import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/home/presentation/home_screen.dart';
import 'package:planner/features/auth/presentation/auth_providers.dart';

import '../../support/fake_auth.dart';

import 'package:material_ui/material_ui.dart';
import 'package:planner/app.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/core/notifications/notification_providers.dart';
import 'package:planner/core/providers/database_provider.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/widget/presentation/widget_providers.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../support/fake_scheduler.dart';
import '../../support/fake_widget_gateway.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  late AppDatabase db;
  late DriftTaskRepository repo;
  late FakeWidgetGateway gateway;

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftTaskRepository(db);
    gateway = FakeWidgetGateway();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountStoreProvider.overrideWithValue(
            MemoryAccountStore(testAccount),
          ),
          appDatabaseProvider.overrideWithValue(db),
          reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
          widgetGatewayProvider.overrideWithValue(gateway),
        ],
        child: const PlannerApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shutDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  }

  testWidgets('pushes today to the widget on start and on every change', (
    tester,
  ) async {
    await repo.createTask(TaskDraft(title: 'Water plants', dueAt: today));
    await repo.createTask(
      TaskDraft(title: 'Later', dueAt: today.add(const Duration(days: 3))),
    );
    await pumpApp(tester);

    expect(gateway.pushes, isNotEmpty);
    expect(gateway.last.items.map((i) => i.title), ['Water plants']);
    expect(gateway.last.total, 1);
    expect(gateway.last.done, 0);

    final id = (await repo.watchTasks().first)
        .firstWhere((t) => t.title == 'Water plants')
        .id;
    await repo.setDone(id, true);
    await tester.pumpAndSettle();

    expect(gateway.last.done, 1);
    expect(gateway.last.items.single.done, isTrue);

    await repo.createTask(TaskDraft(title: 'New today', dueAt: today));
    await tester.pumpAndSettle();
    expect(gateway.last.total, 2);

    await shutDown(tester);
  });

  testWidgets('tapping the widget plus opens the new-task screen', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('What needs to be done?'), findsNothing);

    gateway.tap('planner://widget/new');
    await tester.pumpAndSettle();
    expect(find.text('What needs to be done?'), findsOneWidget);

    await shutDown(tester);
  });

  testWidgets('tapping a task on the widget opens it', (tester) async {
    final id = await repo.createTask(
      TaskDraft(title: 'Call mum', dueAt: today),
    );
    await pumpApp(tester);

    gateway.tap('planner://widget/task?id=$id');
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Call mum'), findsOneWidget);

    await shutDown(tester);
  });

  testWidgets('cold start from a widget tap opens the target', (tester) async {
    gateway.initial = Uri.parse('planner://widget/new');
    await pumpApp(tester);
    expect(find.text('What needs to be done?'), findsOneWidget);
    await shutDown(tester);
  });

  testWidgets('unknown or foreign links are ignored', (tester) async {
    await pumpApp(tester);
    gateway.tap('https://example.com/new');
    gateway.tap('planner://widget/open');
    await tester.pumpAndSettle();
    expect(find.text('What needs to be done?'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    await shutDown(tester);
  });
}
