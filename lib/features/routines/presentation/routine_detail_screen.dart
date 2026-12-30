import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/routine_time.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/calc/set_numbering.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../share/presentation/share_routine_screen.dart';
import '../../../core/widgets/set_columns.dart';
import '../../workout/presentation/set_table.dart';
import '../domain/plan_summary.dart';
import 'coach_folder.dart';
import 'favourite_star.dart';
import 'routine_providers.dart';
import 'routine_start.dart';
import '../../../core/widgets/appear.dart';

/// One routine with its planned sets, and the button that turns it into a
/// running session.
class RoutineDetailScreen extends ConsumerWidget {
  const RoutineDetailScreen({super.key, required this.routineId});

  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(routineDetailProvider(routineId));
    final formatters = ref.watch(formattersProvider);
    final folders = ref.watch(routineFoldersProvider).value ?? const [];
    final versions = ref.watch(routineVersionsProvider(routineId)).value;
    final forCoach = folders.any(
      (f) => f.isCoach && f.id == detail.value?.routine.folderId,
    );

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (detail.value != null)
            FavouriteStar(routine: detail.value!.routine),
          PopupMenuButton<String>(
            popUpAnimationStyle: AppMotion.popup,
            onSelected: (value) => _onMenu(context, ref, value),
            itemBuilder: (context) => [
              menuItem(
                value: 'edit',
                icon: Icons.edit_outlined,
                label: 'Bewerken',
              ),
              menuItem(
                value: 'schedule',
                icon: Icons.event_repeat_outlined,
                label: 'Inplannen op dagen',
              ),
              menuItem(
                value: 'move',
                icon: Icons.drive_file_move_outline,
                label: 'Verplaatsen naar map',
              ),
              if (versions != null && versions.isNotEmpty)
                menuItem(
                  value: 'versions',
                  icon: Icons.history,
                  label: 'Vorige versies',
                ),
              menuItem(
                value: 'share',
                icon: Icons.qr_code_2,
                label: 'Delen via QR',
              ),
              menuItem(
                value: 'duplicate',
                icon: Icons.copy_all_outlined,
                label: 'Dupliceren',
              ),
              menuLine(context),
              menuItem(
                value: 'delete',
                icon: Icons.delete_outline,
                label: 'Verwijderen',
                destructive: true,
              ),
            ],
          ),
        ],
      ),
      body: Arriving(
        child: detail.when(
          loading: () => const PageLoading(),
          error: (error, _) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(routineDetailProvider(routineId)),
          ),
          data: (routine) {
            if (routine == null) {
              return const EmptyState(
                icon: Icons.help_outline,
                title: 'Routine niet gevonden',
                message: 'Deze routine bestaat niet meer.',
              );
            }
            if (routine.exercises.isEmpty) {
              return EmptyState(
                icon: Icons.playlist_add,
                title: 'Nog geen oefeningen',
                message: 'Voeg oefeningen toe voordat je deze routine start.',
                actionLabel: 'Routine bewerken',
                onAction: () => context.push(Routes.routineEdit(routineId)),
              );
            }

            return ListView(
              padding: EdgeInsets.only(
                bottom: AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                _Heading(
                  routine: routine,
                  defaultRestSeconds:
                      ref.watch(settingsProvider).value?.defaultRestSeconds ??
                      90,
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(indent: kPageInset, endIndent: kPageInset),
                _ScheduleBand(
                  days: WeekdaySet(routine.routine.scheduledDays),
                  onTap: () => _schedule(context, ref),
                ),
                if (forCoach)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: InfoBanner(
                      icon: Icons.chat_bubble_outline,
                      message:
                          'Deze routine staat in de map Coach: de coach mag ze '
                          'aanpassen. Hoe ze voor elke wijziging was, zet je '
                          'terug via Vorige versies in het menu.',
                    ),
                  ),
                if (routine.routine.notes != null &&
                    routine.routine.notes!.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: InfoBanner(
                      icon: Icons.sticky_note_2_outlined,
                      message: routine.routine.notes!,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      child: RowList(
                        inset: 0,
                        children: [
                          for (final exercise in routine.exercises)
                            _ExerciseRow(
                              key: ValueKey(exercise.routineExercise.id),
                              detail: exercise,
                              formatters: formatters,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      // Present from the first frame, including while the routine is still
      // being read: starting needs nothing but the id, which this screen was
      // given, so showing it early promises nothing it cannot do.
      bottomNavigationBar:
          detail.hasError || (detail.hasValue && detail.value == null)
          ? null
          : BottomButtons(
              children: [
                FilledButton.icon(
                  onPressed: () => _start(context, ref),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start workout'),
                ),
              ],
            ),
    );
  }

  Future<void> _start(BuildContext context, WidgetRef ref) =>
      startSession(context, ref, routineId: routineId);

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    try {
      await _runMenu(context, ref, value);
    } on Object catch (error) {
      // Without this the failure went nowhere: the button appeared to do
      // nothing at all. Surfaced, not swallowed - the action still failed.
      if (context.mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Dat lukte niet',
          detail: '$error',
        );
      }
      rethrow;
    }
  }

  /// Puts this routine on a set of weekdays, which is what the Start tab reads
  /// to know what today is for.
  Future<void> _schedule(BuildContext context, WidgetRef ref) async {
    final actions = ref.read(routineActionsProvider);
    final current = await actions.scheduledDays(routineId);
    if (!context.mounted) return;

    final chosen = await pickWeekdays(context, current: current);
    if (chosen == null || chosen == current) return;

    await actions.setScheduledDays(routineId, chosen);
    if (!context.mounted) return;
    showMessage(
      context,
      MessageKind.done,
      chosen.isEmpty
          ? 'Niet meer ingepland'
          : Formatters.scheduleSentence(chosen),
    );
  }

  /// The versions kept before each change, and putting one back.
  ///
  /// Putting back keeps the routine as it is now first, so that too can be
  /// undone.
  Future<void> _versions(
    BuildContext context,
    WidgetRef ref,
    RoutineActions actions,
  ) async {
    final versions =
        ref.read(routineVersionsProvider(routineId)).value ?? const [];
    if (versions.isEmpty) return;

    final picked = await showAppSheet<RoutineVersionRow>(
      context: context,
      title: 'Vorige versies',
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final version in versions)
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(
                Formatters.relativeDayTime(
                  DateTime.fromMillisecondsSinceEpoch(version.savedAt),
                ),
              ),
              subtitle: version.note == null ? null : Text(version.note!),
              onTap: () => Navigator.of(sheetContext).pop(version),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;

    final ok = await confirm(
      context,
      title: 'Deze versie terugzetten?',
      message:
          'De routine wordt weer zoals ze toen was. Zoals ze nu is, blijft '
          'bewaard: die kan je daarna ook weer terugzetten.',
      confirmLabel: 'Terugzetten',
    );
    if (!ok) return;

    final left = await actions.restoreVersion(picked.id);
    if (!context.mounted) return;
    showMessage(
      context,
      MessageKind.info,
      left == 0
          ? 'Vorige versie teruggezet'
          : 'Vorige versie teruggezet, zonder $left '
                '${left == 1 ? 'oefening die' : 'oefeningen die'} niet meer '
                'bestaan',
    );
  }

  /// Moving a routine used to mean opening the whole editor. This is the same
  /// change in two taps.
  Future<void> _moveToFolder(
    BuildContext context,
    WidgetRef ref,
    RoutineActions actions,
  ) async {
    final current = await actions.routineFolderId(routineId);
    final coach = ref.read(coachEnabledProvider);
    var folders = visibleFolders(await actions.folders(), coach: coach);
    if (!context.mounted) return;

    // With no folders yet the sheet would only offer "no folder", which is
    // useless, so making one is offered right there - unless there is a
    // coach, whose folder is then on offer too.
    if (folders.isEmpty && !coach) {
      final name = await promptForText(
        context,
        title: 'Eerste map maken',
        label: 'Naam',
        hintText: 'bijvoorbeeld Push Pull Legs',
      );
      if (name == null || name.trim().isEmpty) return;
      await actions.createFolder(name);
      folders = visibleFolders(await actions.folders(), coach: coach);
      if (!context.mounted) return;
    }
    final hasCoachFolder = folders.any((f) => f.isCoach);

    final choice = await showAppSheet<_FolderChoice>(
      context: context,
      title: 'In welke map?',
      large: true,
      note: const Text('Zo staan je routines bij elkaar.'),
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OptionRow(
            leading: const Icon(Icons.folder_off_outlined),
            title: 'Geen map',
            selected: current == null,
            onTap: () =>
                Navigator.of(sheetContext).pop(const _FolderChoice(null)),
          ),
          for (final folder in folders)
            OptionRow(
              leading: Icon(
                folder.isCoach
                    ? Icons.chat_bubble_outline
                    : Icons.folder_outlined,
              ),
              title: folder.name,
              subtitle: folder.isCoach
                  ? 'De coach mag routines hier aanpassen'
                  : null,
              selected: current == folder.id,
              onTap: () =>
                  Navigator.of(sheetContext).pop(_FolderChoice(folder.id)),
            ),
          // The coach's folder before there is one: it is made when the
          // first routine goes in.
          if (coach && !hasCoachFolder)
            OptionRow(
              leading: const Icon(Icons.chat_bubble_outline),
              title: 'Coach',
              subtitle: 'De coach mag routines hier aanpassen',
              onTap: () =>
                  Navigator.of(sheetContext)
                      .pop(const _FolderChoice(null, coach: true)),
            ),
          OptionRow(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: 'Nieuwe map',
            onTap: () =>
                Navigator.of(sheetContext)
                    .pop(const _FolderChoice(null, createNew: true)),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;

    var target = choice.folderId;
    final toCoach =
        choice.coach || folders.any((f) => f.isCoach && f.id == target);
    final alreadyThere = folders.any((f) => f.isCoach && f.id == current);
    if (toCoach && !alreadyThere) {
      final name = (await actions.routine(routineId))?.name ?? '';
      if (!context.mounted) return;
      final ok = await confirmHandToCoach(context, routineName: name);
      if (!ok) return;
      if (choice.coach) target = await actions.ensureCoachFolder();
    }
    if (choice.createNew && context.mounted) {
      final name = await promptForText(
        context,
        title: 'Nieuwe map',
        label: 'Naam',
        hintText: 'bijvoorbeeld Push Pull Legs',
      );
      if (name == null || name.trim().isEmpty) return;
      target = await actions.createFolder(name);
    }

    await actions.moveToFolder(routineId, target);
    if (!context.mounted) return;

    final label = target == null
        ? 'Verplaatst naar het hoofdniveau'
        : 'Verplaatst naar '
              '"${(await actions.folders()).firstWhere((f) => f.id == target).name}"';
    if (context.mounted) showMessage(context, MessageKind.done, label);
  }

  Future<void> _runMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    final actions = ref.read(routineActionsProvider);
    switch (value) {
      case 'edit':
        context.push(Routes.routineEdit(routineId));
      case 'schedule':
        await _schedule(context, ref);

      case 'move':
        await _moveToFolder(context, ref, actions);

      case 'versions':
        await _versions(context, ref, actions);

      case 'share':
        await ShareRoutineScreen.open(context, routineId);

      case 'duplicate':
        final id = await actions.duplicate(routineId);
        if (context.mounted) {
          showMessage(context, MessageKind.done, 'Kopie gemaakt');
          context.pushReplacement(Routes.routineDetail(id));
        }
      case 'delete':
        // A session of the running schema goes through the schema: deleted
        // here, with the words for any routine, the weeks still to come lost
        // it (DECISIONS 286).
        final db = ref.read(databaseProvider);
        final routine = await db.routinesDao.getRoutine(routineId);
        final running = await db.plansDao.running();
        if (routine?.planId != null && routine!.planId == running?.id) {
          if (!context.mounted) return;
          showMessage(
            context,
            MessageKind.info,
            'Dit is een sessie van je schema "${running!.name}". Haal ze '
            'eruit via het schema of de coach, zodat de weken kloppen.',
          );
          return;
        }
        if (!context.mounted) return;
        final ok = await confirm(
          context,
          title: 'Routine verwijderen?',
          message:
              'De routine verdwijnt. Workouts die je er al mee logde blijven '
              'in je geschiedenis staan.',
          confirmLabel: 'Verwijderen',
          destructive: true,
        );
        if (!ok) return;
        await actions.delete(routineId);
        if (context.mounted) context.pop();
    }
  }
}

/// Its name, large, and what it comes to.
class _Heading extends StatelessWidget {
  const _Heading({required this.routine, required this.defaultRestSeconds});

  final RoutineDetail routine;
  final int defaultRestSeconds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sets = routine.exercises.fold(
      0,
      (n, e) => n + e.sets.where((s) => s.setType != SetType.drop.wire).length,
    );
    final minutes = estimatedRoutineMinutes([
      for (final (i, exercise) in routine.exercises.indexed)
        for (final set in exercise.sets)
          PlannedSetTime(
            exercise: i,
            restSeconds: exercise.routineExercise.restSeconds,
            durationSeconds: set.targetDurationSeconds,
          ),
    ], defaultRestSeconds: defaultRestSeconds);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kPageInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageTitle(routine.routine.name),
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              Formatters.amount(
                routine.exercises.length,
                'oefening',
                'oefeningen',
              ),
              Formatters.amount(sets, 'set', 'sets'),
              Formatters.unbroken('ongeveer $minutes min'),
            ].join(', '),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The line that says which days this routine is on, and opens the sheet.
///
/// Always there, also when nothing is planned: a schedule hidden behind a menu
/// is a schedule nobody finds.
class _ScheduleBand extends StatelessWidget {
  const _ScheduleBand({required this.days, required this.onTap});

  final WeekdaySet days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: LooseRow(
        onTap: onTap,
        leading: Icon(
          Icons.calendar_today_outlined,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        title: Formatters.scheduleSentence(days),
        titleStyle: theme.textTheme.bodyMedium?.copyWith(
          color: days.isEmpty ? theme.colorScheme.onSurfaceVariant : null,
        ),
        trailing: const RowArrow(),
      ),
    );
  }
}

/// One exercise: what is planned on one line, and its sets under it after a
/// tap.
class _ExerciseRow extends StatefulWidget {
  const _ExerciseRow({
    super.key,
    required this.detail,
    required this.formatters,
  });

  final RoutineExerciseDetail detail;
  final Formatters formatters;

  @override
  State<_ExerciseRow> createState() => _ExerciseRowState();
}

class _ExerciseRowState extends State<_ExerciseRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final detail = widget.detail;
    // The weights as the stack of its machine says them.
    final pulley = detail.exercise.usualPulley;
    final formatters = widget.formatters.onPulley(pulley);
    final group = detail.routineExercise.supersetGroup;
    final rest = detail.routineExercise.restSeconds;
    final note = detail.routineExercise.notes?.trim() ?? '';
    final labels = labelSets(
      detail.sets.map((s) => SetType.fromWire(s.setType)),
    );
    final planned = <SetValues>[
      for (final set in detail.sets)
        (
          weightKg: set.targetWeightKg,
          reps: set.targetReps,
          durationSeconds: set.targetDurationSeconds,
          distanceM: set.targetDistanceM,
          rpe: null,
        ),
    ];
    final columns = filledColumns(planned);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  ExerciseAvatar(exercise: detail.exercise, size: 44),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail.exercise.name,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                        ),
                        Text(
                          [
                            planSummary([
                              for (final set in detail.sets)
                                (
                                  type: SetType.fromWire(set.setType),
                                  weightKg: set.targetWeightKg,
                                  reps: set.targetReps,
                                  durationSeconds: set.targetDurationSeconds,
                                  distanceM: set.targetDistanceM,
                                ),
                            ], formatters),
                            if (pulley != 1)
                              Formatters.pulleyName(pulley).toLowerCase(),
                            if (group != null)
                              'superset ${String.fromCharCode(65 + group)}',
                          ].join(', '),
                          style: muted,
                        ),
                        if (note.isNotEmpty)
                          Text(
                            note,
                            maxLines: _open ? null : 1,
                            overflow: _open ? null : TextOverflow.ellipsis,
                            style: muted,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 22,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.move),
          curve: AppMotion.moveCurve,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (planned.isNotEmpty) ...[
                        SetTableHeader(
                          columns: columns,
                          formatters: formatters,
                          addedWeight:
                              ExerciseCategory.fromWire(
                                detail.exercise.category,
                              ) ==
                              ExerciseCategory.bodyweight,
                          words: false,
                        ),
                        for (final (i, set) in planned.indexed)
                          PlannedSetRow(
                            values: set,
                            label: labels[i],
                            columns: columns,
                            formatters: formatters,
                          ),
                      ],
                      Padding(
                        padding: const EdgeInsets.only(left: AppSpacing.sm),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.md,
                          children: [
                            if (rest != null)
                              Text(
                                'Rust $rest sec',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: () => context.push(
                                Routes.exerciseDetail(detail.exercise.id),
                              ),
                              child: const Text('Bekijk de oefening'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// What the folder sheet hands back. A null id means the top level; the
/// create flag means the user wants a folder that does not exist yet.
class _FolderChoice {
  const _FolderChoice(
    this.folderId, {
    this.createNew = false,
    this.coach = false,
  });

  final String? folderId;

  /// The coach's folder, which does not exist yet.
  final bool coach;
  final bool createNew;
}
