import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/calc/progression.dart';
import '../../../core/calc/set_numbering.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/util/feedback_service.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/add_row.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/drop_line.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/more_menu.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/reorderable_cards.dart';
import '../../../core/widgets/tick_box.dart';
import '../../../routing/routes.dart';
import '../../deload/presentation/deload_providers.dart';
import '../../deload/presentation/deload_widgets.dart';
import '../../exercises/presentation/exercise_library_screen.dart';
import '../../exercises/presentation/exercise_preview_sheet.dart';
import '../../../core/widgets/set_columns.dart';
import 'plate_calculator_sheet.dart';
import 'pr_attempt_card.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import 'pr_attempt_providers.dart';
import '../domain/pr_ramp.dart';
import 'pr_attempt_screen.dart';
import 'rest_timer_bar.dart';
import 'warmup_sheet.dart';
import 'workout_providers.dart';
import '../../exercises/presentation/machines.dart';
import '../../exercises/presentation/pulley.dart';
import '../../../core/widgets/appear.dart';

/// Which cell the keypad is editing.
class _KeypadTarget {
  const _KeypadTarget(this.setId, this.kind);

  final String setId;
  final KeypadFieldKind kind;

  @override
  bool operator ==(Object other) =>
      other is _KeypadTarget && other.setId == setId && other.kind == kind;

  @override
  int get hashCode => Object.hash(setId, kind);
}

