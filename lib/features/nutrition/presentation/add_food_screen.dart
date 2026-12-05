import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/providers/core_providers.dart';
import '../../chat/data/ai_client.dart' show FoodLookupException, OffProduct;
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../domain/nutrition_format.dart';
import 'barcode_scan_screen.dart';
import 'entry_sheet.dart';
import 'nutrition_lookup.dart';
import 'nutrition_providers.dart';
import 'photo_estimate_screen.dart';

/// Adding something to a day: your favourites and recent foods without
/// typing, a search through your own foods, a scan, a quick entry, or a
/// new food. Online only with *Producten online opzoeken* on: a scan your
/// own foods do not know, and *Zoek online* (DECISIONS 320).
class AddFoodScreen extends ConsumerStatefulWidget {
  const AddFoodScreen({super.key, required this.day, required this.meal});

  final int day;
  final Meal meal;

  @override
  ConsumerState<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends ConsumerState<AddFoodScreen> {
  final _query = TextEditingController();
  late Meal _meal = widget.meal;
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
        .searchFoods(text);
    if (mounted && search == _search) setState(() => _found = found);
  }

  NutritionDao get _dao => ref.read(databaseProvider).nutritionDao;

  /// Whether this screen is the one on top: a late answer does not open
  /// anything over a screen you went to in the meantime.
  bool get _onTop => mounted && (ModalRoute.of(context)?.isCurrent ?? false);

  /// Says what went where, and closes this screen - only this one.
  void _done(String name, Meal meal) {
    showSnack(context, '$name bij ${meal.label.toLowerCase()}');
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
      showSnack(context, 'Open Food Facts kent de kcal niet. Vul ze aan.');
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

  /// A scan looks in your own foods first, then at Open Food Facts when
  /// that is on; one found nowhere becomes a new food with its barcode.
  Future<void> _scan() async {
    if (_busy) return;
    final code = await BarcodeScanScreen.open(context);
    if (code == null || !mounted) return;
    setState(() => _busy = true);
    final BarcodeResult result;
    try {
      result = await ref.read(nutritionLookupProvider).barcode(code);
    } on FoodLookupException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (!_onTop) return;
      showSnack(context, e.message, isError: true);
      await _newFood(barcode: code);
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!_onTop) return;
    switch (result) {
      case FoundLocally(:final food):
        await _pick(food);
      case FoundOnline(:final product):
        await _pickOnline(product);
      case NotFound(:final lookedUp):
        showSnack(
          context,
          lookedUp
              ? 'Open Food Facts kent deze barcode niet. Vul hem een keer in.'
              : 'Niet bij je producten. Vul het een keer in.',
        );
        await _newFood(barcode: code);
    }
  }

  /// A photo of the plate: taken, scaled down, and handed to the estimate
  /// screen, which sends nothing until you tap there.
  Future<void> _photo() async {
    final photo = await pickPlate(context);
    if (photo == null || !mounted) return;
    final added = await context.push<bool>(
      Routes.nutritionPhoto(widget.day, _meal.wire),
      extra: photo,
    );
    if (added == true && mounted) context.pop();
  }

  /// One request per tap, never while typing: Open Food Facts allows ten
  /// searches a minute.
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
    final searching = _query.text.trim().isNotEmpty;
    final settings = ref.watch(settingsProvider).value;
    final online =
        (settings?.trackNutrition ?? false) &&
        (settings?.nutritionOnline ?? false);
    final favorites = ref.watch(favoriteFoodsProvider).value ?? const [];
    final recent = ref.watch(recentFoodsProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Toevoegen · ${dayTitle(widget.day, ref.watch(nutritionTodayProvider))}',
        ),
      ),
      // While a scan or search is on its way, nothing else starts: its
      // answer would land on whatever was opened meanwhile.
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                0,
              ),
              child: MealChips(
                meal: _meal,
                onChanged: (m) => setState(() => _meal = m),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Zoek in je producten',
                ),
                onChanged: (text) {
                  setState(() {});
                  _onQuery(text);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _scan,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scannen'),
                  ),
                  if (ref.watch(photoEstimateAvailableProvider))
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _photo,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Foto'),
                    ),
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
            if (searching) ...[
              const SectionHeader('In je producten'),
              if (_found.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Text(
                    'Niets gevonden. Maak het aan met Nieuw product.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              for (final food in _found) _FoodTile(food: food, onTap: _pick),
              if (online) ...[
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
                if (_onlineError case final error?)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      error,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                if (_online case final products?) ...[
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
                        ].join(' · '),
                      ),
                      onTap: () => _pickOnline(product),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'Gegevens van Open Food Facts, onder de Open Database '
                      'License. Een product wordt pas bewaard als je het '
                      'toevoegt.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ] else ...[
              if (favorites.isNotEmpty) ...[
                const SectionHeader('Favorieten'),
                for (final food in favorites)
                  _FoodTile(food: food, onTap: _pick),
              ],
              if (recent.isNotEmpty) ...[
                const SectionHeader('Recent'),
                for (final food in recent) _FoodTile(food: food, onTap: _pick),
              ],
              if (favorites.isEmpty && recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Wat je vaak eet, staat hier straks klaar. Begin met '
                    'zoeken, scannen of een nieuw product.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.food, required this.onTap});

  final FoodRow food;
  final ValueChanged<FoodRow> onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(food.favorite ? Icons.star : Icons.restaurant_outlined),
      title: Text(food.name),
      subtitle: Text(foodLine(food)),
      trailing: IconButton(
        icon: const Icon(Icons.edit_outlined),
        tooltip: 'Product aanpassen',
        onPressed: () => context.push(Routes.nutritionFood(food.id)),
      ),
      onTap: () => onTap(food),
    );
  }
}
