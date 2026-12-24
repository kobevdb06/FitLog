import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/search_field.dart';
import '../../chat/data/ai_client.dart' show FoodLookupException, OffProduct;
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_colors.dart';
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

class _AddFoodScreenState extends ConsumerState<AddFoodScreen> {
  final _query = TextEditingController();
  late Meal _meal = widget.meal;
  late LogTab _tab = widget.tab;
  LogFilter _filter = LogFilter.all;
  bool _favourites = false;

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
    final amount = await showAmountSheet(context, food: food, meal: _meal);
    if (amount == null || !mounted) return;
    await _dao.logFood(
      food: food,
      grams: amount.grams,
      day: widget.day,
      meal: amount.meal,
    );
    if (mounted) _done(food.name, amount.meal);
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
      hintText: 'Naam van de maaltijd',
    );
    if (name == null || name.trim().isEmpty || !_onTop) return;
    final id = await _dao.saveMeal(name);
    if (mounted && _onTop) await showMealEditor(context, mealId: id);
  }

  List<Widget> _savedMeals() => [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _createMeal,
          icon: const Icon(Icons.add),
          label: const Text('Nieuwe maaltijd'),
        ),
      ),
    ),
    ...ref
        .watch(savedMealsProvider)
        .when(
          loading: () => const [PageLoading()],
          error: (error, _) => [
            ErrorState(
              error: error,
              onRetry: () => ref.invalidate(savedMealsProvider),
            ),
          ],
          data: (meals) => [
            if (meals.isEmpty)
              const ListTile(title: Text('Nog geen bewaarde maaltijden.')),
            for (final meal in meals)
              ListTile(
                title: Text(meal.name),
                onTap: () => _logMeal(meal),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: '${meal.name} aanpassen',
                  onPressed: () => showMealEditor(context, mealId: meal.id),
                ),
              ),
          ],
        ),
  ];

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
    final amount = await showAmountSheet(
      context,
      food: unsavedRow(draft),
      meal: _meal,
    );
    if (amount == null || !mounted) return;
    final food = await keepFood(_dao, draft);
    await _dao.logFood(
      food: food,
      grams: amount.grams,
      day: widget.day,
      meal: amount.meal,
    );
    if (mounted) _done(food.name, amount.meal);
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
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Sluiten',
          onPressed: () => context.pop(),
        ),
        title: const Text('Log voeding'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Text(
                  dayTitle(widget.day, ref.watch(nutritionTodayProvider)),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                for (final m in Meal.values)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      label: Text(m.label),
                      selected: m == _meal,
                      onSelected: (_) => setState(() => _meal = m),
                    ),
                  ),
              ],
            ),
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

  Widget _searchTab(BuildContext context) {
    final theme = Theme.of(context);
    final showingMeals = !_favourites && _filter == LogFilter.meals;
    final searching = _query.text.trim().isNotEmpty;
    final settings = ref.watch(settingsProvider).value;
    final online =
        (settings?.trackNutrition ?? false) &&
        (settings?.nutritionOnline ?? false);
    final favorites = ref.watch(favoriteFoodsProvider).value ?? const [];
    final recent = ref.watch(recentFoodsProvider).value ?? const [];
    final base = ref.watch(baseFoodsProvider).value ?? const [];
    final mine = [
      for (final f in ref.watch(ownFoodsProvider).value ?? const <FoodRow>[])
        if (f.source != FoodSource.base) f,
    ];
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    List<Widget> foods(List<FoodRow> list) => [
      for (final food in list)
        _FoodTile(
          food: food,
          onTap: _pick,
          // Changed: the results are read again, so what is logged is what
          // is shown.
          onEdited: () => _onQuery(_query.text),
        ),
    ];

    final List<Widget> results;
    if (showingMeals) {
      results = _savedMeals();
    } else if (_favourites) {
      results = favorites.isEmpty
          ? [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'Nog geen favorieten. Tik op het sterretje van een product.',
                  style: muted,
                ),
              ),
            ]
          : foods(favorites);
    } else if (searching) {
      final shown = _filter == LogFilter.recent
          ? [
              for (final f in recent)
                if (f.name.toLowerCase().contains(
                  _query.text.trim().toLowerCase(),
                ))
                  f,
            ]
          : _found;
      results = [
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              online
                  ? 'Niets bij je producten. Zoek online, of maak het aan.'
                  : 'Niets gevonden. Maak het aan met Nieuw product.',
              style: muted,
            ),
          ),
        ...foods(shown),
        if (online && _filter == LogFilter.all) ..._onlinePart(context),
      ];
    } else {
      results = switch (_filter) {
        LogFilter.recent =>
          recent.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text('Nog niets gegeten.', style: muted),
                  ),
                ]
              : foods(recent),
        LogFilter.mine =>
          mine.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'Producten die je zelf maakt of scant, staan hier.',
                      style: muted,
                    ),
                  ),
                ]
              : foods(mine),
        LogFilter.all => [
          if (recent.isNotEmpty) ...[
            const SectionHeader('Recent'),
            ...foods(recent),
            const SectionHeader('Alle producten'),
          ],
          ...foods(base),
        ],
        LogFilter.meals => const [],
      };
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        if (!showingMeals)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              0,
            ),
            child: SearchField(
              controller: _query,
              hint: 'Zoek producten',
              onChanged: (text) {
                setState(() {});
                _onQuery(text);
              },
              onSubmitted: (_) {
                if (online) _searchOnline();
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            0,
          ),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                icon: Icon(
                  _favourites ? Icons.favorite : Icons.favorite_border,
                ),
                tooltip: 'Favorieten',
                onPressed: () => setState(() => _favourites = !_favourites),
              ),
              for (final f in LogFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: ChoiceChip(
                    label: Text(f.label),
                    selected: !_favourites && _filter == f,
                    onSelected: (_) => setState(() {
                      _favourites = false;
                      _filter = f;
                      if (f != LogFilter.meals) _onQuery(_query.text);
                    }),
                  ),
                ),
            ],
          ),
        ),
        if (!showingMeals)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              0,
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                OutlinedButton.icon(
                  onPressed: _quick,
                  icon: const Icon(Icons.bolt_outlined),
                  label: const Text('Snel'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      _newFood(name: searching ? _query.text.trim() : null),
                  icon: const Icon(Icons.add),
                  label: const Text('Nieuw product'),
                ),
              ],
            ),
          ),
        ...results,
      ],
    );
  }

  List<Widget> _onlinePart(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          0,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _searchOnline,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.travel_explore),
            label: const Text('Zoek online'),
          ),
        ),
      ),
      Reveal(
        child: switch (_onlineError) {
          final error? => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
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
              const SectionHeader('Open Food Facts'),
              if (products.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Text(
                    'Open Food Facts vond niets.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              for (final product in products)
                ListTile(
                  leading: const Icon(Icons.public),
                  title: Text(product.name),
                  subtitle: Text(
                    [
                      'Open Food Facts',
                      ?product.brand,
                      if (product.kcal100g case final kcal?)
                        '${kcalLabel(kcal)} per 100 g'
                      else
                        'kcal niet bekend',
                    ].join(', '),
                  ),
                  onTap: () => _pickOnline(product),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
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
  mine('Mijn producten'),
  recent('Recent'),
  meals('Maaltijden');

  const LogFilter(this.label);
  final String label;
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.food, required this.onTap, this.onEdited});

  final FoodRow food;
  final ValueChanged<FoodRow> onTap;
  final VoidCallback? onEdited;

  @override
  Widget build(BuildContext context) {
    final serving = food.servingGrams;
    return ListTile(
      leading: Icon(food.favorite ? Icons.star : Icons.restaurant_outlined),
      title: Text(food.name),
      subtitle: Text(
        serving == null
            ? foodLine(food)
            : [
                // Its licence asks for the source under each product.
                if (food.source == FoodSource.openFoodFacts) 'Open Food Facts',
                kcalLabel(food.kcal100g * serving / 100),
                '${food.servingName ?? 'portie'} (${gramsNumber(serving)} g)',
              ].join(', '),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.edit_outlined),
        tooltip: 'Product aanpassen',
        onPressed: () async {
          await context.push(Routes.nutritionFood(food.id));
          onEdited?.call();
        },
      ),
      onTap: () => onTap(food),
    );
  }
}