/// The screen the whole app is built around: logging a session set by set.
///
/// Every edit is written straight to the database, so a crash or a forced
/// close loses nothing and the session simply resumes on the next start.
class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() =>
      _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen> {
  _KeypadTarget? _target;
  KeypadValue _keypadValue = const KeypadValue.empty();

  @override
  void initState() {
    super.initState();
    // The screen stays on for the whole session. A device without the plugin
    // (or a test environment) must not take the screen down with it.
    unawaited(WakelockPlus.enable().catchError((Object _) {}));
  }

  @override
  void dispose() {
    unawaited(WakelockPlus.disable().catchError((Object _) {}));
    super.dispose();
  }

  FeedbackService _feedback(AppSettingsRow? settings) => FeedbackService(
    setCheckSoundEnabled: settings?.setCheckSoundEnabled ?? true,
  );

  // --- Which exercise is open ------------------------------------------------

  /// The exercise you are at. Its card shows its sets; the others are folded
  /// to a row, so what comes next is in sight (DECISIONS 348).
  String? _openId;

  /// Whether that one still had sets to do when the screen last looked.
  bool _openHadWork = false;

  /// The one just finished. It stays open until you start on the next:
  /// correcting the last set, or giving it an RPE, comes after the tick.
  String? _doneId;

  static bool _hasWork(WorkoutExerciseDetail exercise) => exercise.openSets > 0;

  /// [id] with the rest of its superset: you go back and forth between those.
  static List<WorkoutExerciseDetail> _together(
    WorkoutDetail workout,
    String? id,
  ) {
    for (final exercise in workout.exercises) {
      if (exercise.workoutExercise.id != id) continue;
      final group = exercise.workoutExercise.supersetGroup;
      return group == null ? [exercise] : workout.supersetMembers(group);
    }
    return const [];
  }

  /// Moves on once the open exercise is done, whoever ticked its last set:
  /// this screen, or the panel over another app.
  void _followSession(WorkoutDetail workout) {
    final open = _together(workout, _openId);
    final busy = open.any(_hasWork);
    if (open.isNotEmpty && (busy || !_openHadWork)) {
      _openHadWork = busy;
      return;
    }

    // The next one with something left: after this one first, then from the
    // top, for what you put off.
    final all = workout.exercises;
    final from = open.isEmpty
        ? 0
        : all.indexWhere(
                (e) => e.workoutExercise.id == open.last.workoutExercise.id,
              ) +
              1;
    final next = [
      ...all.skip(from),
      ...all.take(from),
    ].where(_hasWork).firstOrNull;
    if (next != null) {
      _doneId = open.isEmpty ? null : _openId;
      _openId = next.workoutExercise.id;
      _openHadWork = true;
    } else {
      if (open.isEmpty) _openId = all.lastOrNull?.workoutExercise.id;
      _openHadWork = false;
    }
  }

  bool _isOpen(WorkoutDetail workout, String id) =>
      _together(workout, _openId).any((e) => e.workoutExercise.id == id) ||
      _together(workout, _doneId).any((e) => e.workoutExercise.id == id);

  /// The one that stays where it is on the screen while others fold: what
  /// folds above it would pull it away from under your finger.
  String? _stillId;

  void _openCard(WorkoutExerciseDetail exercise) => setState(() {
    _target = null;
    _doneId = null;
    _openId = _stillId = exercise.workoutExercise.id;
    _openHadWork = _hasWork(exercise);
  });

  /// You start on this exercise: the finished one above it folds.
  void _startOn(WorkoutDetail workout, WorkoutExerciseDetail exercise) {
    if (_doneId == null) return;
    final id = exercise.workoutExercise.id;
    final isDone = _together(
      workout,
      _doneId,
    ).any((e) => e.workoutExercise.id == id);
    if (isDone) return;
    setState(() {
      _doneId = null;
      _stillId = id;
    });
  }

  /// The exercises in another order. What you bring forward past the one you
  /// are at is what you do now, so that opens and the other folds. Changes
  /// further down leave it as it is (DECISIONS 376).
  void _reorder(WorkoutDetail workout, List<String> order) {
    unawaited(ref.read(workoutControllerProvider).reorderExercises(order));

    final all = workout.exercises;
    final open = {
      for (final e in _together(workout, _openId)) e.workoutExercise.id,
    };
    if (open.isEmpty) return;
    final was = all.indexWhere((e) => open.contains(e.workoutExercise.id));
    final behind = {
      for (final e in all.skip(was))
        if (_hasWork(e) && !open.contains(e.workoutExercise.id))
          e.workoutExercise.id: e,
    };
    final next = order
        .takeWhile((id) => !open.contains(id))
        .map((id) => behind[id])
        .nonNulls
        .firstOrNull;
    if (next != null) _openCard(next);
  }

  // --- Keypad ---------------------------------------------------------------

  /// The formatters for the machine of the set the pad is on: what you type
  /// is what its stack says.
  Formatters _ofTarget(WorkoutDetail? workout, Formatters formatters) {
    final target = _target;
    if (target == null || workout == null) return formatters;
    final owner = _ownerOf(workout, target.setId);
    return owner == null ? formatters : formatters.onPulley(owner.pulley);
  }

  void _focus(WorkoutSetRow row, KeypadFieldKind kind, Formatters formatters) {
    // The RPE is chosen, not typed. A bare pad asks for a number on a scale
    // nobody has been shown; the sheet asks how many reps were left, which is
    // something you counted while you were doing it.
    if (kind == KeypadFieldKind.rpe) {
      unawaited(_askRpe(row));
      return;
    }

    // The next key can lead into an exercise that is still folded.
    final workout = _lastSeen;
    final owner = workout == null ? null : _ownerOf(workout, row.id);
    final stack = formatters.onPulley(owner?.pulley ?? 1);

    setState(() {
      if (owner != null && !_isOpen(workout!, owner.workoutExercise.id)) {
        _doneId = null;
        // The set you go to is brought into view by itself.
        _stillId = null;
        _openId = owner.workoutExercise.id;
        _openHadWork = _hasWork(owner);
      }
      _target = _KeypadTarget(row.id, kind);
      _keypadValue = switch (kind) {
        KeypadFieldKind.weight => KeypadValue.fromNumber(
          row.weightKg == null ? null : stack.toDisplayWeight(row.weightKg!),
        ),
        KeypadFieldKind.reps => KeypadValue.fromNumber(row.reps, decimals: 0),
        KeypadFieldKind.duration => KeypadValue.fromNumber(
          row.durationSeconds,
          decimals: 0,
        ),
        KeypadFieldKind.distance => KeypadValue.fromNumber(
          row.distanceM == null
              ? null
              : formatters.toDisplayDistance(row.distanceM!),
        ),
        KeypadFieldKind.rpe => KeypadValue.fromNumber(row.rpe, decimals: 1),
      };
    });
  }

  Future<void> _writeKeypadValue(
    KeypadValue value,
    Formatters formatters,
  ) async {
    final target = _target;
    if (target == null) return;
    final controller = ref.read(workoutControllerProvider);
    final stack = _ofTarget(_lastSeen, formatters);

    switch (target.kind) {
      case KeypadFieldKind.weight:
        final number = value.number;
        await controller.updateSetValues(
          target.setId,
          weightKg: Value(
            number == null ? null : stack.fromDisplayWeight(number),
          ),
        );
      case KeypadFieldKind.reps:
        await controller.updateSetValues(
          target.setId,
          reps: Value(value.intValue),
        );
      case KeypadFieldKind.duration:
        await controller.updateSetValues(
          target.setId,
          durationSeconds: Value(value.intValue),
        );
      case KeypadFieldKind.distance:
        final typed = value.number;
        await controller.updateSetValues(
          target.setId,
          distanceM: Value(
            typed == null ? null : formatters.fromDisplayDistance(typed),
          ),
        );
      case KeypadFieldKind.rpe:
        await controller.updateSetValues(
          target.setId,
          rpe: Value(value.number),
        );
    }
  }

  /// Along the columns of this exercise, then on to the next set. This is what
  /// makes logging possible without ever leaving the keypad.
  ///
  /// Which columns those are depends on the exercise: weight and reps for
  /// anything you load, a time for a plank, a distance and a time for a run.
  void _moveToNextField(WorkoutDetail workout, Formatters formatters) {
    final target = _target;
    if (target == null) return;

    final owner = _ownerOf(workout, target.setId);
    if (owner != null) {
      // Only the fields you type into: the next key should not pop a sheet
      // open halfway through a row.
      final columns = setColumnsFor(owner.category, owner.sets.map(setValues))
        ..remove(KeypadFieldKind.rpe);
      final at = columns.indexOf(target.kind);
      if (at >= 0 && at + 1 < columns.length) {
        final row = _findSet(workout, target.setId);
        // An attempt is one lift: its weight is all there is to type.
        if (row != null && !row.isAttempt) {
          _focus(row, columns[at + 1], formatters);
          return;
        }
      }
    }

    final flat = <({WorkoutExerciseDetail owner, WorkoutSetRow set})>[
      for (final exercise in workout.exercises)
        for (final set in exercise.sets)
          // Past an attempt you answered: there is nothing to fill in there.
          if (!set.isAttempt || !set.isSettled || set.id == target.setId)
            (owner: exercise, set: set),
    ];
    final index = flat.indexWhere((e) => e.set.id == target.setId);
    if (index >= 0 && index + 1 < flat.length) {
      final next = flat[index + 1];
      final columns = setColumnsFor(
        next.owner.category,
        next.owner.sets.map(setValues),
      )..remove(KeypadFieldKind.rpe);
      if (columns.isNotEmpty) {
        _focus(next.set, columns.first, formatters);
        return;
      }
    }
    setState(() => _target = null);
  }

  /// Opening the plate calculator from the pad, or null where it would not
  /// mean anything.
  VoidCallback? _platesAction(WorkoutDetail workout, Formatters formatters) {
    final target = _target;
    if (target == null || target.kind != KeypadFieldKind.weight) return null;

    final owner = _ownerOf(workout, target.setId);
    if (owner == null || owner.category != ExerciseCategory.barbell) {
      return null;
    }

    final typed = _keypadValue.number;
    return () => PlateCalculatorSheet.show(
      context,
      targetKg: typed == null ? null : formatters.fromDisplayWeight(typed),
    );
  }

  /// "Set 4 · Bench Press": which set the keypad is filling in.
  ///
  /// The row itself is in view above the pad, but the name of its exercise
  /// often is not: that sits at the top of a card that has scrolled away.
  String? _targetName(WorkoutDetail workout) {
    final target = _target;
    if (target == null) return null;
    final owner = _ownerOf(workout, target.setId);
    if (owner == null) return null;

    final labels = labelsOf(owner.sets);
    final label = labels[owner.sets.indexWhere((s) => s.id == target.setId)];
    final set = label.isAttempt
        ? 'Poging'
        : label.isWarmup
        ? 'Warming-up'
        : label.isDrop
        ? 'Drop'
        : 'Set ${label.text}';
    return '$set, ${owner.exercise.name}';
  }

  WorkoutExerciseDetail? _ownerOf(WorkoutDetail workout, String setId) {
    for (final exercise in workout.exercises) {
      if (exercise.sets.any((s) => s.id == setId)) return exercise;
    }
    return null;
  }

  Future<void> _askRpe(WorkoutSetRow row) async {
    // The pad goes away first, or the sheet opens over it and leaves the old
    // field looking active underneath.
    setState(() => _target = null);

    final picked = await pickRpe(context, current: row.rpe);
    if (picked == null) return;
    await ref
        .read(workoutControllerProvider)
        .updateSetValues(
          row.id,
          rpe: Value(picked == kRpeCleared ? null : picked),
        );
  }

  /// Straight back to an empty set, whichever state it was in.
  Future<void> _resetSet(WorkoutSetRow row, AppSettingsRow? settings) async {
    if (!row.isCompleted && !row.isSkipped) return;
    unawaited(_feedback(settings).setUncompleted());
    await ref.read(workoutControllerProvider).uncompleteSet(row.id);
  }

  WorkoutSetRow? _findSet(WorkoutDetail workout, String setId) {
    for (final exercise in workout.exercises) {
      for (final s in exercise.sets) {
        if (s.id == setId) return s;
      }
    }
    return null;
  }

  // --- Set completion -------------------------------------------------------

  /// One button, three states: empty, done, skipped, and round again.
  ///
  /// The second tap used to clear the tick. It now marks the set as one you
  /// deliberately left out, which is a thing worth keeping - the next session
  /// says "Overgeslagen" in that row instead of showing a dash. Clearing is still
  /// one gesture away: a long press, see [_resetSet].
  Future<void> _toggleSet(WorkoutSetRow row, AppSettingsRow? settings) async {
    final controller = ref.read(workoutControllerProvider);
    final feedback = _feedback(settings);

    if (row.isSkipped) {
      unawaited(feedback.setUncompleted());
      await controller.uncompleteSet(row.id);
      return;
    }

    if (row.isCompleted) {
      unawaited(feedback.setUncompleted());
      await controller.skipSet(row.id);
      return;
    }

    final result = await controller.completeSet(setId: row.id);
    if (result == null) return;

    // Feedback runs alongside: a slow or missing vibrator must never delay the
    // rest timer.
    unawaited(
      result.hasRecord ? feedback.personalRecord() : feedback.setCompleted(),
    );

    await ref
        .read(restTimerProvider.notifier)
        .after(result.rest, withSound: settings?.restSoundEnabled ?? true);

    if (!mounted) return;
    setState(() => _target = null);

    if (result.hasRecord && (settings?.prAlertEnabled ?? true)) {
      final line = await _recordLine(row.id);
      if (!mounted) return;
      showMessage(context, MessageKind.record, 'Nieuw record', detail: line);
    }
  }

  /// Which exercise, and what you lifted: "Bench Press, 90 kg × 5". Read
  /// afresh: ticking a set can fill its empty cells.
  Future<String?> _recordLine(String setId) async {
    final id = ref.read(activeWorkoutProvider).value?.workout.id;
    if (id == null) return null;
    final formatters = ref.read(formattersProvider);
    final workout = await ref
        .read(databaseProvider)
        .workoutsDao
        .getWorkoutDetail(id);
    for (final exercise
        in workout?.exercises ?? const <WorkoutExerciseDetail>[]) {
      for (final set in exercise.sets) {
        if (set.id != setId) continue;
        final what = formatters
            .onPulley(exercise.pulley)
            .setSummary(
              weightKg: set.weightKg,
              reps: set.reps,
              durationSeconds: set.durationSeconds,
              distanceM: set.distanceM,
            );
        return '${exercise.exercise.name}, $what';
      }
    }
    return null;
  }

  /// How an attempt went, said on the spot: the same feedback and rest as
  /// ticking off a set, only without a message - the row itself says it is a
  /// record.
  Future<void> _answerAttempt(
    WorkoutSetRow row,
    AttemptAnswer answer,
    AppSettingsRow? settings,
  ) async {
    setState(() => _target = null);
    final outcome = await ref
        .read(workoutControllerProvider)
        .answerAttempt(row.id, answer);
    if (outcome == null) return;

    final feedback = _feedback(settings);
    unawaited(
      outcome.isRecord ? feedback.personalRecord() : feedback.setCompleted(),
    );
    await ref
        .read(restTimerProvider.notifier)
        .after(outcome.rest, withSound: settings?.restSoundEnabled ?? true);
  }

  /// "Wijzig" beside an answer. No rest and no buzz: the lift was a while ago.
  Future<void> _changeAttempt(WorkoutSetRow row, double pulley) async {
    setState(() => _target = null);
    final choice = await askAttempt(context, ref, row, pulley: pulley);
    final answer = choice?.answer;
    if (answer == null) return;
    await ref.read(workoutControllerProvider).answerAttempt(row.id, answer);
  }

  // --- Finishing ------------------------------------------------------------

  /// Afronden is under way: a second tap does nothing (DECISIONS 245).
  bool _finishing = false;

  Future<void> _finish(WorkoutDetail workout) async {
    if (_finishing) return;
    _finishing = true;
    try {
      await _finishAsked(workout);
    } finally {
      _finishing = false;
    }
  }

  Future<void> _finishAsked(WorkoutDetail workout) async {
    final pending = workout.pendingSets;
    // Nothing ticked: nothing to keep. The one way out of a session you
    // started by accident, now that throwing one away has no button of its
    // own (DECISIONS 359). An attempt at a record that failed did happen.
    if (workout.doneSets == 0) {
      final stop = await ask<bool>(
        context,
        builder: (context) => AskSheet(
          title: 'Stoppen met deze workout?',
          message:
              'Je hebt nog niets afgevinkt, dus er is niets om te bewaren.',
          answers: [
            AskButton(
              'Verder trainen',
              onPressed: () => Navigator.of(context).pop(false),
            ),
            AskButton(
              'Stoppen zonder bewaren',
              weight: AskWeight.plainDanger,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      );
      if (stop ?? false) await _cancel(workout);
      return;
    }

    // Not ticked off, which is not the same as empty: a set can hold numbers
    // you never got to. The buttons say what happens to them, and that the
    // session ends either way.
    final one = pending == 1;
    final discard = await ask<bool>(
      context,
      builder: (context) => AskSheet(
        title: 'Workout afronden?',
        message: pending == 0
            ? 'Je workout komt in je geschiedenis.'
            : '$pending ${one ? 'set is' : 'sets zijn'} nog niet afgevinkt.',
        answers: [
          if (pending == 0)
            AskButton(
              'Workout afronden',
              onPressed: () => Navigator.of(context).pop(false),
            )
          else ...[
            AskButton(
              'Afronden zonder die ${one ? 'set' : 'sets'}',
              onPressed: () => Navigator.of(context).pop(true),
            ),
            AskButton(
              'Bewaren als niet gedaan',
              weight: AskWeight.quiet,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
          AskButton(
            'Verder trainen',
            weight: AskWeight.plain,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
    if (discard == null) return;

    final id = workout.workout.id;
    _leaving = true;
    try {
      await ref
          .read(workoutControllerProvider)
          .finish(id, discardPending: discard);
    } on Object catch (error) {
      // Said, and the session stays on screen: it is still running.
      _leaving = false;
      if (mounted) {
        setState(() {});
        showMessage(
          context,
          MessageKind.failed,
          'Afronden lukte niet',
          detail: '$error',
          retry: () => _finish(workout),
        );
      }
      return;
    }
    if (mounted) context.pushReplacement(Routes.workoutSummary(id));
  }

  Future<void> _cancel(WorkoutDetail workout) async {
    // Leave first, delete after. Waiting for the database put a pause between
    // the dialog closing and the page moving - two animations with a gap of
    // unknown length in the middle, which is what reads as stuttering. The
    // delete does not need this screen, and the controller outlives it - and
    // it happens however the leaving went (DECISIONS 246).
    final controller = ref.read(workoutControllerProvider);
    final id = workout.workout.id;
    _leaving = true;
    try {
      if (mounted) _leave();
    } finally {
      await controller.cancel(id);
    }
  }

  /// Back to the page under the session, or to Start when there is none -
  /// opened from the shortcut or the notification of an older version.
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.dashboard);
    }
  }

  // --- Build ----------------------------------------------------------------

  /// The session as it last looked, and whether we are on our way out.
  ///
  /// Finishing or throwing a session away empties the provider before this
  /// screen has left. Without these the screen swaps to its "no session"
  /// state first and slides that away instead - a flash of the wrong thing,
  /// right at the moment the page starts moving, which is exactly where the
  /// eye is. Pressing the chevron never showed it, because nothing changes in
  /// the database there.
  WorkoutDetail? _lastSeen;
  bool _leaving = false;

  @override
  Widget build(BuildContext context) {
    final workoutAsync = ref.watch(activeWorkoutProvider);
    final formatters = ref.watch(formattersProvider);
    final settings = ref.watch(settingsProvider).value;
    final trackRpe = settings?.trackRpe ?? false;

    return Arriving(
      child: workoutAsync.when(
        loading: () => const Scaffold(body: PageLoading()),
        error: (error, _) => Scaffold(
          body: ErrorState(
            error: error,
            onRetry: () => ref.invalidate(activeWorkoutProvider),
          ),
        ),
        data: (live) {
          if (live != null) _lastSeen = live;
          // On the way out, keep showing what was there until the page is gone.
          final workout = live ?? (_leaving ? _lastSeen : null);
          if (workout != null) _followSession(workout);

          if (workout == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Workout')),
              body: EmptyState(
                icon: Icons.fitness_center,
                title: 'Geen lopende workout',
                message: 'Start een routine of een lege workout om te loggen.',
                actionLabel: 'Naar routines',
                onAction: () => context.go(Routes.train),
              ),
            );
          }

          // Which sets in this session earned a record. One answer for the whole
          // screen; every card used to ask for the same one separately.
          final recordSetIds =
              ref
                  .watch(workoutRecordSetIdsProvider(workout.workout.id))
                  .value ??
              const <String>{};

          // Asked for once, here, instead of twice per exercise per side down in
          // the cards. Seven answers arriving at seven moments meant seven
          // rebuilds of everything, right while the page was still sliding in.
          final previous =
              ref
                  .watch(
                    previousSessionProvider(
                      workout.workout.id,
                      lineUpOf(workout),
                    ),
                  )
                  .value ??
              PreviousSession.empty;

          return PopScope(
            // With the keypad up, going back means "put that away" - it is the
            // thing in front of you. Without this the gesture walked straight
            // out of the running session, which is a long way from what was
            // asked for and easy to do by accident while logging.
            canPop: _target == null,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              setState(() => _target = null);
            },
            child: Scaffold(
              appBar: AppBar(
                toolbarHeight: 72,
                titleSpacing: 0,
                leading: IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down),
                  tooltip: 'Verbergen',
                  onPressed: _leave,
                ),
                title: InkWell(
                  onTap: () async {
                    final name = await promptForText(
                      context,
                      title: 'Naam van de workout',
                      label: 'Naam',
                      initialValue: workout.workout.name,
                    );
                    if (name == null || name.trim().isEmpty) return;
                    await ref
                        .read(workoutControllerProvider)
                        .rename(workout.workout.id, name.trim());
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        workout.workout.name,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(height: 1.2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // Smaller when the buttons beside it leave too little
                      // room: at text 2.0 that was 68 dp (DECISIONS 307).
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (workout.workout.isDeload) ...[
                              DeloadTag(light: workout.workout.isLight),
                              const SizedBox(width: AppSpacing.xs),
                            ],
                            _ElapsedLabel(
                              startedAt: workout.workout.startedAt,
                              // What you skipped is no longer to do.
                              sets: workout.totalSets - workout.skippedSets,
                              done: workout.doneSets,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  // Room before it: the count of the sets stood against it.
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: () => _finish(workout),
                    child: const Text('Afronden'),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                ],
              ),
              body: workout.exercises.isEmpty
                  ? Column(
                      children: [
                        Expanded(
                          child: EmptyState(
                            icon: Icons.add_circle_outline,
                            title: 'Nog geen oefeningen',
                            message: 'Voeg de eerste oefening toe en begin te loggen.',
                            actionLabel: 'Oefening toevoegen',
                            onAction: () => _addExercises(workout),
                          ),
                        ),
                      ],
                    )
                  // The same cards as the routine editor's, put in order the
                  // same way; the "add exercise" button sits under them
                  // without becoming one of them.
                  : AfterTheSlide(
                      child: ReorderableCards(
                        itemCount: workout.exercises.length,
                        keyOf: (index) => ValueKey(
                          workout.exercises[index].workoutExercise.id,
                        ),
                        itemPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        onOrder: (keys) => _reorder(workout, [
                          for (final key in keys)
                            (key as ValueKey<String>).value,
                        ]),
                        // Three lines until tapped open: the sets are what
                        // this screen is for.
                        header: MomentAnswerCard(
                          moment: CoachMoment.before,
                          subject: workout.workout.id,
                          askNow: true,
                          compact: true,
                          title: 'Voor je workout',
                          about: 'mijn workout "${workout.workout.name}"',
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            AppSpacing.xs,
                          ),
                        ),
                        summaryOf: (index) => _summaryOf(
                          context,
                          workout.exercises[index],
                          formatters.onPulley(workout.exercises[index].pulley),
                        ),
                        cardBuilder: (context, index, handle) {
                          final exercise = workout.exercises[index];
                          void starting() => _startOn(workout, exercise);
                          return _ExerciseCard(
                            workout: workout,
                            detail: exercise,
                            handle: handle,
                            open: _isOpen(workout, exercise.workoutExercise.id),
                            aboveStill: workout.exercises
                                .skip(index + 1)
                                .any((e) => e.workoutExercise.id == _stillId),
                            onOpen: () => _openCard(exercise),
                            formatters: formatters.onPulley(exercise.pulley),
                            settings: settings,
                            previous: previous,
                            trackRpe: trackRpe,
                            recordSetIds: recordSetIds,
                            activeTarget: _target,
                            onFocus: (row, kind) {
                              starting();
                              _focus(row, kind, formatters);
                            },
                            onToggle: (row) {
                              starting();
                              _toggleSet(row, settings);
                            },
                            onReset: (row) => _resetSet(row, settings),
                            onAnswer: (row, answer) {
                              starting();
                              _answerAttempt(row, answer, settings);
                            },
                            onChangeAttempt: (row) =>
                                _changeAttempt(row, exercise.pulley),
                            onPulley: () {
                              // The pad holds the number of the old machine.
                              setState(() => _target = null);
                              changeMachine(context, ref, exercise);
                            },
                          );
                        },
                        footer: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.xs,
                            AppSpacing.md,
                            AppSpacing.xl,
                          ),
                          child: AddRow(
                            label: 'Oefening toevoegen',
                            onPressed: () => _addExercises(workout),
                          ),
                        ),
                      ),
                    ),
              // The pad rises and sinks instead of appearing and vanishing.
              // Its height is animated as well as its position: the bar it
              // replaces is much shorter, and without that the body would jump
              // by three hundred pixels the moment the slide starts.
              bottomNavigationBar: AnimatedSize(
                duration: AppMotion.of(context, kKeypadSlide),
                reverseDuration: AppMotion.of(context, AppMotion.exit),
                curve: AppMotion.enterCurve,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: AppMotion.of(context, kKeypadSlide),
                  reverseDuration: AppMotion.of(context, AppMotion.exit),
                  switchInCurve: AppMotion.enterCurve,
                  switchOutCurve: AppMotion.exitCurve,
                  // Only ever the one that is arriving: the two panels are
                  // different heights, and letting them overlap makes the box
                  // jump to whichever is taller for the length of the animation.
                  layoutBuilder: (current, previous) =>
                      current ?? const SizedBox.shrink(),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 1),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                  child: _target != null
                      ? KeypadAway(
                          key: const ValueKey('keypad'),
                          place: () => _target,
                          onDismiss: () => setState(() => _target = null),
                          child: NumericKeypad(
                            value: _keypadValue,
                            kind: _target!.kind,
                            subtitle: _targetName(workout),
                            unitLabel: switch (_target!.kind) {
                              KeypadFieldKind.weight =>
                                formatters.weightUnitLabel,
                              KeypadFieldKind.distance =>
                                formatters.distanceUnitLabel,
                              KeypadFieldKind.duration => 'sec',
                              _ => null,
                            },
                            steps:
                                _target!.kind == KeypadFieldKind.weight &&
                                    formatters.weightUnit == WeightUnit.lb
                                ? const [2.5, 5, 10]
                                : null,
                            // Only where there is a bar to load, and with the
                            // number you are typing rather than a guess from the
                            // heaviest set of the exercise: standing on the weight
                            // field is the moment the app knows exactly which
                            // weight you mean.
                            onPlates: _platesAction(workout, formatters),
                            feedback: _feedback(settings),
                            onChanged: (value) {
                              setState(() => _keypadValue = value);
                              _writeKeypadValue(value, formatters);
                            },
                            onNext: () => _moveToNextField(workout, formatters),
                            onDone: () => setState(() => _target = null),
                          ),
                        )
                      : const RestTimerBar(key: ValueKey('rest')),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addExercises(WorkoutDetail workout) async {
    final picked = await ExerciseLibraryScreen.pick(
      context,
      excludeIds: workout.exercises.map((e) => e.exercise.id).toSet(),
      title: 'Oefeningen',
    );
    if (picked == null || picked.isEmpty) return;
    // With everything else done, what you add is what you do now.
    if (!_openHadWork) _openId = null;
    await ref
        .read(workoutControllerProvider)
        .addExercises(workout.workout.id, picked);
  }
}

/// An exercise on one row: what is planned, or how far you are.
ReorderSummary _summaryOf(
  BuildContext context,
  WorkoutExerciseDetail exercise,
  Formatters formatters, {
  Widget? trailing,
}) {
  final group = exercise.workoutExercise.supersetGroup;
  // A drop is part of its set (DECISIONS 382).
  final sets = exercise.ownSets.where((s) => !s.isSkipped).toList();
  final done = sets.where((s) => s.isDone).length;
  final heaviest = [
    for (final s in sets)
      if (SetType.fromWire(s.setType) != SetType.warmup) s.weightKg ?? 0,
  ].fold<double>(0, (a, b) => a > b ? a : b);
  final finished = done > 0 && done == sets.length;
  final count = Formatters.amount(sets.length, 'set', 'sets');

  return ReorderSummary(
    title: exercise.exercise.name,
    subtitle: sets.isEmpty && exercise.sets.isNotEmpty
        ? 'Overgeslagen'
        : finished
        ? '$count gedaan'
        : done > 0
        ? '$done van $count gedaan'
        : heaviest > 0
        ? '$count, ${formatters.weight(heaviest)}'
        : count,
    subtitleColor: finished ? AppColors.successOf(context) : null,
    trailing: trailing,
    accent: group == null
        ? null
        : AppColors.supersets[group % AppColors.supersets.length],
  );
}

// --- Exercise card ----------------------------------------------------------

/// How long you have been at it, ticking once a second.
///
/// Its own widget with its own timer, because the screen used to rebuild
/// entirely for this: every second, every visible exercise and every set row
/// was built again so that one line of text could change. That is 17 to 27 ms
/// of work per second while you are logging, and a one in three chance of
/// landing in the middle of a page transition.
class _ElapsedLabel extends StatefulWidget {
  const _ElapsedLabel({
    required this.startedAt,
    required this.sets,
    required this.done,
  });

  /// Unix millis.
  final int startedAt;

  final int sets;
  final int done;

  @override
  State<_ElapsedLabel> createState() => _ElapsedLabelState();
}

class _ElapsedLabelState extends State<_ElapsedLabel> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(widget.startedAt))
        .inSeconds;

    return Text(
      [
        Formatters.duration(elapsed),
        if (widget.sets > 0) '${widget.done} van ${widget.sets} sets',
      ].join(', '),
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({
    required this.workout,
    required this.detail,
    required this.handle,
    required this.open,
    required this.aboveStill,
    required this.onOpen,
    required this.formatters,
    required this.settings,
    required this.previous,
    required this.trackRpe,
    required this.recordSetIds,
    required this.activeTarget,
    required this.onFocus,
    required this.onToggle,
    required this.onReset,
    required this.onAnswer,
    required this.onChangeAttempt,
    required this.onPulley,
  });

  final WorkoutDetail workout;
  final WorkoutExerciseDetail detail;

  /// What picks the card up to put it somewhere else.
  final Widget handle;

  /// Its sets in sight, or folded to a row that [onOpen] opens.
  final bool open;

  /// Whether the list gives way when it folds, so what is below stays put.
  final bool aboveStill;
  final VoidCallback onOpen;

  /// Those of the machine it is on today.
  final Formatters formatters;
  final AppSettingsRow? settings;

  /// Handed down rather than watched. A card that watches is a card that
  /// rebuilds on its own schedule, and there are as many of them as you have
  /// exercises.
  final PreviousSession previous;
  final bool trackRpe;
  final Set<String> recordSetIds;

  final _KeypadTarget? activeTarget;
  final void Function(WorkoutSetRow, KeypadFieldKind) onFocus;
  final void Function(WorkoutSetRow) onToggle;
  final void Function(WorkoutSetRow) onReset;
  final void Function(WorkoutSetRow, AttemptAnswer) onAnswer;
  final void Function(WorkoutSetRow) onChangeAttempt;
  final VoidCallback onPulley;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FoldingCard(
    open: open,
    holdsBelow: aboveStill,
    child: _card(context, ref),
  );

  Widget _card(BuildContext context, WidgetRef ref) {
    final group = detail.workoutExercise.supersetGroup;
    final groupColor = group == null
        ? null
        : AppColors.supersets[group % AppColors.supersets.length];

    final menu = _ExerciseMenu(
      detail: detail,
      prAttempts: _prAttemptsAllowed(ref),
      // Assisted is a weight taken off, and warming up to less help
      // than you will use is not a warm-up.
      warmup:
          detail.category.hasWeight &&
          detail.category != ExerciseCategory.assistedBodyweight,
      machine:
          detail.exercise.isOnStack &&
          detail.machine == null &&
          detail.pulley == 1 &&
          !detail.exercise.showsPulley(settings),
      onMenu: (value) => _onMenu(context, ref, value),
    );
    if (!open) {
      return FoldedCard(
        summary: _summaryOf(context, detail, formatters, trailing: menu),
        handle: handle,
        onTap: onOpen,
      );
    }

    // One history per side that is actually on screen. Both hands is one
    // list; one at a time is two, and they do not mix.
    final sides = detail.workoutExercise.isUnilateral
        ? const <SetSide?>[SetSide.left, SetSide.right]
        : const <SetSide?>[null];
    final previousBySide = <SetSide?, List<WorkoutSetRow>?>{
      for (final side in sides)
        side: previous.setsFor(detail.exercise.id, side),
    };
    final previousNote = previous.noteFor(detail.exercise.id);

    // Which value columns make sense here: weight and reps for anything you
    // load, a time for a plank, a distance and a time for a run.
    final columns = setColumnsFor(
      detail.category,
      detail.sets.map(setValues),
      trackRpe: trackRpe,
    );

    // Numbering is derived from the current types and sides, so switching one
    // set to warm-up - or the exercise to one arm at a time - renumbers
    // everything below it on this very build.
    final labels = labelsOf(detail.sets);

    Widget setRow(int i, {required bool showPrevious}) => _InView(
      key: ValueKey(detail.sets[i].id),
      active: activeTarget?.setId == detail.sets[i].id,
      child: SetRow(
        row: detail.sets[i],
        label: labels[i],
        previous: matchingSet(previousBySide[labels[i].side], labels[i]),
        showPrevious: showPrevious,
        isNew: _step?.added.contains(detail.sets[i].id) ?? false,
        columns: columns,
        formatters: formatters,
        isRecord: recordSetIds.contains(detail.sets[i].id),
        activeKind: activeTarget?.setId == detail.sets[i].id
            ? activeTarget!.kind
            : null,
        onFocus: (kind) => onFocus(detail.sets[i], kind),
        onToggle: () => onToggle(detail.sets[i]),
        onReset: () => onReset(detail.sets[i]),
        onCopyPrevious: _copyPreviousAction(
          ref,
          detail.sets[i],
          matchingSet(previousBySide[labels[i].side], labels[i]),
          columns,
        ),
        onDelete: () => deleteSetWithUndo(context, ref, detail.sets[i].id),
        onSetType: (type) => ref
            .read(workoutControllerProvider)
            .setSetType(detail.sets[i].id, type),
        onAddDrop: () =>
            ref.read(workoutControllerProvider).addDrop(detail.sets[i].id),
      ),
    );

    // The rows from [from] up to [to], under their column names. The ladder
    // to an attempt has no last time: its weights follow from the target.
    Widget table(int from, int to, {bool showPrevious = true}) => Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Column(
        children: [
          _ColumnHeaders(
            formatters: formatters,
            columns: columns,
            showPrevious: showPrevious,
          ),
          MovingRows(
            items: detail.sets.sublist(from, to),
            idOf: (set) => set.id,
            builder: (context, i, _) =>
                setRow(from + i, showPrevious: showPrevious),
          ),
        ],
      ),
    );

    final addSet = SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: () => ref
            .read(workoutControllerProvider)
            .addSet(detail.workoutExercise.id),
        child: const Text('Set toevoegen'),
      ),
    );

    final inhoud = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CardHeader(
          detail: detail,
          handle: handle,
          groupColor: groupColor,
          group: group,
          menu: menu,
        ),
        // A stack with a pulley hides in its number, so it stands there even
        // where you did not ask for the line.
        // One of your own machines says it with its name (DECISIONS 373).
        Reveal(
          child: switch (detail.machine) {
            final machine? => MachineLine(
              machine: machine,
              exercise: detail.exercise,
              onTap: onPulley,
            ),
            null
                when detail.pulley != 1 ||
                    detail.exercise.showsPulley(settings) =>
              PulleyLine(
                formatters: formatters,
                exampleKg: _exampleKg,
                onTap: onPulley,
              ),
            null => null,
          },
        ),
        _NoteField(
          detail: detail,
          previousNote: previousNote,
          onChanged: (note) => ref
              .read(workoutControllerProvider)
              .setExerciseNote(detail.workoutExercise.id, note),
        ),
        Reveal(
          child: workout.workout.isDeload
              ? _deloadLine(previousBySide)
              : switch (_step) {
                  final step? when _hasOpen => _HintLine(
                    title: _stepTitle(step),
                    basis: _basisOf(_lastSets(previousBySide), formatters),
                    forward: true,
                    action: 'Niet vandaag',
                    quiet: true,
                    onAction: () => ref
                        .read(workoutControllerProvider)
                        .skipStallStep(detail.workoutExercise.id),
                  ),
                  _ => switch (_hint(previousBySide)) {
                    final hint? => _HintLine(
                      title: _hintTitle(hint, formatters),
                      basis: _basisOf(
                        hint.last,
                        formatters,
                        atKg: hint.lastWeightKg,
                        rpe: hint.lastRpe,
                      ),
                      forward: _isForward(hint.kind),
                      action: 'Invullen',
                      onAction: () => _applyHint(context, ref, hint),
                    ),
                    null => null,
                  },
                },
        ),
        if (detail.hasAttempt)
          ..._withAttempt(context, ref, table: table, addSet: addSet)
        else ...[
          table(0, detail.sets.length),
          addSet,
        ],
      ],
    );

    // A superset is its border and "Superset A" under the name, as in the
    // routine editor. It also had a stripe down the left and a letter before
    // the name: three marks for one fact, and the stripe stuck out past the
    // rounded corner.
    return AppCard(
      padding: EdgeInsets.zero,
      borderColor: groupColor,
      child: inhoud,
    );
  }

  /// The sets of an exercise with an attempt at a record in it, in the order
  /// you do them: the warm-ups, the attempt, and what came after.
  ///
  /// Warm-ups that are all behind you fold to one row. After an attempt you
  /// answered comes what can follow it; after ordinary sets, one more of those.
  List<Widget> _withAttempt(
    BuildContext context,
    WidgetRef ref, {
    required Widget Function(int from, int to, {bool showPrevious}) table,
    required Widget addSet,
  }) {
    final sets = detail.sets;
    bool isWarmup(WorkoutSetRow s) =>
        !s.isAttempt && SetType.fromWire(s.setType) == SetType.warmup;

    final parts = <Widget>[];
    var i = 0;
    while (i < sets.length) {
      final row = sets[i];
      if (row.isAttempt) {
        parts.add(
          _SwipeAway(
            key: ValueKey('attempt-${row.id}'),
            onDelete: () => deleteSetWithUndo(context, ref, row.id),
            child: Swap(
              shown: row.isSettled,
              child: row.isSettled
                  ? AnsweredAttempt(
                      row: row,
                      isRecord: recordSetIds.contains(row.id),
                      formatters: formatters,
                      onChange: () => onChangeAttempt(row),
                    )
                  : _InView(
                      active: activeTarget?.setId == row.id,
                      child: OpenAttempt(
                        row: row,
                        warmupsLeft: sets
                            .take(i)
                            .where((s) => isWarmup(s) && !s.isSettled)
                            .length,
                        formatters: formatters,
                        editing: activeTarget?.setId == row.id,
                        onWeight: () => onFocus(row, KeypadFieldKind.weight),
                        onAnswer: (answer) => onAnswer(row, answer),
                      ),
                    ),
            ),
          ),
        );
        i++;
        continue;
      }

      final from = i;
      final warmup = isWarmup(row);
      while (i < sets.length &&
          !sets[i].isAttempt &&
          isWarmup(sets[i]) == warmup) {
        i++;
      }
      final run = sets.sublist(from, i);
      final rows = table(from, i, showPrevious: !warmup);
      parts.add(
        warmup && i < sets.length && run.every((s) => s.isSettled)
            ? WarmupFold(
                key: ValueKey('fold-${row.id}'),
                sets: run,
                child: rows,
              )
            : rows,
      );
    }

    final last = sets.last;
    if (!last.isAttempt) {
      parts.add(addSet);
    } else if (last.isSettled) {
      parts.add(
        AfterAttempt(
          proposedKg: _proposedAttempt(ref),
          formatters: formatters,
          onAnother: () => _addAttempt(context, ref),
          onSets: () {
            onOpen();
            ref
                .read(workoutControllerProvider)
                .addSet(detail.workoutExercise.id);
          },
        ),
      );
    }

    return [
      for (final (at, part) in parts.indexed) ...[
        // The button belongs to the rows above it.
        if (at > 0 && !identical(part, addSet)) const Divider(height: 1),
        part,
      ],
    ];
  }

  /// One step above the last attempt that went up, or null when the last one
  /// did not.
  double? _proposedAttempt(WidgetRef ref) {
    final last = detail.sets.lastWhere((s) => s.isAttempt);
    final kg = last.weightKg;
    if (!last.isCompleted || kg == null) return null;
    if (detail.category != ExerciseCategory.barbell) return kg + _weightStep;
    return nextTargetAfterSuccess(
      achievedKg: kg,
      platesKg: ref.read(barbellSetupProvider).platesKg,
    );
  }

  /// Another attempt under what is there: at the proposed weight, or at the
  /// one you type after a miss.
  Future<void> _addAttempt(BuildContext context, WidgetRef ref) async {
    var weightKg = _proposedAttempt(ref);
    if (weightKg == null) {
      final last = detail.sets.lastWhere((s) => s.isAttempt).weightKg;
      final typed = await showKeypadSheet(
        context: context,
        kind: KeypadFieldKind.weight,
        initialValue: KeypadValue.fromNumber(
          last == null ? null : formatters.toDisplayWeight(last),
        ),
        unitLabel: formatters.weightUnitLabel,
        title: 'Gewicht van je poging',
      );
      final number = typed?.number;
      if (number == null || number <= 0) return;
      weightKg = formatters.fromDisplayWeight(number);
    }
    onOpen();
    await ref
        .read(prAttemptActionsProvider)
        .addAttempt(detail.workoutExercise.id, weightKg: weightKg);
  }

  /// What tapping the previous column does, or null when there is nothing
  /// there worth taking: no previous set, or one you skipped.
  VoidCallback? _copyPreviousAction(
    WidgetRef ref,
    WorkoutSetRow row,
    WorkoutSetRow? previous,
    List<KeypadFieldKind> columns,
  ) {
    if (previous == null || previous.isSkipped) return null;
    return () => ref
        .read(workoutControllerProvider)
        .copyPreviousInto(row.id, previous, columns);
  }

  /// Whether a PR attempt may start here: always, except in a deload whose
  /// plan says not - or a session made lighter, which your deload settings
  /// answer for.
  bool _prAttemptsAllowed(WidgetRef ref) {
    if (!workout.workout.isDeload) return true;
    if (workout.workout.isLight) {
      return ref.watch(settingsProvider).value?.deloadPrAttempts ?? false;
    }
    final deload = ref.watch(currentDeloadProvider).value;
    if (deload == null || !deload.isOnAt(DateTime.now())) return true;
    return deload.plan.prAttempts;
  }

  /// In a deload, not what to try but what this is: the set made lighter,
  /// and what the last ordinary time was. Nothing to fill in - the sets
  /// already hold it.
  Widget? _deloadLine(Map<SetSide?, List<WorkoutSetRow>?> previousBySide) {
    WorkoutSetRow? open;
    for (final s in detail.sets) {
      if (!s.isSettled &&
          !s.isAttempt &&
          SetType.fromWire(s.setType) != SetType.warmup) {
        open = s;
        break;
      }
    }
    if (open == null) return null;
    final before = [
      for (final s in previousBySide.values.expand((sets) => sets ?? const []))
        if (SetType.fromWire(s.setType).isOwnSet && !s.isSkipped) s,
    ];
    final now = formatters.setSummary(
      weightKg: open.weightKg,
      reps: open.reps,
      durationSeconds: open.durationSeconds,
      distanceM: open.distanceM,
    );
    return DeloadLine(
      light: workout.workout.isLight,
      now: now == '-' ? null : now,
      before: before.isEmpty
          ? null
          : formatters.setSummary(
              weightKg: before.first.weightKg,
              reps: before.first.reps,
              durationSeconds: before.first.durationSeconds,
              distanceM: before.first.distanceM,
            ),
    );
  }

  /// What a proposal for a stalled exercise put ready here (DECISIONS 375).
  PreparedStep? get _step => PreparedStep.of(detail.workoutExercise.stallStep);

  bool get _hasOpen => detail.sets.any(
    (s) => !s.isSettled && SetType.fromWire(s.setType) != SetType.warmup,
  );

  String _stepTitle(PreparedStep step) => switch (step.weightKg) {
    final kg? => 'Vandaag ${formatters.weight(kg)} × ${step.reps}',
    null => 'Vandaag een set meer',
  };

  List<HintSet> _lastSets(Map<SetSide?, List<WorkoutSetRow>?> previousBySide) =>
      [
        for (final sets in previousBySide.values)
          for (final s in sets ?? const <WorkoutSetRow>[])
            if (s.isCompleted && !s.isSkipped && !s.isDrop)
              HintSet(
                weightKg: s.weightKg,
                reps: s.reps,
                durationSeconds: s.durationSeconds,
                rpe: s.rpe,
              ),
      ];

  /// What to try today, or null: switched off, a PR attempt (which has its
  /// own ladder), nothing to go on, or nothing left to fill in.
  ProgressionHint? _hint(Map<SetSide?, List<WorkoutSetRow>?> previousBySide) {
    if (!(settings?.progressionHints ?? true)) return null;
    if (detail.hasAttempt) return null;
    if (!_hasOpen) return null;

    final exerciseId = detail.exercise.id;
    return progressionHint(
      category: detail.category,
      last: _lastSets(previousBySide),
      targetReps: previous.targetReps[exerciseId],
      step: _weightStep,
    );
  }

  /// The heaviest weight on the card, to explain the pulley with.
  double? get _exampleKg {
    final heaviest = [for (final s in detail.sets) s.weightKg ?? 0]
        .fold<double>(0, (a, b) => a > b ? a : b);
    return heaviest > 0 ? heaviest : null;
  }

  /// How much heavier one step is here: what your history shows, or what is
  /// usual for this kind of exercise.
  double get _weightStep =>
      previous.weightSteps[detail.exercise.id] ??
      defaultWeightStep(
        detail.category,
        platesKg: settings == null
            ? const []
            : decodePlates(settings!.availablePlatesKg),
        pounds: settings?.unitWeight == WeightUnit.lb.wire,
        pulley: detail.pulley,
      );

  Future<void> _applyHint(
    BuildContext context,
    WidgetRef ref,
    ProgressionHint hint,
  ) async {
    final filled = await ref
        .read(workoutControllerProvider)
        .applyHint(detail.workoutExercise.id, hint);
    if (!context.mounted) return;
    showMessage(
      context,
      MessageKind.done,
      filled == 1 ? '1 set ingevuld' : '$filled sets ingevuld',
    );
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    final controller = ref.read(workoutControllerProvider);

    switch (value) {
      case 'rest':
        final seconds = await showAppSheet<int>(
          context: context,
          title: 'Rust tussen sets',
          large: true,
          note: const Text('Voor deze oefening.'),
          builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in const [0, 30, 60, 90, 120, 150, 180, 240])
                OptionRow(
                  title: switch (option) {
                    0 => 'Geen rust',
                    < 120 => '$option seconden',
                    150 => '2,5 minuten',
                    _ => '${option ~/ 60} minuten',
                  },
                  selected: detail.workoutExercise.restSeconds == option,
                  onTap: () => Navigator.of(context).pop(option),
                ),
            ],
          ),
        );
        if (seconds != null) {
          await controller.setExerciseRest(detail.workoutExercise.id, seconds);
        }

      case 'skip':
        final open = detail.openSets > 0;
        final changed = await controller.setExerciseSkipped(
          detail.workoutExercise.id,
          skipped: open,
        );
        if (changed == 0 || !context.mounted) return;
        showMessage(
          context,
          MessageKind.info,
          open
              ? '${detail.exercise.name} overgeslagen'
              : '${detail.exercise.name} staat weer open',
        );

      case 'unilateral':
        final unilateral = !detail.workoutExercise.isUnilateral;
        await controller.setUnilateral(
          detail.workoutExercise.id,
          unilateral: unilateral,
        );
        if (!context.mounted) return;
        showMessage(
          context,
          MessageKind.info,
          unilateral
              ? 'Elke set staat nu twee keer: links en rechts'
              : 'Terug naar één set voor beide handen',
        );

      case 'fill':
        final filled = await controller.fillRemainingSets(
          detail.workoutExercise.id,
        );
        if (!context.mounted) return;
        showMessage(
          context,
          filled == 0 ? MessageKind.info : MessageKind.done,
          switch (filled) {
            0 => 'Vink eerst één set af om over te nemen.',
            1 => '1 set ingevuld',
            _ => '$filled sets ingevuld',
          },
        );

      case 'note':
        final note = await promptForText(
          context,
          title: 'Notitie',
          note: 'Je ziet ze de volgende keer terug bij deze oefening.',
          label: 'Notitie',
          initialValue: detail.workoutExercise.notes,
          maxLines: 3,
        );
        if (note != null) {
          await controller.setExerciseNote(detail.workoutExercise.id, note);
        }

      case 'replace':
        final picked = await ExerciseLibraryScreen.pick(
          context,
          single: true,
          title: 'Vervangen door',
          replacingId: detail.exercise.id,
          // Not one that is in the session already: it was there twice
          // (DECISIONS 286).
          excludeIds: workout.exercises.map((e) => e.exercise.id).toSet(),
        );
        if (picked != null && picked.isNotEmpty) {
          await controller.replaceExercise(
            detail.workoutExercise.id,
            picked.first,
          );
        }

      case 'machine':
        if (!context.mounted) return;
        await changeMachine(context, ref, detail, pulleyFirst: false);

      case 'superset':
        await _toggleSuperset(ref);

      case 'pr_start':
        // What you already did stays, in front of the ladder.
        if (!context.mounted) return;
        await PrAttemptScreen.open(
          context,
          exercise: detail.exercise,
          workoutExerciseId: detail.workoutExercise.id,
          pulley: detail.pulley,
        );

      case 'pr_again':
        if (!context.mounted) return;
        await _addAttempt(context, ref);

      case 'pr_clear':
        await ref
            .read(prAttemptActionsProvider)
            .revertToNormalExercise(detail.workoutExercise.id);

      case 'warmup':
        final working = detail.sets
            .where((s) => SetType.fromWire(s.setType) != SetType.warmup)
            .map((s) => s.weightKg ?? 0)
            .fold<double>(0, (a, b) => a > b ? a : b);
        if (!context.mounted) return;
        final sets = await WarmupSheet.show(
          context,
          workWeightKg: working,
          stepKg: detail.category == ExerciseCategory.barbell
              ? null
              : _weightStep,
          pulley: detail.pulley,
        );
        if (sets != null && sets.isNotEmpty) {
          await controller.insertWarmupSets(detail.workoutExercise.id, sets);
        }

      case 'remove':
        if (!context.mounted) return;
        final ok = await confirm(
          context,
          title: 'Oefening verwijderen?',
          message: 'De sets van deze oefening verdwijnen uit deze workout.',
          confirmLabel: 'Verwijderen',
          destructive: true,
        );
        if (ok) await controller.removeExercise(detail.workoutExercise.id);
    }
  }

  /// Pairs the exercise with the one after it, or breaks an existing group.
  Future<void> _toggleSuperset(WidgetRef ref) async {
    final controller = ref.read(workoutControllerProvider);
    final group = detail.workoutExercise.supersetGroup;

    if (group != null) {
      for (final member in workout.supersetMembers(group)) {
        await controller.setSupersetGroup(member.workoutExercise.id, null);
      }
      return;
    }

    final index = workout.exercises.indexWhere(
      (e) => e.workoutExercise.id == detail.workoutExercise.id,
    );
    if (index < 0 || index + 1 >= workout.exercises.length) return;

    final next = workout.exercises[index + 1];
    final used = workout.exercises
        .map((e) => e.workoutExercise.supersetGroup)
        .whereType<int>()
        .toSet();
    var candidate = next.workoutExercise.supersetGroup ?? 0;
    while (next.workoutExercise.supersetGroup == null &&
        used.contains(candidate)) {
      candidate++;
    }

    await controller.setSupersetGroup(detail.workoutExercise.id, candidate);
    await controller.setSupersetGroup(next.workoutExercise.id, candidate);
  }
}

