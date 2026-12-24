import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/plateau.dart';
import '../../../core/calc/stall_advice.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../prompts/presentation/prompt_providers.dart';
import '../data/plateau_loader.dart';
import 'progress_providers.dart';
import 'sleep_section.dart';
import '../../../core/widgets/appear.dart';

/// `1`, `1,5`, `10,3`: a rate, as precise as it means anything.
String _rate(double value) => NumberFormat('#,##0.#', 'nl').format(value);

/// `4 weken`.
String _weeks(int weeks) => weeks == 1 ? '1 week' : '$weeks weken';

/// `14 november`.
String _day(DateTime at) => DateFormat('d MMMM', 'nl').format(at);

/// The number a plateau is about, in its own unit.
String plateauValue(
  ProgressMeasure measure,
  double value,
  Formatters formatters,
) => switch (measure) {
  ProgressMeasure.oneRm ||
  ProgressMeasure.loadedOneRm => formatters.estimate(value),
  ProgressMeasure.reps => Formatters.amount(
    value.round(),
    'herhaling',
    'herhalingen',
  ),
  ProgressMeasure.hold => Formatters.duration(value.round()),
};

/// `van 63 naar 58 kg`: the unit once.
String _fromTo(
  ProgressMeasure measure,
  double from,
  double to,
  Formatters formatters,
) {
  final a = plateauValue(measure, from, formatters);
  final b = plateauValue(measure, to, formatters);
  final unit = b.lastIndexOf(' ');
  final short = unit > 0 && a.endsWith(b.substring(unit))
      ? a.substring(0, a.length - (b.length - unit))
      : a;
  return 'van $short naar $b';
}

/// `Staat 5 weken stil op 105 kg` or `Zakte in 4 weken van 63 naar 58 kg`,
/// for a list.
String plateauLine(Plateau plateau, Formatters formatters, {DateTime? now}) {
  final weeks = _weeks(plateau.weeksAt(now ?? DateTime.now()));
  return plateau.isFalling
      ? 'Zakte in $weeks '
            '${_fromTo(plateau.measure, plateau.best, plateau.latest, formatters)}'
      : 'Staat $weeks stil op '
            '${plateauValue(plateau.measure, plateau.best, formatters)}';
}

/// What the coach is asked about a stalled exercise. Put in the field, never
/// sent by the app.
String plateauQuestion(ExercisePlateau found, {DateTime? now}) {
  final weeks = _weeks(found.plateau.weeksAt(now ?? DateTime.now()));
  return 'Mijn ${found.exercise.name} '
      '${found.plateau.isFalling ? 'zakt al $weeks' : 'staat al $weeks stil'}. '
      'Wat zou je anders doen?';
}

/// The muscles whose name is a plural: "waren", not "was".
const _several = {
  'lats',
  'schouders',
  'onderarmen',
  'hamstrings',
  'bilspieren',
  'kuiten',
  'abductoren',
  'adductoren',
};

