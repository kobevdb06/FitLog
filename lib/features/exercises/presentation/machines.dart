import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import 'pulley.dart';
import '../../../core/widgets/appear.dart';

/// The machines you do an exercise on (DECISIONS 373): which one it is now,
/// adding one, and correcting one.

/// How you find a machine set up: `Katrol 2:1, hoogte 12`. Null when there is
/// nothing to say. On a machine the pulley is only named when it has one.
String? machineSetup(ExerciseMachineRow machine, ExerciseRow exercise) {
  final setup = machine.setup;
  if (machine.pulley == 1 && exercise.isOnMachine) return setup;
  final pulley = Formatters.pulleyName(machine.pulley);
  return setup == null ? pulley : '$pulley, ${_inSentence(setup)}';
}

/// `Hoogte 12` after a comma is `hoogte 12`; `TRX` stays as it is.
String _inSentence(String text) =>
    text.length > 1 && text[1] == text[1].toLowerCase()
    ? text[0].toLowerCase() + text.substring(1)
    : text;

/// Where a finished session was done: `Kabel bij het raam, katrol 2:1`. Null
/// for an ordinary stack without a name.
String? machineOf(ExerciseMachineRow? machine, double pulley) {
  final name = pulley == 1 ? null : Formatters.pulleyName(pulley);
  if (machine == null) return name;
  return name == null ? machine.name : '${machine.name}, ${_inSentence(name)}';
}

/// The machine an exercise is on, under its name. A tap changes it.
class MachineLine extends StatelessWidget {
  const MachineLine({
    super.key,
    required this.machine,
    required this.exercise,
    required this.onTap,
    this.inset = AppSpacing.lg,
  });

