import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/plateau.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settled.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../progress/data/main_lifts_loader.dart';
import '../../progress/presentation/lift_row.dart';
import '../../progress/presentation/sleep_section.dart';
import '../data/moment_facts.dart';
import '../data/year_numbers.dart';
import '../domain/coach_moments.dart';
import 'moment_answer_card.dart';
import 'prompt_providers.dart';
import 'review_parts.dart';
import '../../../core/widgets/appear.dart';

final yearNumbersProvider = FutureProvider.autoDispose.family<YearNumbers, int>(
  (ref, year) => yearNumbers(
    ref.watch(databaseProvider),
    year,
    now: DateTime.now(),
    health: true,
  ),
);

final _firstTrainingDayProvider = FutureProvider.autoDispose<DateTime?>(
  (ref) => firstTrainingDay(ref.watch(databaseProvider)),
);

/// When the coach may write about [year]: on the first morning after it.
bool yearReadyForCoach(int year, DateTime now) =>
    !now.isBefore(DateTime(year + 1, 1, 1, kYearHour));

/// `152 trainingen, 34 meer dan in 2025`: what the year comes to. A year that
/// still runs is not held against a whole one, and a whole one not against
/// the year you began somewhere in.
String yearSentence(YearNumbers n, {required bool running}) {
  final workouts = n.totals.workouts;
  if (workouts == 0) {
    return running
        ? 'Nog niet getraind in ${n.year}'
        : 'Niet getraind in ${n.year}';
  }
  final count = Formatters.amount(workouts, 'training', 'trainingen');
  if (running) {
    return n.isFirst && n.firstMonth > 1
        ? '$count sinds ${_monthName(n.firstMonth)}'
        : '$count tot nu toe';
  }
  if (!n.comparable) return '$count in ${n.year}';
  final more = workouts - n.previous.workouts;
  final last = n.year - 1;
  if (more == 0) return '$count, evenveel als in $last';
  return '$count, ${more.abs()} ${more > 0 ? 'meer' : 'minder'} dan in $last';
}

/// The quiet line under [yearSentence].
String? yearMore(YearNumbers n, {required bool running}) {
  final last = n.year - 1;
  if (n.isFirst) {
    if (n.totals.workouts == 0) return null;
    return running || n.firstMonth == 1
        ? 'Je eerste jaar met FitLog.'
        : 'Je eerste jaar met FitLog, sinds ${_monthName(n.firstMonth)}.';
  }
  if (n.previous.workouts == 0) return 'Geen trainingen in $last.';
  if (!n.comparable) {
    return 'In $last begon je in ${_monthName(n.began!.month)}, en werden het '
        'er ${n.previous.workouts}.';
  }
  return running ? 'In heel $last waren het er ${n.previous.workouts}.' : null;
}

String _monthName(int month) => Formatters.monthName(DateTime(2000, month));

/// `143 u`, or in minutes while it is less than an hour. [unit] is what an
/// hour is called.
String _trained(int minutes, Formatters formatters, {String unit = 'u'}) =>
    minutes < 60
    ? '$minutes min'
    : '${formatters.count((minutes / 60).round())} $unit';

/// Overzicht → Jaar: every day you trained, what the year came to, and what
/// the coach says once it is over (DECISIONS 374).
class YearReviewPage extends ConsumerStatefulWidget {
  const YearReviewPage({super.key, this.initial, this.now});

  /// A day in the year to open on; the running year otherwise.
  final DateTime? initial;

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  ConsumerState<YearReviewPage> createState() => _YearReviewState();
}

class _YearReviewState extends ConsumerState<YearReviewPage> {
  late int _year;

  DateTime get _now => widget.now ?? DateTime.now();

  /// By the training day: the session after midnight on New Year's Eve is
  /// still last year's.
  int get _current => trainingDay(_now).year;

  @override
  void initState() {
    super.initState();
    final asked = widget.initial?.year ?? _current;
    _year = asked > _current ? _current : asked;
    _markSeen();
  }

  void _move(int years) {
    setState(() => _year += years);
    _markSeen();
  }

  /// A year that is over and was looked at: Start need not point at it.
  Future<void> _markSeen() async {
    final year = _year;
    if (year >= _current) return;
    final dao = ref.read(databaseProvider).settingsDao;
    final seen = (await dao.getSettings()).yearSeen;
    if (seen != null && seen >= year) return;
    await dao.updateSettings(AppSettingsTableCompanion(yearSeen: Value(year)));
  }

