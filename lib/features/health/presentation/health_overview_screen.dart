import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/recovery.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../../routing/routes.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../progress/presentation/recovery_providers.dart';
import '../domain/health_overview.dart';
import 'health_providers.dart';
import 'steps_week_screen.dart';

/// Gezondheid: the last 30 days - your nights, HRV, resting heart rate,
/// steps, the heart rate during your sessions, runs and rides.
///
/// Herstel is the other half, today: last night is said there, its trend
/// here. Your weight has its own place, Gewicht en maten; this screen leads
/// there. What a watch alone can measure is only shown with Health Connect
/// connected; without it, the screen says how to get it.
class HealthOverviewScreen extends ConsumerWidget {
  const HealthOverviewScreen({super.key, this.now});

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = now ?? DateTime.now();
    final connected = ref.watch(healthConnectEnabledProvider);
    final vitals = ref.watch(vitalsDaysProvider).value ?? const [];
    final sleep = sleepOverview(
      ref.watch(sleepEntriesProvider).value ?? const [],
      vitals,
      now: moment,
    );
    final hrv = readingOverview(vitals, (d) => d.hrvMs, now: moment);
    final resting = readingOverview(vitals, (d) => d.restingHr, now: moment);
    final days =
        ref.watch(healthDaysProvider).value ?? const <DailyVitalsRow>[];
    DailyVitalsRow? latestResting;
    for (final day in days) {
      if (day.restingHr != null) latestResting = day;
    }
    final since = moment.subtract(kHealthWindow);
    final cardio = <CardioSession>[
      for (final session
          in ref.watch(cardioSessionsProvider).value ?? const <CardioSession>[])
        if (!session.start.isBefore(since)) session,
    ].reversed.toList();
    final weight = <ChartPoint>[
      for (final point
          in ref.watch(bodyWeightSeriesProvider).value ?? const <ChartPoint>[])
        if (!point.at.isBefore(since)) point,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gezondheid'),
        actions: [
          IconButton(
            tooltip: 'Over Gezondheid',
            icon: const Icon(Icons.info_outline),
            onPressed: () => _explain(
              context,
              'Over Gezondheid',
              'De laatste 30 dagen. Wat van je horloge komt, haalt FitLog uit '
                  'Health Connect; wat je zelf invult, staat er ook bij. Een '
                  'aanwijzing over je lichaam, geen medische meting.',
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        // Pulling down fetches from the watch, like the button does.
        onRefresh: () =>
            ref.read(healthSyncProvider.notifier).sync(force: true),
        child: ListView(
          padding: EdgeInsets.only(
            bottom: 32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (connected) const _Synced() else const _NotConnected(),
            const SizedBox(height: AppSpacing.md),
            _SleepCard(
              sleep: sleep,
              now: moment,
              oxygen: [
                for (final day in days)
                  if (sleep.last != null &&
                      DateTime.fromMillisecondsSinceEpoch(day.day) ==
                          sleep.last!.morning &&
                      day.spo2Avg != null)
                    day,
              ].firstOrNull,
            ),
            if (connected) ...[
              const SizedBox(height: AppSpacing.md),
              _StepsCard(days: days, now: moment),
            ],
            if (connected ||
                hrv.series.isNotEmpty ||
                resting.series.isNotEmpty) ...[
              const SectionHeader('Hart'),
              CardRows(
                children: [
                  // A watch that does not share HRV gets no empty row for
                  // it, only a line under the card saying why.
                  if (hrv.series.isNotEmpty)
                    _ReadingRow(
                      title: 'HRV',
                      reading: hrv,
                      unit: 'ms',
                      explanation:
                          'Hoger dan gewoonlijk is meestal goed nieuws; een '
                          'paar ochtenden duidelijk lager rekt je '
                          'herstelschatting.',
                    ),
                  if (resting.series.isNotEmpty)
                    _ReadingRow(
                      title: 'Rusthartslag',
                      reading: resting,
                      unit: 'bpm',
                      note: latestResting?.restingHrDerived ?? false
                          ? 'Berekend uit je hartslag tijdens je slaap: het '
                                'laagste halfuur van de nacht. Je horloge '
                                'geeft zelf geen rusthartslag door.'
                          : null,
                      explanation:
                          'Een paar slagen hoger dan gewoonlijk, een paar '
                          'ochtenden na elkaar, is een teken dat je lichaam '
                          'nog bezig is.',
                    )
                  else
                    const LooseRow(
                      title: 'Rusthartslag',
                      subtitle:
                          "Nog niets gemeten. Draag je horloge 's nachts; "
                          'FitLog rekent ze dan uit je hartslag tijdens je '
                          'slaap.',
                      inset: kCardInset,
                    ),
                  if (connected)
                    CardLink(
                      'Hartslag tijdens trainingen',
                      onTap: () => context.push(Routes.heartRateWeeks),
                    ),
                ],
              ),
              if (hrv.series.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kPageInset,
                    AppSpacing.md,
                    kPageInset,
                    0,
                  ),
                  child: Text(
                    'HRV geeft je horloge niet door aan Health Connect, en '
                    'uit je hartslag alleen valt ze niet te berekenen: '
                    'daarvoor is de tijd tussen elke slag nodig.',
                    style: _muted(context),
                  ),
                ),
            ],
            if (connected || cardio.isNotEmpty) ...[
              const SectionHeader('Lopen en fietsen'),
              if (cardio.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kPageInset),
                  child: Text(
                    'Geen lopen of ritten in de laatste 30 dagen.',
                    style: _muted(context),
                  ),
                )
              else
                CardRows(
                  children: [
                    for (final session in cardio)
                      LooseRow(
                        title: Formatters.capitalised(session.kind.label),
                        subtitle: Formatters.longDayInList(session.start),
                        value: '${session.duration.inMinutes} min',
                        inset: kCardInset,
                      ),
                  ],
                ),
            ],
            const SizedBox(height: AppSpacing.md),
            _WeightLink(points: weight),
          ],
        ),
      ),
    );
  }
}

