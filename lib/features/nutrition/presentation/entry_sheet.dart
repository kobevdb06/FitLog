import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/dialogs.dart';
import '../domain/nutrition_format.dart';
import 'nutrition_screen.dart' show deleteEntryWithUndo;
import '../../../core/widgets/appear.dart';

/// The four meals as chips that wrap: four segments do not fit 360 dp at
/// large text.
class MealChips extends StatelessWidget {
  const MealChips({super.key, required this.meal, required this.onChanged});

  final Meal meal;
  final ValueChanged<Meal> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final m in Meal.values)
          ChoiceChip(
            label: Text(m.label),
            selected: m == meal,
            onSelected: (_) => onChanged(m),
          ),
      ],
    );
  }
}

final _numberInput = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

/// A field for a number of zero or more.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    this.suffix,
    this.onChanged,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final String? suffix;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Room between fields: the floating label of the next one ran into
      // the border of this one.
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: _numberInput,
        decoration: InputDecoration(labelText: label, suffixText: suffix),
        onChanged: onChanged,
      ),
    );
  }
}

/// How much of [food], and at which meal. Grams, or portions when the food
/// has one. Null when you back out.
Future<({double grams, Meal meal})?> showAmountSheet(
  BuildContext context, {
  required FoodRow food,
  required Meal meal,
}) => showAppSheet<({double grams, Meal meal})>(
  context: context,
  title: food.name,
  builder: (context) => _AmountForm(food: food, meal: meal),
);

class _AmountForm extends StatefulWidget {
  const _AmountForm({required this.food, required this.meal});

  final FoodRow food;
  final Meal meal;

  @override
  State<_AmountForm> createState() => _AmountFormState();
}

class _AmountFormState extends State<_AmountForm> {
  late final _amount = TextEditingController(
    text: widget.food.servingGrams == null ? '100' : '1',
  );
  late bool _portions = widget.food.servingGrams != null;
  late Meal _meal = widget.meal;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  double? get _grams {
    final value = parseNutritionNumber(_amount.text, above0: true);
    if (value == null) return null;
    return _portions ? value * widget.food.servingGrams! : value;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = widget.food;
    final grams = _grams;
    final values = grams == null
        ? null
        : Macros(
            kcal: food.kcal100g,
            protein: food.protein100g,
            carbs: food.carbs100g,
            fat: food.fat100g,
          ).forGrams(grams);
    final serving = food.servingGrams;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (serving != null) ...[
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                ChoiceChip(
                  label: Text(
                    '${food.servingName ?? 'Portie'} (${gramsNumber(serving)} g)',
                  ),
                  selected: _portions,
                  onSelected: (_) => setState(() {
                    _portions = true;
                    _amount.text = '1';
                  }),
                ),
                ChoiceChip(
                  label: const Text('Gram'),
                  selected: !_portions,
                  onSelected: (_) => setState(() {
                    _portions = false;
                    _amount.text = fieldNumber(serving);
                  }),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          NumberField(
            controller: _amount,
            autofocus: true,
            label: _portions ? 'Aantal' : 'Hoeveel',
            suffix: _portions ? null : 'g',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            values == null
                ? 'Vul een hoeveelheid in.'
                : '${kcalLabel(values.kcal)}, eiwit ${entryMacro(values.protein)}'
                      ', koolh. ${entryMacro(values.carbs)}'
                      ', vet ${entryMacro(values.fat)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (food.source == FoodSource.openFoodFacts)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                'Gegevens van Open Food Facts, onder de Open Database '
                'License. Kijk ze na.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          MealChips(meal: _meal, onChanged: (m) => setState(() => _meal = m)),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: grams == null
                ? null
                : () => Navigator.of(context).pop((grams: grams, meal: _meal)),
            child: const Text('Toevoegen'),
          ),
        ],
      ),
    );
  }
}

/// Energy, and the macros if you know them, typed in: a quick entry, or
/// changing one. Null when you back out.
Future<({EntryDraft draft, Meal meal})?> showQuickSheet(
  BuildContext context, {
  required Meal meal,
  FoodEntryRow? editing,
}) => showAppSheet<({EntryDraft draft, Meal meal})>(
  context: context,
  title: editing == null ? 'Snel toevoegen' : editing.name,
  builder: (context) => _QuickForm(meal: meal, editing: editing),
);

class _QuickForm extends StatefulWidget {
  const _QuickForm({required this.meal, this.editing});

  final Meal meal;
  final FoodEntryRow? editing;

  @override
  State<_QuickForm> createState() => _QuickFormState();
}

class _QuickFormState extends State<_QuickForm> {
  late final _name = TextEditingController(text: widget.editing?.name);
  late final _kcal = TextEditingController(
    text: fieldNumber(widget.editing?.kcal),
  );
  late final _protein = TextEditingController(
    text: fieldNumber(widget.editing?.protein),
  );
  late final _carbs = TextEditingController(
    text: fieldNumber(widget.editing?.carbs),
  );
  late final _fat = TextEditingController(
    text: fieldNumber(widget.editing?.fat),
  );
  late Meal _meal = widget.meal;

