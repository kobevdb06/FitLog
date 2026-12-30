import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/fields.dart';
import '../domain/nutrition_format.dart';
import 'nutrition_screen.dart' show deleteEntryWithUndo;

/// Which of the four moments of the day; null when you back out. [kcal] says
/// what each already has, for the line it stands on.
Future<Meal?> pickMeal(
  BuildContext context, {
  required Meal current,
  String? note,
  Map<Meal, double> kcal = const {},
}) => showAppSheet<Meal>(
  context: context,
  title: 'Voor welk moment?',
  large: true,
  note: note == null ? null : Text(note),
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final meal in Meal.values)
        OptionRow(
          title: meal.label,
          value: switch (kcal[meal]) {
            final has? when has > 0 => kcalLabel(has),
            _ => null,
          },
          selected: meal == current,
          onTap: () => Navigator.of(context).pop(meal),
        ),
    ],
  ),
);

/// The moment of the day in a form.
class MealField extends StatelessWidget {
  const MealField({super.key, required this.meal, required this.onChanged});

  final Meal meal;
  final ValueChanged<Meal> onChanged;

  @override
  Widget build(BuildContext context) => PickerField(
    label: 'Moment',
    text: meal.label,
    onTap: () async {
      final picked = await pickMeal(context, current: meal);
      if (picked != null) onChanged(picked);
    },
  );
}

/// The four numbers of what you eat, beside each other.
class MacroNumbers extends StatelessWidget {
  const MacroNumbers(this.values, {super.key});

  /// Null while there is no amount.
  final Macros? values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final values = this.values;
    String grams(double? value) => values == null ? '-' : entryMacro(value);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        for (final (name, label, value) in [
          ('Kcal', 'Energie', values == null ? '-' : kcalNumber(values.kcal)),
          ('Eiwit', 'Eiwit', grams(values?.protein)),
          ('Koolh.', 'Koolhydraten', grams(values?.carbs)),
          ('Vet', 'Vet', grams(values?.fat)),
        ])
          Expanded(
            child: Semantics(
              label: '$label: $value',
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      name,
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
      ],
    );
  }
}

/// How much of [food], in grams; in portions too when the food has one. Null
/// when you back out. [change] opens the food itself and gives back what it is
/// after that, or null when it is gone.
Future<double?> showAmountSheet(
  BuildContext context, {
  required FoodRow food,
  Future<FoodRow?> Function()? change,
}) {
  // The keyboard of the search would lie over the pad.
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<double>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (context) => _AmountPad(food: food, change: change),
  );
}

class _AmountPad extends StatefulWidget {
  const _AmountPad({required this.food, required this.change});

  final FoodRow food;
  final Future<FoodRow?> Function()? change;

  @override
  State<_AmountPad> createState() => _AmountPadState();
}

class _AmountPadState extends State<_AmountPad> {
  late FoodRow _food = widget.food;
  late bool _portions;
  late KeypadValue _amount;

  /// The number is only a start; the first digit takes its place.
  bool _fresh = true;

  @override
  void initState() {
    super.initState();
    _start(portions: _food.servingGrams != null);
  }

  void _start({required bool portions}) {
    _portions = portions;
    _amount = KeypadValue(
      portions ? '1' : fieldNumber(_food.servingGrams ?? 100),
    );
    _fresh = true;
  }

  Future<void> _change() async {
    final navigator = Navigator.of(context);
    final now = await widget.change!();
    if (!mounted) return;
    if (now == null) {
      navigator.pop();
      return;
    }
    setState(() {
      final serving = now.servingGrams != _food.servingGrams;
      _food = now;
      if (serving) _start(portions: now.servingGrams != null);
    });
  }

