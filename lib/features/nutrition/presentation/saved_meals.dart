import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../domain/nutrition_format.dart';
import '../../../core/widgets/appear.dart';

final savedMealsProvider = StreamProvider.autoDispose<List<FoodMealRow>>(
  (ref) => ref.watch(databaseProvider).nutritionDao.watchMeals(),
);

final _mealItemsProvider = StreamProvider.autoDispose
    .family<List<FoodMealItemRow>, String>(
      (ref, id) => ref.watch(databaseProvider).nutritionDao.watchMealItems(id),
    );

void showLoggedEntriesUndo(
  ScaffoldMessengerState messenger,
  NutritionDao dao,
  List<String> ids,
  String message,
) {
  showUndo(
    messenger,
    message,
    kind: MessageKind.done,
    onUndo: () => dao.undoLoggedEntries(ids),
  );
}

Future<void> showMealEditor(BuildContext context, {required String mealId}) =>
    showAppSheet<void>(
      context: context,
      title: 'Maaltijd aanpassen',
      builder: (context) => Arriving(child: _MealEditor(mealId: mealId)),
    );

class _MealEditor extends ConsumerWidget {
  const _MealEditor({required this.mealId});

  final String mealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dao = ref.watch(databaseProvider).nutritionDao;
    final meals = ref.watch(savedMealsProvider);
    if (meals.hasError) {
      return ErrorState(
        error: meals.error!,
        onRetry: () => ref.invalidate(savedMealsProvider),
      );
    }
    final rows = meals.value;
    if (rows == null) return const PageLoading();
    final current = rows.where((row) => row.id == mealId).firstOrNull;
    if (current == null) return const SizedBox.shrink();
    final name = current.name;
    final items = ref.watch(_mealItemsProvider(mealId));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(name),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final changed = await promptForText(
                context,
                title: 'Naam van de maaltijd',
                label: 'Naam',
                initialValue: name,
              );
              if (changed != null && changed.trim().isNotEmpty) {
                await dao.renameMeal(mealId, changed);
              }
            },
          ),
          ...items.when(
            loading: () => const [PageLoading()],
            error: (error, _) => [
              ErrorState(
                error: error,
                onRetry: () => ref.invalidate(_mealItemsProvider(mealId)),
              ),
            ],
            data: (rows) => [
              if (rows.isEmpty) const Text('Nog geen onderdelen.'),
              MovingRows(
                items: rows,
                of: mealId,
                idOf: (item) => item.id,
                builder: (context, _, item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.name),
                  subtitle: Text(
                    [
                      if (item.grams case final grams?)
                        '${gramsNumber(grams)} g',
                      kcalLabel(item.kcal),
                    ].join(', '),
                  ),
                  onTap: () async {
                    final grams = await _askGrams(
                      context,
                      item.name,
                      item.grams,
                    );
                    if (grams == null) return;
                    final changed = await dao.setMealItemGrams(
                      mealId,
                      item.id,
                      grams,
                    );
                    if (!changed && context.mounted) {
                      showMessage(
                        context,
                        MessageKind.info,
                        'Hoeveelheid niet aangepast',
                      );
                    }
                  },
                  trailing: IconButton(
                    tooltip: '${item.name} schrappen',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => dao.deleteMealItem(mealId, item.id),
                  ),
                ),
              ),
            ],
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final food = await showAppSheet<FoodRow>(
                context: context,
                title: 'Product zoeken',
                builder: (context) => _MealFoodSearch(dao: dao),
              );
              if (food == null || !context.mounted) return;
              final grams = await _askGrams(
                context,
                food.name,
                food.servingGrams ?? 100,
              );
              if (grams == null) return;
              final added = await dao.addMealFood(mealId, food.id, grams);
              if (!added && context.mounted) {
                showMessage(
                  context,
                  MessageKind.info,
                  'Product niet toegevoegd',
                );
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Product toevoegen'),
          ),
          AskButton(
            'Maaltijd verwijderen',
            weight: AskWeight.plainDanger,
            onPressed: () async {
              final confirmed = await confirm(
                context,
                title: 'Maaltijd verwijderen?',
                message: 'Wat je al logde blijft staan.',
                confirmLabel: 'Verwijderen',
                destructive: true,
              );
              if (!confirmed || !context.mounted) return;
              await dao.deleteMeal(mealId);
              if (context.mounted &&
                  ModalRoute.of(context)?.isCurrent == true) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
    );
  }
}

/// How much of it, on the pad; null when you back out or leave it empty.
Future<double?> _askGrams(
  BuildContext context,
  String name,
  double? grams,
) async {
  final result = await showKeypadSheet(
    context: context,
    kind: KeypadFieldKind.distance,
    title: name,
    unitLabel: 'g',
    initialValue: KeypadValue(grams == null ? '' : fieldNumber(grams)),
    steps: const [10, 50],
    replace: true,
  );
  final value = result?.number;
  return value == null || value <= 0 ? null : value;
}

class _MealFoodSearch extends StatefulWidget {
  const _MealFoodSearch({required this.dao});

  final NutritionDao dao;

  @override
  State<_MealFoodSearch> createState() => _MealFoodSearchState();
}

class _MealFoodSearchState extends State<_MealFoodSearch> {
  Future<List<FoodRow>>? _results;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          decoration: const InputDecoration(hintText: 'Zoek producten'),
          onChanged: (value) => setState(() {
            _results = value.trim().isEmpty
                ? null
                : widget.dao.searchFoods(value);
          }),
        ),
        Reveal(
          child: _results != null
              ? FutureBuilder<List<FoodRow>>(
                  future: _results,
                  builder: (context, snapshot) {
                    // Every letter is another search: what was found stays until the
                    // next answer is there.
                    if (!snapshot.hasData && !snapshot.hasError) {
                      return const PageLoading();
                    }
                    if (snapshot.hasError) {
                      return const ListTile(title: Text('Zoeken is mislukt.'));
                    }
                    final foods = snapshot.requireData;
                    return Column(
                      children: [
                        if (foods.isEmpty)
                          const ListTile(title: Text('Niets gevonden.')),
                        for (final food in foods)
                          ListTile(
                            title: Text(food.name),
                            subtitle: food.brand == null
                                ? null
                                : Text(food.brand!),
                            onTap: () => Navigator.of(context).pop(food),
                          ),
                      ],
                    );
                  },
                )
              : null,
        ),
      ],
    ),
  );
}