  final ExerciseMachineRow machine;
  final ExerciseRow exercise;
  final VoidCallback onTap;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final setup = machineSetup(machine, exercise);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: inset,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(machine.name, style: theme.textTheme.bodyLarge),
                      if (setup != null)
                        Text(
                          setup,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(Icons.expand_more, size: 22, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Nieuw toestel", at the end of a list of them.
class NewMachineRow extends StatelessWidget {
  const NewMachineRow({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(Icons.add, size: 24, color: accent),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Nieuw toestel',
                    style: theme.textTheme.titleMedium?.copyWith(color: accent),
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

/// What a tap in the list of machines asks for.
sealed class _Choice {
  const _Choice();
}

class _Take extends _Choice {
  const _Take(this.machine);
  final ExerciseMachineRow machine;
}

class _Edit extends _Choice {
  const _Edit(this.machine);
  final ExerciseMachineRow machine;
}

class _New extends _Choice {
  const _New();
}

/// Asks which of the machines of [exercise] it is, a new one among the
/// answers. Null when nothing was chosen.
///
/// [canEdit] is false where a session is being corrected: a machine changed
/// there would change that session behind the screen.
Future<ExerciseMachineRow?> pickMachine(
  BuildContext context,
  WidgetRef ref, {
  required ExerciseRow exercise,
  required String? currentId,
  bool canEdit = true,
}) async {
  final dao = ref.read(databaseProvider).machinesDao;
  while (true) {
    final machines = await dao.machinesOf(exercise.id);
    if (!context.mounted) return null;
    if (machines.isEmpty) return addMachine(context, ref, exercise: exercise);
    final choice = await showAppSheet<_Choice>(
      context: context,
      title: 'Welk toestel?',
      large: true,
      builder: (context) => _MachineChoices(
        machines: machines,
        exercise: exercise,
        currentId: currentId,
        canEdit: canEdit,
      ),
    );
    if (!context.mounted) return null;
    switch (choice) {
      case null:
        return null;
      case _Take(:final machine):
        return machine;
      case _New():
        return addMachine(context, ref, exercise: exercise);
      case _Edit(:final machine):
        // Back to the list after it: you came to choose.
        await editMachine(context, ref, exercise: exercise, machine: machine);
        if (!context.mounted) return null;
    }
  }
}

class _MachineChoices extends StatelessWidget {
  const _MachineChoices({
    required this.machines,
    required this.exercise,
    required this.currentId,
    required this.canEdit,
  });

  final List<ExerciseMachineRow> machines;
  final ExerciseRow exercise;
  final String? currentId;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    Widget option(ExerciseMachineRow machine) {
      final selected = machine.id == currentId;
      final setup = machineSetup(machine, exercise);
      return Material(
        color: selected
            ? theme.colorScheme.surfaceContainerHighest
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                selected: selected,
                button: true,
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(_Take(machine)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        canEdit ? AppSpacing.xs : AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  machine.name,
                                  style: theme.textTheme.titleMedium,
                                ),
                                if (setup != null)
                                  Text(
                                    setup,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (selected) ...[
                            const SizedBox(width: AppSpacing.md),
                            const Icon(Icons.check, size: 24),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (canEdit)
              IconButton(
                onPressed: () => Navigator.of(context).pop(_Edit(machine)),
                tooltip: '${machine.name} wijzigen',
                color: muted,
                icon: const Icon(Icons.edit_outlined, size: 22),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final machine in machines) option(machine),
          NewMachineRow(onTap: () => Navigator.of(context).pop(const _New())),
        ],
      ),
    );
  }
}

/// What the form gives back.
sealed class _FormAnswer {
  const _FormAnswer();
}

class _Saved extends _FormAnswer {
  const _Saved(this.name, this.setup, this.pulley);
  final String name;
  final String setup;
  final double pulley;
}

class _Removed extends _FormAnswer {
  const _Removed();
}

Future<_FormAnswer?> _machineForm(
  BuildContext context,
  WidgetRef ref, {
  required ExerciseRow exercise,
  ExerciseMachineRow? machine,
  required double pulley,
}) async {
  final taken = {
    for (final other
        in await ref.read(databaseProvider).machinesDao.machinesOf(exercise.id))
      if (other.id != machine?.id) other.name.toLowerCase(),
  };
  if (!context.mounted) return null;
  return showAppSheet<_FormAnswer>(
    context: context,
    title: machine == null ? 'Nieuw toestel' : 'Toestel wijzigen',
    large: true,
    builder: (context) =>
        _MachineForm(machine: machine, pulley: pulley, taken: taken),
  );
}

/// Adds a machine to [exercise]. Null when it was closed.
Future<ExerciseMachineRow?> addMachine(
  BuildContext context,
  WidgetRef ref, {
  required ExerciseRow exercise,
}) async {
  final dao = ref.read(databaseProvider).machinesDao;
  final settings = ref.read(settingsProvider).value;
  // The first is the one you have been using all along.
  final first = (await dao.machinesOf(exercise.id)).isEmpty;
  if (!context.mounted) return null;
  final answer = await _machineForm(
    context,
    ref,
    exercise: exercise,
    pulley: first
        ? exercise.usualPulley
        : exercise.showsPulley(settings)
        ? settings?.defaultPulley ?? 1
        : 1,
  );
  if (answer is! _Saved) return null;
  return dao.add(
    exercise.id,
    name: answer.name,
    setup: answer.setup,
    pulley: answer.pulley,
  );
}

/// Corrects [machine], or takes it out of the choice.
Future<void> editMachine(
  BuildContext context,
  WidgetRef ref, {
  required ExerciseRow exercise,
  required ExerciseMachineRow machine,
}) async {
  final db = ref.read(databaseProvider);
  final answer = await _machineForm(
    context,
    ref,
    exercise: exercise,
    machine: machine,
    pulley: machine.pulley,
  );
  if (!context.mounted) return;
  switch (answer) {
    case null:
      return;
    case _Removed():
      final sure = await confirm(
        context,
        title: '${machine.name} verwijderen?',
        message:
            'Je kunt het niet meer kiezen. Trainingen die je er al op '
            'deed, blijven zoals ze zijn.',
        confirmLabel: 'Verwijderen',
        destructive: true,
      );
      if (sure) await db.machinesDao.remove(machine.id);
    case _Saved(:final name, :final setup, :final pulley):
      // Never done on it: what stands in this session is what it said.
      final before = pulley == machine.pulley
          ? 0
          : await db.workoutsDao.sessionsWithWeight(
              exercise.id,
              notOn: pulley,
              machineId: machine.id,
            );
      if (!context.mounted) return;
      final numbersStand =
          before == 0 ||
          await askEarlierSessions(
            context,
            ref,
            exercise: exercise,
            pulley: pulley,
            machineId: machine.id,
          );
      await db.machinesDao.edit(
        machine.id,
        name: name,
        setup: setup,
        pulley: pulley,
        numbersStand: numbersStand,
      );
  }
}

class _MachineForm extends ConsumerStatefulWidget {
  const _MachineForm({
    required this.machine,
    required this.pulley,
    required this.taken,
  });

  final ExerciseMachineRow? machine;
  final double pulley;

  /// The names the exercise has already, in lower case.
  final Set<String> taken;

  @override
  ConsumerState<_MachineForm> createState() => _MachineFormState();
}

class _MachineFormState extends ConsumerState<_MachineForm> {
  late final _name = TextEditingController(text: widget.machine?.name);
  late final _setup = TextEditingController(text: widget.machine?.setup);
  late double _pulley = widget.pulley;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _setup.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final problem = name.isEmpty
        ? 'Geef het toestel een naam.'
        : widget.taken.contains(name.toLowerCase())
        ? 'Je hebt al een toestel met deze naam.'
        : null;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(_Saved(name, _setup.text, _pulley));
  }

  Future<void> _choosePulley(double? pulley) async {
    FocusScope.of(context).unfocus();
    final chosen = pulley ?? await typePulley(context, current: _pulley);
    if (chosen == null || !mounted) return;
    setState(() => _pulley = chosen);
  }

  /// A plane with its name inside; the cursor says which one you are in.
  static InputDecoration _field(String label, String hint) {
    final border = UnderlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      borderSide: BorderSide.none,
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      counterText: '',
      border: border,
      enabledBorder: border,
      focusedBorder: border,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final formatters = ref.watch(formattersProvider);
    final usual = kUsualPulleys.contains(_pulley);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            autofocus: widget.machine == null,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              if (_problem != null) setState(() => _problem = null);
            },
            decoration: _field('Naam', 'Kabel bij het raam'),
          ),
          Reveal(
            child: switch (_problem) {
              final problem? => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  FieldError(problem),
                ],
              ),
              _ => null,
            },
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _setup,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: _field('Zo stel je het in', 'Zadel, hoogte of handvat'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text('Katrol', style: muted),
          ),
          const SizedBox(height: AppSpacing.sm),
          ChoiceBar<double?>(
            // Null is the one you type.
            values: const [...kUsualPulleys, null],
            selected: usual ? _pulley : null,
            onCard: true,
            label: (pulley) => switch (pulley) {
              1 => Formatters.pulleyName(1),
              final pulley? => Formatters.pulleyName(pulley).split(' ').last,
              null when usual => 'Andere',
              null => Formatters.pulleyName(_pulley).split(' ').last,
            },
            onChanged: _choosePulley,
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              '${formatters.weight(formatters.fromDisplayWeight(45))} op het '
              'toestel telt als '
              '${formatters.weight(formatters.fromDisplayWeight(45) / _pulley)}.',
              style: muted,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AskButton('Bewaren', onPressed: _save),
          if (widget.machine != null)
            AskButton(
              'Toestel verwijderen',
              weight: AskWeight.plainDanger,
              onPressed: () => Navigator.of(context).pop(const _Removed()),
            ),
        ],
      ),
    );
  }
}

