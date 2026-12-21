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
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/reorderable_cards.dart';
import '../../../routing/routes.dart';
import '../../deload/presentation/deload_providers.dart';
import '../../deload/presentation/deload_widgets.dart';
import '../../exercises/presentation/exercise_library_screen.dart';
import '../../exercises/presentation/exercise_preview_sheet.dart';
import '../domain/set_columns.dart';
import 'plate_calculator_sheet.dart';
import 'pr_attempt_card.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import 'pr_attempt_providers.dart';
import 'pr_attempt_screen.dart';
import 'rest_timer_bar.dart';
import 'warmup_sheet.dart';
import 'workout_providers.dart';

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

  // --- Keypad ---------------------------------------------------------------

  void _focus(WorkoutSetRow row, KeypadFieldKind kind, Formatters formatters) {
    // The RPE is chosen, not typed. A bare pad asks for a number on a scale
    // nobody has been shown; the sheet asks how many reps were left, which is
    // something you counted while you were doing it.
    if (kind == KeypadFieldKind.rpe) {
      unawaited(_askRpe(row));
      return;
    }

    setState(() {
      _target = _KeypadTarget(row.id, kind);
      _keypadValue = switch (kind) {
        KeypadFieldKind.weight => KeypadValue.fromNumber(
          row.weightKg == null
              ? null
              : formatters.toDisplayWeight(row.weightKg!),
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

    switch (target.kind) {
      case KeypadFieldKind.weight:
        final number = value.number;
        await controller.updateSetValues(
          target.setId,
          weightKg: Value(
            number == null ? null : formatters.fromDisplayWeight(number),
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
        if (row != null) {
          _focus(row, columns[at + 1], formatters);
          return;
        }
      }
    }

    final flat = <({WorkoutExerciseDetail owner, WorkoutSetRow set})>[
      for (final exercise in workout.exercises)
        for (final set in exercise.sets) (owner: exercise, set: set),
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

    final labels = labelSetsWithSides([
      for (final s in owner.sets)
        (SetType.fromWire(s.setType), SetSide.fromWire(s.side)),
    ]);
    final label = labels[owner.sets.indexWhere((s) => s.id == target.setId)];
    final set = label.isWarmup ? 'Warming-up' : 'Set ${label.text}';
    return '$set · ${owner.exercise.name}';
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

    if (result.restSeconds > 0) {
      await ref
          .read(restTimerProvider.notifier)
          .start(
            seconds: result.restSeconds,
            exerciseName: result.exerciseName,
            withSound: settings?.restSoundEnabled ?? true,
          );
    }

    if (!mounted) return;
    setState(() => _target = null);

    if (result.isPrAttemptSet) {
      await _closePrAttempt(row, PrAttemptResult.success, settings);
      return;
    }

    if (result.hasRecord && (settings?.prAlertEnabled ?? true)) {
      showSnack(
        context,
        'Nieuw record: '
        '${result.records.map((r) => r.type.label).join(', ')}',
      );
    }
  }

  /// Ticking the attempt set means it went up, so that is recorded as a
  /// success; the card menu is where a miss is reported.
  Future<void> _closePrAttempt(
    WorkoutSetRow row,
    PrAttemptResult result,
    AppSettingsRow? settings,
  ) async {
    final workout = await ref.read(activeWorkoutProvider.future);
    if (workout == null || !mounted) return;

    WorkoutExerciseDetail? owner;
    for (final exercise in workout.exercises) {
      if (exercise.sets.any((s) => s.id == row.id)) owner = exercise;
    }
    if (owner == null) return;

    await showPrOutcomeSheet(
      context,
      ref,
      detail: owner,
      result: result,
      achievedKg: row.weightKg ?? owner.workoutExercise.prTargetWeightKg ?? 0,
      extraAttemptsLeft: settings?.prDefaultExtraAttempts ?? 0,
    );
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
    var discard = false;

    if (pending > 0) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Workout afronden?'),
          // Not ticked off, which is not the same as empty: a set can hold
          // numbers you never got to. The buttons say what happens to them,
          // and that the session ends either way.
          content: Text(
            '$pending ${pending == 1 ? 'set is' : 'sets zijn'} niet '
            'afgevinkt. Laat je ${pending == 1 ? 'hem' : 'ze'} weg, of bewaar '
            'je ${pending == 1 ? 'hem' : 'ze'} als niet gedaan?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop('cancel'),
              child: const Text('Terug'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('keep'),
              child: const Text('Bewaren en afronden'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop('discard'),
              child: const Text('Weglaten en afronden'),
            ),
          ],
        ),
      );
      if (choice == null || choice == 'cancel') return;
      discard = choice == 'discard';
    } else {
      final ok = await confirm(
        context,
        title: 'Workout afronden?',
        message: 'Je sessie wordt bewaard in je geschiedenis.',
        confirmLabel: 'Afronden',
      );
      if (!ok) return;
    }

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
        showSnack(context, 'Afronden lukte niet: $error', isError: true);
      }
      return;
    }
    if (mounted) context.pushReplacement(Routes.workoutSummary(id));
  }

  Future<void> _cancel(WorkoutDetail workout) async {
    final ok = await confirm(
      context,
      title: 'Workout weggooien?',
      message:
          'Alles wat je in deze sessie hebt gelogd verdwijnt. Dit kan niet '
          'ongedaan gemaakt worden.',
      confirmLabel: 'Weggooien',
      destructive: true,
    );
    if (!ok) return;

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

    return workoutAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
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
            ref.watch(workoutRecordSetIdsProvider(workout.workout.id)).value ??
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
                      style: Theme.of(context).textTheme.titleMedium,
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
                          _ElapsedLabel(startedAt: workout.workout.startedAt),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => _finish(workout),
                  child: const Text('Klaar'),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'cancel') _cancel(workout);
                  },
                  itemBuilder: (context) => [
                    menuItem(
                      value: 'cancel',
                      icon: Icons.delete_outline,
                      label: 'Workout weggooien',
                      destructive: true,
                    ),
                  ],
                ),
              ],
            ),
            body: workout.exercises.isEmpty
                ? EmptyState(
                    icon: Icons.add_circle_outline,
                    title: 'Nog geen oefeningen',
                    message: 'Voeg de eerste oefening toe en begin te loggen.',
                    actionLabel: 'Oefening toevoegen',
                    onAction: () => _addExercises(workout),
                  )
                // The same cards as the routine editor's, put in order the
                // same way; the "add exercise" button sits under them
                // without becoming one of them.
                : _AfterTheSlide(
                    child: ReorderableCards(
                      itemCount: workout.exercises.length,
                      keyOf: (index) =>
                          ValueKey(workout.exercises[index].workoutExercise.id),
                      itemPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        AppSpacing.sm,
                      ),
                      onOrder: (keys) =>
                          ref.read(workoutControllerProvider).reorderExercises([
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
                          0,
                        ),
                      ),
                      summaryOf: (index) {
                        final exercise = workout.exercises[index];
                        final group = exercise.workoutExercise.supersetGroup;
                        return ReorderSummary(
                          leading: ExerciseAvatar(
                            exercise: exercise.exercise,
                            size: 32,
                          ),
                          title: exercise.exercise.name,
                          subtitle: Formatters.amount(
                            exercise.sets.length,
                            'set',
                            'sets',
                          ),
                          accent: group == null
                              ? null
                              : AppColors.supersets[group %
                                    AppColors.supersets.length],
                        );
                      },
                      cardBuilder: (context, index, handle) => _ExerciseCard(
                        workout: workout,
                        detail: workout.exercises[index],
                        handle: handle,
                        formatters: formatters,
                        settings: settings,
                        previous: previous,
                        trackRpe: trackRpe,
                        recordSetIds: recordSetIds,
                        activeTarget: _target,
                        onFocus: (row, kind) => _focus(row, kind, formatters),
                        onToggle: (row) => _toggleSet(row, settings),
                        onReset: (row) => _resetSet(row, settings),
                      ),
                      footer: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.lg,
                          32,
                        ),
                        child: OutlinedButton.icon(
                          onPressed: () => _addExercises(workout),
                          icon: const Icon(Icons.add),
                          label: const Text('Oefening toevoegen'),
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
                    ? NumericKeypad(
                        key: const ValueKey('keypad'),
                        value: _keypadValue,
                        kind: _target!.kind,
                        subtitle: _targetName(workout),
                        unitLabel: switch (_target!.kind) {
                          KeypadFieldKind.weight => formatters.weightUnitLabel,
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
                      )
                    : const RestTimerBar(key: ValueKey('rest')),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _addExercises(WorkoutDetail workout) async {
    final picked = await ExerciseLibraryScreen.pick(
      context,
      excludeIds: workout.exercises.map((e) => e.exercise.id).toSet(),
      title: 'Oefening toevoegen',
    );
    if (picked == null || picked.isEmpty) return;
    await ref
        .read(workoutControllerProvider)
        .addExercises(workout.workout.id, picked);
  }
}

// --- Exercise card ----------------------------------------------------------

/// Holds a heavy subtree back until the page has finished sliding in.
///
/// The list of exercises costs 40 to 55 ms to build on a phone, and a frame is
/// 16,7 ms. Built while the page is still moving, that is three or four frames
/// of the transition gone - which is exactly what the stutter is. Nothing here
/// makes it cheaper; it just stops happening while something is animating.
///
/// Outside a route - a widget test, or a screen embedded somewhere - there is
/// no animation to wait for and the child is built straight away.
class _AfterTheSlide extends StatefulWidget {
  const _AfterTheSlide({required this.child});

  final Widget child;

  @override
  State<_AfterTheSlide> createState() => _AfterTheSlideState();
}

class _AfterTheSlideState extends State<_AfterTheSlide> {
  bool _settled = false;
  Animation<double>? _watching;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_settled) return;

    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) {
      _settled = true;
      return;
    }
    if (identical(animation, _watching)) return;
    _watching?.removeStatusListener(_onStatus);
    _watching = animation..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    // Only ever forwards. Leaving the page runs the same animation backwards,
    // and blanking the list on the way out would be a flash of nothing.
    if (status != AnimationStatus.completed || _settled || !mounted) return;
    setState(() => _settled = true);
  }

  @override
  void dispose() {
    _watching?.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _settled ? widget.child : const SizedBox.shrink();
}

