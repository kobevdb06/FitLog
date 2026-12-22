/// What you can do with a conversation: from ⋮ over it, from ⋮ or a long
/// press in the list.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/dao/chat_dao.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/dialogs.dart';
import 'chat_providers.dart';
import 'coach_session.dart';

/// What *Nieuwe map* answers in the sheet of folders, where the others
/// answer with their id - which is never this.
const _newFolder = 'nieuw';

/// Vastpinnen, Naar map…, Hernoemen and Verwijderen, from ⋮ or a long
/// press.
Future<void> showThreadActions(
  BuildContext context,
  WidgetRef ref,
  ChatThreadRow thread,
) async {
  final folders = ref.read(chatFoldersProvider).value ?? const [];
  final inFolder = folders.any((folder) => folder.id == thread.folderId);
  final picked = await showAppSheet<String>(
    context: context,
    title: thread.title,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'Laatst: ${Formatters.relativeDayTime(DateTime.fromMillisecondsSinceEpoch(thread.updatedAt))}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
        ListTile(
          leading: Icon(
            thread.pinned ? Icons.push_pin : Icons.push_pin_outlined,
          ),
          title: Text(thread.pinned ? 'Losmaken' : 'Vastpinnen'),
          onTap: () => Navigator.of(context).pop('pin'),
        ),
        ListTile(
          leading: const Icon(Icons.drive_file_move_outline),
          title: const Text('Naar map…'),
          onTap: () => Navigator.of(context).pop('folder'),
        ),
        if (inFolder)
          ListTile(
            leading: const Icon(Icons.folder_off_outlined),
            title: const Text('Uit map halen'),
            onTap: () => Navigator.of(context).pop('out'),
          ),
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
  if (!context.mounted || picked == null) return;
  final chats = ref.read(databaseProvider).chatDao;

  if (picked == 'pin') {
    await chats.setPinned(thread.id, !thread.pinned);
    return;
  }
  if (picked == 'folder') {
    await _toFolder(context, ref, thread);
    return;
  }
  if (picked == 'out') {
    await chats.moveToFolder(thread.id, null);
    return;
  }

  if (picked == 'rename') {
    final name = await promptForText(
      context,
      title: 'Gesprek hernoemen',
      initialValue: thread.title,
      maxLength: ChatDao.titleLength,
    );
    if (name == null) return;
    await chats.renameThread(thread.id, name);
    return;
  }

  final ok = await confirm(
    context,
    title: 'Gesprek verwijderen?',
    message: 'De vragen en antwoorden in "${thread.title}" verdwijnen.',
    confirmLabel: 'Verwijderen',
    destructive: true,
  );
  if (!ok) return;
  await chats.deleteThread(thread.id);
  if (!context.mounted) return;
  if (ref.read(coachSessionControllerProvider).threadId == thread.id) {
    ref.read(coachSessionControllerProvider.notifier).startNew();
  }
}

/// Naar map…: one of the folders, or a new one. The folder opens, so you
/// see where the conversation went.
Future<void> _toFolder(
  BuildContext context,
  WidgetRef ref,
  ChatThreadRow thread,
) async {
  final chats = ref.read(databaseProvider).chatDao;
  final folders = await chats.folders();
  if (!context.mounted) return;
  final picked = await showAppSheet<String>(
    context: context,
    title: 'Naar map',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final folder in folders)
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text(folder.name),
            trailing: folder.id == thread.folderId
                ? const Icon(Icons.check)
                : null,
            onTap: () => Navigator.of(context).pop(folder.id),
          ),
        ListTile(
          leading: const Icon(Icons.create_new_folder_outlined),
          title: const Text('Nieuwe map'),
          onTap: () => Navigator.of(context).pop(_newFolder),
        ),
      ],
    ),
  );
  if (!context.mounted || picked == null) return;

  var folder = picked;
  if (picked == _newFolder) {
    final name = await promptForText(
      context,
      title: 'Nieuwe map',
      hintText: 'Bijvoorbeeld Techniek',
      confirmLabel: 'Maken',
      maxLength: ChatDao.folderNameLength,
    );
    if (name == null) return;
    final made = await chats.folderNamed(name);
    if (made == null) return;
    folder = made;
  }
  await chats.moveToFolder(thread.id, folder);
  await chats.setFolderCollapsed(folder, false);
}
