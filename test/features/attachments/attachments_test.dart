import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/attachments/data/drift_attachment_repository.dart';
import 'package:planner/features/attachments/data/file_attachment_files.dart';
import 'package:planner/features/attachments/domain/attachment.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/in_list.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  test('sizes read well', () {
    expect(formatBytes(12), '12 B');
    expect(formatBytes(340 * 1024), '340 KB');
    expect(formatBytes((1.2 * 1024 * 1024).round()), '1.2 MB');
  });

  test('file names are made safe', () {
    expect(
      FileAttachmentFiles.safeName('my plan (v2).pdf'),
      'my_plan__v2_.pdf',
    );
    expect(
      FileAttachmentFiles.safeName('../../etc/passwd'),
      '.._.._etc_passwd',
    );
    expect(FileAttachmentFiles.safeName(''), 'file');
  });

  group('repository', () {
    late AppDatabase db;
    late DriftAttachmentRepository repo;
    late String taskId;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftAttachmentRepository(db);
      taskId = await DriftTaskRepository(db)
          .createTask(const TaskDraft(title: 'Trip'));
    });
    tearDown(() => db.close());

    test('add, list, soft delete, restore', () async {
      final id = await repo.add(
        taskId,
        const PickedAttachment(
          name: 'ticket.pdf',
          path: '/x/ticket.pdf',
          isImage: false,
          sizeBytes: 2048,
        ),
      );
      var list = await repo.watchForTask(taskId).first;
      expect(list.single.name, 'ticket.pdf');
      expect(list.single.isImage, isFalse);

      await repo.delete(id);
      expect(await repo.watchForTask(taskId).first, isEmpty);
      await repo.restore(id);
      list = await repo.watchForTask(taskId).first;
      expect(list, hasLength(1));
    });
  });

  testWidgets('a task page adds a photo, shows it, removes it, undoes', (
    tester,
  ) async {
    final app = TestApp();
    final id = await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    app.attachmentFiles.next = const PickedAttachment(
      name: 'map.jpg',
      path: '/x/map.jpg',
      isImage: true,
      sizeBytes: 90 * 1024,
    );
    await app.pump(tester);
    await tester.tap(inList('Plan trip'));
    await tester.pumpAndSettle();
    expect(id, isNotEmpty);

    final add = find.text('Add photo');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(app.attachmentFiles.picked, [true]);
    expect(find.text('map.jpg'), findsOneWidget);
    expect(find.text('90 KB'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove map.jpg'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Attachment removed'), findsOneWidget);
    expect(find.text('map.jpg'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('map.jpg'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a refused file explains why', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    app.attachmentFiles.error = const AttachmentException(
      'That file is too big.',
    );
    await app.pump(tester);
    await tester.tap(inList('Plan trip'));
    await tester.pumpAndSettle();
    final add = find.text('Add file');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('That file is too big.'), findsOneWidget);
    await app.shutDown(tester);
  });
}