class _CardHeader extends ConsumerWidget {
  const _CardHeader({
    required this.detail,
    required this.handle,
    required this.groupColor,
    required this.group,
    required this.menu,
  });

  final WorkoutExerciseDetail detail;
  final Widget handle;
  final Color? groupColor;
  final int? group;
  final Widget menu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xs, 6, 2, 0),
      child: Row(
        children: [
          // Only the handle starts a drag. The card is full of tappable set
          // rows, and a drag anywhere on it would fight with every one of them.
          handle,
          Expanded(
            child: InkWell(
              // Mid-set you want the picture and the cue, not four tabs of
              // records and charts with a way back to find. The full page is
              // one more tap from inside the sheet for when you do want it.
              onTap: () => showExercisePreview(
                context,
                exercise: detail.exercise,
                manifest: ref.read(exerciseImagesProvider).value,
                paths: ref.read(appPathsProvider).value,
                onOpenFull: () =>
                    context.push(Routes.exerciseDetail(detail.exercise.id)),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouch,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      detail.exercise.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 17,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (group != null)
                      Text(
                        'Superset ${String.fromCharCode(65 + group!)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.readableOn(
                            groupColor!,
                            theme.colorScheme.surface,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          menu,
        ],
      ),
    );
  }
}

/// What you can do with an exercise: what you need during a session first,
/// the rest behind "Meer opties". The plate calculator is not here: the pad
/// offers it on the weight of a bar, with the number you are typing.
class _ExerciseMenu extends StatelessWidget {
  const _ExerciseMenu({
    required this.detail,
    required this.prAttempts,
    required this.warmup,
    required this.machine,
    required this.onMenu,
  });

  final WorkoutExerciseDetail detail;

  /// False in a deload that leaves records alone.
  final bool prAttempts;

  /// Whether there is a working weight to warm up to.
  final bool warmup;

  /// Whether to offer the machine here: it has no line under the name.
  final bool machine;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) {
    return MoreMenuButton(
      onSelected: onMenu,
      items: [
        // Right under an answered attempt the card itself offers it; after
        // sets for reps this is the way to one more.
        if (detail.hasAttempt && detail.openAttempt == null && prAttempts)
          menuItem(
            value: 'pr_again',
            icon: Icons.emoji_events_outlined,
            label: 'Nog een poging',
          ),
        menuItem(
          value: 'replace',
          icon: Icons.swap_horiz,
          label: 'Oefening vervangen',
        ),
        menuItem(
          value: 'note',
          icon: Icons.sticky_note_2_outlined,
          label: 'Notitie',
        ),
        menuItem(
          value: 'rest',
          icon: Icons.timer_outlined,
          label: 'Rusttimer instellen',
        ),
        menuItem(
          value: 'skip',
          icon: Icons.skip_next_outlined,
          label: detail.openSets > 0
              ? 'Oefening overslaan'
              : 'Oefening toch doen',
        ),
      ],
      more: [
        if (warmup)
          menuItem(
            value: 'warmup',
            icon: Icons.stairs_outlined,
            label: 'Warming-up berekenen',
          ),
        if (machine)
          menuItem(
            value: 'machine',
            icon: Icons.fitness_center,
            label: 'Toestel kiezen',
          ),
        menuItem(
          value: 'fill',
          icon: Icons.content_copy_outlined,
          label: 'Sets overnemen',
        ),
        menuItem(
          value: 'superset',
          icon: Icons.link,
          label: detail.workoutExercise.supersetGroup == null
              ? 'Superset maken'
              : 'Superset opheffen',
        ),
        // A record is lifted with both hands.
        if (!detail.hasAttempt)
          menuItem(
            value: 'unilateral',
            icon: Icons.back_hand_outlined,
            label: detail.workoutExercise.isUnilateral
                ? 'Terug naar twee handen'
                : 'Eén arm per keer',
          ),
        if (detail.openAttempt != null)
          menuItem(
            value: 'pr_clear',
            icon: Icons.undo,
            label: 'Terug naar gewone oefening',
          )
        else if (!detail.hasAttempt && prAttempts)
          menuItem(
            value: 'pr_start',
            icon: Icons.emoji_events_outlined,
            label: 'Omzetten naar PR-poging',
          ),
      ],
      last: [
        menuItem(
          value: 'remove',
          icon: Icons.delete_outline,
          label: 'Verwijderen',
          destructive: true,
        ),
      ],
    );
  }
}

