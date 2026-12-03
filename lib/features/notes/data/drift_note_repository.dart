import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/note.dart';

class DriftNoteRepository implements NoteRepository {
  DriftNoteRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  Note _toNote(NoteRow r) => Note(
    id: r.id,
    title: r.title,
    body: r.body,
    colorValue: r.colorValue,
    isPinned: r.isPinned,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
  );

  @override
  Stream<List<Note>> watchNotes() {
    final query = _db.select(_db.notes)
      ..where((n) => n.deletedAt.isNull())
      ..orderBy([
        (n) => OrderingTerm.desc(n.isPinned),
        (n) => OrderingTerm.desc(n.updatedAt),
      ]);
    return query.watch().map((rows) => [for (final r in rows) _toNote(r)]);
  }

  @override
  Future<Note?> getNote(String id) async {
    final row = await (_db.select(
      _db.notes,
    )..where((n) => n.id.equals(id) & n.deletedAt.isNull())).getSingleOrNull();
    return row == null ? null : _toNote(row);
  }

  @override
  Future<String> createNote({
    String title = '',
    String body = '',
    int? colorValue,
    bool isPinned = false,
  }) async {
    final id = _uuid.v4();
    final now = _now();
    await _db
        .into(_db.notes)
        .insert(
          NotesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            title: Value(title),
            body: Value(body),
            colorValue: Value(colorValue),
            isPinned: Value(isPinned),
          ),
        );
    return id;
  }

  @override
  Future<void> updateNote(
    String id, {
    required String title,
    required String body,
    int? colorValue,
    bool clearColor = false,
    bool? isPinned,
  }) async {
    await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        title: Value(title),
        body: Value(body),
        colorValue: clearColor
            ? const Value(null)
            : Value.absentIfNull(colorValue),
        isPinned: Value.absentIfNull(isPinned),
        updatedAt: Value(_now()),
      ),
    );
  }

  @override
  Future<void> setPinned(String id, bool pinned) async {
    await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(isPinned: Value(pinned), updatedAt: Value(_now())),
    );
  }

  @override
  Future<void> deleteNote(String id) async {
    final now = _now();
    await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<void> restoreNote(String id) async {
    await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(deletedAt: const Value(null), updatedAt: Value(_now())),
    );
  }
}
