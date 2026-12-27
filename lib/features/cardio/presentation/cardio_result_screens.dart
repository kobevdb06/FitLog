import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/cardio.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/number_columns.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import '../../progress/presentation/recovery_providers.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../workout/presentation/after_workout_food.dart';
import '../../workout/presentation/workout_summary_screen.dart';
import '../domain/cardio_text.dart';
import 'cardio_graph.dart';
import 'cardio_providers.dart';

/// What [session] did better than ever, against the ones before it in [all].
Map<CardioRecord, double> _recordsOf(
  CardioDetail session,
  List<CardioDetail> all,
) => cardioRecords(session.totals, [
  for (final s in all)
    if (s.startedAt.isBefore(session.startedAt)) s.totals,
]);

Future<void> _share(CardioDetail session) => SharePlus.instance.share(
  ShareParams(text: cardioAsText(session), subject: session.machine.name),
);

Future<void> _note(
  BuildContext context,
  WidgetRef ref,
  CardioDetail session,
) async {
  final note = await promptForText(
    context,
    title: 'Notitie',
    initialValue: session.row.notes,
    hintText: 'Hoe voelde het?',
    maxLines: 4,
  );
  if (note == null) return;
  await ref
      .read(databaseProvider)
      .cardioDao
      .setNotes(session.id, note.trim().isEmpty ? null : note.trim());
}

const _missing = EmptyState(
  icon: Icons.help_outline,
  title: 'Sessie niet gevonden',
  message: 'Deze sessie bestaat niet meer.',
);

