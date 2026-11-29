import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/attachment.dart';

class DriftAttachmentRepository implements AttachmentRepository {
  DriftAttachmentRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  @override
  Stream<List<Attachment>> watchForTask(String taskId) {
    final q = _db.select(_db.attachments)
      ..where((a) => a.taskId.equals(taskId) & a.deletedAt.isNull())
      ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          Attachment(
            id: r.id,
            taskId: r.taskId,
            name: r.name,
            path: r.path,
            isImage: r.kind == 'image',
            sizeBytes: r.sizeBytes,
          ),
      ],
    );
  }

  @override
  Future<String> add(String taskId, PickedAttachment file) async {
    final id = _uuid.v4();
    final now = _now();
    await _db
        .into(_db.attachments)
        .insert(
          AttachmentsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            taskId: taskId,
            name: file.name,
            path: file.path,
            kind: Value(file.isImage ? 'image' : 'file'),
            sizeBytes: Value(file.sizeBytes),
          ),
        );
    return id;
  }

  @override
  Future<void> delete(String id) async {
    final now = _now();
    await (_db.update(_db.attachments)..where((a) => a.id.equals(id))).write(
      AttachmentsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<void> restore(String id) async {
    await (_db.update(_db.attachments)..where((a) => a.id.equals(id))).write(
      AttachmentsCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(_now()),
      ),
    );
  }
}
