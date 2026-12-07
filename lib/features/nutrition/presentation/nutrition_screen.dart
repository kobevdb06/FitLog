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
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/dialogs.dart';
import 'calendar_sheet.dart';
import 'day_plan_widgets.dart';
import 'day_plan_providers.dart';
import 'entry_sheet.dart';
import 'nutrition_providers.dart';
import 'saved_meals.dart';

/// The colour of each macro, in both themes: the bright one on dark, a
/// darker one on light, for 3:1 as a line (DECISIONS 328).
Color macroColour(BuildContext context, String macro) {
  final light = Theme.of(context).brightness == Brightness.light;
  return switch (macro) {
    'carbs' => light ? const Color(0xFFC2185B) : const Color(0xFFFF5C8A),
    'protein' => light ? const Color(0xFF1565C0) : const Color(0xFF4FA3FF),
    _ => light ? const Color(0xFFC75000) : const Color(0xFFFF8A3D),
  };
}

/// One day of what you eat: what you may still eat, what you burned, a
/// ring per macro, and the four meals (DECISIONS 320, 321, 328).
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
  bool _copyingDay = false;

  Future<void> _copyDay(int day, int today) async {
    if (_copyingDay) return;
    _copyingDay = true;
    try {
      final source = await showDayCalendar(
        context,
        day: shiftDay(day, -1),
        today: today,
        // Not the day itself: that would double it (DECISIONS 335).
        except: day,
      );
      if (source == null || source == day || !mounted) return;
      final approved = await confirm(
        context,
        title: 'Dag kopiëren?',
        message:
            'Voeg alles van ${dayTitle(source, today).toLowerCase()} toe '
            'aan ${dayTitle(day, today).toLowerCase()}.',
        confirmLabel: 'Kopiëren',
      );
      if (!approved || !mounted) return;
      final dao = ref.read(databaseProvider).nutritionDao;
      final messenger = ScaffoldMessenger.of(context);
      final ids = await dao.copyEntries(from: source, to: day);
      if (ids.isNotEmpty) {
        showLoggedEntriesUndo(messenger, dao, ids, 'Dag gekopieerd');
      } else if (mounted) {
        showSnack(context, 'Niets ingevoerd op die dag.');
      }
    } finally {
      _copyingDay = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(nutritionTodayProvider);
    final day = _day ?? widget.day ?? today;
    final entries = ref.watch(dayEntriesProvider(day));
    final yesterday = shiftDay(today, -1);
    final yesterdayRows = day == today
        ? ref.watch(dayEntriesProvider(yesterday)).value ??
              const <FoodEntryRow>[]
        : const <FoodEntryRow>[];
    final yesterdayMeals = {
      for (final row in yesterdayRows) Meal.fromWire(row.meal),
    };

    // The first time, the intake comes by itself - once, and not for
    // whoever already has targets (DECISIONS 327).
    if (ref.watch(intakeDueProvider) && !_intakeOpened) {
      _intakeOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.push(Routes.nutritionIntake);
      });
    }

    final meal = (day == today ? Meal.at(DateTime.now()) : Meal.snack).wire;
    return Scaffold(
      appBar: AppBar(
        title: Text(dayTitle(day, today)),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Barcode scannen',
            onPressed: () =>
                context.push(Routes.nutritionLog(day, meal, tab: 'barcode')),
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
              if (picked != null && mounted) setState(() => _day = picked);
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Doelen en instellingen',
            onPressed: () => context.push(Routes.settingsNutrition),
          ),
          PopupMenuButton<String>(
            tooltip: 'Dagopties',
            onSelected: (_) => _copyDay(day, today),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'copy', child: Text('Dag kopiëren')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Voeding toevoegen',
        onPressed: () => context.push(Routes.nutritionLog(day, meal)),
        child: const Icon(Icons.add),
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
            if (day == today) const AdaptCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                0,
              ),
              child: _DayHeader(day: day),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
              child: WaterRow(day: day),
            ),
            if (rows.isEmpty && yesterdayMeals.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                child: Column(
                  children: [
                    Icon(
                      Icons.apple,
                      size: 56,
                      color: AppColors.successOf(context),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      day == today
                          ? 'Je hebt niets ingevoerd vandaag'
                          : 'Niets ingevoerd op deze dag',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                  yesterday: yesterdayMeals.contains(m) ? yesterday : null,
                  entries: [
                    for (final row in rows)
                      if (Meal.fromWire(row.meal) == m) row,
                  ],
                ),
          ],
        ),
      ),
    );
  }
}

