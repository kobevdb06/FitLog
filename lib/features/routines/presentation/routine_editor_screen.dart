import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/set_numbering.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/colour_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/reorderable_cards.dart';
import '../../../core/widgets/rows.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../exercises/presentation/exercise_library_screen.dart';
import '../../workout/domain/set_columns.dart';
import 'coach_folder.dart';
import 'routine_providers.dart';

/// One exercise while the routine is being edited.
class _DraftExercise {
  _DraftExercise({
    required this.exercise,
    this.restSeconds,
    this.supersetGroup,
    this.notes,
    List<_DraftSet>? sets,
  }) : sets = sets ?? [_DraftSet()];

  final ExerciseRow exercise;
  int? restSeconds;
  int? supersetGroup;
  String? notes;
  List<_DraftSet> sets;
}

class _DraftSet {
  _DraftSet({
    this.setType = SetType.normal,
    this.reps,
    this.weightKg,
    this.durationSeconds,
    this.distanceM,
  });

  SetType setType;
  int? reps;
  double? weightKg;
  int? durationSeconds;
  double? distanceM;

  /// What the column rule needs to see of this set.
  SetValues get values => (
    weightKg: weightKg,
    reps: reps,
    durationSeconds: durationSeconds,
    distanceM: distanceM,
    // A routine plans what to do, not how hard it felt afterwards.
    rpe: null,
  );
}

