/// A free-form note. Plain Dart: no database types.
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.isPinned,
    required this.createdAt,
    required this.updatedAt,
    this.colorValue,
  });

  final String id;
  final String title;
  final String body;
  final int? colorValue;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isEmpty => title.trim().isEmpty && body.trim().isEmpty;

  /// What a card shows as its heading: the title, or the first line.
  String get heading {
    if (title.trim().isNotEmpty) return title.trim();
    final first = body.trim().split('\n').first;
    return first;
  }

  /// The body without a repeated first line (when the heading came from it).
  String get preview {
    if (title.trim().isNotEmpty) return body.trim();
    final lines = body.trim().split('\n');
    return lines.skip(1).join('\n').trim();
  }

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q) || body.toLowerCase().contains(q);
  }
}

abstract interface class NoteRepository {
  /// Pinned first, then newest edit first. Deleted notes are left out.
  Stream<List<Note>> watchNotes();

  Future<Note?> getNote(String id);

  Future<String> createNote({
    String title = '',
    String body = '',
    int? colorValue,
    bool isPinned = false,
  });

  /// [colorValue] null clears the color when [clearColor] is set.
  Future<void> updateNote(
    String id, {
    required String title,
    required String body,
    int? colorValue,
    bool clearColor = false,
    bool? isPinned,
  });

  Future<void> setPinned(String id, bool pinned);

  /// Soft delete (undo with [restoreNote]).
  Future<void> deleteNote(String id);
  Future<void> restoreNote(String id);
}