  double? get _grams {
    final value = _amount.number;
    if (value == null || value <= 0) return null;
    return _portions ? value * _food.servingGrams! : value;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = _food;
    final grams = _grams;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: NumericKeypad(
        value: _amount,
        fresh: _fresh,
        kind: KeypadFieldKind.distance,
        title: 'Hoeveel at je?',
        unitLabel: _portions ? '×' : 'g',
        steps: _portions ? const [0.5, 1] : const [10, 50],
        onChanged: (next) => setState(() {
          _amount = next;
          _fresh = false;
        }),
        onDone: grams == null ? null : () => Navigator.of(context).pop(grams),
        onDismiss: () => Navigator.of(context).pop(),
        above: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      food.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  if (widget.change == null)
                    const SizedBox(height: AppSpacing.minTouch)
                  else
                    IconButton(
                      tooltip: 'Product aanpassen',
                      onPressed: _change,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              MacroNumbers(
                grams == null
                    ? null
                    : Macros(
                        kcal: food.kcal100g,
                        protein: food.protein100g,
                        carbs: food.carbs100g,
                        fat: food.fat100g,
                      ).forGrams(grams),
              ),
              // Its licence asks for the source.
              if (food.source == FoodSource.openFoodFacts)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'Gegevens van Open Food Facts, onder de Open Database '
                    'License. Kijk ze na.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (food.servingGrams case final serving?)
                Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.md,
                    right: AppSpacing.md,
                  ),
                  child: ChoiceBar<bool>(
                    onCard: true,
                    values: const [true, false],
                    label: (portions) => portions
                        ? '${food.servingName ?? 'Portie'} '
                              '(${gramsNumber(serving)} g)'
                        : 'Gram',
                    selected: _portions,
                    onChanged: (portions) =>
                        setState(() => _start(portions: portions)),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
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
  large: true,
  note: const Text('Alleen de energie moet erin.'),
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Naam, mag leeg'),
          ),
          const SizedBox(height: AppSpacing.sm),
          NumberCard(
            children: [
              NumberRow(
                controller: _kcal,
                label: 'Energie',
                suffix: 'kcal',
                autofocus: widget.editing == null,
                onChanged: changed,
              ),
              for (final (label, controller) in [
                ('Eiwit', _protein),
                ('Koolhydraten', _carbs),
                ('Vet', _fat),
              ])
                NumberRow(
                  controller: controller,
                  label: label,
                  suffix: 'g',
                  optional: true,
                  onChanged: changed,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          MealField(meal: _meal, onChanged: (m) => setState(() => _meal = m)),
          const SizedBox(height: AppSpacing.md),
          AskButton(
            widget.editing == null ? 'Toevoegen' : 'Opslaan',
            onPressed: draft == null
                ? null
                : () => Navigator.of(context).pop((draft: draft, meal: _meal)),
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
      large: true,
      note: switch ((entry.source, entry.kcal100g)) {
        (EntrySource.photo, _) => const Text('AI-schatting'),
        (_, final kcal?) => Text('${kcalLabel(kcal)} per 100 g'),
        _ => null,
      },
      builder: (context) => _EntryForm(entry: entry),
    );

class _EntryForm extends ConsumerStatefulWidget {
  const _EntryForm({required this.entry});

  final FoodEntryRow entry;

  @override
  ConsumerState<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<_EntryForm> {
  late double? _grams = widget.entry.grams;
  late Meal _meal = Meal.fromWire(widget.entry.meal);

  /// Whether the amount can change: the entry carries its values per 100 g.
  bool get _byAmount =>
      widget.entry.grams != null && widget.entry.kcal100g != null;

  Future<void> _askGrams() async {
    final result = await showKeypadSheet(
      context: context,
      kind: KeypadFieldKind.distance,
      title: 'Hoeveel at je?',
      unitLabel: 'g',
      initialValue: KeypadValue(fieldNumber(_grams)),
      steps: const [10, 50],
      replace: true,
    );
    final grams = result?.number;
    if (grams != null && grams > 0 && mounted) setState(() => _grams = grams);
  }

  Future<void> _save() async {
    final dao = ref.read(databaseProvider).nutritionDao;
    final entry = widget.entry;
    final navigator = Navigator.of(context);
    if (_grams case final grams? when _byAmount && grams != entry.grams) {
      await dao.setGrams(entry.id, grams);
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
    final entry = widget.entry;
    final grams = _grams;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_byAmount)
            PickerField(
              label: 'Hoeveel',
              text: '${gramsNumber(grams!)} g',
              onTap: _askGrams,
            ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: MacroNumbers(
              _byAmount && grams != entry.grams
                  ? Macros(
                      kcal: entry.kcal100g!,
                      protein: entry.protein100g,
                      carbs: entry.carbs100g,
                      fat: entry.fat100g,
                    ).forGrams(grams!)
                  : Macros(
                      kcal: entry.kcal,
                      protein: entry.protein,
                      carbs: entry.carbs,
                      fat: entry.fat,
                    ),
            ),
          ),
          MealField(meal: _meal, onChanged: (m) => setState(() => _meal = m)),
          const SizedBox(height: AppSpacing.lg),
          AskButton('Opslaan', onPressed: _save),
          if (!_byAmount)
            AskButton(
              'Waarden aanpassen',
              weight: AskWeight.plain,
              onPressed: _editValues,
            ),
          AskButton(
            'Verwijderen',
            weight: AskWeight.plainDanger,
            onPressed: () {
              final messenger = ScaffoldMessenger.of(context);
              final dao = ref.read(databaseProvider).nutritionDao;
              Navigator.of(context).pop();
              deleteEntryWithUndo(messenger, dao, entry.id);
            },
          ),
        ],
      ),
    );
  }
}