/// Whether the numbers typed before were this stack's. Asked the first time a
/// machine or a pulley is chosen: later it is another machine, not a
/// correction of what was typed.
Future<bool> _numbersStand(
  BuildContext context,
  WidgetRef ref,
  ExerciseRow exercise,
  double pulley,
) async {
  if (exercise.pulley != null) return false;
  final before = await ref
      .read(databaseProvider)
      .workoutsDao
      .sessionsWithWeight(exercise.id, notOn: pulley);
  if (before == 0) return true;
  if (!context.mounted) return false;
  return askEarlierSessions(context, ref, exercise: exercise, pulley: pulley);
}

/// Changes what an exercise in the running session is on: one of its
/// machines, or only a pulley while it has none.
Future<void> changeMachine(
  BuildContext context,
  WidgetRef ref,
  WorkoutExerciseDetail detail, {
  bool pulleyFirst = true,
}) async {
  final db = ref.read(databaseProvider);
  final exercise = detail.exercise;
  final machines = await db.machinesDao.machinesOf(exercise.id);
  if (!context.mounted) return;

  if (machines.isEmpty && pulleyFirst) {
    final pulley = await pickPulley(
      context,
      current: detail.pulley,
      offerMachine: true,
    );
    if (pulley == null || !context.mounted) return;
    if (pulley != kNewMachine) {
      if (pulley == detail.pulley) return;
      final stand = await _numbersStand(context, ref, exercise, pulley);
      await db.workoutsDao.setPulley(
        detail.workoutExercise.id,
        pulley,
        numbersStand: stand,
      );
      return;
    }
  }

  final machine = await pickMachine(
    context,
    ref,
    exercise: exercise,
    currentId: detail.workoutExercise.machineId,
  );
  if (machine == null || !context.mounted) return;
  final stand = await _numbersStand(context, ref, exercise, machine.pulley);
  await db.machinesDao.choose(
    detail.workoutExercise.id,
    machine.id,
    numbersStand: stand,
  );
}

/// The same for what [exercise] is usually on, outside a session.
Future<void> changeUsualMachine(
  BuildContext context,
  WidgetRef ref,
  ExerciseRow exercise,
) async {
  final db = ref.read(databaseProvider);
  final machines = await db.machinesDao.machinesOf(exercise.id);
  if (!context.mounted) return;
  if (machines.isNotEmpty) {
    final machine = await pickMachine(
      context,
      ref,
      exercise: exercise,
      currentId: exercise.machineId,
    );
    if (machine == null || !context.mounted) return;
    await useMachine(context, ref, exercise: exercise, machine: machine);
    return;
  }

  final pulley = await pickPulley(context, current: exercise.usualPulley);
  if (pulley == null || pulley == exercise.usualPulley || !context.mounted) {
    return;
  }
  final before = await db.workoutsDao.sessionsWithWeight(
    exercise.id,
    notOn: pulley,
  );
  if (!context.mounted) return;
  // Never done: the weights in its routines are what a stack said.
  final stand =
      before == 0 ||
      await askEarlierSessions(
        context,
        ref,
        exercise: exercise,
        pulley: pulley,
      );
  await db.workoutsDao.setUsualPulley(exercise.id, pulley, numbersStand: stand);
}

/// Makes [machine] the one [exercise] is on next time.
Future<void> useMachine(
  BuildContext context,
  WidgetRef ref, {
  required ExerciseRow exercise,
  required ExerciseMachineRow machine,
}) async {
  final stand = await _numbersStand(context, ref, exercise, machine.pulley);
  await ref
      .read(databaseProvider)
      .machinesDao
      .setUsual(exercise.id, machine.id, numbersStand: stand);
}
