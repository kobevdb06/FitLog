import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../routing/routes.dart';
import '../domain/nutrition_format.dart';
import 'entry_sheet.dart';
import 'nutrition_providers.dart';

/// One day of what you eat: what is left of your targets, and the four
/// meals with what is in them (DECISIONS 320, 321).
class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key, this.day});

  /// The day to open on, `yyyymmdd`; today when null.
  final int? day;

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  int? _day;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(nutritionTodayProvider);
    final day = _day ?? widget.day ?? today;
    final entries = ref.watch(dayEntriesProvider(day));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Voeding'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Doelen en instellingen',
            onPressed: () => context.push(Routes.settingsNutrition),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(
          Routes.nutritionAdd(
            day,
            (day == today ? Meal.at(DateTime.now()) : Meal.snack).wire,
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Toevoegen'),
      ),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(dayEntriesProvider(day)),
        ),
        data: (rows) => ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            _DayPicker(
              day: day,
              today: today,
              // From the day shown when the tap lands, not when the arrow
              // was built: two quick taps are two days.
              onShift: (count) => setState(
                () => _day = shiftDay(_day ?? widget.day ?? today, count),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: _DaySummary(day: day),
            ),
            for (final meal in Meal.values)
              _MealSection(
                day: day,
                meal: meal,
                entries: [
                  for (final row in rows)
                    if (Meal.fromWire(row.meal) == meal) row,
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DayPicker extends StatelessWidget {
  const _DayPicker({
    required this.day,
    required this.today,
    required this.onShift,
  });

  final int day;
  final int today;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Vorige dag',
            onPressed: () => onShift(-1),
          ),
          Expanded(
            child: Text(
              dayTitle(day, today),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Volgende dag',
            onPressed: () => onShift(1),
          ),
        ],
      ),
    );
  }
}

/// The ring of what is left, and a bar per macro. Without a target, only
/// what you ate.
class _DaySummary extends ConsumerWidget {
  const _DaySummary({required this.day});

  final int day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final totals = ref.watch(dayTotalsProvider(day));
    final targets = ref.watch(nutritionTargetsProvider);
    final kcalTarget = targets.kcal;

    final String big;
    final String small;
    if (kcalTarget == null) {
      big = kcalNumber(totals.kcal);
      small = 'kcal gegeten';
    } else if (totals.kcal <= kcalTarget) {
      big = kcalNumber(kcalTarget - totals.kcal);
      small = 'kcal over van ${kcalNumber(kcalTarget)}';
    } else {
      big = kcalNumber(totals.kcal - kcalTarget);
      small = 'kcal boven ${kcalNumber(kcalTarget)}';
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 64,
                child: CircularProgressIndicator(
                  value: kcalTarget == null || kcalTarget <= 0
                      ? 0
                      : (totals.kcal / kcalTarget).clamp(0.0, 1.0),
                  strokeWidth: 7,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(big, style: theme.textTheme.headlineSmall),
                    Text(
                      small,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroBar(
            label: 'Eiwit',
            sum: totals.protein,
            target: targets.protein,
          ),
          _MacroBar(
            label: 'Koolhydraten',
            sum: totals.carbs,
            target: targets.carbs,
          ),
          _MacroBar(label: 'Vet', sum: totals.fat, target: targets.fat),
          if (_missingNote(totals) case final note?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                note,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// "2 regels zonder eiwit": why a value has a ≥ in front.
  static String? _missingNote(NutritionTotals totals) {
    final parts = [
      if (!totals.protein.complete) (totals.protein.missing, 'eiwit'),
      if (!totals.carbs.complete) (totals.carbs.missing, 'koolhydraten'),
      if (!totals.fat.complete) (totals.fat.missing, 'vet'),
    ];
    if (parts.isEmpty) return null;
    final most = parts.map((p) => p.$1).reduce((a, b) => a > b ? a : b);
    final what = parts.map((p) => p.$2).join(', ');
    return '≥: $most ${most == 1 ? 'regel' : 'regels'} zonder $what';
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({required this.label, required this.sum, this.target});

  final String label;
  final MacroSum sum;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = target;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text(
                goal == null
                    ? macroLabel(sum)
                    : '${macroLabel(sum)} / ${gramsNumber(goal)} g',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
          if (goal != null && goal > 0) ...[
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: (sum.known / goal).clamp(0.0, 1.0),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ],
        ],
      ),
    );
  }
}

/// One meal: its total, a + and what is in it.
class _MealSection extends ConsumerWidget {
  const _MealSection({
    required this.day,
    required this.meal,
    required this.entries,
  });

  final int day;
  final Meal meal;
  final List<FoodEntryRow> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final kcal = entries.fold(0.0, (sum, e) => sum + e.kcal);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Text(meal.label, style: theme.textTheme.titleSmall),
                  ),
                  if (entries.isNotEmpty)
                    Text(kcalLabel(kcal), style: theme.textTheme.bodyMedium),
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: '${meal.label}: toevoegen',
                    onPressed: () =>
                        context.push(Routes.nutritionAdd(day, meal.wire)),
                  ),
                ],
              ),
            ),
            for (final entry in entries) ...[
              const Divider(height: 1),
              _EntryTile(entry: entry),
            ],
          ],
        ),
      ),
    );
  }
}

class _EntryTile extends ConsumerWidget {
  const _EntryTile({required this.entry});

  final FoodEntryRow entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        color: theme.colorScheme.errorContainer,
        child: Icon(
          Icons.delete_outline,
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
      onDismissed: (_) => deleteEntryWithUndo(
        ScaffoldMessenger.of(context),
        ref.read(databaseProvider).nutritionDao,
        entry.id,
      ),
      child: ListTile(
        title: Text(entry.name),
        subtitle: Text(
          [
            entryLine(entry),
            if (entry.source == EntrySource.photo) 'AI-schatting',
          ].join(' · '),
        ),
        onTap: () => showEntrySheet(context, entry),
      ),
    );
  }
}

/// Deletes an entry and offers it back. Takes the messenger and the DAO,
/// not a context: the sheet it is called from is gone by then.
Future<void> deleteEntryWithUndo(
  ScaffoldMessengerState messenger,
  NutritionDao dao,
  String id,
) async {
  final gone = await dao.deleteEntry(id);
  if (gone == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('"${gone.name}" verwijderd'),
        action: SnackBarAction(
          label: 'Zet terug',
          onPressed: () => dao.restoreEntry(gone),
        ),
      ),
    );
}