/// The note on an exercise, there only when there is one: this session's, or
/// last time's as a hint.
///
/// An empty "Notitie toevoegen" on every card took a line from each of them
/// for something most exercises never get. A new note starts from the menu.
class _NoteField extends StatefulWidget {
  const _NoteField({
    required this.detail,
    required this.previousNote,
    required this.onChanged,
  });

  final WorkoutExerciseDetail detail;
  final String? previousNote;
  final ValueChanged<String> onChanged;

  @override
  State<_NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<_NoteField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.detail.workoutExercise.notes ?? '',
  );

  /// Emptying the note while typing must not pull the field away from under
  /// your thumb. It goes once you leave it.
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(_NoteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A note written from the menu arrives here. One being typed is already
    // in the field, and overwriting it would move the cursor.
    final stored = widget.detail.workoutExercise.notes ?? '';
    if (!_focus.hasFocus && stored != _controller.text) {
      _controller.text = stored;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown =
        _controller.text.isNotEmpty ||
        widget.previousNote != null ||
        _focus.hasFocus;
    if (!shown) return const Reveal(child: null);

    final theme = Theme.of(context);
    return Reveal(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _kTextLeft,
          0,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: TextField(
          controller: _controller,
          focusNode: _focus,
          maxLines: 2,
          minLines: 1,
          style: theme.textTheme.bodySmall,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            isDense: true,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            // Last time's note is offered as a hint, not as a value.
            hintText: widget.previousNote ?? 'Notitie toevoegen',
            hintStyle: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          onChanged: widget.onChanged,
        ),
      ),
    );
  }
}