/// What you may still eat, a bar, what you ate and the target, what you
/// burned, and a ring per macro.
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
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final Widget headline;
    if (goal == null || goal <= 0) {
      headline = Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Gegeten: '),
            TextSpan(
              text: kcalLabel(totals.kcal),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        style: theme.textTheme.titleMedium,
      );
    } else if (totals.kcal <= goal) {
      headline = Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Je mag nog eten: '),
            TextSpan(
              text: kcalLabel(goal - totals.kcal),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        style: theme.textTheme.titleMedium,
      );
    } else {
      headline = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: kcalLabel(totals.kcal - goal),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const TextSpan(text: ' boven je doel'),
          ],
        ),
        style: theme.textTheme.titleMedium,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        headline,
        if (goal != null && goal > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          LinearProgressIndicator(
            value: (totals.kcal / goal).clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            color: totals.kcal > goal
                ? AppColors.dangerOf(context)
                : AppColors.successOf(context),
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${kcalLabel(totals.kcal)} gegeten',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.successOf(context),
                  ),
                ),
              ),
              Text('Doel: ${kcalNumber(goal)}', style: muted),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        // No flame for a day still to come.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (burn != null && burn.state != BurnState.future)
              _BurnPill(burn: burn),
            ShiftLabel(day: day),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: _MacroRing(
                label: 'Koolhydraten',
                colour: macroColour(context, 'carbs'),
                sum: totals.carbs,
                target: targets.carbs,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MacroRing(
                label: 'Eiwit',
                colour: macroColour(context, 'protein'),
                sum: totals.protein,
                target: targets.protein,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MacroRing(
                label: 'Vet',
                colour: macroColour(context, 'fat'),
                sum: totals.fat,
                target: targets.fat,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// What the day burned, roughly; a tap says how it is worked out.
class _BurnPill extends StatelessWidget {
  const _BurnPill({required this.burn});

  final DayBurn burn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = burn;
    final known = b.state == BurnState.known;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurface,
      ),
      icon: Icon(
        Icons.local_fire_department_outlined,
        color: AppColors.recordOf(context),
      ),
      label: Text(switch (b.state) {
        BurnState.known => '≈ ${kcalLabel(b.kcal)}',
        BurnState.needsWeight => 'Gewicht nodig',
        _ => 'Geen verbranding',
      }),
      onPressed: () => showAppSheet<void>(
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

/// One macro: a ring with how much of the target, and how much is left.
/// An unknown part makes both a bound (DECISIONS 321, 328).
class _MacroRing extends StatelessWidget {
  const _MacroRing({
    required this.label,
    required this.colour,
    required this.sum,
    this.target,
  });

  final String label;
  final Color colour;
  final MacroSum sum;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = target;
    final hasGoal = goal != null && goal > 0;
    final share = hasGoal ? sum.known / goal : 0.0;
    // With an unknown part, a lower bound is rounded down and an upper
    // bound up: what is said stays true (DECISIONS 328).
    final exact = sum.complete;
    final pct = share * 100;
    final centre = hasGoal
        ? exact
              ? '${pct.round()}%'
              : '≥${pct.floor()}%'
        : macroLabel(sum);
    final String below;
    if (!hasGoal) {
      below = 'geen doel';
    } else if (sum.known > goal) {
      final over = sum.known - goal;
      below = exact
          ? '${gramsNumber(over)} g te veel'
          : '≥ ${over.floor()} g te veel';
    } else {
      final left = goal - sum.known;
      below = exact ? '${gramsNumber(left)} g over' : '≤ ${left.ceil()} g over';
    }
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: hasGoal ? share.clamp(0.0, 1.0) : 0,
                strokeWidth: 8,
                color: colour,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          centre,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: colour,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colour,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          below,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: colour),
        ),
      ],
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
      hintText: 'Naam van de maaltijd',
    );
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    await dao.saveMeal(name, from: (day: day, meal: meal));
    if (context.mounted) showSnack(context, 'Maaltijd bewaard');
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
                  if (entries.isNotEmpty)
                    PopupMenuButton<String>(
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
            if (entries.isEmpty && yesterday != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _copyYesterday(context, dao),
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Zelfde als gisteren'),
                  ),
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
