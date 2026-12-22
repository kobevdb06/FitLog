import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../share/presentation/share_routine_screen.dart';
import 'coach_folder.dart';
import 'favourite_star.dart';
import 'routine_providers.dart';
import 'routine_start.dart';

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
        title: Text(detail.value?.routine.name ?? 'Routine'),
        actions: [
          if (detail.value != null)
            FavouriteStar(routine: detail.value!.routine),
          PopupMenuButton<String>(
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
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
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
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            children: [
              _ScheduleBand(
                days: WeekdaySet(routine.routine.scheduledDays),
                onTap: () => _schedule(context, ref),
              ),
              if (forCoach)
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    0,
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
                    AppSpacing.md,
                    AppSpacing.md,
                    0,
                  ),
                  child: InfoBanner(
                    icon: Icons.sticky_note_2_outlined,
                    message: routine.routine.notes!,
                  ),
                ),
              for (final exercise in routine.exercises)
                _ExerciseBlock(detail: exercise, formatters: formatters),
            ],
          );
        },
      ),
      // Present from the first frame, including while the routine is still
      // being read: starting needs nothing but the id, which this screen was
      // given, so showing it early promises nothing it cannot do.
      bottomNavigationBar:
          detail.hasError || (detail.hasValue && detail.value == null)
          ? null
          : BottomButtons(
              children: [
                FilledButton(
                  onPressed: () => _start(context, ref),
                  child: const Text('Start workout'),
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
        showSnack(context, 'Dat lukte niet: $error', isError: true);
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
    showSnack(
      context,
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
    showSnack(
      context,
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
      title: 'Verplaatsen naar map',
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.folder_off_outlined),
            title: const Text('Geen map'),
            selected: current == null,
            onTap: () =>
                Navigator.of(sheetContext).pop(const _FolderChoice(null)),
          ),
          for (final folder in folders)
            ListTile(
              leading: Icon(
                folder.isCoach
                    ? Icons.chat_bubble_outline
                    : Icons.folder_outlined,
              ),
              title: Text(folder.name),
              selected: current == folder.id,
              onTap: () =>
                  Navigator.of(sheetContext).pop(_FolderChoice(folder.id)),
            ),
          // The coach's folder before there is one: it is made when the
          // first routine goes in.
          if (coach && !hasCoachFolder)
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: const Text('Coach'),
              subtitle: const Text('De coach mag routines hier aanpassen'),
              onTap: () =>
                  Navigator.of(sheetContext)
                      .pop(const _FolderChoice(null, coach: true)),
            ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: const Text('Nieuwe map...'),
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
    if (context.mounted) showSnack(context, label);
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
          showSnack(context, 'Kopie gemaakt');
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
          showSnack(
            context,
            'Dit is een sessie van je schema "${running!.name}". Haal ze '
            'eruit via het schema of de coach, zodat de weken kloppen.',
            isError: true,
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
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              Icons.event_repeat_outlined,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                Formatters.scheduleSentence(days),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: days.isEmpty
                      ? theme.colorScheme.onSurfaceVariant
                      : null,
                ),
              ),
            ),
            const RowArrow(),
          ],
        ),
      ),
    );
  }
}

class _ExerciseBlock extends StatelessWidget {
  const _ExerciseBlock({required this.detail, required this.formatters});

  final RoutineExerciseDetail detail;
  final Formatters formatters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final group = detail.routineExercise.supersetGroup;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: AppCard(
        onTap: () => context.push(Routes.exerciseDetail(detail.exercise.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExerciseAvatar(exercise: detail.exercise, size: 36),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        detail.exercise.name,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        [
                          Formatters.amount(detail.sets.length, 'set', 'sets'),
                          if (detail.routineExercise.restSeconds != null)
                            '${detail.routineExercise.restSeconds} s rust',
                          if (group != null)
                            'superset ${String.fromCharCode(65 + group)}',
                        ].join(', '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (detail.routineExercise.notes != null &&
                detail.routineExercise.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                detail.routineExercise.notes!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < detail.sets.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        SetType.fromWire(detail.sets[i].setType).marker ??
                            '${i + 1}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        formatters.setSummary(
                          weightKg: detail.sets[i].targetWeightKg,
                          reps: detail.sets[i].targetReps,
                          durationSeconds: detail.sets[i].targetDurationSeconds,
                        ),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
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