/// What one value cell shows, or null when the set has no value for it yet.
String? _cellValue(
  KeypadFieldKind kind,
  WorkoutSetRow row,
  Formatters formatters,
) => switch (kind) {
  KeypadFieldKind.weight =>
    row.weightKg == null ? null : formatters.weightValue(row.weightKg),
  KeypadFieldKind.reps => row.reps?.toString(),
  KeypadFieldKind.duration =>
    row.durationSeconds == null
        ? null
        : Formatters.duration(row.durationSeconds!),
  KeypadFieldKind.distance =>
    row.distanceM == null ? null : formatters.distanceValue(row.distanceM),
  KeypadFieldKind.rpe => row.rpe == null ? null : formatters.rpeValue(row.rpe),
};

/// Where the name in a card starts, and what stands under it.
const double _kTextLeft = 44;

/// How wide the column with the set's number is, and the one of the tick.
const double _kSetColumn = 40;

/// How much room the previous column gets next to [columns].
///
/// Three value columns and a wide history do not both fit on a phone, and the
/// numbers you are typing matter more than the ones from last time.
int previousFlex(List<KeypadFieldKind> columns) =>
    columns.where(isWideColumn).length > 2 ? 7 : 11;

/// Repetitions are two digits; a weight, a time or a distance are more.
int columnFlex(KeypadFieldKind kind) => kind == KeypadFieldKind.reps ? 6 : 7;

