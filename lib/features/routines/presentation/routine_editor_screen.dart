import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/progression.dart';
import '../../../core/calc/set_numbering.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/colour_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/add_row.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/drop_line.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/reorderable_cards.dart';
import '../../../core/widgets/rows.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../exercises/presentation/exercise_library_screen.dart';
import '../../../core/widgets/set_columns.dart';
import '../domain/plan_summary.dart';
import 'coach_folder.dart';
import 'routine_providers.dart';
import '../../../core/widgets/appear.dart';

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

/// The set at [at] with the drops that hang from it (DECISIONS 382).
List<_DraftSet> _withDrops(_DraftExercise draft, int at) => [
  draft.sets[at],
  for (final i in dropsUnder(labelSets(draft.sets.map((s) => s.setType)), at))
    draft.sets[i],
];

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
  PlannedSet get planned => (
    type: setType,
    weightKg: weightKg,
    reps: reps,
    durationSeconds: durationSeconds,
    distanceM: distanceM,
  );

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
  final _nameFocus = FocusNode();
  bool _nameMissing = false;
  final List<_DraftExercise> _exercises = [];

  String? _folderId;

  /// Where the routine was when the editor opened. Moving it into the
  /// coach's folder asks first; it being there already does not.
  String? _startFolderId;
  int? _colorIndex;

  /// The one exercise whose sets are in sight; the others are a row each.
  _DraftExercise? _open;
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
    _nameFocus.dispose();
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
    _open = _exercises.firstOrNull;
  }

  // --- Editing --------------------------------------------------------------

  Future<void> _addExercises() async {
    final picked = await ExerciseLibraryScreen.pick(
      context,
      excludeIds: _exercises.map((e) => e.exercise.id).toSet(),
      title: 'Oefeningen toevoegen',
    );
    if (picked == null || picked.isEmpty) return;

    final dao = ref.read(databaseProvider).exercisesDao;
    await dao.settlePulleys(picked);
    final rows = await dao.getByIds(picked);
    final byId = {for (final r in rows) r.id: r};
    setState(() {
      for (final id in picked) {
        final row = byId[id];
        if (row == null) continue;
        final added = _DraftExercise(exercise: row);
        _exercises.add(added);
        // The first new one opens: its sets are what comes next.
        if (id == picked.first) _open = added;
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
    final dao = ref.read(databaseProvider).exercisesDao;
    await dao.settlePulleys(picked);
    final rows = await dao.getByIds(picked);
    if (rows.isEmpty) return;
    setState(() {
      final old = _exercises[index];
      final wasOpen = _open == old;
      _exercises[index] = _DraftExercise(
        exercise: rows.first,
        restSeconds: old.restSeconds,
        supersetGroup: old.supersetGroup,
        notes: old.notes,
        sets: old.sets,
      );
      if (wasOpen) _open = _exercises[index];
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

  Future<void> _editRest(_DraftExercise draft) async {
    final result = await showKeypadSheet(
      context: context,
      kind: KeypadFieldKind.duration,
      initialValue: KeypadValue.fromNumber(draft.restSeconds, decimals: 0),
      unitLabel: 'sec',
      title: 'Rust tussen sets',
    );
    if (result == null) return;
    setState(() => draft.restSeconds = result.intValue);
  }

  Future<void> _editNote(_DraftExercise draft) async {
    final note = await promptForText(
      context,
      title: 'Notitie',
      initialValue: draft.notes,
      maxLines: 3,
    );
    if (note == null) return;
    setState(() => draft.notes = note.trim().isEmpty ? null : note.trim());
  }

  ReorderSummary _summaryOf(
    _DraftExercise draft,
    Formatters formatters, {
    Widget? menu,
  }) {
    final group = draft.supersetGroup;
    return ReorderSummary(
      title: draft.exercise.name,
      subtitle: setsAndWeight([
        for (final set in draft.sets) set.planned,
      ], formatters.onPulley(draft.exercise.usualPulley)),
      accent: group == null
          ? null
          : AppColors.supersets[group % AppColors.supersets.length],
      trailing: menu,
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      // At the name itself, wherever in the list you are.
      setState(() => _nameMissing = true);
      _nameFocus.requestFocus();
      return;
    }
    if (_exercises.isEmpty) {
      showMessage(context, MessageKind.info, 'Voeg minstens een oefening toe');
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
      showMessage(
        context,
        MessageKind.failed,
        'Bewaren lukte niet',
        detail: '$error',
        retry: _save,
      );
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
        title: Text(widget.routineId == null ? 'Nieuw' : 'Bewerken'),
        titleSpacing: 0,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, AppSpacing.minTouch),
            ),
            onPressed: _saving ? null : _save,
            child: const Text('Opslaan'),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      // The same cards as a running session's, put in order the same way.
      body: ReorderableCards(
        header: _Header(
          nameController: _nameController,
          nameFocus: _nameFocus,
          nameMissing: _nameMissing,
          onName: () {
            if (_nameMissing) setState(() => _nameMissing = false);
          },
          notesController: _notesController,
          folders: folders,
          folderId: _folderId,
          onFolder: (value) => _pickFolder(value, folders),
          colorIndex: _colorIndex,
          onColour: (value) => setState(() => _colorIndex = value),
          count: _exercises.length,
        ),
        itemCount: _exercises.length,
        // The draft itself, not its place: the same exercise can be in a
        // routine twice, and a key that holds the position changes with it.
        keyOf: (index) => ObjectKey(_exercises[index]),
        itemPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        onReorder: (from, to) => setState(() {
          final item = _exercises.removeAt(from);
          _exercises.insert(to, item);
        }),
        summaryOf: (index) => _summaryOf(_exercises[index], formatters),
        cardBuilder: (context, index, handle) {
          final draft = _exercises[index];
          final menu = _ExerciseMenu(
            grouped: draft.supersetGroup != null,
            canSuperset: index + 1 < _exercises.length,
            onRemove: () => setState(() {
              _exercises.removeAt(index);
              if (_open == draft) _open = null;
              _dropLoneSupersets();
            }),
            onReplace: () => _replaceExercise(index),
            onToggleSuperset: () => _toggleSuperset(index),
            onRest: () => _editRest(draft),
            onNote: () => _editNote(draft),
          );
          if (_open != draft) {
            return FoldedCard(
              summary: _summaryOf(draft, formatters, menu: menu),
              handle: handle,
              onTap: () => setState(() => _open = draft),
            );
          }
          return _ExerciseEditorCard(
            handle: handle,
            menu: menu,
            onFold: () => setState(() => _open = null),
            draft: draft,
            formatters: formatters.onPulley(draft.exercise.usualPulley),
            onAddSet: () => setState(() {
              final last = draft.sets
                  .where((s) => s.setType != SetType.drop)
                  .lastOrNull;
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
              final gone = _withDrops(draft, setIndex);
              draft.sets.removeWhere(gone.contains);
              if (draft.sets.isEmpty) draft.sets.add(_DraftSet());
            }),
            onEditValue: (set, kind) => _editSetValue(
              set,
              kind,
              formatters.onPulley(draft.exercise.usualPulley),
            ),
            onSetType: (set, type) => setState(() {
              // Nothing hangs from a warm-up: its drops become sets.
              if (type == SetType.warmup) {
                for (final drop in _withDrops(
                  draft,
                  draft.sets.indexOf(set),
                ).skip(1)) {
                  drop.setType = SetType.normal;
                }
              }
              set.setType = type;
            }),
            onAddDrop: (set) => setState(() {
              final family = _withDrops(draft, draft.sets.indexOf(set));
              final above = family.last;
              draft.sets.insert(
                draft.sets.indexOf(above) + 1,
                _DraftSet(
                  setType: SetType.drop,
                  reps: above.reps,
                  durationSeconds: above.durationSeconds,
                  distanceM: above.distanceM,
                  weightKg: above.weightKg == null
                      ? null
                      : dropWeight(
                          above.weightKg!,
                          defaultWeightStep(
                            ExerciseCategory.fromWire(draft.exercise.category),
                            pulley: draft.exercise.usualPulley,
                          ),
                        ),
                ),
              );
            }),
            onRest: () => _editRest(draft),
          );
        },
        footer: Padding(
          // Room under the button, so the last card can come up from
          // behind the keyboard and the navigation bar.
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg + 120,
          ),
          child: AddRow(label: 'Oefening toevoegen', onPressed: _addExercises),
        ),
      ),
    );
  }
}

class _Header extends StatefulWidget {
  const _Header({
    required this.nameController,
    required this.nameFocus,
    required this.nameMissing,
    required this.onName,
    required this.notesController,
    required this.folders,
    required this.folderId,
    required this.onFolder,
    required this.colorIndex,
    required this.onColour,
    required this.count,
  });

  final TextEditingController nameController;
  final FocusNode nameFocus;
  final bool nameMissing;

  /// The name changed.
  final VoidCallback onName;
  final TextEditingController notesController;
  final List<RoutineFolderRow> folders;
  final String? folderId;
  final ValueChanged<String?> onFolder;
  final int? colorIndex;
  final ValueChanged<int?> onColour;

  /// How many exercises there are.
  final int count;

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  bool _colours = false;

  Future<void> _note() async {
    final note = await promptForText(
      context,
      title: 'Notitie',
      initialValue: widget.notesController.text,
      maxLines: 4,
    );
    if (note == null || !mounted) return;
    setState(() => widget.notesController.text = note.trim());
  }

  Future<void> _folder() async {
    final picked = await pickFolder(
      context,
      current: widget.folderId,
      folders: widget.folders,
    );
    if (picked != null) widget.onFolder(picked.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final line = UnderlineInputBorder(
      borderSide: BorderSide(color: AppColors.edgeOf(context)),
    );
    final note = widget.notesController.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.sm,
            kPageInset,
            AppSpacing.lg,
          ),
          child: Semantics(
            label: 'Naam',
            child: TextField(
              controller: widget.nameController,
              focusNode: widget.nameFocus,
              onChanged: (_) => widget.onName(),
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.text,
              minLines: 1,
              maxLines: 2,
              style: theme.textTheme.headlineMedium,
              decoration: InputDecoration(
                filled: false,
                hintText: 'Naam',
                error: widget.nameMissing
                    ? const FieldError('Geef de routine een naam')
                    : null,
                hintStyle: theme.textTheme.headlineMedium?.copyWith(
                  color: muted,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.sm,
                ),
                border: line,
                enabledBorder: line,
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: theme.colorScheme.onSurface,
                    width: 2,
                  ),
                ),
                suffixIcon: ExcludeSemantics(
                  child: IconButton(
                    onPressed: widget.nameFocus.requestFocus,
                    icon: Icon(Icons.edit_outlined, size: 20, color: muted),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: RowList(
              inset: 0,
              children: [
                Column(
                  children: [
                    _ChoiceRow(
                      label: 'Kleur',
                      value: ColourDot(colorIndex: widget.colorIndex, size: 22),
                      icon: _colours ? Icons.expand_less : Icons.expand_more,
                      expanded: _colours,
                      onTap: () => setState(() => _colours = !_colours),
                    ),
                    AnimatedSize(
                      duration: AppMotion.of(context, AppMotion.move),
                      curve: AppMotion.moveCurve,
                      alignment: Alignment.topCenter,
                      child: !_colours
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.sm,
                                0,
                                AppSpacing.sm,
                                AppSpacing.md,
                              ),
                              child: ColourPicker(
                                selected: widget.colorIndex,
                                onChanged: widget.onColour,
                                name: widget.nameController.text,
                              ),
                            ),
                    ),
                  ],
                ),
                if (widget.folders.isNotEmpty)
                  _ChoiceRow(
                    label: 'Map',
                    // An id that is not in the list is a folder that was
                    // deleted while this editor was open; the routines in it
                    // moved to the top level, so that is what this says
                    // rather than throwing.
                    value: _RowText(
                      widget.folders
                              .where((f) => f.id == widget.folderId)
                              .map((f) => f.name)
                              .firstOrNull ??
                          'Geen map',
                    ),
                    icon: Icons.expand_more,
                    onTap: _folder,
                  ),
                _ChoiceRow(
                  label: 'Notitie',
                  value: _RowText(note.isEmpty ? 'Toevoegen' : note),
                  icon: Icons.chevron_right,
                  onTap: _note,
                ),
              ],
            ),
          ),
        ),
        SectionHeader(
          'Oefeningen',
          note: widget.count == 0 ? null : '${widget.count}',
        ),
      ],
    );
  }
}

