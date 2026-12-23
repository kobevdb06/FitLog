import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/muscle_bars.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settled.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../progress/presentation/sleep_section.dart';
import '../data/moment_facts.dart';
import '../domain/coach_moments.dart';
import 'moment_answer_card.dart';
import 'prompt_providers.dart';

/// The numbers of the month from [start], next to the month before.
final monthNumbersProvider = FutureProvider.autoDispose
    .family<({MonthNumbers month, MonthNumbers previous}), DateTime>((
      ref,
      start,
    ) async {
      final db = ref.watch(databaseProvider);
      final end = DateTime(start.year, start.month + 1);
      final before = DateTime(start.year, start.month - 1);
      return (
        month: await monthNumbers(db, start, end, health: true),
        previous: await monthNumbers(db, before, start, health: true),
      );
    });

/// When the coach may write about the month from [start]: on its first
/// morning after it, at [kMonthHour].
bool monthReadyForCoach(DateTime start, DateTime now) =>
    !now.isBefore(DateTime(start.year, start.month + 1, 1, kMonthHour));

/// `16 trainingen, 3 meer dan in oktober`: what the month comes to. A month
/// that still runs is not held against a whole one.
String monthSentence(
  DateTime start, {
  required int workouts,
  required int before,
  required bool running,
}) {
  final name = Formatters.monthName(start);
  if (workouts == 0) {
    return running ? 'Nog niet getraind in $name' : 'Niet getraind in $name';
  }
  final count = Formatters.amount(workouts, 'training', 'trainingen');
  if (running) return '$count tot nu toe';
  if (before == 0) return '$count in $name';
  final last = Formatters.monthName(DateTime(start.year, start.month - 1));
  final more = workouts - before;
  if (more == 0) return '$count, evenveel als in $last';
  return '$count, ${more.abs()} ${more > 0 ? 'meer' : 'minder'} dan in $last';
}

/// Voortgang → Maandoverzicht: a month at a time, the numbers next to the
/// month before, and what the coach says once it is over.
class MonthReviewScreen extends ConsumerStatefulWidget {
  const MonthReviewScreen({super.key, this.initial});

  /// A day in the month to open on; the month that last ended otherwise.
  final DateTime? initial;

  @override
  ConsumerState<MonthReviewScreen> createState() => _MonthReviewScreenState();
}

class _MonthReviewScreenState extends ConsumerState<MonthReviewScreen> {
  late DateTime _start = _open();

  DateTime _open() {
    if (widget.initial case final day?) return DateTime(day.year, day.month);
    final now = DateTime.now();
    return DateTime(now.year, now.month - 1);
  }

