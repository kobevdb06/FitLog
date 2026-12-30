/// The conversations with the coach, in a panel from the left - the way
/// ChatGPT and Claude keep theirs.
///
/// It comes over the whole screen, the tab bar too, and is opened with the
/// button only: swiping in from the edge would fight the swipe between the
/// tabs. Swiping it back, or tapping beside it, closes it.
///
/// Two lists, switched at the top the way Claude switches between Chat and
/// Code: the conversations, and the schema's - each with the conversation it
/// was made in.
///
/// The conversations you come back to are pinned at the top, or kept in
/// folders under that; the rest goes by the day it was last added to.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/dao/chat_dao.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/side_panel.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../../workout/presentation/workout_providers.dart';
import 'chat_providers.dart';
import 'coach_plan_parts.dart';
import 'coach_session.dart';
import 'drawer_row.dart';
import 'thread_actions.dart';
import '../../../core/widgets/appear.dart';

/// [plans] are the schema's, for the Schema's list.
Future<void> showCoachDrawer(
  BuildContext context, {
  required CoachPlanParts plans,
}) => showSidePanel<void>(
  context,
  fromLeft: true,
  builder: (context) => _CoachDrawer(plans: plans),
);

/// Where a conversation goes in the list, by the day it was last added to.
enum ThreadGroup {
  today('Vandaag'),
  yesterday('Gisteren'),
  week('Afgelopen week'),
  earlier('Eerder');

  const ThreadGroup(this.label);

  final String label;

  /// Counted on the calendar, in UTC, where every day has 24 hours.
  static ThreadGroup of(DateTime at, DateTime now) {
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
    return switch (days) {
      <= 0 => today,
      1 => yesterday,
      < 7 => week,
      _ => earlier,
    };
  }
}

/// Which list the panel shows.
enum _Shelf { chats, plans }

class _CoachDrawer extends ConsumerStatefulWidget {
  const _CoachDrawer({required this.plans});

  final CoachPlanParts plans;

  @override
  ConsumerState<_CoachDrawer> createState() => _CoachDrawerState();
}

class _CoachDrawerState extends ConsumerState<_CoachDrawer> {
  final _search = TextEditingController();
  Future<List<ChatThreadRow>>? _found;

  /// How far it was pulled back towards the edge.
  double _drag = 0;

  /// Opened on the schema's when a schema's conversation is on screen.
  late _Shelf _shelf = _onPlan ? _Shelf.plans : _Shelf.chats;

  bool get _onPlan {
    final shown = ref.read(coachSessionControllerProvider).threadId;
    final threads = ref.read(chatThreadsProvider).value ?? const [];
    return shown != null &&
        threads.any((t) => t.id == shown && t.planId != null);
  }

  CoachSessionController get _session =>
      ref.read(coachSessionControllerProvider.notifier);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _find(String query) => setState(() {
    _found = query.trim().isEmpty
        ? null
        : ref.read(databaseProvider).chatDao.searchThreads(query);
  });

  void _open(ChatThreadRow thread, {required String? running}) {
    _session.show(
      thread.id,
      workoutId: thread.workoutId != null && thread.workoutId == running
          ? running
          : null,
    );
    Navigator.of(context).pop();
  }

  void _startNew() {
    _session.startNew();
    Navigator.of(context).pop();
  }