TextStyle? _muted(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

String _length(Duration d) {
  final minutes = d.inMinutes.remainder(60);
  return minutes == 0 ? '${d.inHours} u' : '${d.inHours} u $minutes';
}

String _number(double value) =>
    Formatters.number((value * 10).roundToDouble() / 10);

/// Where the numbers come from and when they last came: a line that leads
/// to Health Connect's own settings, with fetching now at the end of it.
class _Synced extends ConsumerWidget {
  const _Synced();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final synced = ref.watch(settingsProvider).value?.healthConnectSyncedAt;
    final busy = ref.watch(healthSyncProvider).busy;
    final at = synced == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(synced);
    final now = DateTime.now();
    final today =
        at != null &&
        DateTime(at.year, at.month, at.day) ==
            DateTime(now.year, now.month, now.day);

    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => context.push(Routes.healthConnect),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  kPageInset,
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                ),
                child: Text(switch (at) {
                  null => 'Health Connect',
                  final at when today =>
                    'Health Connect, opgehaald om ${Formatters.time(at)}',
                  final at =>
                    'Health Connect, opgehaald '
                        '${Formatters.weekdayDayMonthShort(at)} om '
                        '${Formatters.time(at)}',
                }, style: _muted(context)),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Nu ophalen',
            onPressed: busy
                ? null
                : () => ref.read(healthSyncProvider.notifier).sync(force: true),
            icon: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.sync,
                    size: 20,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
          ),
        ],
      ),
    );
  }
}

/// What a number means, said once, on request.
///
/// [above] is what those words are about: the last 30 days as a chart.
Future<void> _explain(
  BuildContext context,
  String title,
  String text, {
  Widget? above,
}) => showAppSheet<void>(
  context: context,
  title: title,
  builder: (context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (above != null) ...[above, const SizedBox(height: AppSpacing.lg)],
        Text(text, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  ),
);

/// The top of a card about one number: what it is, a quiet line, and the
/// number itself at the right.
class _CardHead extends StatelessWidget {
  const _CardHead({required this.title, required this.more, this.value});

  final String title;
  final String more;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              Text(more, style: _muted(context)),
            ],
          ),
        ),
        if (value case final value?) ...[
          const SizedBox(width: AppSpacing.md),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

class _NotConnected extends StatelessWidget {
  const _NotConnected();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InfoBanner(
            icon: Icons.watch_outlined,
            message:
                'Verbind Health Connect om hier ook je HRV, rusthartslag, je '
                'hartslag tijdens trainingen en je lopen te zien. Wat je zelf '
                'invult, staat er ook zonder.',
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: () => context.push(Routes.healthConnect),
            child: const Text('Health Connect verbinden'),
          ),
        ],
      ),
    );
  }
}