/// What FitLog proposes, and why: from your own numbers, no coach in it.
///
/// [stack] shows the weights as the machine says them.
({String title, String why}) adviceText(
  ExercisePlateau found, {
  required Formatters stack,
  DateTime? now,
}) {
  final plateau = found.plateau;
  final facts = found.context;
  final advice = found.advice;
  final muscle = found.exercise.primaryMuscle;
  final sets = facts.setsPerSession.round() < 1
      ? 1
      : facts.setsPerSession.round();
  final amount = Formatters.amount(sets, 'set', 'sets');

  switch (advice.kind) {
    case StallKind.lighter:
      final to = stack.weight(advice.weightKg);
      final peak = plateau.peak;
      final last = plateau.last;
      if (plateau.isFalling && peak?.reps != null && last?.reps != null) {
        final then = stack.weight(peak!.weightKg);
        final before = peak.weightKg == last!.weightKg
            ? 'Je tilde $then eerst ${peak.reps} keer en nu nog '
                  '${last.reps} keer.'
            : 'Je tilde eerst $then × ${peak.reps} en nu '
                  '${stack.weight(last.weightKg)} × ${last.reps}.';
        return (
          title: 'Ga terug naar $to',
          why:
              '$before Doe $amount van ${advice.reps} met $to en bouw weer '
              'op.',
        );
      }
      return (
        title: 'Ga even terug naar $to',
        why:
            'Doe $amount van ${advice.reps} en bouw weer op naar '
            '${stack.weight(last?.weightKg)}.',
      );
    case StallKind.rest:
      final was = _several.contains(muscle) ? 'waren' : 'was';
      return (
        title: 'Geef je $muscle een dag meer rust',
        why: facts.unrecovered > 0
            ? 'Bij ${facts.unrecovered} van je ${facts.sessions} trainingen '
                  '$was je $muscle nog niet hersteld.'
            : 'Je doet al genoeg sets. Met meer rust ertussen kan je er meer '
                  'uithalen.',
      );
    case StallKind.moreSets:
      final before = facts.muscleSetsPerWeekBefore;
      final fewer = before != null && before - facts.muscleSetsPerWeek >= 1;
      return (
        title: 'Doe een set meer',
        why: fewer
            ? 'Je deed '
                  '${Formatters.amount(facts.muscleSetsPerWeek.round(), 'set', 'sets')} '
                  'voor $muscle per week. Daarvoor waren het er '
                  '${before.round()}.'
            : 'Je doet $amount per keer. Eén meer geeft je $muscle een '
                  'nieuwe prikkel.',
      );
    case StallKind.sleep:
      return (
        title: 'Slaap eerst weer wat langer',
        why:
            'Je sliep ${nightLength(facts.averageSleep!)} per nacht. Daarvoor '
            'was dat ${nightLength(facts.averageSleepBefore!)}.',
      );
    case StallKind.fewerReps:
      final weeks = _weeks(plateau.weeksAt(now ?? DateTime.now()));
      return (
        title: 'Doe minder herhalingen, met meer gewicht',
        why:
            'Je deed $weeks lang sets van ${facts.typicalReps}. Doe er nu '
            '$sets van ${advice.reps} met ${stack.weight(advice.weightKg)}.',
      );
  }
}

/// What FitLog has to say about an exercise that stands still, whichever of
/// these it is: a proposal, what you chose to do, that it helped, or that you
/// asked it to be quiet. Nothing at all otherwise.
class StallCard extends ConsumerWidget {
  const StallCard({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stalls = ref.watch(stallsProvider).value;
    if (stalls == null) return const Reveal(child: null);
    final found = ref.watch(exercisePlateauProvider(exerciseId));
    final chosen = stalls.steps[exerciseId];

    final Widget? card;
    if (stalls.muted.contains(exerciseId)) {
      card = _OnPurposeCard(exerciseId: exerciseId);
    } else if (chosen != null) {
      card = _ChosenCard(chosen: chosen, found: found);
    } else if (found != null) {
      card = PlateauCard(found: found);
    } else {
      card = null;
    }
    if (card == null) return const Reveal(child: null);

    return Reveal(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: card,
      ),
    );
  }
}

/// The top of the card: a sign, what is going on, and a line about it.
class _Head extends StatelessWidget {
  const _Head({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kCardInset,
        kCardInset,
        kCardInset,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The card and its rows, clipped to its corners.
class _Card extends StatelessWidget {
  const _Card({required this.head, required this.rows});

  final List<Widget> head;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ...head,
          RowList(inset: 0, lineAbove: true, children: rows),
        ],
      ),
    ),
  );
}

/// One stalled exercise: since when, what it stopped at, and one thing to
/// change. The numbers behind it are a tap away.
class PlateauCard extends ConsumerWidget {
  const PlateauCard({super.key, required this.found, this.now});

  final ExercisePlateau found;

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    // With the moment on, the coach answers under the card by itself, and
    // a question put ready would be the same thing twice.
    final coach =
        ref.watch(coachEnabledProvider) &&
        !(ref.watch(momentPromptProvider(CoachMoment.plateau))?.enabled ??
            false);
    final plateau = found.plateau;
    final advice = adviceText(
      found,
      stack: formatters.onPulley(found.exercise.usualPulley),
      now: now,
    );
    final dao = ref.read(databaseProvider).stallDao;

