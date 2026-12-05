import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../domain/nutrition_format.dart';
import 'barcode_scan_screen.dart';
import 'entry_sheet.dart';
import 'nutrition_providers.dart';

/// Adding something to a day: your favourites and recent foods without
/// typing, a search through your own foods, a scan, a quick entry, or a
/// new food. Nothing here goes online (DECISIONS 320).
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

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _onQuery(String text) async {
    final search = ++_search;
    final found = await ref
        .read(databaseProvider)
        .nutritionDao
        .searchFoods(text);
    if (mounted && search == _search) setState(() => _found = found);
  }

  NutritionDao get _dao => ref.read(databaseProvider).nutritionDao;

  /// Says what went where, and closes this screen.
  void _done(String name, Meal meal) {
    showSnack(context, '$name bij ${meal.label.toLowerCase()}');
    context.pop();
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

  Future<void> _newFood({String? barcode, String? name}) async {
    final food = await context.push<FoodRow>(
      Routes.nutritionFoodNewWith(barcode: barcode, name: name),
    );
    if (food != null && mounted) await _pick(food);
  }

  /// A scan looks in your own foods; one it does not find becomes a new
  /// food with its barcode filled in.
  Future<void> _scan() async {
    final code = await BarcodeScanScreen.open(context);
    if (code == null || !mounted) return;
    final food = await _dao.foodByBarcode(code);
    if (!mounted) return;
    if (food != null) {
      await _pick(food);
      return;
    }
    showSnack(context, 'Niet bij je producten. Vul het een keer in.');
    await _newFood(barcode: code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final searching = _query.text.trim().isNotEmpty;
    final favorites = ref.watch(favoriteFoodsProvider).value ?? const [];
    final recent = ref.watch(recentFoodsProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Toevoegen · ${dayTitle(widget.day, ref.watch(nutritionTodayProvider))}',
        ),
      ),
      body: ListView(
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
                  onPressed: _scan,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scannen'),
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
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Text(
                  'Niets gevonden. Maak het aan met Nieuw product.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            for (final food in _found) _FoodTile(food: food, onTap: _pick),
          ] else ...[
            if (favorites.isNotEmpty) ...[
              const SectionHeader('Favorieten'),
              for (final food in favorites) _FoodTile(food: food, onTap: _pick),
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
