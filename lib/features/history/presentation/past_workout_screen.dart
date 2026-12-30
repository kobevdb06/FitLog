import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/past_workout.dart';
import '../../../core/db/models.dart' show ExercisePulley;
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/day_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/add_row.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/drop_line.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../exercises/presentation/exercise_library_screen.dart';
import '../../../core/widgets/set_columns.dart';
import 'history_providers.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../exercises/presentation/machines.dart';
import '../../exercises/presentation/pulley.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

/// Which routine a session added afterwards starts from: `(routineId: null)`
/// for none, null when the sheet was closed.
Future<({String? routineId})?> pickRoutineToLog(
  BuildContext context,
  List<RoutineRow> routines,
) => showAppSheet<({String? routineId})>(
  context: context,
  title: 'Training toevoegen',
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ListTile(
        leading: const Icon(Icons.add),
        title: const Text('Leeg beginnen'),
        onTap: () => Navigator.of(context).pop((routineId: null)),
      ),
      for (final routine in routines)
        ListTile(
          leading: const Icon(Icons.fitness_center),
          title: Text(routine.name),
          onTap: () => Navigator.of(context).pop((routineId: routine.id)),
        ),
    ],
  ),
);

/// Adding a session you forgot, or correcting one from your history.
///
/// Everything happens in a copy; only Bewaren writes, and backing out
/// changes nothing (DECISIONS 343).
class PastWorkoutScreen extends ConsumerStatefulWidget {
  const PastWorkoutScreen({super.key, this.workoutId, this.routineId});

  /// The session to correct, or null to add one.
  final String? workoutId;

  /// What a new one starts from, or null for an empty one.
  final String? routineId;

  @override
  ConsumerState<PastWorkoutScreen> createState() => _PastWorkoutScreenState();
}

class _PastWorkoutScreenState extends ConsumerState<PastWorkoutScreen> {
  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _nameFocus = FocusNode();
  final _scroll = ScrollController();
  bool _nameMissing = false;

  PastWorkout? _draft;
  bool _loading = true;
  Object? _error;
  bool _changed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    _scroll.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final db = ref.read(databaseProvider);
      final PastWorkout? draft;
      if (widget.workoutId case final id?) {
        final detail = await db.workoutsDao.getWorkoutDetail(id);
        draft = detail == null || detail.isActive
            ? null
            : PastWorkout.of(detail);
      } else {
        // An hour ago, on a round five minutes: it is over by now, so it can
        // be saved as it stands.
        final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
        final start = DateTime(
          hourAgo.year,
          hourAgo.month,
          hourAgo.day,
          hourAgo.hour,
          hourAgo.minute - hourAgo.minute % 5,
        );
        final routine = widget.routineId == null
            ? null
            : await db.routinesDao.getRoutineDetail(widget.routineId!);
        draft = routine == null
            ? PastWorkout(name: 'Losse workout', startedAt: start)
            : PastWorkout.fromRoutine(routine, startedAt: start);
      }
      if (!mounted) return;
      _name.text = draft?.name ?? '';
      _notes.text = draft?.notes ?? '';
      setState(() {
        _draft = draft;
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _changed = true;
  });

  // --- When -----------------------------------------------------------------

  Future<void> _pickDay(PastWorkout draft) async {
    final now = DateTime.now();
    final at = draft.startedAt;
    final day = await showDayPicker(
      context,
      title: 'Wanneer trainde je?',
      chosen: at,
      first: at.year < 2000 ? at : DateTime(2000),
      last: at.isAfter(now) ? at : now,
    );
    if (day == null || !mounted) return;
    _change(
      () => draft.startedAt = DateTime(
        day.year,
        day.month,
        day.day,
        at.hour,
        at.minute,
        at.second,
        at.millisecond,
      ),
    );
  }