  void _move(int months) =>
      setState(() => _start = DateTime(_start.year, _start.month + months));

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    final onNext = _start.isBefore(current) ? () => _move(1) : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Maandoverzicht')),
      body: PeriodSwipe(
        onPrevious: () => _move(-1),
        onNext: onNext,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
          children: [
            PeriodHeader(
              title: Formatters.monthYear(_start),
              subtitle: switch ((now.year - _start.year) * 12 +
                  now.month -
                  _start.month) {
                <= 0 => 'Deze maand',
                1 => 'Vorige maand',
                final back => '$back maanden geleden',
              },
              previous: 'Vorige maand',
              next: 'Volgende maand',
              onPrevious: () => _move(-1),
              onNext: onNext,
            ),
            Settled<DateTime>(
              wanted: _start,
              needs: (ref, start) => [
                ref.watch(monthNumbersProvider(start)),
                ref.watch(
                  momentAnswerProvider(
                    CoachMoment.month,
                    MomentSubject.month(start),
                  ),
                ),
              ],
              // Another month is another page: the coach's card asks for its
              // own month when it comes in.
              builder: (context, ref, start) => Column(
                key: ValueKey(start),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _month(
                  context,
                  ref,
                  start,
                  current: current,
                  now: now,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _month(
    BuildContext context,
    WidgetRef ref,
    DateTime start, {
    required DateTime current,
    required DateTime now,
  }) {
    final theme = Theme.of(context);
    final numbers = ref.watch(monthNumbersProvider(start)).value;
    final formatters = ref.watch(formattersProvider);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final ready = monthReadyForCoach(start, now);
    final subject = MomentSubject.month(start);
    final before = Formatters.monthName(DateTime(start.year, start.month - 1));

    return [
      if (numbers == null)
        const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Center(child: CircularProgressIndicator()),
        )
      else ...[
        OpeningSentence(
          monthSentence(
            start,
            workouts: numbers.month.workouts,
            before: numbers.previous.workouts,
            running: !start.isBefore(current),
          ),
          more: numbers.previous.workouts == 0
              ? 'Geen trainingen de maand ervoor.'
              : !start.isBefore(current)
              ? 'In $before waren het er ${numbers.previous.workouts}.'
              : null,
        ),
        RowList(
          children: [
            for (final (title, value, was) in [
              ('Sets', '${numbers.month.sets}', '${numbers.previous.sets}'),
              (
                'Volume',
                formatters.volume(numbers.month.volumeKg),
                formatters.volume(numbers.previous.volumeKg),
              ),
              (
                'Records',
                '${numbers.month.records}',
                '${numbers.previous.records}',
              ),
            ])
              LooseRow(
                title: title,
                subtitle: numbers.previous.workouts == 0
                    ? null
                    : 'In $before $was',
                value: value,
              ),
          ],
        ),
        if (numbers.month.workouts > 0 || ready)
          MomentAnswerCard(
            moment: CoachMoment.month,
            subject: subject,
            askNow: ready && numbers.month.workouts > 0,
            onlyAnswered: !ready,
            title: 'De coach over je maand',
            about: 'mijn maand ${Formatters.monthYear(start)}',
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
          ),
        if (numbers.month.muscles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    'Sets per spiergroep',
                    padding: EdgeInsets.only(bottom: AppSpacing.sm),
                  ),
                  MuscleBars(
                    gap: AppSpacing.sm,
                    bars: [
                      for (final MapEntry(key: muscle, value: sets)
                          in numbers.month.muscles.entries)
                        MuscleBar(
                          muscle: muscle,
                          value: sets.toDouble(),
                          label: '$sets',
                          difference: numbers.previous.workouts == 0
                              ? null
                              : _difference(
                                  sets -
                                      (numbers.previous.muscles[muscle] ?? 0),
                                ),
                        ),
                    ],
                  ),
                  if (numbers.previous.workouts > 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text('Rechts het verschil met $before.', style: muted),
                  ],
                ],
              ),
            ),
          ),
        if (numbers.month.weightFirst != null ||
            numbers.month.sleepMinutes != null) ...[
          const SectionHeader('Lichaam'),
          RowList(
            children: [
              if (numbers.month.weightFirst case final first?)
                _weight(first, numbers.month.weightLast!, formatters),
              if (numbers.month.sleepMinutes case final minutes?)
                LooseRow(
                  title: 'Slaap per nacht',
                  subtitle: switch (numbers.previous.sleepMinutes) {
                    final was? =>
                      'In $before ${nightLength(Duration(minutes: was))}',
                    null => null,
                  },
                  value: nightLength(Duration(minutes: minutes)),
                ),
            ],
          ),
        ],
      ],
    ];
  }

  static String _difference(int sets) => sets == 0
      ? 'gelijk'
      : sets > 0
      ? '+$sets'
      : '−${-sets}';

  static Widget _weight(double first, double last, Formatters formatters) {
    // From what is shown: 79,4 to 80,1 is 0,7, whatever is behind it.
    final change = last - first;
    if (first == last) {
      return LooseRow(title: 'Gewicht', value: formatters.weight(first));
    }
    return LooseRow(
      title: 'Gewicht',
      subtitle:
          'Van ${formatters.weightValue(first)} naar '
          '${formatters.weight(last)}',
      value: '${change > 0 ? '+' : '−'}${formatters.weight(change.abs())}',
    );
  }
}