  @override
  Widget build(BuildContext context) {
    final began = ref.watch(_firstTrainingDayProvider).value;
    final onPrevious = began != null && _year > began.year
        ? () => _move(-1)
        : null;
    final onNext = _year < _current ? () => _move(1) : null;
    return PeriodSwipe(
      onPrevious: onPrevious,
      onNext: onNext,
      child: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          PeriodHeader(
            title: '$_year',
            subtitle: switch (_current - _year) {
              <= 0 => 'Dit jaar',
              1 => 'Vorig jaar',
              final back => '$back jaar geleden',
            },
            previous: 'Vorig jaar',
            next: 'Volgend jaar',
            onPrevious: onPrevious,
            onNext: onNext,
          ),
          Settled<int>(
            wanted: _year,
            needs: (ref, year) => [
              ref.watch(yearNumbersProvider(year)),
              ref.watch(
                momentAnswerProvider(
                  CoachMoment.year,
                  MomentSubject.year(year),
                ),
              ),
            ],
            builder: (context, ref, year) =>
                switch (ref.watch(yearNumbersProvider(year))) {
                  AsyncValue(value: final numbers?) => _Year(
                    key: ValueKey(year),
                    numbers: numbers,
                    now: _now,
                    running: year >= _current,
                  ),
                  AsyncValue(:final error?) => ErrorState(
                    error: error,
                    onRetry: () => ref.invalidate(yearNumbersProvider(year)),
                  ),
                  _ => const Padding(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: PageLoading(),
                  ),
                },
          ),
        ],
      ),
    );
  }
}

class _Year extends ConsumerWidget {
  const _Year({
    super.key,
    required this.numbers,
    required this.now,
    required this.running,
  });

  final YearNumbers numbers;
  final DateTime now;
  final bool running;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    final n = numbers;
    final totals = n.totals;
    final previous = n.comparable ? n.previous : null;
    final last = n.year - 1;
    final trained = totals.workouts > 0;
    final ready = yearReadyForCoach(n.year, now);

    final coach = MomentAnswerCard(
      moment: CoachMoment.year,
      subject: MomentSubject.year(n.year),
      askNow: ready,
      onlyAnswered: !ready,
      waiting: ready ? null : 'De coach schrijft op 1 januari over je jaar.',
      title: 'De coach over je jaar',
      about: 'mijn jaar ${n.year}',
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpeningSentence(
          yearSentence(n, running: running),
          more: yearMore(n, running: running),
        ),
        if (trained && !running) ...[
          RowList(
            children: [
              for (final (title, value, was) in [
                (
                  'Getraind',
                  _trained(totals.minutes, formatters),
                  _trained(n.previous.minutes, formatters, unit: 'uur'),
                ),
                (
                  'Volume',
                  formatters.volume(totals.volumeKg),
                  formatters.volume(n.previous.volumeKg),
                ),
                ('Records', '${totals.records}', '${n.previous.records}'),
              ])
                LooseRow(
                  title: title,
                  subtitle: previous == null ? null : 'In $last $was',
                  value: value,
                ),
            ],
          ),
          coach,
        ],
        if (trained)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: _TrainedDays(numbers: n, today: trainingDay(now)),
          ),
        if (trained && running)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.xl,
              kPageInset,
              0,
            ),
            child: StatRow(
              children: [
                StatTile(
                  value: _trained(totals.minutes, formatters),
                  label: 'Getraind',
                ),
                StatTile(
                  value: formatters.volume(totals.volumeKg),
                  label: 'Volume',
                ),
                StatTile(value: '${totals.records}', label: 'Records'),
              ],
            ),
          ),
        if (n.lifts.isNotEmpty) _Lifts(lifts: n.lifts),
        _Highlights(numbers: n),
        MuscleCard(
          totals,
          previous: running ? null : previous,
          against: '$last',
        ),
        if (trained && running) coach,
        BodySection(
          totals,
          sleepNote: running
              ? 'Gemiddeld dit jaar'
              : switch (previous?.sleepMinutes) {
                  final was? =>
                    'In $last ${nightLength(Duration(minutes: was))}',
                  null => null,
                },
        ),
      ],
    );
  }
}

/// The exercises done most in the year, from its first sessions to its last.
class _Lifts extends ConsumerWidget {
  const _Lifts({required this.lifts});