    return _Card(
      head: [
        _Head(
          icon: plateau.isFalling ? Icons.trending_down : Icons.trending_flat,
          title: switch (plateau.fallingSince) {
            final since? => 'Zakt sinds ${_day(since)}',
            null => 'Staat stil sinds ${_day(plateau.since)}',
          },
          text: _what(formatters),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(advice.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(advice.why, style: theme.textTheme.bodyMedium),
                  // A day of rest or a night of sleep FitLog cannot put
                  // ready, so there is nothing to press.
                  if (found.advice.kind.inSession) ...[
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: () => dao.choose(
                        found.exercise.id,
                        found.advice,
                        // Dropping: what it has to beat is where it is now.
                        bestBefore: plateau.isFalling
                            ? plateau.latest
                            : plateau.best,
                        machineId: plateau.last?.machineId,
                      ),
                      child: const Text('Volgende keer doen'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
      rows: [
        _Figures(found: found),
        if (coach)
          LooseRow(
            title: 'Vraag de coach',
            inset: kCardInset,
            trailing: const RowArrow(),
            onTap: () {
              ref
                  .read(coachDraftProvider.notifier)
                  .put(plateauQuestion(found, now: now));
              context.go(Routes.chat);
            },
          ),
        LooseRow(
          title: 'Dit is bewust',
          tooltip: 'Niets meer melden over deze oefening',
          inset: kCardInset,
          onTap: () => dao.setMuted(found.exercise.id, true),
        ),
      ],
    );
  }

  String _what(Formatters formatters) {
    final plateau = found.plateau;
    final measure = plateau.measure;
    if (plateau.isFalling) {
      final way = _fromTo(measure, plateau.best, plateau.latest, formatters);
      return switch (measure) {
        ProgressMeasure.oneRm => 'Je geschatte 1RM ging $way.',
        ProgressMeasure.loadedOneRm =>
          'Je geschatte 1RM, met je lichaam erbij, ging $way.',
        ProgressMeasure.reps =>
          'Je meeste herhalingen in één set gingen van '
              '${plateau.best.round()} naar ${plateau.latest.round()}.',
        ProgressMeasure.hold => 'Je langste tijd ging $way.',
      };
    }
    final weeks = _weeks(plateau.weeksAt(now ?? DateTime.now()));
    final best = plateauValue(measure, plateau.best, formatters);
    return switch (measure) {
      ProgressMeasure.oneRm =>
        'Je geschatte 1RM kwam in $weeks niet boven $best.',
      ProgressMeasure.loadedOneRm =>
        'Je geschatte 1RM, met je lichaam erbij, kwam in $weeks niet boven '
            '$best.',
      ProgressMeasure.reps =>
        'Je meeste herhalingen in één set kwamen in $weeks niet boven '
            '${plateau.best.round()}.',
      ProgressMeasure.hold =>
        'Je langste tijd kwam in $weeks niet boven $best.',
    };
  }
}

/// `Je doet een set meer`: what you chose.
String _chosenTitle(StallStepRow row, Formatters stack) => switch (row.what) {
  StallKind.lighter => 'Je bouwt weer op vanaf ${stack.weight(row.weightKg)}',
  StallKind.fewerReps =>
    'Je doet sets van ${row.reps} met ${stack.weight(row.weightKg)}',
  StallKind.moreSets => 'Je doet een set meer',
  _ => 'Je pakt het aan',
};

/// What you chose to do, until FitLog can tell whether it helped; and after
/// that, for a while, that it did.
class _ChosenCard extends ConsumerWidget {
  const _ChosenCard({required this.chosen, required this.found});

  final ChosenStep chosen;
  final ExercisePlateau? found;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    final row = chosen.row;
    final stack = formatters.onPulley(chosen.pulley);
    final dao = ref.read(databaseProvider).stallDao;

    if (chosen.helped) {
      final best = chosen.bestAfter ?? row.bestBefore;
      return _Card(
        head: [
          _Head(
            icon: Icons.check,
            title: 'Dat hielp',
            text: best > row.bestBefore
                ? 'Je ging '
                      '${_fromTo(chosen.measure, row.bestBefore, best, formatters)}'
                      ' sinds ${_day(row.began)}.'
                : 'Je doet meer met hetzelfde gewicht sinds '
                      '${_day(row.began)}.',
          ),
        ],
        rows: [
          LooseRow(
            title: 'Sluiten',
            inset: kCardInset,
            onTap: () => dao.end(row.id),
          ),
        ],
      );
    }

    return _Card(
      head: [
        _Head(
          icon: Icons.check,
          title: _chosenTitle(row, stack),
          text: chosen.trained
              ? 'Sinds ${_day(row.began)}. Op '
                    '${_day(row.began.add(kStallStepFor))} kijkt FitLog of '
                    'het hielp.'
              : 'Vanaf je volgende training. Na 3 weken kijkt FitLog of het '
                    'hielp.',
        ),
      ],
      rows: [
        if (found case final found?) _Figures(found: found),
        LooseRow(
          title: 'Toch niet doen',
          inset: kCardInset,
          onTap: () => dao.undo(row.id),
        ),
      ],
    );
  }
}

/// You keep it level on purpose: that is said here, with the way back.
class _OnPurposeCard extends ConsumerWidget {
  const _OnPurposeCard({required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    padding: EdgeInsets.zero,
    child: LooseRow(
      title: 'Dit is bewust zo',
      subtitle: 'FitLog meldt niets meer',
      inset: kCardInset,
      trailing: OutlinedButton(
        onPressed: () =>
            ref.read(databaseProvider).stallDao.setMuted(exerciseId, false),
        child: const Text('Weer volgen'),
      ),
    ),
  );
}

/// The row that opens what the proposal is read off.
class _Figures extends StatefulWidget {
  const _Figures({required this.found});

  final ExercisePlateau found;

  @override
  State<_Figures> createState() => _FiguresState();
}

class _FiguresState extends State<_Figures> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final facts = widget.found.context;
    return SmoothHeight(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LooseRow(
            title: _open ? 'Verberg de cijfers' : 'Bekijk de cijfers',
            inset: kCardInset,
            trailing: Icon(
              _open ? Icons.expand_less : Icons.expand_more,
              size: 22,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onTap: () => setState(() => _open = !_open),
          ),
          Reveal(
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      kCardInset,
                      0,
                      kCardInset,
                      AppSpacing.md,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Fact(
                          'Sets voor ${widget.found.exercise.primaryMuscle} per week',
                          _rate(facts.muscleSetsPerWeek),
                          before: switch (facts.muscleSetsPerWeekBefore) {
                            final rate? => _rate(rate),
                            null => null,
                          },
                        ),
                        _Fact('Keer per week', _rate(facts.sessionsPerWeek)),
                        _Fact('Sets per keer', _rate(facts.setsPerSession)),
                        if (facts.typicalReps case final reps?)
                          _Fact('Herhalingen', 'meestal $reps'),
                        if (facts.averageSleep case final sleep?)
                          _Fact(
                            'Slaap per nacht',
                            nightLength(sleep),
                            before: switch (facts.averageSleepBefore) {
                              final earlier? => nightLength(earlier),
                              null => null,
                            },
                          ),
                        // A hold puts no load on the estimate, so there is nothing
                        // to say.
                        if (widget.found.plateau.measure !=
                                ProgressMeasure.hold &&
                            facts.sessions > 0)
                          _Fact(
                            'Nog niet hersteld',
                            '${facts.unrecovered} van ${facts.sessions} keer',
                          ),
                      ],
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// One line of the figures: what, how much it was before, and how much now.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.before});

  final String label;
  final String value;
  final String? before;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      // Beside each other, or under each other where large letters leave no
      // room.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpacing.md,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text.rich(
            TextSpan(
              children: [
                if (before case final earlier? when earlier != value)
                  TextSpan(
                    text: '$earlier naar ',
                    style: TextStyle(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                TextSpan(text: value),
              ],
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// The exercises on Voortgang that ask for attention, each opening its chart.
/// Nothing at all while everything goes forward - or while you are already
/// doing something about it.
class PlateauSection extends ConsumerWidget {
  const PlateauSection({super.key, this.now});

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = [
      for (final item
          in ref.watch(stallsProvider).value?.plateaus ??
              const <ExercisePlateau>[])
        if (item.step == null) item,
    ];
    if (found.isEmpty) return const Reveal(child: null);
    final formatters = ref.watch(formattersProvider);

    return Reveal(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            'Vraagt aandacht',
            padding: EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.xl,
              kPageInset,
              AppSpacing.xs,
            ),
          ),
          RowList(
            children: [
              for (final item in found)
                LooseRow(
                  title: item.exercise.name,
                  subtitle: plateauLine(item.plateau, formatters, now: now),
                  trailing: const RowArrow(),
                  onTap: () =>
                      context.push(Routes.exerciseCharts(item.exercise.id)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
