import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/database_provider.dart';
import '../data/drift_attachment_repository.dart';
import '../data/file_attachment_files.dart';
import '../domain/attachment.dart';

part 'attachment_providers.g.dart';

@Riverpod(keepAlive: true)
AttachmentRepository attachmentRepository(Ref ref) =>
    DriftAttachmentRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
AttachmentFiles attachmentFiles(Ref ref) => FileAttachmentFiles();

@riverpod
Stream<List<Attachment>> taskAttachments(Ref ref, String taskId) =>
    ref.watch(attachmentRepositoryProvider).watchForTask(taskId);
