import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settled.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../../routing/routes.dart';
import '../domain/nutrition_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import 'calendar_sheet.dart';
import 'day_plan_widgets.dart';
import 'empty_bowl.dart';
import 'day_plan_providers.dart';
import 'entry_sheet.dart';
import 'nutrition_providers.dart';
import 'saved_meals.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

/// One day of what you eat: what you may still eat, what you burned, a
/// bar per macro, and the four meals (DECISIONS 320, 321, 328).
class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key, this.day});

  /// The day to open on, `yyyymmdd`; today when null.
  final int? day;

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  int? _day;
  bool _intakeOpened = false;

  /// Shows [day]. Today is kept as "today", so the page does not stay behind
  /// on it once the next day begins.
  void _show(int day, int today) =>
      setState(() => _day = day == today && widget.day == null ? null : day);

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(nutritionTodayProvider);
    final day = _day ?? widget.day ?? today;
    final yesterday = shiftDay(today, -1);

    // The first time, the intake comes by itself - once, and not for
    // whoever already has targets (DECISIONS 327).
    if (ref.watch(intakeDueProvider) && !_intakeOpened) {
      _intakeOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.push(Routes.nutritionIntake);
      });
    }

    String mealOf(int day) =>
        (day == today ? Meal.at(DateTime.now()) : Meal.snack).wire;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Voeding'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Barcode scannen',
            onPressed: () => context.push(
              Routes.nutritionLog(day, mealOf(day), tab: 'barcode'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Kalender',
            onPressed: () async {
              final picked = await showDayCalendar(
                context,
                day: day,
                today: today,
              );
              if (picked != null && mounted) _show(picked, today);
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Doelen en instellingen',
            onPressed: () => context.push(Routes.nutritionSettings),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Yesterday was three taps away, through the calendar. Tomorrow
          // too: a day can be filled in ahead (DECISIONS 368).
          PeriodHeader(
            title: dayTitle(day, today),
            previous: 'Vorige dag',
            next: 'Volgende dag',
            onPrevious: () => _show(shiftDay(day, -1), today),
            onNext: () => _show(shiftDay(day, 1), today),
          ),
          Expanded(
            child: Settled<int>(
              wanted: day,
              needs: (ref, day) => [
                ref.watch(dayEntriesProvider(day)),
                ref.watch(dayShiftProvider(day)),
                ref.watch(dayBurnProvider(day)),
                ref.watch(dayWaterProvider(day)),
                if (day == today) ref.watch(dayEntriesProvider(yesterday)),
              ],
              builder: (context, ref, day) {
                final entries = ref.watch(dayEntriesProvider(day));
                final yesterdayRows = day == today
                    ? ref.watch(dayEntriesProvider(yesterday)).value ??
                          const <FoodEntryRow>[]
                    : const <FoodEntryRow>[];
                final yesterdayMeals = {
                  for (final row in yesterdayRows) Meal.fromWire(row.meal),
                };

                return Arriving(
                  child: entries.when(
                    loading: () => const PageLoading(),
                    error: (error, _) => ErrorState(
                      error: error,
                      onRetry: () => ref.invalidate(dayEntriesProvider(day)),
                    ),
                    data: (rows) => ListView(
                      padding: EdgeInsets.only(
                        bottom:
                            AppSpacing.xxl +
                            MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        if (day == today) const AdaptCard(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            kPageInset,
                            AppSpacing.md,
                            kPageInset,
                            AppSpacing.lg,
                          ),
                          child: _DayHeader(day: day),
                        ),
                        if (rows.isEmpty && yesterdayMeals.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xxl,
                            ),
                            child: Column(
                              children: [
                                const EmptyBowl(),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  day == today
                                      ? 'Je hebt niets ingevoerd vandaag'
                                      : 'Niets ingevoerd op deze dag',
                                  style: Theme.of(context).textTheme.bodyLarge
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        for (final m in Meal.values)
                          if (rows.any((r) => Meal.fromWire(r.meal) == m) ||
                              yesterdayMeals.contains(m))
                            _MealSection(
                              day: day,
                              meal: m,
                              yesterday: yesterdayMeals.contains(m)
                                  ? yesterday
                                  : null,
                              entries: [
                                for (final row in rows)
                                  if (Meal.fromWire(row.meal) == m) row,
                              ],
                            ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.md,
                            AppSpacing.md,
                            0,
                          ),
                          child: FilledButton.icon(
                            onPressed: () => context.push(
                              Routes.nutritionLog(day, mealOf(day)),
                            ),
                            icon: const Icon(Icons.add),
                            label: const Text('Voeding toevoegen'),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.md,
                            AppSpacing.md,
                            0,
                          ),
                          child: WaterRow(day: day),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// What you may still eat, a bar, what you ate and the target, a bar per
/// macro, and what you burned.
class _DayHeader extends ConsumerWidget {
  const _DayHeader({required this.day});

  final int day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final totals = ref.watch(dayTotalsProvider(day));
    // With the shift of a training or rest day in it (DECISIONS 331).
    final targets = ref.watch(dayTargetsProvider(day));
    final goal = targets.kcal;
    final burn = ref.watch(dayBurnProvider(day)).value;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final hasGoal = goal != null && goal > 0;
    final over = hasGoal && totals.kcal > goal;
    final (number, after) = !hasGoal
        ? (totals.kcal, 'kcal gegeten')
        : over
        ? (totals.kcal - goal, 'kcal boven je doel')
        : (goal - totals.kcal, 'kcal mag je nog eten');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BigNumber(kcalNumber(number), after: after, size: 60),
        if (hasGoal) ...[
          const SizedBox(height: AppSpacing.md),
          MovingBar(
            value: (totals.kcal / goal).clamp(0.0, 1.0),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: over
                ? AppColors.dangerOf(context)
                : AppColors.accentOf(context),
            backgroundColor: AppColors.trackOf(context),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.md,
            children: [
              Text('${kcalNumber(totals.kcal)} gegeten', style: muted),
              Text('doel ${kcalNumber(goal)}', style: muted),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _MacroBar(
                label: 'Eiwit',
                sum: totals.protein,
                target: targets.protein,
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: _MacroBar(
                label: 'Koolh.',
                spoken: 'Koolhydraten',
                sum: totals.carbs,
                target: targets.carbs,
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: _MacroBar(
                label: 'Vet',
                sum: totals.fat,
                target: targets.fat,
              ),
            ),
          ],
        ),
        // Nothing burned is said for a day still to come.
        Reveal(
          child: burn != null && burn.state != BurnState.future
              ? _BurnLine(burn: burn)
              : null,
        ),
        ShiftLabel(day: day),
      ],
    );
  }
}

/// What the day burned, roughly; a tap says how it is worked out.
class _BurnLine extends StatelessWidget {
  const _BurnLine({required this.burn});

  final DayBurn burn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = burn;
    final known = b.state == BurnState.known;
    return InkWell(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
        child: Row(
          children: [
            Expanded(
              child: Text(switch (b.state) {
                BurnState.known => 'Verbrand: ≈ ${kcalLabel(b.kcal)}',
                BurnState.needsWeight => 'Verbrand: gewicht nodig',
                _ => 'Nog niets verbrand',
              }, style: theme.textTheme.bodyMedium),
            ),
            Icon(
              Icons.info_outline,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
      onTap: () => showAppSheet<void>(
        context: context,
        title: 'Wat je verbrandde',
        builder: (context) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text(
            [
              if (b.state == BurnState.needsWeight)
                'Zonder weging valt er niets te schatten. Vul je gewicht in '
                    'bij Profiel.'
              else if (!known)
                'Geen workouts en geen stappen die dag.'
              else ...[
                if (b.workouts > 0)
                  'Workouts: ≈ ${kcalLabel(b.workoutKcal)} (${b.workouts}, '
                      'vanaf 04.00 die dag).',
                if (b.steps case final steps?)
                  'Stappen: ≈ ${kcalLabel(b.stepsKcal!)} ($steps, voor die '
                      'kalenderdag).'
                else
                  'Stappen niet beschikbaar.',
              ],
              'Een schatting van wat je bovenop je rust verbrandt, uit je '
                  'gewicht. Stappen tijdens een workout kunnen dubbel '
                  'tellen. Het telt niet bij je doel: je training zit daar '
                  'al in.',
            ].join('\n\n'),
          ),
        ),
      ),
    );
  }
}

/// One macro: how much of the target, and a bar. An unknown part makes it a
/// bound (DECISIONS 321, 328).
class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.sum,
    this.spoken,
    this.target,
  });

  final String label;
  final String? spoken;
  final MacroSum sum;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = target;
    final hasGoal = goal != null && goal > 0;
    // With an unknown part it is a lower bound, rounded down so it stays
    // true.
    final eaten = sum.complete
        ? gramsNumber(sum.known)
        : '≥ ${gramsNumber(sum.known.floorToDouble())}';
    final over = hasGoal && sum.known > goal;
    return Semantics(
      container: true,
      label:
          '${spoken ?? label}: $eaten gram'
          '${hasGoal ? ' van ${gramsNumber(goal)}' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$label, g',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                text: eaten,
                children: [
                  if (hasGoal)
                    TextSpan(
                      text: ' / ${gramsNumber(goal)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              style: rowValueStyle(context),
            ),
          ),
          if (hasGoal) ...[
            const SizedBox(height: AppSpacing.sm),
            MovingBar(
              value: (sum.known / goal).clamp(0.0, 1.0),
              minHeight: 5,
              borderRadius: BorderRadius.circular(3),
              color: over
                  ? AppColors.recordOf(context)
                  : AppColors.accentOf(context),
              backgroundColor: AppColors.trackOf(context),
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
    this.yesterday,
  });

  final int day;
  final Meal meal;
  final List<FoodEntryRow> entries;
  final int? yesterday;

  Future<void> _saveMeal(BuildContext context, NutritionDao dao) async {
    final name = await promptForText(
      context,
      title: 'Bewaar als maaltijd',
      label: 'Naam',
      hintText: 'bijvoorbeeld Ontbijt met kwark',
    );
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    await dao.saveMeal(name, from: (day: day, meal: meal));
    if (context.mounted) {
      showMessage(context, MessageKind.done, 'Maaltijd bewaard');
    }
  }

  Future<void> _copyYesterday(BuildContext context, NutritionDao dao) async {
    final messenger = ScaffoldMessenger.of(context);
    final ids = await dao.copyEntries(
      from: yesterday!,
      to: day,
      meal: meal,
      onlyIfEmpty: true,
    );
    if (ids.isNotEmpty) {
      showLoggedEntriesUndo(messenger, dao, ids, '${meal.label} gekopieerd');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dao = ref.watch(databaseProvider).nutritionDao;
    final kcal = entries.fold(0.0, (sum, e) => sum + e.kcal);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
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
                    child: Text(meal.label, style: theme.textTheme.titleMedium),
                  ),
                  if (entries.isNotEmpty)
                    Text(
                      kcalNumber(kcal),
                      semanticsLabel: kcalLabel(kcal),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  IconButton(
                    icon: Icon(Icons.add, color: AppColors.accentOf(context)),
                    tooltip: '${meal.label}: toevoegen',
                    onPressed: () =>
                        context.push(Routes.nutritionAdd(day, meal.wire)),
                  ),
                  if (entries.isNotEmpty)
                    PopupMenuButton<String>(
                      popUpAnimationStyle: AppMotion.popup,
                      tooltip: '${meal.label}: opties',
                      onSelected: (_) => _saveMeal(context, dao),
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'save',
                          child: Text('Bewaar als maaltijd'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Reveal(
              child: entries.isEmpty && yesterday != null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _copyYesterday(context, dao),
                          icon: const Icon(Icons.copy_outlined),
                          label: const Text('Zelfde als gisteren'),
                        ),
                      ),
                    )
                  : null,
            ),
            MovingRows(
              items: entries,
              of: day,
              idOf: (entry) => entry.id,
              builder: (context, _, entry) => _EntryTile(entry: entry),
            ),
            if (entries.isNotEmpty) const SizedBox(height: AppSpacing.sm),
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
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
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
      child: InkWell(
        onTap: () => showEntrySheet(context, entry),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(entry.name, style: quiet),
                      if (entry.source == EntrySource.photo)
                        Text('AI-schatting', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  kcalNumber(entry.kcal),
                  semanticsLabel: entryLine(entry),
                  style: quiet?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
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
  showUndo(
    messenger,
    '${gone.name} verwijderd',
    onUndo: () => dao.restoreEntry(gone),
  );
}