  void _go(String route) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(route);
  }

  /// What the menu of a conversation did shows in what was found too.
  Future<void> _actions(ChatThreadRow thread) async {
    await showThreadActions(context, ref, thread);
    if (mounted && _found != null) _find(_search.text);
  }

  /// Hernoemen and Verwijderen for a folder, from ⋮ or a long press.
  /// Verwijderen takes the folder away, not what is in it.
  Future<void> _folderActions(ChatFolderRow folder, int count) async {
    final picked = await showAppSheet<String>(
      context: context,
      title: folder.name,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Hernoemen'),
            onTap: () => Navigator.of(context).pop('rename'),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              'Verwijderen',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () => Navigator.of(context).pop('delete'),
          ),
        ],
      ),
    );
    if (!mounted || picked == null) return;
    final chats = ref.read(databaseProvider).chatDao;

    if (picked == 'rename') {
      final name = await promptForText(
        context,
        title: 'Map hernoemen',
        label: 'Naam',
        initialValue: folder.name,
        maxLength: ChatDao.folderNameLength,
      );
      if (name == null) return;
      await chats.renameFolder(folder.id, name);
      return;
    }

    final ok = await confirm(
      context,
      title: 'Map verwijderen?',
      message: switch (count) {
        0 => '"${folder.name}" is leeg.',
        1 => '"${folder.name}" verdwijnt. Het gesprek erin blijft, zonder map.',
        _ =>
          '"${folder.name}" verdwijnt. De $count gesprekken erin blijven, '
              'zonder map.',
      },
      confirmLabel: 'Verwijderen',
      destructive: true,
    );
    if (ok) await chats.deleteFolder(folder.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final threads = [
      for (final thread in ref.watch(chatThreadsProvider).value ?? const [])
        if (thread.planId == null) thread,
    ];
    final shown = ref.watch(coachSessionControllerProvider).threadId;
    final running = ref.watch(activeWorkoutProvider).value?.workout.id;
    final width = math.min(340.0, MediaQuery.sizeOf(context).width * 0.85);
    final folders = ref.watch(chatFoldersProvider).value ?? const [];
    final chats = ref.read(databaseProvider).chatDao;

    Widget tile(ChatThreadRow thread, {bool inFolder = false}) {
      final (name, day) = threadNameAndDay(thread.title);
      return DrawerRow(
        indent: inFolder,
        selected: thread.id == shown,
        icon: thread.pinned
            ? Icons.push_pin_outlined
            : thread.workoutId != null
            ? Icons.fitness_center
            : Icons.chat_bubble_outline,
        title: name,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (day != null)
              Text(
                day,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            DrawerMore(tooltip: 'Meer', onPressed: () => _actions(thread)),
          ],
        ),
        onTap: () => _open(thread, running: running),
        onLongPress: () => _actions(thread),
      );
    }

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    final known = {for (final folder in folders) folder.id};
    final pinned = [
      for (final thread in threads)
        if (thread.pinned) thread,
    ];
    // A pinned one stays in its folder too: that is where it belongs, the
    // pin is a way to get to it sooner.
    final inFolders = <String, List<ChatThreadRow>>{};
    for (final thread in threads) {
      if (thread.folderId case final id? when known.contains(id)) {
        inFolders.putIfAbsent(id, () => []).add(thread);
      }
    }
    // The rest goes by day, under what was pinned or put away above.
    final loose = [
      for (final thread in threads)
        if (!thread.pinned && !known.contains(thread.folderId)) thread,
    ];

    List<Widget> folder(ChatFolderRow folder) {
      final inside = inFolders[folder.id] ?? const <ChatThreadRow>[];
      final open = !folder.isCollapsed;
      return [
        Semantics(
          expanded: open,
          child: DrawerRow(
            // Shut is full: the outlines of an open and a shut folder are
            // too alike to tell apart.
            icon: open ? Icons.folder_open : Icons.folder,
            title: folder.name,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${inside.length}', style: theme.textTheme.bodySmall),
                DrawerMore(
                  tooltip: 'Meer over ${folder.name}',
                  onPressed: () => _folderActions(folder, inside.length),
                ),
              ],
            ),
            onTap: () => chats.setFolderCollapsed(folder.id, open),
            onLongPress: () => _folderActions(folder, inside.length),
          ),
        ),
        Reveal(
          child: open && inside.isNotEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final thread in inside) tile(thread, inFolder: true),
                  ],
                )
              : null,
        ),
      ];
    }

    final now = DateTime.now();
    final ofWorkout = running == null
        ? null
        : loose.where((t) => t.workoutId == running).firstOrNull;
    final grouped = <ThreadGroup, List<ChatThreadRow>>{};
    for (final thread in loose) {
      if (thread.id == ofWorkout?.id) continue;
      final group = ThreadGroup.of(
        DateTime.fromMillisecondsSinceEpoch(thread.updatedAt),
        now,
      );
      grouped.putIfAbsent(group, () => []).add(thread);
    }

    final list = _found == null
        ? <Widget>[
            if (pinned.isNotEmpty) ...[
              heading('Vastgepind'),
              for (final thread in pinned) tile(thread),
            ],
            if (folders.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              for (final each in folders) ...folder(each),
            ],
            if (ofWorkout != null) ...[heading('Nu'), tile(ofWorkout)],
            for (final group in ThreadGroup.values)
              if (grouped[group] case final threads?) ...[
                heading(group.label),
                for (final thread in threads) tile(thread),
              ],
            if (threads.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  'Nog geen gesprekken. Wat je vraagt, komt hier.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ]
        : [
            FutureBuilder<List<ChatThreadRow>>(
              future: _found,
              builder: (context, found) {
                final rows = found.data;
                if (rows == null) return const SizedBox.shrink();
                if (rows.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Text(
                      'Niets gevonden.',
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading(
                      Formatters.amount(rows.length, 'gesprek', 'gesprekken'),
                    ),
                    for (final row in rows) tile(row),
                  ],
                );
              },
            ),
          ];

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: GestureDetector(
        onHorizontalDragUpdate: (details) =>
            setState(() => _drag = math.min(0, _drag + details.delta.dx)),
        onHorizontalDragEnd: (details) {
          if (_drag < -width / 3 || (details.primaryVelocity ?? 0) < -500) {
            Navigator.of(context).pop();
          } else {
            setState(() => _drag = 0);
          }
        },
        child: Transform.translate(
          offset: Offset(_drag, 0),
          child: Semantics(
            label: 'Gesprekken',
            explicitChildNodes: true,
            child: Material(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadiusDirectional.horizontal(
                end: Radius.circular(AppSpacing.radiusXl),
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: width,
                height: double.infinity,
                child: SafeArea(
                  right: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ChoiceBar<_Shelf>(
                          values: _Shelf.values,
                          label: (shelf) => switch (shelf) {
                            _Shelf.chats => 'Chats',
                            _Shelf.plans => "Schema's",
                          },
                          selected: _shelf,
                          onCard: true,
                          onChanged: (picked) =>
                              setState(() => _shelf = picked),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (_shelf == _Shelf.plans) ...[
                          DrawerRow(
                            icon: Icons.add,
                            title: 'Nieuw schema',
                            strong: true,
                            onTap: () => _go(Routes.planNew),
                          ),
                          Expanded(
                            child: widget.plans.shelf(
                              shown: shown,
                              onOpen: (thread) =>
                                  _open(thread, running: running),
                              heading: heading,
                            ),
                          ),
                        ] else ...[
                          SearchField(
                            controller: _search,
                            hint: 'Zoek in gesprekken',
                            onCard: true,
                            onChanged: _find,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          if (_found == null)
                            DrawerRow(
                              icon: Icons.add,
                              title: 'Nieuw gesprek',
                              strong: true,
                              onTap: _startNew,
                            ),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xs,
                              ),
                              children: list,
                            ),
                          ),
                        ],
                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.xs),
                        DrawerRow(
                          icon: Icons.sticky_note_2_outlined,
                          title: 'Wat de coach onthoudt',
                          trailing: Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.md,
                            ),
                            child: Text(
                              '${ref.watch(coachNotesProvider).value?.length ?? 0}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          onTap: () => _go(Routes.coachMemory),
                        ),
                        DrawerRow(
                          icon: Icons.tune,
                          title: 'Instellingen',
                          trailing: const Padding(
                            padding: EdgeInsets.only(right: AppSpacing.sm),
                            child: RowArrow(),
                          ),
                          onTap: () => _go(Routes.settingsCoach),
                        ),
                      ],
                    ),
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

/// A conversation about a workout is called after it and its day, `Push, 19
/// okt.`: in the panel the two stand apart, so the names line up and the days
/// do. Any other title is only a name.
(String, String?) threadNameAndDay(String title) {
  final match = RegExp(
    r'^(.+?)(?:, | · )(\d{1,2} \p{L}+)\.?$',
    unicode: true,
  ).firstMatch(title);
  return match == null ? (title, null) : (match[1]!, match[2]);
}