  @override
  void dispose() {
    for (final c in [_name, _kcal, _protein, _carbs, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Empty is not known; anything else must be a number.
  (bool, double?) _optional(TextEditingController c) {
    if (c.text.trim().isEmpty) return (true, null);
    final value = parseNutritionNumber(c.text);
    return (value != null, value);
  }

  EntryDraft? get _draft {
    final kcal = parseNutritionNumber(_kcal.text);
    final (pOk, protein) = _optional(_protein);
    final (cOk, carbs) = _optional(_carbs);
    final (fOk, fat) = _optional(_fat);
    if (kcal == null || !pOk || !cOk || !fOk) return null;
    final name = _name.text.trim();
    return EntryDraft(
      name: name.isEmpty ? 'Snel toegevoegd' : name,
      macros: Macros(kcal: kcal, protein: protein, carbs: carbs, fat: fat),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    void changed(String _) => setState(() {});
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Naam (mag leeg)'),
            ),
          ),
          NumberField(
            controller: _kcal,
            label: 'Energie',
            suffix: 'kcal',
            autofocus: widget.editing == null,
            onChanged: changed,
          ),
          NumberField(
            controller: _protein,
            label: 'Eiwit (mag leeg)',
            suffix: 'g',
            onChanged: changed,
          ),
          NumberField(
            controller: _carbs,
            label: 'Koolhydraten (mag leeg)',
            suffix: 'g',
            onChanged: changed,
          ),
          NumberField(
            controller: _fat,
            label: 'Vet (mag leeg)',
            suffix: 'g',
            onChanged: changed,
          ),
          const SizedBox(height: AppSpacing.md),
          MealChips(meal: _meal, onChanged: (m) => setState(() => _meal = m)),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: draft == null
                ? null
                : () => Navigator.of(context).pop((draft: draft, meal: _meal)),
            child: Text(widget.editing == null ? 'Toevoegen' : 'Opslaan'),
          ),
        ],
      ),
    );
  }
}

/// An entry you tapped: its amount, or its values when it has no amount
/// to go by, its meal, and the way to delete it.
Future<void> showEntrySheet(BuildContext context, FoodEntryRow entry) =>
    showAppSheet<void>(
      context: context,
      title: entry.name,
      builder: (context) => _EntryForm(entry: entry),
    );

class _EntryForm extends ConsumerStatefulWidget {
  const _EntryForm({required this.entry});

  final FoodEntryRow entry;

  @override
  ConsumerState<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<_EntryForm> {
  late final _grams = TextEditingController(
    text: fieldNumber(widget.entry.grams),
  );
  late Meal _meal = Meal.fromWire(widget.entry.meal);

  /// Whether the amount can change: the entry carries its values per 100 g.
  bool get _byAmount =>
      widget.entry.grams != null && widget.entry.kcal100g != null;

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final dao = ref.read(databaseProvider).nutritionDao;
    final entry = widget.entry;
    final navigator = Navigator.of(context);
    if (_byAmount) {
      final grams = parseNutritionNumber(_grams.text, above0: true);
      if (grams == null) return;
      if (grams != entry.grams) await dao.setGrams(entry.id, grams);
    }
    if (_meal.wire != entry.meal) await dao.setMeal(entry.id, _meal);
    navigator.pop();
  }

  Future<void> _editValues() async {
    final dao = ref.read(databaseProvider).nutritionDao;
    final navigator = Navigator.of(context);
    final result = await showQuickSheet(
      context,
      meal: _meal,
      editing: widget.entry,
    );
    if (result == null) return;
    await dao.setValues(
      widget.entry.id,
      result.draft.macros,
      name: result.draft.name,
    );
    if (result.meal.wire != widget.entry.meal) {
      await dao.setMeal(widget.entry.id, result.meal);
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = widget.entry;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${kcalLabel(entry.kcal)}, eiwit ${entryMacro(entry.protein)}'
            ', koolh. ${entryMacro(entry.carbs)}, vet ${entryMacro(entry.fat)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (entry.source == EntrySource.photo)
            Text(
              'AI-schatting',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Swap(
            shown: _byAmount,
            child: _byAmount
                ? NumberField(
                    controller: _grams,
                    label: 'Hoeveel',
                    suffix: 'g',
                    onChanged: (_) => setState(() {}),
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _editValues,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Waarden aanpassen'),
                    ),
                  ),
          ),
          const SizedBox(height: AppSpacing.md),
          MealChips(meal: _meal, onChanged: (m) => setState(() => _meal = m)),
          const SizedBox(height: AppSpacing.md),
          FilledButton(onPressed: _save, child: const Text('Opslaan')),
          TextButton(
            onPressed: () {
              final messenger = ScaffoldMessenger.of(context);
              final dao = ref.read(databaseProvider).nutritionDao;
              Navigator.of(context).pop();
              deleteEntryWithUndo(messenger, dao, entry.id);
            },
            child: const Text('Verwijderen'),
          ),
        ],
      ),
    );
  }
}