  final List<MainLift> lifts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    final up = lifts.any(
      (lift) => (shownLiftChange(lift.trend, formatters) ?? 0) > 0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          up ? 'Sterker geworden' : 'Hoofdoefeningen',
          note:
              lifts.any(
                (lift) =>
                    lift.trend.measure == ProgressMeasure.oneRm ||
                    lift.trend.measure == ProgressMeasure.loadedOneRm,
              )
              ? 'geschatte 1RM'
              : null,
        ),
        RowList(
          children: [
            for (final lift in lifts) LiftRow(lift: lift, showGoal: false),
          ],
        ),
      ],
    );
  }
}

/// What stood out: only what there is something to say about.
class _Highlights extends ConsumerWidget {
  const _Highlights({required this.numbers});

  final YearNumbers numbers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    final n = numbers;
    String times(int workouts) =>
        Formatters.amount(workouts, 'training', 'trainingen');
    final rows = [
      if (n.busiest case final busiest?)
        LooseRow(
          title: 'Drukste maand',
          subtitle: times(busiest.workouts),
          value: Formatters.capitalised(_monthName(busiest.month)),
        ),
      if (n.streak case final streak?)
        LooseRow(
          title: 'Langste reeks',
          subtitle: 'Sinds ${Formatters.dayMonthWords(streak.since)}',
          value: '${streak.weeks} weken',
        ),
      if (n.heaviest case final heaviest?)
        LooseRow(
          title: 'Zwaarste training',
          subtitle:
              '${heaviest.name}, ${Formatters.dayMonthWords(heaviest.day)}',
          value: formatters.volume(heaviest.volumeKg),
        ),
      if (n.mostDone case final done?)
        LooseRow(
          title: 'Vaakst gedaan',
          subtitle: times(done.workouts),
          // A name rather than a number: on two lines where it is long.
          trailing: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.45,
            ),
            child: Text(
              done.name,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: rowValueStyle(context),
            ),
          ),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Hoogtepunten'),
        RowList(children: rows),
      ],
    );
  }
}

/// A row per month, a dot per day: lit on the days you trained, and nothing
/// yet where a day still has to come.
class _TrainedDays extends StatelessWidget {
  const _TrainedDays({required this.numbers, required this.today});

  final YearNumbers numbers;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = numbers;
    final until = today.year == n.year ? today.month : 12;
    final label = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final count = theme.textTheme.titleSmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final months = [for (var m = n.firstMonth; m <= until; m++) m];
    // As wide as the widest, so every row of dots starts and ends alike.
    double widest(Iterable<String> texts, TextStyle? style) => texts
        .map((text) => textWidth(context, text, style))
        .reduce((a, b) => a > b ? a : b)
        .ceilToDouble();
    String short(int month) => Formatters.month(DateTime(n.year, month));
    final labelWidth = widest(months.map(short), label);
    final countWidth = widest(months.map((m) => '${n.perMonth[m - 1]}'), count);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            'Elke trainingsdag',
            padding: EdgeInsets.only(bottom: AppSpacing.sm),
          ),
          for (final month in months)
            Semantics(
              label:
                  '${_monthName(month)}, '
                  '${Formatters.amount(n.perMonth[month - 1], 'training', 'trainingen')}',
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1),
                  child: Row(
                    children: [
                      SizedBox(
                        width: labelWidth,
                        child: Text(short(month), style: label, maxLines: 1),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: CustomPaint(
                          size: const Size.fromHeight(10),
                          painter: _DotsPainter(
                            // Up to today: the rest still has to come.
                            days: [
                              for (
                                var day = DateTime(n.year, month);
                                day.month == month && !day.isAfter(today);
                                day = DateTime(n.year, month, day.day + 1)
                              )
                                n.trained.contains(day),
                            ],
                            on: AppColors.accentOf(context),
                            off: AppColors.trackOf(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      SizedBox(
                        width: countWidth,
                        child: Text(
                          '${n.perMonth[month - 1]}',
                          textAlign: TextAlign.end,
                          style: count,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter({required this.days, required this.on, required this.off});

  /// Whether you trained, a day at a time from the first of the month.
  final List<bool> days;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 31;
    final radius = (step * 0.38).clamp(1.5, 5.0);
    for (final (i, trained) in days.indexed) {
      canvas.drawCircle(
        Offset(step * (i + 0.5), size.height / 2),
        radius,
        Paint()..color = trained ? on : off,
      );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.on != on || old.off != off || !_same(old.days, days);

  static bool _same(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (final (i, value) in a.indexed) {
      if (value != b[i]) return false;
    }
    return true;
  }
}