class _RowText extends StatelessWidget {
  const _RowText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.end,
    style: Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  );
}

/// One thing you can set about the routine: its name on the left, what it is
/// now on the right.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.expanded,
  });

  final String label;
  final Widget value;
  final IconData icon;
  final VoidCallback onTap;

  /// For the one that unfolds in place.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Text(label, style: theme.textTheme.bodyMedium),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Align(alignment: Alignment.centerRight, child: value),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(icon, size: 22, color: theme.colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseMenu extends StatelessWidget {
  const _ExerciseMenu({
    required this.grouped,
    required this.canSuperset,
    required this.onRemove,
    required this.onReplace,
    required this.onToggleSuperset,
    required this.onRest,
    required this.onNote,
  });

  final bool grouped;
  final bool canSuperset;
  final VoidCallback onRemove;
  final VoidCallback onReplace;
  final VoidCallback onToggleSuperset;
  final VoidCallback onRest;
  final VoidCallback onNote;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    popUpAnimationStyle: AppMotion.popup,
    onSelected: (value) => switch (value) {
      'rest' => onRest(),
      'note' => onNote(),
      'replace' => onReplace(),
      'superset' => onToggleSuperset(),
      'remove' => onRemove(),
      _ => null,
    },
    itemBuilder: (context) => [
      menuItem(
        value: 'rest',
        icon: Icons.timer_outlined,
        label: 'Rusttimer instellen',
      ),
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
      if (canSuperset || grouped)
        menuItem(
          value: 'superset',
          icon: grouped ? Icons.link_off : Icons.link,
          label: grouped ? 'Superset opheffen' : 'Superset met volgende',
        ),
      menuLine(context),
      menuItem(
        value: 'remove',
        icon: Icons.delete_outline,
        label: 'Verwijderen',
        destructive: true,
      ),
    ],
  );
}