/// How long you slept on average, with the last seven nights as bars. Last
/// night itself is on Herstel. A tap on the top says what the score is, with
/// all 30 nights.
class _SleepCard extends StatelessWidget {
  const _SleepCard({required this.sleep, required this.now, this.oxygen});

  final SleepOverview sleep;
  final DateTime now;

  /// The day of the last night's morning, when it has the blood oxygen of
  /// it.
  final DailyVitalsRow? oxygen;

  @override
  Widget build(BuildContext context) {
    final nights = sleep.nights;
    if (sleep.last == null) {
      return const CardRows(
        children: [
          LooseRow(
            title: 'Slaap',
            subtitle:
                'Nog geen nachten. Vul ze in onder Herstel, of laat ze van '
                'je gsm of je horloge komen.',
            inset: kCardInset,
          ),
        ],
      );
    }
    final score =
        (nights.fold<int>(0, (sum, n) => sum + n.score) / nights.length)
            .round();
    final byMorning = {for (final n in nights) n.morning: n};
    final week = [
      for (var back = 6; back >= 0; back--)
        DateTime(now.year, now.month, now.day - back),
    ];
    final lastShown = week.lastIndexWhere(byMorning.containsKey);

    return CardRows(
      children: [
        Semantics(
          button: true,
          hint: 'Over de slaapscore',
          child: InkWell(
            onTap: () => _explain(
              context,
              'Slaapscore',
              "FitLog's eigen getal van 0 tot 100, want Health Connect geeft "
                  'de score van je horloge niet door. De helft gaat over hoe '
                  'lang je sliep (niets onder vier uur, alles vanaf acht), '
                  'een kwart over je diepe en REM-slaap als die gemeten '
                  'zijn, en een kwart over je HRV en rusthartslag die '
                  'ochtend tegenover je gewone.',
              above: _NightBars(nights: nights, now: now),
            ),
            child: Padding(
              padding: const EdgeInsets.all(kCardInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CardHead(
                    title: 'Slaap',
                    more:
                        'Gemiddeld, ${Formatters.unbroken('slaapscore $score')}',
                    value: _length(sleep.average!),
                  ),
                  if (lastShown >= 0) ...[
                    const SizedBox(height: AppSpacing.lg),
                    DayBars(
                      height: 84,
                      values: [
                        for (final day in week)
                          byMorning[day]?.length.inMinutes.toDouble(),
                      ],
                      labels: [
                        for (final day in week)
                          Formatters.weekdayShort(day.weekday),
                      ],
                      current: lastShown,
                      say: (v) => _length(Duration(minutes: v.round())),
                    ),
                  ],
                  if (oxygen case final day?) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Zuurstof die nacht: gemiddeld '
                      '${_number(day.spo2Avg!)}%, laagste '
                      '${_number(day.spo2Min ?? day.spo2Avg!)}%',
                      style: _muted(context),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        CardLink('Alle nachten', onTap: () => context.push(Routes.sleepWeeks)),
      ],
    );
  }
}

/// The first morning of the window the screen looks at.
DateTime _windowStart(DateTime now) =>
    DateTime(now.year, now.month, now.day - kHealthWindow.inDays + 1);

/// A slot per day of the window, a bar where there was a night - as high
/// as its score, the last in full colour. A slot per day rather than a bar
/// per night: one night filled the whole width, and a week without nights
/// did not show as a gap.
class _NightBars extends StatelessWidget {
  const _NightBars({required this.nights, required this.now});

  final List<NightPoint> nights;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colour = Theme.of(context).colorScheme.primary;
    final start = _windowStart(now);
    final byMorning = {for (final night in nights) night.morning: night};
    final last = nights.isEmpty ? null : nights.last.morning;
    return Semantics(
      label:
          '${nights.length} nachten, scores van '
          '${nights.map((n) => n.score).reduce((a, b) => a < b ? a : b)} tot '
          '${nights.map((n) => n.score).reduce((a, b) => a > b ? a : b)}',
      excludeSemantics: true,
      child: SizedBox(
        height: 64,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < kHealthWindow.inDays; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                child: switch (byMorning[DateTime(
                  start.year,
                  start.month,
                  start.day + i,
                )]) {
                  final night? => FractionallySizedBox(
                    heightFactor: (night.score / 100).clamp(0.05, 1.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: night.morning == last
                            ? colour
                            : colour.withValues(alpha: 0.35),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  null => const SizedBox.shrink(),
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.days, required this.now});

  final List<DailyVitalsRow> days;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    final start = weekStartOf(now);
    int? todays;
    final week = <int>[];
    for (final day in days) {
      final steps = day.steps;
      if (steps == null) continue;
      final at = DateTime.fromMillisecondsSinceEpoch(day.day);
      if (at == today) todays = steps;
      if (!at.isBefore(start)) week.add(steps);
    }

    return CardRows(
      children: [
        Padding(
          padding: const EdgeInsets.all(kCardInset),
          child: _CardHead(
            title: 'Stappen',
            more: week.isEmpty
                ? 'Vandaag'
                : 'Vandaag, gemiddeld '
                      '${formatSteps((week.reduce((a, b) => a + b) / week.length).round())}',
            value: todays == null ? '-' : formatSteps(todays),
          ),
        ),
        CardLink('Per dag', onTap: () => context.push(Routes.stepsWeeks)),
      ],
    );
  }
}

/// One daily reading: the latest, where it usually sits, and which way it
/// goes. A tap shows the 30 days and says what to make of it.
class _ReadingRow extends StatelessWidget {
  const _ReadingRow({
    required this.title,
    required this.reading,
    required this.unit,
    required this.explanation,
    this.note,
  });

  final String title;

  /// Never empty: without readings there is no row to show.
  final ReadingOverview reading;
  final String unit;
  final String explanation;

  /// Where the numbers came from, when that is worth saying.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final values = [for (final point in reading.series) point.value];
    final recent = values.length > 7
        ? values.sublist(values.length - 7)
        : values;
    // The line is the first to go where the letters are large.
    final roomy = MediaQuery.textScalerOf(context).scale(1) <= 1.15;
    return LooseRow(
      title: title,
      subtitle: 'Gewoonlijk ${reading.usual!.round()} $unit',
      inset: kCardInset,
      tooltip: 'Over $title',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (roomy && recent.length > 1) ...[
            SizedBox(width: 76, child: Sparkline(values: recent, height: 24)),
            const SizedBox(width: AppSpacing.lg),
          ],
          Text(
            '${_number(reading.latest!)} $unit',
            style: rowValueStyle(context),
          ),
        ],
      ),
      onTap: () => _explain(
        context,
        title,
        [
          'Laatst gemeten op '
              '${Formatters.weekdayDayMonth(reading.latestDay!)}.',
          ?note,
          explanation,
        ].join('\n\n'),
        above: TrendLineChart(
          points: reading.series,
          height: 140,
          valueLabel: _number,
        ),
      ),
    );
  }
}

/// Your weight lives in Gewicht en maten: here only the latest, and the way
/// there.
class _WeightLink extends ConsumerWidget {
  const _WeightLink({required this.points});

  final List<ChartPoint> points;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    return CardRows(
      children: [
        LooseRow(
          title: 'Gewicht',
          subtitle: points.isEmpty
              ? 'Bij je lichaamsmetingen'
              : Formatters.longDayInList(points.last.at),
          value: points.isEmpty ? null : formatters.weight(points.last.value),
          trailing: const RowArrow(),
          inset: kCardInset,
          onTap: () => context.push(Routes.measurements),
        ),
      ],
    );
  }
}
