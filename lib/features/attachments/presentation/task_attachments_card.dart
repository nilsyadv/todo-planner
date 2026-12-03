import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/undo_popup.dart';
import '../domain/attachment.dart';
import 'attachment_providers.dart';

/// Photos and files kept with a task. They live in the app's private folder
/// (a backup keeps the list, not the files).
class TaskAttachmentsCard extends ConsumerWidget {
  const TaskAttachmentsCard({super.key, required this.taskId});

  final String taskId;

  Future<void> _add(
    BuildContext context,
    WidgetRef ref, {
    required bool image,
    required int count,
  }) async {
    void say(String m) {
      if (context.mounted) showNoticePopup(context, m);
    }

    if (count >= maxAttachmentsPerTask) {
      say('A task can have $maxAttachmentsPerTask attachments.');
      return;
    }
    try {
      final picked = await ref.read(attachmentFilesProvider).pick(image: image);
      if (picked == null) return;
      await ref.read(attachmentRepositoryProvider).add(taskId, picked);
    } on AttachmentException catch (e) {
      say(e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = ref.watch(taskAttachmentsProvider(taskId)).value ?? const [];
    final repo = ref.read(attachmentRepositoryProvider);
    final files = ref.read(attachmentFilesProvider);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.attach_file),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Attachments',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Kept on this device. A backup keeps the list, not the files.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            for (final a in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: a.isImage
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(a.path),
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined, size: 40),
                        ),
                      )
                    : const Icon(Icons.insert_drive_file_outlined, size: 40),
                title: Text(
                  a.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(formatBytes(a.sizeBytes)),
                onTap: a.isImage
                    ? () => showDialog<void>(
                        context: context,
                        builder: (dialog) => Dialog(
                          child: InteractiveViewer(
                            child: Image.file(
                              File(a.path),
                              errorBuilder: (_, _, _) => const Padding(
                                padding: EdgeInsets.all(32),
                                child: Text('This picture is not available.'),
                              ),
                            ),
                          ),
                        ),
                      )
                    : null,
                trailing: Wrap(
                  children: [
                    if (!a.isImage)
                      IconButton(
                        tooltip: 'Save a copy of ${a.name}',
                        icon: const Icon(Icons.save_alt),
                        onPressed: () => files.saveCopy(a.path, a.name),
                      ),
                    IconButton(
                      tooltip: 'Remove ${a.name}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await repo.delete(a.id);
                        if (!context.mounted) return;
                        showUndoPopup(
                          context,
                          message: 'Attachment removed',
                          onUndo: () => repo.restore(a.id),
                        );
                      },
                    ),
                  ],
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.photo_outlined),
                  label: const Text('Add photo'),
                  onPressed: () =>
                      _add(context, ref, image: true, count: items.length),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Add file'),
                  onPressed: () =>
                      _add(context, ref, image: false, count: items.length),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