/// Whether a column needs a share of the row or a fixed sliver of it.
///
/// An RPE is one or two characters and never more; a weight can be four. Giving
/// them the same width took room away from the previous column until it could
/// no longer show what you did last time, which is the one thing that column
/// is for.
bool isWideColumn(KeypadFieldKind kind) => kind != KeypadFieldKind.rpe;

/// Wide enough for "10", and for a thumb.
const double kRpeColumnWidth = 46;

bool _isForward(HintKind kind) => switch (kind) {
  HintKind.heavier || HintKind.moreReps || HintKind.longer => true,
  HintKind.sameWeight || HintKind.repeat || HintKind.evenReps => false,
};

/// Short, and naming the weight where there is one: it shares its line with
/// "Invullen", and on a 360 dp phone with large text that leaves room for
/// about twenty characters.
String _hintTitle(ProgressionHint hint, Formatters formatters) =>
    switch (hint.kind) {
      HintKind.heavier =>
        'Probeer ${formatters.weight(hint.weightKg)} × ${hint.reps}',
      HintKind.sameWeight =>
        '${formatters.weight(hint.weightKg)}, mik op ${hint.reps}',
      HintKind.repeat =>
        'Nog eens ${formatters.weight(hint.weightKg)} × ${hint.reps}',
      HintKind.moreReps => 'Mik op ${hint.reps} reps',
      HintKind.evenReps => 'Mik op ${hint.reps} per set',
      HintKind.longer => 'Probeer ${Formatters.duration(hint.seconds!)}',
    };