/// Right after a session, like the one after a workout: what it came to, what
/// the coach says, and what is still worth saying about it.
class CardioSummaryScreen extends ConsumerWidget {
  const CardioSummaryScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(cardioSessionProvider(sessionId));
    final session = found.value;
    final all = session == null
        ? null
        : ref.watch(machineSessionsProvider(session.machine.id)).value;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Arriving(
          child: found.hasValue && session == null
              ? _missing
              : session == null || all == null
              ? const PageLoading()
              : _Summary(session: session, all: all),
        ),
      ),
      bottomNavigationBar: BottomButtons(
        children: [
          FilledButton(
            onPressed: () => context.go(Routes.dashboard),
            child: const Text('Klaar'),
          ),
        ],
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.session, required this.all});

  final CardioDetail session;
  final List<CardioDetail> all;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final records = _recordsOf(session, all);
    final green = AppColors.successOf(context);
    final kind = session.machine.kind.load;
    final estimates = ref.watch(recoveryEstimatesProvider).value;

    // Not a ListView, for the same reason as after a workout: what loads for
    // itself came back empty.
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: kPageInset,
              right: AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${session.machine.name}, '
                    '${Formatters.weekdayDayMonth(session.startedAt)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delen als tekst',
                  onPressed: () => unawaited(_share(session)),
                  icon: const Icon(Icons.ios_share),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.md,
              kPageInset,
              AppSpacing.xl,
            ),
            child: PageTitle(cardioHeadline(session, records)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kPageInset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SummaryFigure(value: cardioClock(session.time), label: 'Duur'),
                if (session.km case final km?)
                  SummaryFigure(value: '${cardioKm(km)} km', label: 'Afstand'),
                if (session.kcal case final kcal?)
                  SummaryFigure(
                    value: Formatters.number(kcal),
                    label: 'Kcal',
                    flex: 3,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          MomentAnswerCard(
            moment: CoachMoment.cardio,
            subject: session.id,
            askNow: true,
            about: 'mijn cardiosessie op ${session.machine.inWords}',
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
          ),
          if (records.isNotEmpty) ...[
            const SectionHeader(
              'Nieuwe records',
              padding: EdgeInsets.fromLTRB(
                kPageInset,
                AppSpacing.sm,
                kPageInset,
                0,
              ),
            ),
            RowList(
              children: [
                if (records[CardioRecord.distance] case final was?)
                  LooseRow(
                    title: 'Afstand',
                    subtitle: 'Vorige beste ${cardioKm(was)} km',
                    value: '${cardioKm(session.km!)} km',
                    valueColor: green,
                  ),
                if (records[CardioRecord.time] case final was?)
                  LooseRow(
                    title: 'Duur',
                    subtitle:
                        'Vorige beste '
                        '${cardioClock(Duration(seconds: was.round()))}',
                    value: cardioClock(session.time),
                    valueColor: green,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: EffortSlider(
              initial: PerceivedEffort.fromWire(session.row.perceivedEffort),
              onRated: (effort) => ref
                  .read(databaseProvider)
                  .cardioDao
                  .setEffort(session.id, effort),
            ),
          ),
          AfterWorkoutFood(
            startedAt: session.row.startedAt,
            endedAt: session.row.endedAt,
          ),
          const SizedBox(height: AppSpacing.lg),
          RowList(
            lineAbove: true,
            children: [
              // Of a machine of your own the app does not know what it tires.
              if (kind != null)
                SummaryRecovery(
                  estimates: estimates == null
                      ? null
                      : [
                          for (final e in estimates)
                            if (kCardioMuscles[kind]!.contains(e.muscle)) e,
                        ],
                ),
              LooseRow(
                title: 'Notitie',
                subtitle: (session.row.notes ?? '').isEmpty
                    ? 'Hoe voelde het?'
                    : session.row.notes,
                trailing: const RowArrow(),
                onTap: () => unawaited(_note(context, ref, session)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _Menu { numbers, note, share, delete }

/// A session looked back on: what it came to, and how each setting went.
class CardioDetailScreen extends ConsumerWidget {
  const CardioDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  Future<void> _picked(
    BuildContext context,
    WidgetRef ref,
    CardioDetail session,
    _Menu item,
  ) async {
    switch (item) {
      case _Menu.numbers:
        await context.push(Routes.cardioNumbers(session.id));
      case _Menu.note:
        await _note(context, ref, session);
      case _Menu.share:
        await _share(session);
      case _Menu.delete:
        final sure = await confirm(
          context,
          title: 'Sessie verwijderen?',
          message: 'Dit kan je niet ongedaan maken.',
          confirmLabel: 'Verwijderen',
          destructive: true,
        );
        if (!sure || !context.mounted) return;
        final db = ref.read(databaseProvider);
        context.pop();
        await db.cardioDao.deleteSession(session.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(cardioSessionProvider(sessionId));
    final session = found.value;
    final all = session == null
        ? null
        : ref.watch(machineSessionsProvider(session.machine.id)).value;
    if (session == null || all == null) {
      return Scaffold(
        appBar: AppBar(),
        body: found.hasValue && session == null
            ? _missing
            : const PageLoading(),
      );
    }

    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final records = _recordsOf(session, all);
    final km = session.km;
    final far = records.containsKey(CardioRecord.distance);
    // Beaten since, it was the best of its day.
    final beaten = all.any(
      (s) => far
          ? (s.km ?? 0) > session.km! + 0.005
          : s.time.inSeconds > session.time.inSeconds,
    );
    final best = records.isEmpty
        ? null
        : beaten
        ? 'Toen je ${far ? 'verste' : 'langste'}'
        : 'Je ${far ? 'verste' : 'langste'} op ${session.machine.inWords}';
    final tiles = [
      if (km != null) StatTile(label: 'Tijd', value: cardioClock(session.time)),
      if (session.kcal case final kcal?)
        StatTile(label: 'Kcal', value: Formatters.number(kcal)),
      if (km != null && km > 0)
        StatTile(label: 'Per km', value: cardioClock(session.time * (1 / km))),
    ];
    final courses = session.courses;
    final felt = PerceivedEffort.fromWire(session.row.perceivedEffort);
    final amount = session.row.goalAmount;

    return Scaffold(
      appBar: AppBar(
        title: Text(session.machine.name),
        actions: [
          PopupMenuButton<_Menu>(
            popUpAnimationStyle: AppMotion.popup,
            tooltip: 'Meer',
            onSelected: (item) => _picked(context, ref, session, item),
            itemBuilder: (context) => [
              if (session.machine.values.any((v) => !v.isDuring && v.isOn))
                menuItem(
                  value: _Menu.numbers,
                  icon: Icons.edit_outlined,
                  label: 'Cijfers aanpassen',
                ),
              menuItem(value: _Menu.note, icon: Icons.notes, label: 'Notitie'),
              menuItem(
                value: _Menu.share,
                icon: Icons.ios_share,
                label: 'Delen als tekst',
              ),
              menuItem(
                value: _Menu.delete,
                icon: Icons.delete_outline,
                label: 'Verwijderen',
                destructive: true,
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              0,
              kPageInset,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${Formatters.capitalised(Formatters.weekdayDayMonth(session.startedAt))}, '
                  '${Formatters.time(session.startedAt)}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                const SizedBox(height: AppSpacing.md),
                if (km != null)
                  BigNumber(cardioKm(km), after: 'km', size: 56)
                else
                  BigNumber(cardioClock(session.time), size: 56),
                if (best != null)
                  Text(
                    best,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.successOf(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
          if (tiles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kPageInset),
              child: StatRow(children: tiles),
            ),
          MomentAnswerCard(
            moment: CoachMoment.cardio,
            subject: session.id,
            about: 'mijn cardiosessie op ${session.machine.inWords}',
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
              0,
            ),
          ),
          for (final (i, value) in courses.indexed)
            CardioCourse(
              name: value.name,
              average: cardioAverageText(session, value),
              changes: session.changes[value.id]!,
              time: session.time,
              axis: i == courses.length - 1,
            ),
          const SizedBox(height: AppSpacing.xl),
          RowList(
            lineAbove: true,
            children: [
              for (final value in session.machine.values)
                if (session.results[value.id] case final amount?
                    when value.what != CardioRole.distance &&
                        value.what != CardioRole.kcal)
                  LooseRow(
                    title: value.name,
                    value: withUnit(
                      cardioAmount(amount, value.what),
                      value.unit,
                    ),
                  ),
              if (session.row.avgHeartRate case final average?)
                LooseRow(
                  title: 'Hartslag',
                  subtitle: 'Van je horloge',
                  value: '$average',
                ),
              if (session.goal case final goal? when amount != null)
                LooseRow(
                  title: 'Doel',
                  subtitle: cardioGoalReached(session, session.time)!
                      ? 'Gehaald'
                      : 'Niet gehaald',
                  value: goal == CardioGoal.time
                      ? '${Formatters.number(amount)} min'
                      : '${cardioGoalAmount(amount)} km',
                ),
              if (felt != null)
                LooseRow(title: 'Hoe zwaar het was', value: felt.label),
              if (session.row.notes case final notes? when notes.isNotEmpty)
                LooseRow(
                  title: 'Notitie',
                  subtitle: notes,
                  onTap: () => unawaited(_note(context, ref, session)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What the line of a machine can be about.
enum _About {
  distance('Afstand'),
  time('Tijd'),
  kcal('Kcal'),
  pace('Tijd per km');

  const _About(this.label);

  final String label;

  double? of(CardioDetail s) => switch (this) {
    distance => s.km,
    time => s.time.inSeconds.toDouble(),
    kcal => s.kcal,
    pace => (s.km ?? 0) <= 0 ? null : s.time.inSeconds / s.km!,
  };

  String text(double v) => switch (this) {
    distance => cardioKm(v),
    kcal => Formatters.number(v),
    time || pace => cardioClock(Duration(seconds: v.round())),
  };
}

/// One machine: whether you get further on it, and every time before.
/// Machines are never held against each other: what they say is not the same.
class CardioMachineScreen extends ConsumerStatefulWidget {
  const CardioMachineScreen({super.key, required this.machineId});

  final String machineId;

  @override
  ConsumerState<CardioMachineScreen> createState() =>
      _CardioMachineScreenState();
}

class _CardioMachineScreenState extends ConsumerState<CardioMachineScreen> {
  _About? _picked;

  @override
  Widget build(BuildContext context) {
    final machine = ref.watch(cardioMachineProvider(widget.machineId)).value;
    final sessions = ref.watch(machineSessionsProvider(widget.machineId)).value;
    if (machine == null || sessions == null) {
      return Scaffold(appBar: AppBar(), body: const PageLoading());
    }
    final known = [
      for (final about in _About.values)
        if (sessions.any((s) => about.of(s) != null)) about,
    ];
    final about = known.contains(_picked) ? _picked : known.firstOrNull;
    // The oldest first, as the line goes.
    final values = about == null
        ? const <double>[]
        : [for (final s in sessions.reversed) ?about.of(s)];

    return Scaffold(
      appBar: AppBar(
        title: Text(machine.name),
        actions: [
          if (!machine.row.isRemoved)
            IconButton(
              tooltip: 'Aanpassen',
              onPressed: () =>
                  context.push(Routes.cardioMachineEdit(machine.id)),
              icon: const Icon(Icons.edit_outlined),
            ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: sessions.isEmpty
          ? const EmptyState(
              icon: Icons.show_chart,
              title: 'Nog geen sessies',
              message: 'Na je eerste keer zie je hier of je vooruitgaat.',
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kPageInset),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      QuietPicker<_About>(
                        values: known,
                        selected: about!,
                        label: (a) => a.label,
                        shown: about.label,
                        tooltip: 'Kies wat de lijn toont',
                        onChanged: (a) => setState(() => _picked = a),
                      ),
                      BigNumber(
                        about.text(values.last),
                        after: about == _About.distance ? 'km' : '',
                        size: 56,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (values.length > 1)
                  EdgeLineChart(
                    values: values,
                    said:
                        '${about.label}, van ${about.text(values.first)} naar '
                        '${about.text(values.last)}',
                  ),
                const SectionHeader('Eerdere keren'),
                _EarlierTimes(sessions: sessions),
              ],
            ),
      bottomNavigationBar: machine.row.isRemoved
          ? null
          : BottomButtons(
              children: [
                FilledButton.icon(
                  onPressed: () => context.push(Routes.cardioStart(machine.id)),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start'),
                ),
              ],
            ),
    );
  }
}

/// Every time on one machine, the newest first: a card per month, and the
/// numbers in columns. What nobody filled in has no column.
class _EarlierTimes extends StatelessWidget {
  const _EarlierTimes({required this.sessions});

  final List<CardioDetail> sessions;

  static const double _dayWidth = 48;
  static const double _arrowWidth = 20;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final far = sessions.any((s) => s.km != null);
    final burned = sessions.any((s) => s.kcal != null);
    // The first time you got that far; with one time there is no furthest.
    CardioDetail? furthest;
    if (sessions.length > 1) {
      for (final s in sessions) {
        if (s.km != null && s.km! >= (furthest?.km ?? 0)) furthest = s;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md + AppSpacing.lg,
            0,
            AppSpacing.md + AppSpacing.md,
            0,
          ),
          child: ColumnNames(
            [if (far) 'Km', 'Tijd', if (burned) 'Kcal'],
            lead: 'Dag',
            leadWidth: _dayWidth,
            afterWidth: _arrowWidth,
          ),
        ),
        for (final (i, (month, times)) in byMonth(
          sessions,
          (s) => s.startedAt,
        ).indexed) ...[
          SectionHeader(
            Formatters.monthHeading(month),
            note: '${times.length} keer',
            padding: EdgeInsets.fromLTRB(
              kPageInset,
              i == 0 ? AppSpacing.sm : AppSpacing.lg,
              kPageInset,
              AppSpacing.sm,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: RowList(
                inset: 0,
                children: [
                  for (final s in times)
                    InkWell(
                      onTap: () => context.push(Routes.cardioDetail(s.id)),
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: AppSpacing.lg,
                          right: AppSpacing.md,
                        ),
                        child: ColumnNumbers(
                          [
                            if (far) s.km == null ? '-' : cardioKm(s.km!),
                            cardioClock(s.time),
                            if (burned)
                              s.kcal == null ? '-' : Formatters.number(s.kcal!),
                          ],
                          said: [
                            Formatters.dayMonthWords(trainingDay(s.startedAt)),
                            if (s.km case final km?) '${cardioKm(km)} km',
                            cardioClock(s.time),
                            if (s.kcal case final kcal?)
                              '${Formatters.number(kcal)} kcal',
                            if (s == furthest) 'je verste',
                          ].join(', '),
                          height: AppSpacing.minTouch,
                          best: s == furthest ? 0 : null,
                          lead: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _day(s.startedAt),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: muted,
                              ),
                            ),
                          ),
                          leadWidth: _dayWidth,
                          after: Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: muted,
                          ),
                          afterWidth: _arrowWidth,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// `do 24`.
  static String _day(DateTime at) {
    final day = trainingDay(at);
    return '${Formatters.weekdayShort(day.weekday)} ${day.day}';
  }
}