  Future<void> _pickStart(PastWorkout draft) async {
    final at = draft.startedAt;
    final time = await showDayTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(at),
      helpText: 'Hoe laat begon je?',
    );
    if (time == null || !mounted) return;
    _change(
      () => draft.startedAt = DateTime(
        at.year,
        at.month,
        at.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _pickDuration(PastWorkout draft) async {
    final result = await showKeypadSheet(
      context: context,
      // Whole minutes: the pad for a time counts in seconds.
      kind: KeypadFieldKind.reps,
      initialValue: KeypadValue.fromNumber(
        (draft.durationSeconds / 60).round(),
        decimals: 0,
      ),
      title: 'Hoelang trainde je?',
      unitLabel: 'min',
    );
    final minutes = result?.intValue;
    if (minutes == null || !mounted) return;
    _change(() => draft.durationSeconds = minutes * 60);
  }

  // --- What -----------------------------------------------------------------

  Future<void> _addExercises(PastWorkout draft) async {
    final picked = await ExerciseLibraryScreen.pick(
      context,
      excludeIds: draft.exercises.map((e) => e.exercise.id).toSet(),
      title: 'Oefeningen',
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    final dao = ref.read(databaseProvider).exercisesDao;
    await dao.settlePulleys(picked);
    final rows = await dao.getByIds(picked);
    if (!mounted) return;
    final byId = {for (final row in rows) row.id: row};
    _change(() {
      for (final id in picked) {
        if (byId[id] case final row?) {
          draft.exercises.add(PastExercise(exercise: row, sets: [PastSet()]));
        }
      }
    });
  }

  void _move(PastWorkout draft, int index, int by) => _change(() {
    final exercise = draft.exercises.removeAt(index);
    draft.exercises.insert(index + by, exercise);
  });

  /// Another machine that day. Only of this session: which one you usually
  /// use is chosen while training, or in the settings.
  Future<void> _pickPulley(PastExercise exercise) async {
    final own = await ref
        .read(databaseProvider)
        .machinesDao
        .machinesOf(exercise.exercise.id);
    if (!mounted) return;
    if (own.isEmpty) {
      final pulley = await pickPulley(
        context,
        current: exercise.pulley,
        offerMachine: true,
      );
      if (pulley == null || pulley == exercise.pulley || !mounted) return;
      if (pulley != kNewMachine) {
        _change(() => exercise.changePulley(pulley));
        return;
      }
    }
    final machine = await pickMachine(
      context,
      ref,
      exercise: exercise.exercise,
      currentId: exercise.machineId,
      canEdit: false,
    );
    if (machine == null || !mounted) return;
    _change(() => exercise.changeMachine(machine));
  }

  Future<void> _editValue(
    PastSet set,
    KeypadFieldKind kind,
    Formatters formatters,
  ) async {
    if (kind == KeypadFieldKind.rpe) {
      final picked = await pickRpe(context, current: set.rpe);
      if (picked == null || !mounted) return;
      _change(() => set.rpe = picked == kRpeCleared ? null : picked);
      return;
    }

    final result = await showKeypadSheet(
      context: context,
      kind: kind,
      initialValue: switch (kind) {
        KeypadFieldKind.weight => KeypadValue.fromNumber(
          set.weightKg == null
              ? null
              : formatters.toDisplayWeight(set.weightKg!),
        ),
        KeypadFieldKind.distance => KeypadValue.fromNumber(
          set.distanceM == null
              ? null
              : formatters.toDisplayDistance(set.distanceM!),
        ),
        KeypadFieldKind.duration => KeypadValue.fromNumber(
          set.durationSeconds,
          decimals: 0,
        ),
        _ => KeypadValue.fromNumber(set.reps, decimals: 0),
      },
      unitLabel: switch (kind) {
        KeypadFieldKind.weight => formatters.weightUnitLabel,
        KeypadFieldKind.distance => formatters.distanceUnitLabel,
        KeypadFieldKind.duration => 'sec',
        _ => null,
      },
      title: switch (kind) {
        KeypadFieldKind.weight => 'Gewicht',
        KeypadFieldKind.distance => 'Afstand',
        KeypadFieldKind.duration => 'Tijd',
        _ => 'Reps',
      },
    );
    if (result == null || !mounted) return;
    final number = result.number;
    _change(() {
      switch (kind) {
        case KeypadFieldKind.weight:
          set.weightKg = number == null
              ? null
              : formatters.fromDisplayWeight(number);
        case KeypadFieldKind.distance:
          set.distanceM = number == null
              ? null
              : formatters.fromDisplayDistance(number);
        case KeypadFieldKind.duration:
          set.durationSeconds = result.intValue;
        case KeypadFieldKind.reps:
          set.reps = result.intValue;
        case KeypadFieldKind.rpe:
          // Handled above, before the pad is opened.
          break;
      }
      set.markChanged();
    });
  }

  // --- Leaving --------------------------------------------------------------

  Future<void> _save(PastWorkout draft) async {
    draft
      ..name = _name.text
      ..notes = _notes.text;
    if (draft.name.trim().isEmpty) {
      // The whole form is long: up to the name, with the mistake under it.
      setState(() => _nameMissing = true);
      if (_scroll.hasClients) _scroll.jumpTo(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nameFocus.requestFocus();
      });
      return;
    }
    if (draft.problem(DateTime.now()) case final problem?) {
      showMessage(context, MessageKind.failed, problem);
      return;
    }

    setState(() => _saving = true);
    final bool followed;
    try {
      followed = await ref.read(historyActionsProvider).savePast(draft);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(
        context,
        MessageKind.failed,
        'Bewaren lukte niet',
        detail: '$error',
        retry: () => _save(draft),
      );
      return;
    }
    if (!mounted) return;
    if (!followed) {
      showMessage(
        context,
        MessageKind.info,
        'De training is bewaard, maar Health Connect kon niet bijgewerkt '
        'worden',
      );
    }
    Navigator.of(context).pop();
  }

  Future<void> _askToLeave() async {
    final leave = await confirm(
      context,
      title: 'Wijzigingen weggooien?',
      message: 'Wat je hier aanpaste, is nog niet bewaard.',
      confirmLabel: 'Weggooien',
      destructive: true,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;

    return PopScope(
      canPop: !_changed && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        // Saved leaves through here too: that pop is already done.
        if (!didPop && !_saving) _askToLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: BarTitle(
            widget.workoutId == null
                ? 'Training toevoegen'
                : 'Training bewerken',
          ),
          actions: [
            TextButton(
              onPressed: draft == null || _saving ? null : () => _save(draft),
              child: const Text('Bewaren'),
            ),
          ],
        ),
        body: Arriving(
          child: _loading
              ? const PageLoading()
              : _error != null
              ? ErrorState(error: _error!, onRetry: _load)
              : draft == null
              ? const EmptyState(
                  icon: Icons.help_outline,
                  title: 'Workout niet gevonden',
                  message: 'Deze sessie is verwijderd, of loopt nog.',
                )
              // Out of reach while it is being written.
              : AbsorbPointer(absorbing: _saving, child: _form(draft)),
        ),
      ),
    );
  }

  Widget _form(PastWorkout draft) {
    final formatters = ref.watch(formattersProvider);
    final trackRpe = ref.watch(settingsProvider).value?.trackRpe ?? false;
    return ListView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        TextField(
          controller: _name,
          focusNode: _nameFocus,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Naam',
            error: _nameMissing
                ? const FieldError('Geef de training een naam')
                : null,
          ),
          onChanged: (_) => _change(() => _nameMissing = false),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _WhenTile(
                icon: Icons.event,
                label: 'Datum',
                value: Formatters.date(draft.startedAt),
                onTap: () => _pickDay(draft),
              ),
              _WhenTile(
                icon: Icons.schedule,
                label: 'Begonnen',
                value: Formatters.time(draft.startedAt),
                onTap: () => _pickStart(draft),
              ),
              _WhenTile(
                icon: Icons.timer_outlined,
                label: 'Duur',
                value: Formatters.durationWords(draft.durationSeconds),
                onTap: () => _pickDuration(draft),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < draft.exercises.length; i++)
          Padding(
            key: ObjectKey(draft.exercises[i]),
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _ExerciseCard(
              exercise: draft.exercises[i],
              columns: setColumnsFor(
                ExerciseCategory.fromWire(draft.exercises[i].exercise.category),
                draft.exercises[i].sets.map(_valuesOf),
                trackRpe: trackRpe,
              ),
              formatters: formatters.onPulley(draft.exercises[i].pulley),
              settings: ref.watch(settingsProvider).value,
              machine: ref
                  .watch(machinesByIdProvider)
                  .value?[draft.exercises[i].machineId],
              onPulley: () => _pickPulley(draft.exercises[i]),
              onUp: i == 0 ? null : () => _move(draft, i, -1),
              onDown: i == draft.exercises.length - 1
                  ? null
                  : () => _move(draft, i, 1),
              onRemove: () =>
                  _change(() => draft.removeExercise(draft.exercises[i])),
              onAddSet: () => _change(draft.exercises[i].addSet),
              onRemoveSet: (set) =>
                  _change(() => draft.exercises[i].removeSet(set)),
              onTick: (set) => _change(() => draft.exercises[i].tick(set)),
              onEdit: (set, kind) => _editValue(
                set,
                kind,
                formatters.onPulley(draft.exercises[i].pulley),
              ),
            ),
          ),
        AddRow(
          label: 'Oefening toevoegen',
          onPressed: () => _addExercises(draft),
        ),
        if (draft.canTickAll) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => _change(draft.tickAll),
              icon: const Icon(Icons.done_all, size: 18),
              label: const Text('Alles afvinken'),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Notitie'),
          onChanged: (_) => _change(() {}),
        ),
        if (draft.isNew && draft.canTickAll) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Alleen afgevinkte sets worden bewaard.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

SetValues _valuesOf(PastSet set) => (
  weightKg: set.weightKg,
  reps: set.reps,
  durationSeconds: set.durationSeconds,
  distanceM: set.distanceM,
  rpe: set.rpe,
);

class _WhenTile extends StatelessWidget {
  const _WhenTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    subtitle: Text(value),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.columns,
    required this.formatters,
    required this.settings,
    required this.machine,
    required this.onPulley,
    required this.onUp,
    required this.onDown,
    required this.onRemove,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onTick,
    required this.onEdit,
  });