/// `Vorige keer 3 × 8 met 80 kg, RPE 8`, or `12, 11, 10` where they
/// differed; null without a last time.
///
/// Of the sets [atKg] when given, otherwise of the heaviest.
String? _basisOf(
  List<HintSet> last,
  Formatters formatters, {
  double? atKg,
  double? rpe,
}) {
  final heaviest = [for (final s in last) s.weightKg ?? 0]
      .fold<double>(0, (a, b) => a > b ? a : b);
  final kg = atKg ?? (heaviest > 0 ? heaviest : null);
  final reps = [
    for (final s in last)
      if (s.reps != null && (kg == null || s.weightKg == kg)) s.reps!,
  ];
  if (reps.isEmpty) {
    final longest = last
        .map((s) => s.durationSeconds ?? 0)
        .fold<int>(0, (a, b) => a > b ? a : b);
    return longest == 0 ? null : 'Vorige keer ${Formatters.duration(longest)}';
  }
  final sets = reps.toSet().length == 1
      ? '${reps.length} × ${reps.first}'
      : reps.join(', ');
  final weight = kg == null ? '' : ' met ${formatters.weight(kg)}';
  final felt = rpe == null ? '' : ', RPE ${formatters.rpeValue(rpe)}';
  return 'Vorige keer $sets$weight$felt';
}

/// What to do today on this exercise, and what that is based on: a hint to
/// take over, or what was put ready.
///
/// Two short lines under the name: there to glance at between sets, not to
/// read. Ticking the sets off stays yours.
class _HintLine extends StatelessWidget {
  const _HintLine({
    required this.title,
    required this.basis,
    required this.forward,
    required this.action,
    required this.onAction,
    this.quiet = false,
  });

  final String title;
  final String? basis;
  final bool forward;
  final String action;
  final VoidCallback onAction;

  /// The button is a way out rather than what to do.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = forward
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        _kTextLeft,
        0,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      // "Invullen" beside the title, and what the hint is based on under
      // both, the whole width: beside the basis it broke that over two
      // lines with "RPE 10" alone on the second.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(color: colour),
                ),
              ),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: quiet
                      ? theme.colorScheme.onSurfaceVariant
                      : null,
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(action),
              ),
            ],
          ),
          if (basis case final basis?)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Text(
                basis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ColumnHeaders extends StatelessWidget {
  const _ColumnHeaders({
    required this.formatters,
    required this.columns,
    required this.showPrevious,
  });

  final Formatters formatters;
  final List<KeypadFieldKind> columns;

  /// Without it the column keeps its room, so the numbers stay in line.
  final bool showPrevious;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          SizedBox(
            width: _kSetColumn,
            child: ColumnLabel('Set', style: style),
          ),
          Expanded(
            flex: previousFlex(columns),
            child: ColumnLabel(
              showPrevious ? 'Vorige' : '',
              style: style,
              alignment: AlignmentDirectional.centerStart,
            ),
          ),
          for (final kind in columns)
            if (isWideColumn(kind))
              Expanded(
                flex: columnFlex(kind),
                child: ColumnLabel(columnLabel(kind, formatters), style: style),
              )
            else
              SizedBox(
                width: kRpeColumnWidth,
                child: ColumnLabel(columnLabel(kind, formatters), style: style),
              ),
          const SizedBox(width: AppSpacing.setCheckbox),
        ],
      ),
    );
  }
}

/// How long the keypad takes to rise or sink. Short enough not to be in the
/// way between two sets, long enough to read as a movement.
const Duration kKeypadSlide = AppMotion.enter;

/// Keeps the set you are typing in where you can see it.
///
/// The pad comes up over the bottom half of the screen. A set tapped down
/// there, or reached with the next key, ended up behind it: you typed into a
/// row you could not see. So when a row becomes the one being typed in, the
/// list moves just far enough to show it - straight away, for a row that is
/// already out of sight, and again once the pad has finished rising, for one
/// it has just covered.
class _InView extends StatefulWidget {
  const _InView({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_InView> createState() => _InViewState();
}

class _InViewState extends State<_InView> {
  Timer? _onceRisen;

  @override
  void initState() {
    super.initState();
    if (widget.active) _reveal();
  }

  @override
  void didUpdateWidget(_InView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _reveal();
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    _onceRisen?.cancel();
    _onceRisen = Timer(kKeypadSlide, _show);
  }

  void _show() {
    if (!mounted || !widget.active) return;
    // Below the pad, it comes up to sit on it; above the top, it comes down
    // to the top. Already in view, neither moves anything.
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(
        context,
        duration: AppMotion.of(context, AppMotion.move),
        curve: AppMotion.moveCurve,
        alignmentPolicy: policy,
      );
    }
  }

  @override
  void dispose() {
    _onceRisen?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Swiping a set away, with the red ground that says so.
class _SwipeAway extends StatelessWidget {
  const _SwipeAway({super.key, required this.onDelete, required this.child});

  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) => Dismissible(
    key: key!,
    direction: DismissDirection.endToStart,
    background: Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Icon(Icons.delete_outline, color: AppColors.dangerOf(context)),
    ),
    onDismissed: (_) => onDelete(),
    child: child,
  );
}

/// One row of the set table. Exported so the widget test can drive it.
class SetRow extends StatelessWidget {
  const SetRow({
    super.key,
    required this.row,
    required this.label,
    required this.previous,
    required this.columns,
    required this.formatters,
    required this.isRecord,
    required this.activeKind,
    required this.onFocus,
    required this.onToggle,
    required this.onReset,
    required this.onCopyPrevious,
    required this.onDelete,
    required this.onSetType,
    this.onAddDrop,
    this.showPrevious = true,
    this.isNew = false,
  });