/// Building and changing a routine: order, sets, targets, rest and supersets.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({super.key, this.routineId, this.folderId});

  final String? routineId;
  final String? folderId;

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();
  final List<_DraftExercise> _exercises = [];

  String? _folderId;

  /// Where the routine was when the editor opened. Moving it into the
  /// coach's folder asks first; it being there already does not.
  String? _startFolderId;
  int? _colorIndex;
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _folderId = widget.folderId;
    _startFolderId = widget.folderId;
    if (widget.routineId == null) {
      _loaded = true;
      _nameController.text = 'Nieuwe routine';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// A folder picked in the header. Into the coach's folder only after the
  /// question, unless the routine was there already.
  Future<void> _pickFolder(
    String? folderId,
    List<RoutineFolderRow> folders,
  ) async {
    final toCoach = folders.any((f) => f.isCoach && f.id == folderId);
    if (toCoach && folderId != _startFolderId) {
      final ok = await confirmHandToCoach(
        context,
        routineName: _nameController.text,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _folderId = folderId);
  }

  void _prefill(RoutineDetail detail) {
    if (_loaded) return;
    _loaded = true;
    _nameController.text = detail.routine.name;
    _notesController.text = detail.routine.notes ?? '';
    _folderId = detail.routine.folderId;
    _startFolderId = detail.routine.folderId;
    _colorIndex = detail.routine.colorIndex;
    _exercises.addAll(
      detail.exercises.map(
        (e) => _DraftExercise(
          exercise: e.exercise,
          restSeconds: e.routineExercise.restSeconds,
          supersetGroup: e.routineExercise.supersetGroup,
          notes: e.routineExercise.notes,
          sets: e.sets
              .map(
                (s) => _DraftSet(
                  setType: SetType.fromWire(s.setType),
                  reps: s.targetReps,
                  weightKg: s.targetWeightKg,
                  durationSeconds: s.targetDurationSeconds,
                  distanceM: s.targetDistanceM,
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  // --- Editing --------------------------------------------------------------

  Future<void> _addExercises() async {
    final picked = await ExerciseLibraryScreen.pick(
      context,
      excludeIds: _exercises.map((e) => e.exercise.id).toSet(),
      title: 'Oefeningen toevoegen',
    );
    if (picked == null || picked.isEmpty) return;

    final rows = await ref.read(databaseProvider).exercisesDao.getByIds(picked);
    final byId = {for (final r in rows) r.id: r};
    setState(() {
      for (final id in picked) {
        final row = byId[id];
        if (row != null) _exercises.add(_DraftExercise(exercise: row));
      }
    });
  }

  Future<void> _replaceExercise(int index) async {
    final picked = await ExerciseLibraryScreen.pick(
      context,
      single: true,
      title: 'Vervangen door',
      replacingId: _exercises[index].exercise.id,
      // Not one that is in the routine already: it was there twice
      // (DECISIONS 286).
      excludeIds: _exercises.map((e) => e.exercise.id).toSet(),
    );
    if (picked == null || picked.isEmpty) return;
    final rows = await ref.read(databaseProvider).exercisesDao.getByIds(picked);
    if (rows.isEmpty) return;
    setState(() {
      final old = _exercises[index];
      _exercises[index] = _DraftExercise(
        exercise: rows.first,
        restSeconds: old.restSeconds,
        supersetGroup: old.supersetGroup,
        notes: old.notes,
        sets: old.sets,
      );
    });
  }

  /// A superset with one exercise left in it is none: taking one out left
  /// the other marked, with nothing to alternate with (DECISIONS 286).
  void _dropLoneSupersets() {
    final counts = <int, int>{};
    for (final e in _exercises) {
      if (e.supersetGroup case final group?) {
        counts[group] = (counts[group] ?? 0) + 1;
      }
    }
    for (final e in _exercises) {
      if (counts[e.supersetGroup] == 1) e.supersetGroup = null;
    }
  }

  /// Groups this exercise with the one below it. Reusing the lowest free group
  /// number keeps the letters stable as A, B, C.
  void _toggleSuperset(int index) {
    setState(() {
      final current = _exercises[index];
      if (current.supersetGroup != null) {
        current.supersetGroup = null;
        _dropLoneSupersets();
        return;
      }
      if (index + 1 >= _exercises.length) return;

      final next = _exercises[index + 1];
      final group =
          next.supersetGroup ??
          () {
            final used = _exercises
                .map((e) => e.supersetGroup)
                .whereType<int>()
                .toSet();
            var candidate = 0;
            while (used.contains(candidate)) {
              candidate++;
            }
            return candidate;
          }();
      current.supersetGroup = group;
      next.supersetGroup = group;
    });
  }

  /// Types the target for one column of one set.
  ///
  /// Which columns exist depends on the exercise, the same way it does in a
  /// running session: kilograms and reps for anything you load, a time for a
  /// hold, a distance and a time for a run.
  Future<void> _editSetValue(
    _DraftSet set,
    KeypadFieldKind kind,
    Formatters formatters,
  ) async {
    final initial = switch (kind) {
      KeypadFieldKind.weight => KeypadValue.fromNumber(
        set.weightKg == null ? null : formatters.toDisplayWeight(set.weightKg!),
      ),
      KeypadFieldKind.reps => KeypadValue.fromNumber(set.reps, decimals: 0),
      KeypadFieldKind.duration => KeypadValue.fromNumber(
        set.durationSeconds,
        decimals: 0,
      ),
      KeypadFieldKind.distance => KeypadValue.fromNumber(
        set.distanceM == null
            ? null
            : formatters.toDisplayDistance(set.distanceM!),
      ),
      // A routine has no RPE target; the rule never asks for this column.
      KeypadFieldKind.rpe => KeypadValue.fromNumber(null),
    };

    final result = await showKeypadSheet(
      context: context,
      kind: kind,
      initialValue: initial,
      unitLabel: switch (kind) {
        KeypadFieldKind.weight => formatters.weightUnitLabel,
        KeypadFieldKind.distance => formatters.distanceUnitLabel,
        KeypadFieldKind.duration => 'sec',
        _ => null,
      },
      title: switch (kind) {
        KeypadFieldKind.weight => 'Doelgewicht',
        KeypadFieldKind.reps => 'Doelreps',
        KeypadFieldKind.duration => 'Doeltijd',
        KeypadFieldKind.distance => 'Doelafstand',
        KeypadFieldKind.rpe => 'Doel-RPE',
      },
      steps:
          kind == KeypadFieldKind.weight &&
              formatters.weightUnit == WeightUnit.lb
          ? const [2.5, 5, 10]
          : null,
    );
    if (result == null) return;

    setState(() {
      switch (kind) {
        case KeypadFieldKind.weight:
          final value = result.number;
          set.weightKg = value == null
              ? null
              : formatters.fromDisplayWeight(value);
        case KeypadFieldKind.reps:
          set.reps = result.intValue;
        case KeypadFieldKind.duration:
          set.durationSeconds = result.intValue;
        case KeypadFieldKind.distance:
          final value = result.number;
          set.distanceM = value == null
              ? null
              : formatters.fromDisplayDistance(value);
        case KeypadFieldKind.rpe:
          break;
      }
    });
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'Geef de routine een naam.', isError: true);
      return;
    }
    if (_exercises.isEmpty) {
      showSnack(context, 'Voeg minstens een oefening toe.', isError: true);
      return;
    }

    setState(() => _saving = true);
    final draft = RoutineDraft(
      name: name,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      folderId: _folderId,
      colorIndex: _colorIndex,
      exercises: _exercises
          .map(
            (e) => RoutineExerciseDraft(
              exerciseId: e.exercise.id,
              restSeconds: e.restSeconds,
              supersetGroup: e.supersetGroup,
              notes: e.notes,
              sets: e.sets
                  .map(
                    (s) => RoutineSetDraft(
                      setType: s.setType,
                      targetReps: s.reps,
                      targetWeightKg: s.weightKg,
                      targetDurationSeconds: s.durationSeconds,
                      targetDistanceM: s.distanceM,
                    ),
                  )
                  .toList(),
            ),
          )
          .toList(),
    );

    final actions = ref.read(routineActionsProvider);
    try {
      if (widget.routineId == null) {
        await actions.create(draft);
      } else {
        await actions.update(widget.routineId!, draft);
      }
    } on Object catch (error) {
      // Said, and the button back: it stayed "bezig" for good (DECISIONS
      // 286).
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Bewaren lukte niet: $error', isError: true);
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final formatters = ref.watch(formattersProvider);
    final folders = visibleFolders(
      ref.watch(routineFoldersProvider).value ?? const [],
      coach: ref.watch(coachEnabledProvider),
    );

    if (widget.routineId != null) {
      final detail = ref.watch(routineDetailProvider(widget.routineId!)).value;
      if (detail != null) _prefill(detail);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Routine'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Opslaan'),
          ),
        ],
      ),
      // The same cards as a running session's, put in order the same way.
      body: ReorderableCards(
        header: _Header(
          nameController: _nameController,
          notesController: _notesController,
          folders: folders,
          folderId: _folderId,
          onFolder: (value) => _pickFolder(value, folders),
          colorIndex: _colorIndex,
          onColour: (value) => setState(() => _colorIndex = value),
        ),
        itemCount: _exercises.length,
        // The draft itself, not its place: the same exercise can be in a
        // routine twice, and a key that holds the position changes with it.
        keyOf: (index) => ObjectKey(_exercises[index]),
        itemPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        onReorder: (from, to) => setState(() {
          final item = _exercises.removeAt(from);
          _exercises.insert(to, item);
        }),
        summaryOf: (index) {
          final draft = _exercises[index];
          final group = draft.supersetGroup;
          return ReorderSummary(
            leading: ExerciseAvatar(exercise: draft.exercise, size: 32),
            title: draft.exercise.name,
            subtitle: Formatters.amount(draft.sets.length, 'set', 'sets'),
            accent: group == null
                ? null
                : AppColors.supersets[group % AppColors.supersets.length],
          );
        },
        cardBuilder: (context, index, handle) {
          final draft = _exercises[index];
          return _ExerciseEditorCard(
            handle: handle,
            draft: draft,
            formatters: formatters,
            canSuperset: index + 1 < _exercises.length,
            onRemove: () => setState(() {
              _exercises.removeAt(index);
              _dropLoneSupersets();
            }),
            onReplace: () => _replaceExercise(index),
            onToggleSuperset: () => _toggleSuperset(index),
            onAddSet: () => setState(() {
              final last = draft.sets.isEmpty ? null : draft.sets.last;
              draft.sets.add(
                _DraftSet(
                  reps: last?.reps,
                  weightKg: last?.weightKg,
                  durationSeconds: last?.durationSeconds,
                  distanceM: last?.distanceM,
                ),
              );
            }),
            onRemoveSet: (setIndex) => setState(() {
              draft.sets.removeAt(setIndex);
              if (draft.sets.isEmpty) draft.sets.add(_DraftSet());
            }),
            onEditValue: (set, kind) => _editSetValue(set, kind, formatters),
            onSetType: (set, type) => setState(() => set.setType = type),
            onRest: () async {
              final result = await showKeypadSheet(
                context: context,
                kind: KeypadFieldKind.duration,
                initialValue: KeypadValue.fromNumber(
                  draft.restSeconds,
                  decimals: 0,
                ),
                unitLabel: 'sec',
                title: 'Rust tussen sets',
              );
              if (result == null) return;
              setState(() => draft.restSeconds = result.intValue);
            },
            onNote: () async {
              final note = await promptForText(
                context,
                title: 'Notitie',
                initialValue: draft.notes,
                maxLines: 3,
              );
              if (note == null) return;
              setState(
                () => draft.notes = note.trim().isEmpty ? null : note.trim(),
              );
            },
          );
        },
        footer: Padding(
          // Room under the button, so the last card can come up from
          // behind the keyboard and the navigation bar.
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.lg + 120,
          ),
          child: OutlinedButton.icon(
            onPressed: _addExercises,
            icon: const Icon(Icons.add),
            label: const Text('Oefening toevoegen'),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.nameController,
    required this.notesController,
    required this.folders,
    required this.folderId,
    required this.onFolder,
    required this.colorIndex,
    required this.onColour,
  });

  final TextEditingController nameController;
  final TextEditingController notesController;
  final List<RoutineFolderRow> folders;
  final String? folderId;
  final ValueChanged<String?> onFolder;
  final int? colorIndex;
  final ValueChanged<int?> onColour;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          TextField(
            controller: nameController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Naam'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: notesController,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Notitie'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Loose(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Kleur',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ColourPicker(selected: colorIndex, onChanged: onColour),
          if (folders.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            PickerField(
              label: 'Map',
              leading: Icon(
                folders.any((f) => f.id == folderId)
                    ? Icons.folder_outlined
                    : Icons.folder_off_outlined,
              ),
              // An id that is not in the list is a folder that was deleted
              // while this editor was open; the routines in it moved to the
              // top level, so that is what this says rather than throwing.
              text:
                  folders
                      .where((f) => f.id == folderId)
                      .map((f) => f.name)
                      .firstOrNull ??
                  'Geen map',
              muted: !folders.any((f) => f.id == folderId),
              onTap: () async {
                final picked = await pickFolder(
                  context,
                  current: folderId,
                  folders: folders,
                );
                if (picked != null) onFolder(picked.id);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ExerciseEditorCard extends StatelessWidget {
  const _ExerciseEditorCard({
    required this.handle,
    required this.draft,
    required this.formatters,
    required this.canSuperset,
    required this.onRemove,
    required this.onReplace,
    required this.onToggleSuperset,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onEditValue,
    required this.onSetType,
    required this.onRest,
    required this.onNote,
  });

  /// What picks the card up to put it somewhere else.
  final Widget handle;
  final _DraftExercise draft;
  final Formatters formatters;
  final bool canSuperset;
  final VoidCallback onRemove;
  final VoidCallback onReplace;
  final VoidCallback onToggleSuperset;
  final VoidCallback onAddSet;
  final ValueChanged<int> onRemoveSet;
  final void Function(_DraftSet, KeypadFieldKind) onEditValue;
  final void Function(_DraftSet, SetType) onSetType;
  final VoidCallback onRest;
  final VoidCallback onNote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final group = draft.supersetGroup;
    final groupColor = group == null
        ? null
        : AppColors.supersets[group % AppColors.supersets.length];
    // The same rule the running session uses, so a routine can only aim at
    // what you will actually be able to log.
    final columns = setColumnsFor(
      ExerciseCategory.fromWire(draft.exercise.category),
      draft.sets.map((s) => s.values),
    );

    return AppCard(
      borderColor: groupColor,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
              0,
            ),
            child: Row(
              children: [
                handle,
                ExerciseAvatar(exercise: draft.exercise, size: 32),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        draft.exercise.name,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (group != null)
                        Text(
                          'Superset ${String.fromCharCode(65 + group)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: groupColor,
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) => switch (value) {
                    'rest' => onRest(),
                    'note' => onNote(),
                    'replace' => onReplace(),
                    'superset' => onToggleSuperset(),
                    'remove' => onRemove(),
                    _ => null,
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'rest',
                      child: Text('Rusttimer instellen'),
                    ),
                    const PopupMenuItem(value: 'note', child: Text('Notitie')),
                    const PopupMenuItem(
                      value: 'replace',
                      child: Text('Oefening vervangen'),
                    ),
                    if (canSuperset || group != null)
                      PopupMenuItem(
                        value: 'superset',
                        child: Text(
                          group == null
                              ? 'Superset met volgende'
                              : 'Superset opheffen',
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Verwijderen'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (draft.notes != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                draft.notes!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 36,
                      child: ColumnLabel(
                        'Set',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        alignment: AlignmentDirectional.centerStart,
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
                    const SizedBox(width: 40),
                  ],
                ),
                for (var i = 0; i < draft.sets.length; i++)
                  _SetRow(
                    label: labelSets(draft.sets.map((s) => s.setType))[i],
                    set: draft.sets[i],
                    columns: columns,
                    formatters: formatters,
                    onEditValue: (kind) => onEditValue(draft.sets[i], kind),
                    onRemove: () => onRemoveSet(i),
                    onSetType: (type) => onSetType(draft.sets[i], type),
                  ),
                TextButton.icon(
                  onPressed: onAddSet,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Set toevoegen'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.label,
    required this.set,
    required this.columns,
    required this.formatters,
    required this.onEditValue,
    required this.onRemove,
    required this.onSetType,
  });

  final SetLabel label;
  final _DraftSet set;
  final List<KeypadFieldKind> columns;
  final Formatters formatters;
  final ValueChanged<KeypadFieldKind> onEditValue;
  final VoidCallback onRemove;
  final ValueChanged<SetType> onSetType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Semantics(
              label: 'Set ${label.text}, type ${set.setType.label}',
              button: true,
              child: InkWell(
                // Exactly the same gesture as in a running session, so a
                // warm-up can be baked into the template.
                onTap: () async {
                  final type = await pickSetType(context, current: set.setType);
                  if (type != null && type != set.setType) onSetType(type);
                },
                onLongPress: () async {
                  final type = await pickSetType(context, current: set.setType);
                  if (type != null && type != set.setType) onSetType(type);
                },
                child: SizedBox(
                  height: AppSpacing.minTouch,
                  child: Center(
                    child: Text(
                      label.text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: setTypeColor(context, set.setType),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          for (final kind in columns)
            Expanded(
              child: _ValueCell(
                text: _targetText(kind, set, formatters),
                onTap: () => onEditValue(kind),
              ),
            ),
          SizedBox(
            width: 40,
            child: IconButton(
              tooltip: 'Set verwijderen',
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// What one target cell shows, or a dash when nothing is aimed at.
String _targetText(
  KeypadFieldKind kind,
  _DraftSet set,
  Formatters formatters,
) => switch (kind) {
  KeypadFieldKind.weight =>
    set.weightKg == null ? '-' : formatters.weightValue(set.weightKg),
  KeypadFieldKind.reps => set.reps?.toString() ?? '-',
  KeypadFieldKind.duration =>
    set.durationSeconds == null
        ? '-'
        : Formatters.duration(set.durationSeconds!),
  KeypadFieldKind.distance =>
    set.distanceM == null ? '-' : formatters.distanceValue(set.distanceM),
  KeypadFieldKind.rpe => '-',
};

class _ValueCell extends StatelessWidget {
  const _ValueCell({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: SizedBox(
            height: AppSpacing.minTouch,
            child: Center(child: Text(text, style: theme.textTheme.bodyLarge)),
          ),
        ),
      ),
    );
  }
}