class _ExerciseEditorCard extends StatelessWidget {
  const _ExerciseEditorCard({
    required this.handle,
    required this.menu,
    required this.onFold,
    required this.draft,
    required this.formatters,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onEditValue,
    required this.onSetType,
    required this.onAddDrop,
    required this.onRest,
  });

  /// What picks the card up to put it somewhere else.
  final Widget handle;
  final Widget menu;

  /// Back to a row, by its name.
  final VoidCallback onFold;
  final _DraftExercise draft;
  final Formatters formatters;
  final VoidCallback onAddSet;
  final ValueChanged<int> onRemoveSet;
  final void Function(_DraftSet, KeypadFieldKind) onEditValue;
  final void Function(_DraftSet, SetType) onSetType;
  final ValueChanged<_DraftSet> onAddDrop;
  final VoidCallback onRest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final small = theme.textTheme.bodySmall?.copyWith(color: muted);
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
    final labels = labelSets(draft.sets.map((s) => s.setType)).toList();

    return AppCard(
      borderColor: groupColor,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: AppSpacing.xs),
              handle,
              Expanded(
                child: InkWell(
                  onTap: onFold,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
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
                            style: small?.copyWith(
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
              const SizedBox(width: 2),
            ],
          ),
          Reveal(
            child: draft.notes != null
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Text(draft.notes!, style: small),
                  )
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: _setColumn(context, labels),
                      child: ColumnLabel('Set', style: small),
                    ),
                    for (final kind in columns)
                      Expanded(
                        child: ColumnLabel(
                          columnLabel(kind, formatters),
                          style: small,
                        ),
                      ),
                    const SizedBox(width: AppSpacing.minTouch),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                MovingRows(
                  items: draft.sets,
                  idOf: (set) => set,
                  builder: (context, i, set) => _SetRow(
                    label: labels[i],
                    setWidth: _setColumn(context, labels),
                    set: set,
                    columns: columns,
                    formatters: formatters,
                    onEditValue: (kind) => onEditValue(set, kind),
                    onRemove: () => onRemoveSet(i),
                    onSetType: (type) => onSetType(set, type),
                    onAddDrop: () => onAddDrop(set),
                  ),
                ),
                // Under each other where large letters leave no room.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: onAddSet,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                      ),
                      child: const Text('Set toevoegen'),
                    ),
                    TextButton(
                      onPressed: onRest,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        foregroundColor: muted,
                        textStyle: theme.textTheme.bodyMedium,
                      ),
                      child: Text(
                        draft.restSeconds == null
                            ? 'Rust instellen'
                            : 'Rust ${draft.restSeconds} sec',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Room for the number, and for the line with "Drop" where one hangs.
double _setColumn(BuildContext context, List<SetLabel> labels) =>
    labels.any((l) => l.isDrop)
    ? 28 + MediaQuery.textScalerOf(context).scale(36)
    : 40;

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.setWidth,
    required this.onAddDrop,
    required this.label,
    required this.set,
    required this.columns,
    required this.formatters,
    required this.onEditValue,
    required this.onRemove,
    required this.onSetType,
  });

  final double setWidth;
  final VoidCallback onAddDrop;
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
    Future<void> choose() async {
      final type = await pickSetType(
        context,
        current: set.setType,
        name: setName(label),
        onAddDrop: onAddDrop,
      );
      if (type != null && type != set.setType) onSetType(type);
    }

    final text = Text(
      label.text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: setTypeColor(context, set.setType),
        fontWeight: FontWeight.w600,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: setWidth,
            child: Semantics(
              label: 'Set ${label.text}, type ${set.setType.label}',
              button: true,
              child: InkWell(
                // Exactly the same gesture as in a running session, so a
                // warm-up can be baked into the template.
                onTap: choose,
                onLongPress: choose,
                child: SizedBox(
                  height: AppSpacing.minTouch,
                  // The number stays where the line leaves it.
                  child: Row(
                    children: [
                      if (label.isDrop) ...[
                        SizedBox(
                          width: 24,
                          child: DropLine(
                            first: label.dropIndex == 0,
                            // With the room between two rows.
                            rowHeight: AppSpacing.minTouch + 12,
                            stem: setWidth > 40 ? 14 : 8,
                          ),
                        ),
                        const SizedBox(width: 4),
                        text,
                      ] else
                        SizedBox(
                          width: setWidth > 40 ? 28 : 40,
                          child: Center(child: text),
                        ),
                    ],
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
            width: AppSpacing.minTouch,
            child: IconButton(
              tooltip: label.isDrop ? 'Drop verwijderen' : 'Set verwijderen',
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 20),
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
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: SizedBox(
            height: AppSpacing.minTouch,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: rowValueStyle(context)
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