  final WorkoutSetRow row;
  final SetLabel label;
  final WorkoutSetRow? previous;

  /// Whether the column with last time says anything, a dash included.
  final bool showPrevious;

  /// A set that was put in for you: there is no last time to show.
  final bool isNew;

  /// The value columns this exercise shows, in order.
  final List<KeypadFieldKind> columns;

  final Formatters formatters;
  final bool isRecord;
  final KeypadFieldKind? activeKind;
  final ValueChanged<KeypadFieldKind> onFocus;
  final VoidCallback onToggle;

  /// Long press on the check box: back to an empty set in one gesture.
  final VoidCallback onReset;

  /// Tapping the previous column: takes last session's numbers into this row.
  /// Null when there is nothing there to take.
  final VoidCallback? onCopyPrevious;

  final VoidCallback onDelete;
  final ValueChanged<SetType> onSetType;

  /// Hangs a drop from this set.
  final VoidCallback? onAddDrop;

  Future<void> _chooseType(BuildContext context, SetType current) async {
    final type = await pickSetType(
      context,
      current: current,
      name: setName(label),
      onAddDrop: onAddDrop,
      onDelete: onDelete,
    );
    if (type != null && type != current) onSetType(type);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final setType = SetType.fromWire(row.setType);
    if (label.isDrop) return _drop(context);

    return _SwipeAway(
      key: ValueKey('dismiss-${row.id}'),
      onDelete: onDelete,
      // No colour behind a finished row: its tick says it, and its numbers
      // lose the field around them. What is left to do stands out.
      child: Row(
        children: [
          SizedBox(
            width: _kSetColumn,
            child: Semantics(
              label: 'Set ${label.text}, type ${setType.label}',
              button: true,
              child: InkWell(
                // Tapping is the primary route to the set type; long press
                // still works for anyone who learned that first.
                onTap: () => _chooseType(context, setType),
                onLongPress: () => _chooseType(context, setType),
                child: SizedBox(
                  height: AppSpacing.setCheckbox,
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          label.text,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color:
                                setType == SetType.normal &&
                                    (row.isCompleted || row.isSkipped)
                                ? theme.colorScheme.onSurfaceVariant
                                : setTypeColor(context, setType),
                          ),
                        ),
                        if (isRecord) ...[
                          const SizedBox(width: 2),
                          Icon(
                            Icons.emoji_events,
                            size: 11,
                            color: AppColors.recordOf(context),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: previousFlex(columns),
            // Plain text, but tapping it puts those numbers in the row -
            // otherwise last session sits there being unreachable while you
            // type it over by hand. No button styling: it has to stay
            // readable at a glance, which is what it is mostly for.
            child: InkWell(
              onTap: showPrevious ? onCopyPrevious : null,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: SizedBox(
                height: AppSpacing.minTouch,
                // Smaller rather than cut off: half of what you did last
                // time says nothing.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    !showPrevious
                        ? ''
                        : previous == null && isNew
                        ? 'nieuw'
                        : _previousText(previous, formatters),
                    maxLines: 1,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
          for (final kind in columns)
            if (isWideColumn(kind))
              Expanded(
                flex: columnFlex(kind),
                child: _Cell(
                  text: _cellValue(kind, row, formatters),
                  // Nothing to suggest from a set that was skipped: there
                  // are no numbers in it to copy.
                  placeholder: previous == null || previous!.isSkipped
                      ? '-'
                      : _cellValue(kind, previous!, formatters) ?? '-',
                  active: activeKind == kind,
                  settled: row.isCompleted || row.isSkipped,
                  onTap: () => onFocus(kind),
                ),
              )
            else
              SizedBox(
                width: kRpeColumnWidth,
                child: _Cell(
                  text: _cellValue(kind, row, formatters),
                  // No suggestion from last time here: how hard a set felt
                  // is about this set, not about the one before it.
                  placeholder: '-',
                  active: activeKind == kind,
                  settled: row.isCompleted || row.isSkipped,
                  // To failure is a ten: nothing to fill in there.
                  fixed: setType == SetType.failure
                      ? formatters.rpeValue(kFailureRpe)
                      : null,
                  onTap: () => onFocus(kind),
                ),
              ),
          _CheckBox(
            completed: row.isCompleted,
            skipped: row.isSkipped,
            onTap: onToggle,
            onLongPress: onReset,
          ),
        ],
      ),
    );
  }
}

extension on SetRow {
  /// A branch of the set above it: no number, no RPE and no box of its own.
  /// The line takes the place of the number, and "Drop" with last time under
  /// it that of the previous column.
  Widget _drop(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    void choose() => unawaited(_chooseType(context, SetType.drop));

    return _SwipeAway(
      key: ValueKey('dismiss-${row.id}'),
      onDelete: onDelete,
      child: SizedBox(
        height: AppSpacing.setCheckbox,
        child: Row(
          children: [
            SizedBox(
              width: _kSetColumn,
              child: Semantics(
                label: 'Drop van de set erboven',
                button: true,
                child: InkWell(
                  onTap: choose,
                  onLongPress: choose,
                  child: DropLine(
                    first: label.dropIndex == 0,
                    rowHeight: AppSpacing.setCheckbox,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: previousFlex(columns),
              child: InkWell(
                onTap: onCopyPrevious ?? choose,
                onLongPress: choose,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: SizedBox(
                  height: AppSpacing.setCheckbox,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Drop',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.accentOf(context),
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                          if (previous != null && showPrevious)
                            Text(
                              _previousText(previous, this.formatters),
                              style: small?.copyWith(height: 1.2),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            for (final kind in columns)
              if (isWideColumn(kind))
                Expanded(
                  flex: columnFlex(kind),
                  child: _Cell(
                    text: _cellValue(kind, row, this.formatters),
                    placeholder: previous == null || previous!.isSkipped
                        ? '-'
                        : _cellValue(kind, previous!, this.formatters) ?? '-',
                    active: activeKind == kind,
                    settled: row.isCompleted || row.isSkipped,
                    onTap: () => onFocus(kind),
                  ),
                )
              else
                const SizedBox(width: kRpeColumnWidth),
            const SizedBox(width: AppSpacing.setCheckbox),
          ],
        ),
      ),
    );
  }
}

/// What you did last time, without the unit: the column beside it says it.
String _previousText(WorkoutSetRow? previous, Formatters formatters) {
  if (previous == null) return '-';
  // Last time you left this one out on purpose. A dash would read as "no
  // data"; this says which of the two it is.
  if (previous.isSkipped) return 'Overgeslagen';
  if (previous.weightKg != null && previous.reps != null) {
    return '${formatters.weightValue(previous.weightKg)} × ${previous.reps}';
  }
  return formatters.setSummary(
    weightKg: previous.weightKg,
    reps: previous.reps,
    durationSeconds: previous.durationSeconds,
    distanceM: previous.distanceM,
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.text,
    required this.placeholder,
    required this.active,
    required this.settled,
    required this.onTap,
    this.fixed,
  });

  /// What always stands here: a number in grey, and no field.
  final String? fixed;

  /// The stored value, or null when the set has not been filled in yet.
  final String? text;

  /// Last session's value, shown grey until the set is actually filled in.
  final String placeholder;

  final bool active;

  /// Done or skipped: a number, no longer a field asking for one. A tap
  /// still changes it.
  final bool settled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      child: _FadingField(
        color: active
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: settled || fixed != null ? 0 : 1,
              ),
        radius: _radius,
        child: InkWell(
          onTap: fixed == null ? onTap : null,
          borderRadius: BorderRadius.circular(_radius),
          child: SizedBox(
            height: AppSpacing.minTouch,
            child: Center(
              // Smaller rather than in two: with RPE on and large letters a
              // cell is about 43 dp, and "102,5" broke in two with its bottom
              // half cut off (DECISIONS 289).
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  fixed ?? text ?? placeholder,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 18,
                    color: text == null || fixed != null
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.onSurface,
                    fontWeight: text == null || fixed != null
                        ? FontWeight.w400
                        : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const double _radius = 10;
}

/// The ground of a cell: it fades along when the set is ticked off.
class _FadingField extends StatelessWidget {
  const _FadingField({
    required this.color,
    required this.radius,
    required this.child,
  });

  final Color color;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: color),
    duration: AppMotion.of(context, AppMotion.fast),
    curve: AppMotion.enterCurve,
    child: child,
    builder: (context, color, child) => Material(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      child: child,
    ),
  );
}

/// The set button, which cycles through the three states it can show.
///
/// Green tick: done. Red cross: skipped on purpose. Grey: not yet.
class _CheckBox extends StatelessWidget {
  const _CheckBox({
    required this.completed,
    required this.skipped,
    required this.onTap,
    required this.onLongPress,
  });

  final bool completed;
  final bool skipped;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: completed
          ? 'Set voltooid'
          : skipped
          ? 'Set overgeslagen'
          : 'Set afvinken',
      button: true,
      child: SizedBox(
        width: AppSpacing.setCheckbox,
        height: AppSpacing.setCheckbox,
        child: InkResponse(
          onTap: onTap,
          onLongPress: onLongPress,
          radius: 28,
          child: Center(
            child: TickBox(done: completed, skipped: skipped),
          ),
        ),
      ),
    );
  }
}

/// Deletes the set, and offers it back for a few seconds: a swipe next to
/// the cells you tap all the time took it at once (DECISIONS 280).
Future<void> deleteSetWithUndo(
  BuildContext context,
  WidgetRef ref,
  String setId,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final controller = ref.read(workoutControllerProvider);
  final removed = await controller.deleteSet(setId);
  if (removed.isEmpty) return;
  showUndo(
    messenger,
    removed.first.isDrop ? 'Drop verwijderd' : 'Set verwijderd',
    onUndo: () => unawaited(controller.restoreSets(removed)),
  );
}
