import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/database_provider.dart';
import '../data/drift_note_repository.dart';
import '../domain/note.dart';

part 'note_providers.g.dart';

@Riverpod(keepAlive: true)
NoteRepository noteRepository(Ref ref) =>
    DriftNoteRepository(ref.watch(appDatabaseProvider));

@riverpod
Stream<List<Note>> notes(Ref ref) =>
    ref.watch(noteRepositoryProvider).watchNotes();