  final PastExercise exercise;
  final List<KeypadFieldKind> columns;
  final Formatters formatters;
  final AppSettingsRow? settings;
  final ExerciseMachineRow? machine;
  final VoidCallback onPulley;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onRemove;
  final VoidCallback onAddSet;
  final void Function(PastSet set) onRemoveSet;
  final void Function(PastSet set) onTick;
  final void Function(PastSet set, KeypadFieldKind kind) onEdit;

  @override
  Widget build(BuildContext context) {
    final hasLine =
        machine != null ||
        exercise.pulley != 1 ||
        exercise.exercise.showsPulley(settings);
    final theme = Theme.of(context);
    final labels = exercise.labels;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExerciseAvatar(exercise: exercise.exercise, size: 32),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  exercise.exercise.name,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              PopupMenuButton<VoidCallback>(
                popUpAnimationStyle: AppMotion.popup,
                onSelected: (action) => action(),
                itemBuilder: (context) => [
                  // Without a line under the name this is the way to it.
                  if (exercise.exercise.isOnStack && !hasLine)
                    menuItem(
                      value: onPulley,
                      icon: Icons.fitness_center,
                      label: 'Toestel kiezen',
                    ),
                  if (onUp case final up?)
                    menuItem(
                      value: up,
                      icon: Icons.arrow_upward,
                      label: 'Omhoog',
                    ),
                  if (onDown case final down?)
                    menuItem(
                      value: down,
                      icon: Icons.arrow_downward,
                      label: 'Omlaag',
                    ),
                  menuItem(
                    value: onRemove,
                    icon: Icons.delete_outline,
                    label: 'Verwijderen',
                    destructive: true,
                  ),
                ],
              ),
            ],
          ),
          Reveal(
            child: switch (machine) {
              final machine? => MachineLine(
                machine: machine,
                exercise: exercise.exercise,
                onTap: onPulley,
                inset: 0,
              ),
              null when hasLine => PulleyLine(
                formatters: formatters,
                exampleKg: [for (final s in exercise.sets) s.weightKg ?? 0.0]
                    .fold<double>(0, (a, b) => a > b ? a : b),
                onTap: onPulley,
                inset: 0,
              ),
              null => null,
            },
          ),
          Row(
            children: [
              SizedBox(
                width: 32,
                child: ColumnLabel(
                  'Set',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final kind in columns)
                Expanded(
                  child: ColumnLabel(
                    columnLabel(kind, formatters),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(width: 2 * AppSpacing.minTouch),
            ],
          ),
          MovingRows(
            items: exercise.sets,
            idOf: (set) => set,
            builder: (context, i, set) => Row(
              children: [
                SizedBox(
                  width: 32,
                  height: AppSpacing.minTouch,
                  child: labels[i].isDrop
                      ? Semantics(
                          label: 'Drop',
                          child: DropLine(
                            first: labels[i].dropIndex == 0,
                            rowHeight: AppSpacing.minTouch,
                          ),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${labels[i].text}${set.side?.marker ?? ''}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: setTypeColor(context, set.type),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                ),
                for (final kind in columns)
                  Expanded(
                    // To failure is a ten, and a drop has none.
                    child: kind == KeypadFieldKind.rpe && labels[i].isDrop
                        ? const SizedBox.shrink()
                        : _Value(
                            text: _valueText(kind, set, formatters),
                            label:
                                'Set ${labels[i].text}, '
                                '${columnLabel(kind, formatters).toLowerCase()}',
                            onTap:
                                kind == KeypadFieldKind.rpe &&
                                    set.type == SetType.failure
                                ? null
                                : () => onEdit(set, kind),
                          ),
                  ),
                SizedBox(
                  width: AppSpacing.minTouch,
                  child: labels[i].isDrop
                      ? null
                      : IconButton(
                          tooltip: set.isAttempt
                              ? switch (set) {
                                  PastSet(isDone: true) => 'Poging gehaald',
                                  PastSet(isMissed: true) =>
                                    'Poging niet gehaald',
                                  _ => 'Poging niet gedaan',
                                }
                              : set.isDone
                              ? 'Set voltooid'
                              : set.isSkipped
                              ? 'Set overgeslagen'
                              : 'Set afvinken',
                          onPressed: () => onTick(set),
                          color: set.isDone
                              ? AppColors.successOf(context)
                              : set.isSkipped
                              ? AppColors.dangerOf(context)
                              : null,
                          icon: Icon(
                            set.isDone
                                ? Icons.check_box
                                : set.isSkipped || set.isMissed
                                ? Icons.disabled_by_default_outlined
                                : Icons.check_box_outline_blank,
                          ),
                        ),
                ),
                SizedBox(
                  width: AppSpacing.minTouch,
                  child: IconButton(
                    tooltip: labels[i].isDrop
                        ? 'Drop verwijderen'
                        : 'Set verwijderen',
                    onPressed: () => onRemoveSet(set),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onAddSet,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Set toevoegen'),
          ),
        ],
      ),
    );
  }
}

String _valueText(KeypadFieldKind kind, PastSet set, Formatters formatters) =>
    switch (kind) {
      KeypadFieldKind.weight =>
        set.weightKg == null ? '-' : formatters.weightValue(set.weightKg),
      KeypadFieldKind.reps => set.reps?.toString() ?? '-',
      KeypadFieldKind.duration =>
        set.durationSeconds == null
            ? '-'
            : Formatters.duration(set.durationSeconds!),
      KeypadFieldKind.distance =>
        set.distanceM == null ? '-' : formatters.distanceValue(set.distanceM),
      KeypadFieldKind.rpe =>
        set.rpe == null ? '-' : formatters.rpeValue(set.rpe),
    };

class _Value extends StatelessWidget {
  const _Value({required this.text, required this.label, required this.onTap});

  final String text;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        label: label,
        button: true,
        child: Material(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: SizedBox(
              height: AppSpacing.minTouch - 4,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(text, style: theme.textTheme.bodyLarge),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
