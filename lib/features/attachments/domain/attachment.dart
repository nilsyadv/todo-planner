/// A photo or file kept with a task. Plain Dart, no database types.
class Attachment {
  const Attachment({
    required this.id,
    required this.taskId,
    required this.name,
    required this.path,
    required this.isImage,
    required this.sizeBytes,
  });

  final String id;
  final String taskId;
  final String name;
  final String path;
  final bool isImage;
  final int sizeBytes;
}

/// A file the person chose, already copied into the app's private folder.
class PickedAttachment {
  const PickedAttachment({
    required this.name,
    required this.path,
    required this.isImage,
    required this.sizeBytes,
  });

  final String name;
  final String path;
  final bool isImage;
  final int sizeBytes;
}

const maxAttachmentsPerTask = 10;
const maxAttachmentBytes = 20 * 1024 * 1024;

/// `1.2 MB`, `340 KB`, `12 B`.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Where the files live. A seam: tests use a fake.
abstract interface class AttachmentFiles {
  /// Lets the person choose a photo or any file and copies it into the app's
  /// private folder. Null when cancelled. Throws [AttachmentException] with a
  /// readable message (too big, unreadable).
  Future<PickedAttachment?> pick({required bool image});

  Future<void> delete(String path);

  /// Lets the person save a copy somewhere (system dialog). False if
  /// cancelled.
  Future<bool> saveCopy(String path, String name);
}

class AttachmentException implements Exception {
  const AttachmentException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AttachmentRepository {
  Stream<List<Attachment>> watchForTask(String taskId);

  Future<String> add(String taskId, PickedAttachment file);

  /// Soft delete (undo with [restore]); the file stays until the row is
  /// gone for good.
  Future<void> delete(String id);
  Future<void> restore(String id);
}