/// How long you have been at it, ticking once a second.
///
/// Its own widget with its own timer, because the screen used to rebuild
/// entirely for this: every second, every visible exercise and every set row
/// was built again so that one line of text could change. That is 17 to 27 ms
/// of work per second while you are logging, and a one in three chance of
/// landing in the middle of a page transition.
class _ElapsedLabel extends StatefulWidget {
  const _ElapsedLabel({required this.startedAt});

  /// Unix millis.
  final int startedAt;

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
      Formatters.duration(elapsed),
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
    required this.formatters,
    required this.settings,
    required this.previous,
    required this.trackRpe,
    required this.recordSetIds,
    required this.activeTarget,
    required this.onFocus,
    required this.onToggle,
    required this.onReset,
  });

  final WorkoutDetail workout;
  final WorkoutExerciseDetail detail;

  /// What picks the card up to put it somewhere else.
  final Widget handle;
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = detail.workoutExercise.supersetGroup;
    final groupColor = group == null
        ? null
        : AppColors.supersets[group % AppColors.supersets.length];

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
    final labels = labelSetsWithSides([
      for (final s in detail.sets)
        (SetType.fromWire(s.setType), SetSide.fromWire(s.side)),
    ]);

    final inhoud = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (detail.workoutExercise.isPrAttempt)
          PrAttemptHeader(detail: detail, formatters: formatters),
        _CardHeader(
          detail: detail,
          handle: handle,
          groupColor: groupColor,
          group: group,
          prAttempts: _prAttemptsAllowed(ref),
          // Assisted is a weight taken off, and warming up to less help
          // than you will use is not a warm-up.
          warmup:
              detail.category.hasWeight &&
              detail.category != ExerciseCategory.assistedBodyweight,
          onMenu: (value) => _onMenu(context, ref, value),
        ),
        _NoteField(
          detail: detail,
          previousNote: previousNote,
          onChanged: (note) => ref
              .read(workoutControllerProvider)
              .setExerciseNote(detail.workoutExercise.id, note),
        ),
        if (workout.workout.isDeload)
          ?_deloadLine(previousBySide)
        else if (_hint(previousBySide) case final hint?)
          _HintLine(
            hint: hint,
            formatters: formatters,
            onApply: () => _applyHint(context, ref, hint),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Column(
            children: [
              _ColumnHeaders(formatters: formatters, columns: columns),
              for (var i = 0; i < detail.sets.length; i++)
                _InView(
                  key: ValueKey(detail.sets[i].id),
                  active: activeTarget?.setId == detail.sets[i].id,
                  child: SetRow(
                    row: detail.sets[i],
                    label: labels[i],
                    previous: _previousFor(
                      previousBySide[labels[i].side],
                      labels[i],
                    ),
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
                      _previousFor(previousBySide[labels[i].side], labels[i]),
                      columns,
                    ),
                    onDelete: () =>
                        deleteSetWithUndo(context, ref, detail.sets[i].id),
                    onSetType: (type) => ref
                        .read(workoutControllerProvider)
                        .setSetType(detail.sets[i].id, type),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => ref
                      .read(workoutControllerProvider)
                      .addSet(detail.workoutExercise.id),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Set toevoegen'),
                ),
              ),
            ],
          ),
        ),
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
      if (!s.isCompleted &&
          !s.isSkipped &&
          SetType.fromWire(s.setType) != SetType.warmup) {
        open = s;
        break;
      }
    }
    if (open == null) return null;
    final before = [
      for (final s in previousBySide.values.expand((sets) => sets ?? const []))
        if (SetType.fromWire(s.setType) != SetType.warmup && !s.isSkipped) s,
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

  /// What to try today, or null: switched off, a PR attempt (which has its
  /// own ladder), nothing to go on, or nothing left to fill in.
  ProgressionHint? _hint(Map<SetSide?, List<WorkoutSetRow>?> previousBySide) {
    if (!(settings?.progressionHints ?? true)) return null;
    if (detail.workoutExercise.isPrAttempt) return null;
    final open = detail.sets.any(
      (s) =>
          !s.isCompleted &&
          !s.isSkipped &&
          SetType.fromWire(s.setType) != SetType.warmup,
    );
    if (!open) return null;

    final exerciseId = detail.exercise.id;
    return progressionHint(
      category: detail.category,
      last: [
        for (final sets in previousBySide.values)
          for (final s in sets ?? const <WorkoutSetRow>[])
            if (s.isCompleted && !s.isSkipped)
              HintSet(
                weightKg: s.weightKg,
                reps: s.reps,
                durationSeconds: s.durationSeconds,
                rpe: s.rpe,
              ),
      ],
      targetReps: previous.targetReps[exerciseId],
      step:
          previous.weightSteps[exerciseId] ??
          defaultWeightStep(
            detail.category,
            platesKg: settings == null
                ? const []
                : decodePlates(settings!.availablePlatesKg),
            pounds: settings?.unitWeight == WeightUnit.lb.wire,
          ),
    );
  }

  Future<void> _applyHint(
    BuildContext context,
    WidgetRef ref,
    ProgressionHint hint,
  ) async {
    final filled = await ref
        .read(workoutControllerProvider)
        .applyHint(detail.workoutExercise.id, hint);
    if (!context.mounted) return;
    showSnack(
      context,
      filled == 1 ? '1 set ingevuld' : '$filled sets ingevuld',
    );
  }

  /// The matching working set from the previous session, or null.
  ///
  /// Matched on the working index, so working set 1 lines up with working
  /// set 1. A warm-up row has no counterpart and shows a dash.
  WorkoutSetRow? _previousFor(List<WorkoutSetRow>? previous, SetLabel label) {
    final index = label.workingIndex;
    if (previous == null || index == null) return null;
    if (index >= previous.length) return null;
    return previous[index];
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
          builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in const [0, 30, 60, 90, 120, 150, 180, 240])
                ListTile(
                  title: Text(option == 0 ? 'Geen rust' : '$option seconden'),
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
        final open = detail.sets.any((s) => !s.isCompleted && !s.isSkipped);
        final changed = await controller.setExerciseSkipped(
          detail.workoutExercise.id,
          skipped: open,
        );
        if (changed == 0 || !context.mounted) return;
        showSnack(
          context,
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
        showSnack(
          context,
          unilateral
              ? 'Elke set staat nu twee keer: links en rechts'
              : 'Terug naar één set voor beide handen',
        );

      case 'fill':
        final filled = await controller.fillRemainingSets(
          detail.workoutExercise.id,
        );
        if (!context.mounted) return;
        showSnack(context, switch (filled) {
          0 => 'Vink eerst één set af om over te nemen.',
          1 => '1 set ingevuld',
          _ => '$filled sets ingevuld',
        }, isError: filled == 0);

      case 'note':
        final note = await promptForText(
          context,
          title: 'Notitie',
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

      case 'superset':
        await _toggleSuperset(ref);

      case 'pr_start':
        // The ladder replaces every set of the exercise: ask first when some
        // are ticked off already. They went without a word (DECISIONS 281).
        final done = detail.sets.where((s) => s.isCompleted).length;
        if (done > 0) {
          if (!context.mounted) return;
          final replace = await confirm(
            context,
            title: 'Afgevinkte sets vervangen?',
            message:
                'Je vinkte al $done ${done == 1 ? 'set' : 'sets'} van deze '
                'oefening af. Een PR-poging vervangt alle sets door de '
                'opwarmladder, en wat je afvinkte verdwijnt uit deze '
                'workout.',
            confirmLabel: 'Toch omzetten',
            destructive: true,
          );
          if (!replace) return;
        }
        if (!context.mounted) return;
        await PrAttemptScreen.open(
          context,
          exercise: detail.exercise,
          workoutExerciseId: detail.workoutExercise.id,
        );

      case 'pr_failed':
        if (!context.mounted) return;
        await showPrOutcomeSheet(
          context,
          ref,
          detail: detail,
          result: PrAttemptResult.failed,
          achievedKg: detail.workoutExercise.prTargetWeightKg ?? 0,
          extraAttemptsLeft: 0,
        );

      case 'pr_abandon':
        await ref
            .read(prAttemptActionsProvider)
            .finish(detail.workoutExercise.id, PrAttemptResult.abandoned);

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
        final sets = await WarmupSheet.show(context, workWeightKg: working);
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
    this.prAttempts = true,
    this.warmup = true,
    required this.onMenu,
  });

  final WorkoutExerciseDetail detail;
  final Widget handle;
  final Color? groupColor;
  final int? group;

  /// False in a deload that leaves records alone.
  final bool prAttempts;

  /// Whether there is a working weight to warm up to.
  final bool warmup;
  final ValueChanged<String> onMenu;

  bool get isPrAttempt => detail.workoutExercise.isPrAttempt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.xs,
        0,
      ),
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
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                // The picture and the name, as in the routine editor. The
                // name used to be in the accent colour, which made every card
                // start with what looked like a link.
                child: Row(
                  children: [
                    ExerciseAvatar(exercise: detail.exercise, size: 32),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            detail.exercise.name,
                            style: theme.textTheme.titleSmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (group != null)
                            Text(
                              'Superset ${String.fromCharCode(65 + group!)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: groupColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: onMenu,
            // What you do with the sets, then with the exercise, then
            // removing it. The plate calculator is not here: the pad offers
            // it on the weight of a bar, with the number you are typing.
            itemBuilder: (context) => [
              menuItem(
                value: 'rest',
                icon: Icons.timer_outlined,
                label: 'Rusttimer instellen',
              ),
              menuItem(
                value: 'fill',
                icon: Icons.content_copy_outlined,
                label: 'Volgende sets invullen als de afgevinkte',
              ),
              if (warmup)
                menuItem(
                  value: 'warmup',
                  icon: Icons.stairs_outlined,
                  label: 'Warming-up berekenen',
                ),
              const PopupMenuDivider(),
              menuItem(
                value: 'note',
                icon: Icons.sticky_note_2_outlined,
                label: 'Notitie',
              ),
              menuItem(
                value: 'replace',
                icon: Icons.swap_horiz,
                label: 'Oefening vervangen',
              ),
              menuItem(
                value: 'superset',
                icon: Icons.link,
                label: group == null ? 'Superset maken' : 'Superset opheffen',
              ),
              menuItem(
                value: 'unilateral',
                icon: Icons.back_hand_outlined,
                label: detail.workoutExercise.isUnilateral
                    ? 'Terug naar twee handen'
                    : 'Eén arm per keer',
              ),
              menuItem(
                value: 'skip',
                icon: Icons.next_plan_outlined,
                label: detail.sets.any((s) => !s.isCompleted && !s.isSkipped)
                    ? 'Oefening overslaan'
                    : 'Oefening toch doen',
              ),
              if (isPrAttempt) ...[
                menuItem(
                  value: 'pr_failed',
                  icon: Icons.close,
                  label: 'Poging niet gelukt',
                ),
                menuItem(
                  value: 'pr_abandon',
                  icon: Icons.stop_circle_outlined,
                  label: 'Poging afbreken',
                ),
                menuItem(
                  value: 'pr_clear',
                  icon: Icons.undo,
                  label: 'Terug naar gewone oefening',
                ),
              ] else if (prAttempts)
                menuItem(
                  value: 'pr_start',
                  icon: Icons.emoji_events_outlined,
                  label: 'Omzetten naar PR-poging',
                ),
              const PopupMenuDivider(),
              menuItem(
                value: 'remove',
                icon: Icons.delete_outline,
                label: 'Verwijderen',
                destructive: true,
              ),
            ],
          ),
        ],
      ),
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
    if (!shown) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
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

/// How much room the previous column gets next to [columns].
///
/// Three value columns and a wide history do not both fit on a phone, and the
/// numbers you are typing matter more than the ones from last time.
int previousFlex(List<KeypadFieldKind> columns) =>
    columns.where(isWideColumn).length > 2 ? 2 : 3;

/// Whether a column needs a share of the row or a fixed sliver of it.
///
/// An RPE is one or two characters and never more; a weight can be four. Giving
/// them the same width took room away from the previous column until it could
/// no longer show what you did last time, which is the one thing that column
/// is for.
bool isWideColumn(KeypadFieldKind kind) => kind != KeypadFieldKind.rpe;

/// Wide enough for "10", and for a thumb.
const double kRpeColumnWidth = 46;

/// What to try today on this exercise, and what that is based on.
///
/// Two short lines under the name: there to glance at between sets, not to
/// read.
/// Filling it in is a tap; ticking the sets off stays yours.
class _HintLine extends StatelessWidget {
  const _HintLine({
    required this.hint,
    required this.formatters,
    required this.onApply,
  });

  final ProgressionHint hint;
  final Formatters formatters;
  final VoidCallback onApply;

  bool get _forward => switch (hint.kind) {
    HintKind.heavier || HintKind.moreReps || HintKind.longer => true,
    HintKind.sameWeight || HintKind.repeat || HintKind.evenReps => false,
  };

  /// Short, and naming the weight where there is one: it shares its line
  /// with "Invullen", and on a 360 dp phone with large text that leaves room
  /// for about twenty characters.
  String get _title => switch (hint.kind) {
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
  /// differed.
  String get _basis {
    if (hint.kind == HintKind.longer) {
      final longest = hint.last
          .map((s) => s.durationSeconds ?? 0)
          .fold<int>(0, (a, b) => a > b ? a : b);
      return 'Vorige keer ${Formatters.duration(longest)}';
    }
    final sets = [
      for (final s in hint.last)
        if (s.reps != null &&
            (hint.lastWeightKg == null || s.weightKg == hint.lastWeightKg))
          s.reps!,
    ];
    final reps = sets.toSet().length == 1
        ? '${sets.length} × ${sets.first}'
        : sets.join(', ');
    final weight = hint.lastWeightKg == null
        ? ''
        : ' met ${formatters.weight(hint.lastWeightKg)}';
    final rpe = hint.lastRpe == null
        ? ''
        : ', RPE ${formatters.rpeValue(hint.lastRpe)}';
    return 'Vorige keer $reps$weight$rpe';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = _forward
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        0,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: _forward
              ? theme.colorScheme.primary.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        // "Invullen" beside the title, and what the hint is based on under
        // both, the whole width. Beside the basis it broke that over two
        // lines with "RPE 10" alone on the second; beside a long title it
        // broke the title. The titles are short now, so they keep the line.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _forward ? Icons.trending_up : Icons.repeat,
                  size: _iconSize,
                  color: colour,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    _title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: _forward ? colour : null,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onApply,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Invullen'),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(
                left: _iconSize + AppSpacing.sm,
                right: AppSpacing.sm,
              ),
              child: Text(
                _basis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const double _iconSize = 20;
}

class _ColumnHeaders extends StatelessWidget {
  const _ColumnHeaders({required this.formatters, required this.columns});

  final Formatters formatters;
  final List<KeypadFieldKind> columns;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      letterSpacing: 0.6,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: ColumnLabel(
              'SET',
              style: style,
              alignment: AlignmentDirectional.centerStart,
            ),
          ),
          Expanded(
            flex: previousFlex(columns),
            child: ColumnLabel('VORIGE', style: style),
          ),
          for (final kind in columns)
            if (isWideColumn(kind))
              Expanded(
                flex: 2,
                child: ColumnLabel(columnLabel(kind, formatters), style: style),
              )
            else
              SizedBox(
                width: kRpeColumnWidth,
                child: ColumnLabel(columnLabel(kind, formatters), style: style),
              ),
          SizedBox(
            width: AppSpacing.setCheckbox,
            child: Icon(
              Icons.check,
              size: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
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
  });

  final WorkoutSetRow row;
  final SetLabel label;
  final WorkoutSetRow? previous;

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

  Future<void> _chooseType(BuildContext context, SetType current) async {
    final type = await pickSetType(
      context,
      current: current,
      onDelete: onDelete,
    );
    if (type != null && type != current) onSetType(type);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final setType = SetType.fromWire(row.setType);

    return Dismissible(
      key: ValueKey('dismiss-${row.id}'),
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
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 1),
        decoration: BoxDecoration(
          color: row.isCompleted
              ? AppColors.success.withValues(alpha: 0.12)
              : row.isSkipped
              ? AppColors.danger.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 40,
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
                              fontWeight: FontWeight.w700,
                              color: setTypeColor(context, setType),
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
                onTap: onCopyPrevious,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    previous == null
                        ? '-'
                        : previous!.isSkipped
                        // Last time you left this one out on purpose. A dash
                        // would read as "no data"; this says which of the two
                        // it is.
                        ? 'Overgeslagen'
                        : formatters.setSummary(
                            weightKg: previous!.weightKg,
                            reps: previous!.reps,
                            durationSeconds: previous!.durationSeconds,
                            distanceM: previous!.distanceM,
                          ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            for (final kind in columns)
              if (isWideColumn(kind))
                Expanded(
                  flex: 2,
                  child: _Cell(
                    text: _cellValue(kind, row, formatters),
                    // Nothing to suggest from a set that was skipped: there
                    // are no numbers in it to copy.
                    placeholder: previous == null || previous!.isSkipped
                        ? '-'
                        : _cellValue(kind, previous!, formatters) ?? '-',
                    active: activeKind == kind,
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
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.text,
    required this.placeholder,
    required this.active,
    required this.onTap,
  });

  /// The stored value, or null when the set has not been filled in yet.
  final String? text;

  /// Last session's value, shown grey until the set is actually filled in.
  final String placeholder;

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      child: Material(
        color: active
            ? AppColors.accent.withValues(alpha: 0.18)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: SizedBox(
            height: AppSpacing.minTouch,
            child: Center(
              // Smaller rather than in two: with RPE on and large letters a
              // cell is about 43 dp, and "102,5" broke in two with its bottom
              // half cut off (DECISIONS 289).
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text ?? placeholder,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: text == null
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.onSurface,
                    fontWeight: text == null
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
    final theme = Theme.of(context);
    final filled = completed
        ? AppColors.successOf(context)
        : skipped
        ? AppColors.dangerOf(context)
        : null;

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
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: filled ?? theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: filled ?? theme.colorScheme.outline),
              ),
              child: Icon(
                skipped ? Icons.close : Icons.check,
                size: 20,
                color: filled == null
                    ? theme.colorScheme.onSurfaceVariant
                    : Colors.white,
              ),
            ),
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
  if (removed == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Set verwijderd'),
        action: SnackBarAction(
          label: 'Ongedaan maken',
          onPressed: () => unawaited(controller.restoreSet(removed)),
        ),
      ),
    );
}
