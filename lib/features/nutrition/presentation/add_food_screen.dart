import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/tab_press.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/search_field.dart';
import '../../chat/data/ai_client.dart' show FoodLookupException, OffProduct;
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/fit_camera_view.dart';
import '../../../routing/routes.dart';
import '../../share/domain/scanned_qr.dart';
import '../domain/nutrition_format.dart';
import 'barcode_scan_screen.dart';
import 'entry_sheet.dart';
import 'nutrition_lookup.dart';
import 'nutrition_providers.dart';
import 'photo_estimate_screen.dart';
import 'saved_meals.dart';
import '../../../core/widgets/appear.dart';

/// Log voeding: three tabs at the bottom - AI-scan, Zoek and Barcode. Zoek
/// has your recent foods and the base list without typing, your foods and
/// the base list while typing, Snel and Nieuw product always; online only
/// with *Producten online opzoeken* on (DECISIONS 320, 328).
class AddFoodScreen extends ConsumerStatefulWidget {
  const AddFoodScreen({
    super.key,
    required this.day,
    required this.meal,
    this.tab = LogTab.search,
  });

  final int day;
  final Meal meal;

  /// The tab it opens on.
  final LogTab tab;

  @override
  ConsumerState<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends ConsumerState<AddFoodScreen>
    with SingleTickerProviderStateMixin {
  final _query = TextEditingController();
  late Meal _meal = widget.meal;
  late LogTab _tab = widget.tab;
  LogFilter _filter = LogFilter.all;
  late final _tabs = TabController(
    length: LogFilter.values.length,
    vsync: this,
  );

  /// A scanned code being handled, a sheet for it included: the camera
  /// rests meanwhile.
  bool _handling = false;
  List<FoodRow> _found = const [];

  /// The search that answered last; an older one coming in late is dropped.
  int _search = 0;

  /// What Open Food Facts found for [_onlineTerm]; not stored until picked.
  List<OffProduct>? _online;
  String? _onlineTerm;
  String? _onlineError;

  /// A scan or a search on its way: one at a time, and nothing new is
  /// started until it is back.
  bool _busy = false;

  @override
  void dispose() {
    _query.dispose();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _onQuery(String text) async {
    if (text.trim() != _onlineTerm) {
      _online = null;
      _onlineError = null;
    }
    final search = ++_search;
    final found = await ref
        .read(databaseProvider)
        .nutritionDao
        .searchFoods(
          text,
          sources: _filter == LogFilter.mine
              ? const {FoodSource.own, FoodSource.openFoodFacts}
              : null,
        );
    if (mounted && search == _search) setState(() => _found = found);
  }

  NutritionDao get _dao => ref.read(databaseProvider).nutritionDao;

  /// Whether this screen is the one on top: a late answer does not open
  /// anything over a screen you went to in the meantime.
  bool get _onTop => mounted && (ModalRoute.of(context)?.isCurrent ?? false);

  /// Says what went where, and closes this screen - only this one.
  void _done(String name, Meal meal) {
    showMessage(
      context,
      MessageKind.done,
      '$name bij ${meal.label.toLowerCase()}',
    );
    if (_onTop) context.pop();
  }

  Future<void> _pick(FoodRow food) async {
    var now = food;
    final grams = await showAmountSheet(
      context,
      food: food,
      change: () async {
        await context.push(Routes.nutritionFood(food.id));
        final changed = await _dao.foodById(food.id);
        // The results are read again too: what is logged is what is shown.
        if (mounted) unawaited(_onQuery(_query.text));
        if (changed == null || changed.archived) return null;
        return now = changed;
      },
    );
    if (grams == null || !mounted) return;
    final meal = _meal;
    await _dao.logFood(food: now, grams: grams, day: widget.day, meal: meal);
    if (mounted) _done(now.name, meal);
  }

  Future<void> _pickMeal() async {
    final eaten = await _dao.entries(from: widget.day, to: widget.day);
    if (!mounted) return;
    final kcal = <Meal, double>{};
    for (final entry in eaten) {
      final meal = Meal.fromWire(entry.meal);
      kcal[meal] = (kcal[meal] ?? 0) + entry.kcal;
    }
    final picked = await pickMeal(
      context,
      current: _meal,
      note: '${fullDay(widget.day)}.',
      kcal: kcal,
    );
    if (picked != null && mounted) setState(() => _meal = picked);
  }

  Future<void> _quick() async {
    final result = await showQuickSheet(context, meal: _meal);
    if (result == null || !mounted) return;
    await _dao.logEntries(
      [result.draft],
      day: widget.day,
      meal: result.meal,
      source: EntrySource.quick,
    );
    if (mounted) _done(result.draft.name, result.meal);
  }

  Future<void> _logMeal(FoodMealRow meal) async {
    if (_busy) return;
    final dao = _dao;
    final destination = _meal;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final ids = await dao.logMeal(
        meal.id,
        day: widget.day,
        meal: destination,
      );
      if (ids.isEmpty) {
        if (mounted && _onTop) {
          showMessage(
            context,
            MessageKind.info,
            'Deze maaltijd heeft geen onderdelen',
          );
        }
        return;
      }
      showLoggedEntriesUndo(
        messenger,
        dao,
        ids,
        '${meal.name} bij ${destination.label.toLowerCase()}',
      );
      if (mounted && _onTop) context.pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createMeal() async {
    final name = await promptForText(
      context,
      title: 'Nieuwe maaltijd',
      label: 'Naam',
      hintText: 'bijvoorbeeld Ontbijt met kwark',
    );
    if (name == null || name.trim().isEmpty || !_onTop) return;
    final id = await _dao.saveMeal(name);
    if (mounted && _onTop) await showMealEditor(context, mealId: id);
  }

  List<Widget> _savedMeals() => ref
      .watch(savedMealsProvider)
      .when(
        loading: () => const [SliverToBoxAdapter(child: PageLoading())],
        error: (error, _) => [
          SliverToBoxAdapter(
            child: ErrorState(
              error: error,
              onRetry: () => ref.invalidate(savedMealsProvider),
            ),
          ),
        ],
        data: (meals) => meals.isEmpty
            ? [
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.restaurant_outlined,
                    title: 'Nog geen maaltijden',
                    message:
                        'Bewaar wat je vaak samen eet, en log het in een keer.',
                    actionLabel: 'Nieuwe maaltijd',
                    onAction: _createMeal,
                  ),
                ),
              ]
            : [
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.md),
                ),
                SliverCard(
                  count: meals.length,
                  row: (index) {
                    final meal = meals[index];
                    return LooseRow(
                      title: meal.name,
                      inset: kCardInset,
                      onTap: () => _logMeal(meal),
                      trailing: IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: '${meal.name} aanpassen',
                        onPressed: () =>
                            showMealEditor(context, mealId: meal.id),
                      ),
                    );
                  },
                ),
              ],
      );

  Future<void> _newFood({
    String? barcode,
    String? name,
    FoodDraft? draft,
  }) async {
    final food = await context.push<FoodRow>(
      Routes.nutritionFoodNewWith(barcode: barcode, name: name),
      extra: draft,
    );
    if (food != null && mounted) await _pick(food);
  }

  /// A product of Open Food Facts: shown with its amount first, and only
  /// stored once you add it. Without kcal, you fill that in first.
  Future<void> _pickOnline(OffProduct product) async {
    // A barcode you already have is yours, with your values: what is shown
    // is what is logged.
    if (normalizeBarcode(product.barcode) case final code?) {
      final own = await _dao.foodByBarcode(code);
      if (!mounted) return;
      if (own != null) {
        await _pick(own);
        return;
      }
    }
    final draft = draftOf(product);
    if (draft == null) {
      showMessage(
        context,
        MessageKind.info,
        'Open Food Facts kent de kcal niet. Vul ze aan.',
      );
      await _newFood(draft: partialDraftOf(product));
      return;
    }
    final grams = await showAmountSheet(context, food: unsavedRow(draft));
    if (grams == null || !mounted) return;
    final meal = _meal;
    final food = await keepFood(_dao, draft);
    await _dao.logFood(food: food, grams: grams, day: widget.day, meal: meal);
    if (mounted) _done(food.name, meal);
  }

  /// A scanned barcode: your own foods first, then Open Food Facts when
  /// that is on; one found nowhere becomes a new food with its barcode.
  /// The camera rests until all that is done, and an answer that comes in
  /// after you went to another tab opens nothing.
  Future<void> _onCode(String code) async {
    if (_busy || _handling) return;
    setState(() => _handling = true);
    try {
      await _handleCode(code);
    } finally {
      if (mounted) setState(() => _handling = false);
    }
  }

  Future<void> _onProduct(ScannedProduct scan) async {
    if (_busy || _handling || !_onTop || _tab != LogTab.barcode) return;
    final product = scan.product;
    setState(() => _handling = true);
    try {
      await _newFood(
        draft: FoodDraft(
          name: product.name,
          brand: product.brand,
          barcode: product.barcode,
          kcal100g: product.kcal100g,
          protein100g: product.protein100g,
          carbs100g: product.carbs100g,
          fat100g: product.fat100g,
          fiber100g: product.fiber100g,
          servingName: product.servingName,
          servingGrams: product.servingGrams,
        ),
      );
    } finally {
      if (mounted) setState(() => _handling = false);
    }
  }

  Future<void> _handleCode(String code) async {
    setState(() => _busy = true);
    final BarcodeResult result;
    try {
      result = await ref.read(nutritionLookupProvider).barcode(code);
    } on FoodLookupException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (!_onTop || _tab != LogTab.barcode) return;
      showMessage(context, MessageKind.failed, e.message);
      await _newFood(barcode: code);
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!_onTop || _tab != LogTab.barcode) return;
    switch (result) {
      case FoundLocally(:final food):
        await _pick(food);
      case FoundOnline(:final product):
        await _pickOnline(product);
      case NotFound(:final lookedUp):
        showMessage(
          context,
          MessageKind.info,
          lookedUp
              ? 'Open Food Facts kent deze barcode niet. ${ref.read(photoEstimateAvailableProvider) ? 'Fotografeer het etiket, of vul hem in.' : 'Vul hem een keer in.'}'
              : 'Niet bij je producten. ${ref.read(photoEstimateAvailableProvider) ? 'Fotografeer het etiket, of vul het in.' : 'Vul het een keer in.'}',
        );
        await _newFood(barcode: code);
    }
  }

  /// *Scan* under FitLog's camera: the estimate starts at once, and what it
  /// finds is checked there before anything is added (DECISIONS 340).
  Future<void> _scan(String path) async {
    final Uint8List photo;
    try {
      photo = await ref.read(photoPreparerProvider)(path, kPlateLongEdge);
    } on Object {
      if (mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Die foto kon niet gelezen worden',
        );
      }
      return;
    }
    if (!mounted) return;
    final added = await context.push<bool>(
      Routes.nutritionPhoto(widget.day, _meal.wire, scan: true),
      extra: photo,
    );
    if (added == true && mounted) context.pop();
  }

  /// One request per tap or Enter, never while typing: Open Food Facts
  /// allows ten searches a minute.
  Future<void> _searchOnline() async {
    final term = _query.text.trim();
    if (_busy || term.isEmpty || term == _onlineTerm && _online != null) {
      return;
    }
    setState(() {
      _busy = true;
      _onlineError = null;
    });
    try {
      final found = await ref.read(nutritionLookupProvider).search(term);
      // An answer for a term that is no longer there is not shown under
      // the new one.
      if (!mounted || _query.text.trim() != term) return;
      setState(() {
        _online = found;
        _onlineTerm = term;
      });
    } on FoodLookupException catch (e) {
      if (mounted && _query.text.trim() == term) {
        setState(() => _onlineError = e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = _query.text.trim();
    return Scaffold(
      appBar: AppBar(
        // The page scrolls under it in the same colour.
        scrolledUnderElevation: 0,
        toolbarHeight: max(
          kToolbarHeight,
          MediaQuery.textScalerOf(context).scale(44) + AppSpacing.sm,
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Sluiten',
          onPressed: () => context.pop(),
        ),
        titleSpacing: 0,
        title: Tooltip(
          message: 'Ander moment',
          child: InkWell(
            onTap: _pickMeal,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _meal.label,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      const Icon(Icons.expand_more, size: 20),
                    ],
                  ),
                  Text(
                    fullDay(widget.day),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          PopupMenuButton<VoidCallback>(
            popUpAnimationStyle: AppMotion.popup,
            tooltip: 'Nieuw',
            icon: const Icon(Icons.add),
            enabled: !_busy,
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              menuItem(
                value: _quick,
                icon: Icons.bolt_outlined,
                label: 'Snel toevoegen',
              ),
              menuItem(
                value: () => _newFood(name: name.isEmpty ? null : name),
                icon: Icons.add,
                label: 'Nieuw product',
              ),
              menuItem(
                value: _createMeal,
                icon: Icons.restaurant_outlined,
                label: 'Nieuwe maaltijd',
              ),
            ],
          ),
        ],
        bottom: _tab != LogTab.search
            ? null
            : TabPress(
                child: TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  labelPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  onTap: (index) {
                    setState(() => _filter = LogFilter.values[index]);
                    if (_filter != LogFilter.meals) _onQuery(_query.text);
                  },
                  tabs: [
                    for (final filter in LogFilter.values)
                      Tab(child: TabWord(filter.label)),
                  ],
                ),
              ),
      ),
      // While a scan or search is on its way, nothing else starts: its
      // answer would land on whatever was opened meanwhile.
      body: AbsorbPointer(
        absorbing: _busy,
        child: switch (_tab) {
          LogTab.photo => _photoTab(context),
          LogTab.search => _searchTab(context),
          LogTab.barcode => Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: BarcodeScanView(
              onCode: _onCode,
              onProduct: _onProduct,
              paused: _busy || _handling,
            ),
          ),
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: ChoiceBar<LogTab>(
            values: const [LogTab.photo, LogTab.search, LogTab.barcode],
            label: (tab) => switch (tab) {
              LogTab.photo => 'AI-scan',
              LogTab.search => 'Zoek',
              LogTab.barcode => 'Barcode',
            },
            selected: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
        ),
      ),
    );
  }

  Widget _photoTab(BuildContext context) {
    final theme = Theme.of(context);
    final available = ref.watch(photoEstimateAvailableProvider);
    // With the coach on, the camera is open straight away (DECISIONS 340).
    if (available) {
      return FitCameraView(
        hint: 'Zet je bord in het kader',
        frame: true,
        confirmLabel: 'Scan',
        confirmIcon: Icons.auto_awesome_outlined,
        onConfirm: _scan,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Icon(
          Icons.auto_awesome_outlined,
          size: 56,
          color: AppColors.accentOf(context),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Een foto van je bord',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Een foto van je bord, geschat door Gemini. Daarvoor zet je '
          'eerst de AI-coach aan met een sleutel van Google.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: () => context.push(Routes.coachKey),
          child: const Text('Coach aanzetten'),
        ),
      ],
    );
  }

  Widget _searchTab(BuildContext context) => CustomScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    slivers: [
      if (_filter != LogFilter.meals)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: SearchField(
              controller: _query,
              hint: 'Zoek een product',
              onChanged: (text) {
                setState(() {});
                _onQuery(text);
              },
              onSubmitted: (_) {
                if (_mayOnline) _searchOnline();
              },
            ),
          ),
        ),
      ...switch (_query.text.trim()) {
        _ when _filter == LogFilter.meals => _savedMeals(),
        '' => _lists(),
        final term => _results(term),
      },
      const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
    ],
  );

  bool get _mayOnline {
    final settings = ref.watch(settingsProvider).value;
    return (settings?.trackNutrition ?? false) &&
        (settings?.nutritionOnline ?? false);
  }

  List<FoodRow> get _recent => ref.watch(recentFoodsProvider).value ?? const [];
  List<FoodRow> get _favourites =>
      ref.watch(favoriteFoodsProvider).value ?? const [];

  /// Foods under a heading that says once what the numbers are of.
  List<Widget> _foods(String title, List<FoodRow> foods) => [
    SliverToBoxAdapter(child: SectionHeader(title, note: 'per 100 g')),
    SliverCard(
      count: foods.length,
      row: (index) {
        final food = foods[index];
        return _FoodLine(
          name: food.name,
          more: [
            // Its licence asks for the source under each product.
            if (food.source == FoodSource.openFoodFacts) 'Open Food Facts',
            if (food.brand case final brand? when brand.isNotEmpty) brand,
            if (food.protein100g case final protein?)
              '${gramsNumber(protein)} g eiwit',
          ],
          kcal: food.kcal100g,
          onTap: () => _pick(food),
        );
      },
    ),
  ];

  Widget _empty(IconData icon, String title, String message) =>
      SliverToBoxAdapter(
        child: EmptyState(icon: icon, title: title, message: message),
      );

  /// What stands there before you type.
  List<Widget> _lists() {
    switch (_filter) {
      case LogFilter.all:
        final base = ref.watch(baseFoodsProvider).value ?? const [];
        return [
          if (_recent.isNotEmpty) ..._foods('Recent', _recent),
          if (base.isNotEmpty) ..._foods('Alle producten', base),
        ];
      case LogFilter.recent:
        return _recent.isEmpty
            ? [
                _empty(
                  Icons.history,
                  'Nog niets gegeten',
                  'Wat je toevoegt, vind je hier snel terug.',
                ),
              ]
            : _foods('Laatst gegeten', _recent);
      case LogFilter.favourites:
        return _favourites.isEmpty
            ? [
                _empty(
                  Icons.star_border,
                  'Nog geen favorieten',
                  'Tik op het sterretje van een product.',
                ),
              ]
            : _foods('Favorieten', _favourites);
      case LogFilter.mine:
        final mine = [
          for (final food
              in ref.watch(ownFoodsProvider).value ?? const <FoodRow>[])
            if (food.source != FoodSource.base) food,
        ];
        return mine.isEmpty
            ? [
                _empty(
                  Icons.inventory_2_outlined,
                  'Nog geen eigen producten',
                  'Wat je zelf maakt of scant, staat hier.',
                ),
              ]
            : _foods('Eigen producten', mine);
      case LogFilter.meals:
        return const [];
    }
  }

  /// What goes with [term], and where else to look.
  List<Widget> _results(String term) {
    List<FoodRow> among(List<FoodRow> foods) => [
      for (final food in foods)
        if (food.name.toLowerCase().contains(term.toLowerCase())) food,
    ];
    final shown = switch (_filter) {
      LogFilter.recent => among(_recent),
      LogFilter.favourites => among(_favourites),
      _ => _found,
    };
    final theme = Theme.of(context);
    return [
      if (shown.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Text(
              'Niets gevonden bij je producten.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        )
      else
        ..._foods('Gevonden', shown),
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader('Niet wat je zoekt?'),
            CardRows(
              children: [
                if (_mayOnline)
                  LooseRow(
                    leading: _busy
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.travel_explore,
                            color: AppColors.accentOf(context),
                          ),
                    title: 'Zoek online',
                    subtitle: 'Bij Open Food Facts',
                    inset: kCardInset,
                    onTap: _busy ? null : _searchOnline,
                  ),
                LooseRow(
                  leading: Icon(Icons.add, color: AppColors.accentOf(context)),
                  title: 'Maak "$term" zelf aan',
                  subtitle: 'Met de cijfers van het etiket',
                  inset: kCardInset,
                  onTap: () => _newFood(name: term),
                ),
              ],
            ),
            if (_mayOnline) ..._onlinePart(context),
          ],
        ),
      ),
    ];
  }

  List<Widget> _onlinePart(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Reveal(
        child: switch (_onlineError) {
          final error? => Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              0,
            ),
            child: Text(
              error,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
          _ => null,
        },
      ),
      Reveal(
        child: switch (_online) {
          final products? => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                'Open Food Facts',
                note: products.isEmpty ? null : 'per 100 g',
              ),
              if (products.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  child: Text(
                    'Open Food Facts vond niets.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (products.isNotEmpty)
                CardRows(
                  children: [
                    for (final product in products)
                      _FoodLine(
                        name: product.name,
                        more: ['Open Food Facts', ?product.brand],
                        kcal: product.kcal100g,
                        onTap: () => _pickOnline(product),
                      ),
                  ],
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.xl,
                  0,
                ),
                child: Text(
                  'Gegevens van Open Food Facts, onder de Open Database License. '
                  'Een product wordt pas bewaard als je het toevoegt.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          _ => null,
        },
      ),
    ];
  }
}

/// The tabs of Log voeding.
enum LogTab {
  photo,
  search,
  barcode;

  static LogTab fromWire(String? wire) => switch (wire) {
    'foto' => LogTab.photo,
    'barcode' => LogTab.barcode,
    _ => LogTab.search,
  };
}

/// What the search tab shows.
enum LogFilter {
  all('Alles'),
  recent('Recent'),
  favourites('Favoriet'),
  mine('Eigen'),
  meals('Maaltijden');

  const LogFilter(this.label);
  final String label;
}

/// A food in a card: its name, a little about it, and its kcal on the right.
class _FoodLine extends StatelessWidget {
  const _FoodLine({
    required this.name,
    required this.more,
    required this.kcal,
    required this.onTap,
  });

  final String name;
  final List<String> more;

  /// Null when it is not known.
  final double? kcal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LooseRow(
      title: name,
      subtitle: more.isEmpty ? null : more.join(', '),
      inset: kCardInset,
      onTap: onTap,
      trailing: Text.rich(
        TextSpan(
          text: kcal == null ? '?' : kcalNumber(kcal!),
          children: [
            TextSpan(
              text: ' kcal',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        style: theme.textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
