import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/domain/backup_snapshot.dart';
import 'package:planner/features/notes/data/drift_note_repository.dart';
import 'package:planner/features/notes/domain/note.dart';

import '../../support/drawer_nav.dart';
import '../../support/memory_safety_store.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  group('repository', () {
    late AppDatabase db;
    late DriftNoteRepository repo;
    var t = DateTime(2026, 6, 1, 9);
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      t = DateTime(2026, 6, 1, 9);
      repo = DriftNoteRepository(
        db,
        clock: () => t = t.add(const Duration(minutes: 1)),
      );
    });
    tearDown(() => db.close());

    test('newest edit first, pinned above everything', () async {
      final a = await repo.createNote(title: 'A', body: 'first');
      final b = await repo.createNote(title: 'B');
      await repo.setPinned(a, true);
      var list = await repo.watchNotes().first;
      expect(list.map((n) => n.title), ['A', 'B']);

      await repo.setPinned(a, false);
      await repo.updateNote(a, title: 'A', body: 'edited');
      list = await repo.watchNotes().first;
      expect(list.map((n) => n.id), [a, b], reason: 'edited most recently');
    });

    test('delete is soft and can be undone', () async {
      final id = await repo.createNote(title: 'Gone');
      await repo.deleteNote(id);
      expect(await repo.watchNotes().first, isEmpty);
      expect(await repo.getNote(id), isNull);
      final rows = await db.select(db.notes).get();
      expect(rows.single.deletedAt, isNotNull, reason: 'row is kept');
      await repo.restoreNote(id);
      expect((await repo.watchNotes().first).single.title, 'Gone');
    });

    test('color can be set and cleared', () async {
      final id = await repo.createNote(title: 'C', colorValue: 0xFF42A5F5);
      expect((await repo.getNote(id))!.colorValue, 0xFF42A5F5);
      await repo.updateNote(id, title: 'C', body: '', clearColor: true);
      expect((await repo.getNote(id))!.colorValue, isNull);
    });

    test(
      'backup keeps notes; a v1 backup without notes still restores',
      () async {
        await repo.createNote(title: 'Keep me', body: 'x');
        final service = BackupService(db, MemorySafetyCopyStore());
        final json = await service.exportJson();
        final decoded = jsonDecode(json) as Map<String, dynamic>;
        expect(decoded['schemaVersion'], 9);
        expect((decoded['tables'] as Map)['notes'], hasLength(1));

        // Restore into an empty database.
        final other = AppDatabase(NativeDatabase.memory());
        addTearDown(other.close);
        final otherService = BackupService(other, MemorySafetyCopyStore());
        await otherService.restore(otherService.parse(json));
        expect((await other.select(other.notes).get()).single.title, 'Keep me');

        // An old (version 1) file has no "notes" table at all.
        (decoded['tables'] as Map).remove('notes');
        decoded['schemaVersion'] = 1;
        final old = BackupSnapshot.parse(
          jsonEncode(decoded),
          supportedSchemaVersion: 2,
        );
        expect(old.notes, isEmpty);
      },
    );
  });

  group('Note', () {
    final n = Note(
      id: '1',
      title: '',
      body: 'Shopping list\nmilk\neggs',
      isPinned: false,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    test('heading and preview come from the body when there is no title', () {
      expect(n.heading, 'Shopping list');
      expect(n.preview, 'milk\neggs');
      expect(n.matches('MILK'), isTrue);
      expect(n.matches('bread'), isFalse);
      expect(n.matches('  '), isTrue);
    });
  });

  group('screens', () {
    testWidgets('write a note, find it, edit it, delete and undo', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Notes');
      expect(find.text('No notes yet'), findsOneWidget);

      await tester.tap(find.byTooltip('New note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Ideas');
      await tester.enterText(
        find.widgetWithText(TextField, 'Write something...'),
        'Build a flip clock',
      );
      await tester.pump();
      expect(find.text('5 words'), findsOneWidget);
      // Leave: it saves by itself.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Ideas'), findsOneWidget);
      expect(find.text('Build a flip clock'), findsOneWidget);

      // Search.
      await tester.enterText(
        find.widgetWithText(TextField, 'Search notes'),
        'zzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching notes'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Search notes'),
        'flip',
      );
      await tester.pumpAndSettle();
      expect(find.text('Ideas'), findsOneWidget);

      // Open, delete, undo.
      await tester.tap(find.text('Ideas'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete note'));
      // No question first: Undo brings it back.
      await tester.pumpAndSettle();
      expect(find.text('Note deleted'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Ideas'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.text('Ideas'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('long-press a note: action popup with pin and delete', (
      tester,
    ) async {
      final app = TestApp();
      final repo = DriftNoteRepository(app.db);
      await repo.createNote(title: 'Hold me');
      await app.pump(tester);
      await openFromDrawer(tester, 'Notes');
      await tester.longPress(find.text('Hold me'));
      await tester.pumpAndSettle();
      expect(find.text('Pin to top'), findsOneWidget);
      await tester.tap(find.text('Pin to top'));
      await tester.pumpAndSettle();
      expect(find.text('Pinned'), findsOneWidget);

      await tester.longPress(find.text('Hold me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Hold me'), findsNothing);
      await app.shutDown(tester);
    });

    testWidgets('a note deleted before it was saved comes back with Undo', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Notes');
      await tester.tap(find.byTooltip('New note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Just typed');
      await tester.tap(find.byTooltip('Delete note'));
      await tester.pumpAndSettle();
      expect(find.text('Just typed'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Just typed'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('an empty new note is not kept', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Notes');
      await tester.tap(find.byTooltip('New note'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('No notes yet'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('pinned notes get their own section', (tester) async {
      final app = TestApp();
      final repo = DriftNoteRepository(app.db);
      await repo.createNote(title: 'Plain');
      await repo.createNote(title: 'Important', isPinned: true);
      await app.pump(tester);
      await openFromDrawer(tester, 'Notes');
      expect(find.text('Pinned'), findsOneWidget);
      expect(find.text('Others'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('a note becomes a task without a date, with undo', (
      tester,
    ) async {
      final app = TestApp();
      await DriftNoteRepository(app.db)
          .createNote(title: 'Call the bank', body: 'Ask about the fee');
      await app.pump(tester);
      await openFromDrawer(tester, 'Notes');
      await tester.tap(find.byTooltip('Make a task of it'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      var row = await app.db.select(app.db.tasks).getSingle();
      expect(row.title, 'Call the bank');
      expect(row.notes, 'Ask about the fee');
      expect(row.dueAt, isNull);
      expect(row.deletedAt, isNull);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      row = await app.db.select(app.db.tasks).getSingle();
      expect(row.deletedAt, isNotNull);
      await app.shutDown(tester);
    });

    testWidgets('notes page survives a tiny screen at 200% font', (
      tester,
    ) async {
      final app = TestApp();
      final repo = DriftNoteRepository(app.db);
      await repo.createNote(
        title: 'A very long note title that keeps going and going',
        body: 'Body ' * 80,
        colorValue: 0xFFEF5350,
      );
      await app.pump(tester, size: const Size(320, 568), textScale: 2);
      await openFromDrawer(tester, 'Notes');
      expect(tester.takeException(), isNull);
      await app.shutDown(tester);
    });
  });
}
