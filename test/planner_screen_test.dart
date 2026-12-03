import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/auth/presentation/auth_providers.dart';

import 'support/fake_auth.dart';

import 'package:material_ui/material_ui.dart';
import 'package:planner/app.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/core/notifications/notification_providers.dart';
import 'package:planner/core/providers/database_provider.dart';
import 'package:planner/features/planner/domain/ai_plan.dart';
import 'package:planner/features/planner/domain/planner_exception.dart';
import 'package:planner/features/planner/domain/planner_settings.dart';
import 'package:planner/features/planner/presentation/planner_providers.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/widget/presentation/widget_providers.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'support/fake_planner.dart';
import 'support/fake_scheduler.dart';
import 'support/fake_widget_gateway.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  const ready = PlannerSettings(
    provider: AiProvider.openai,
    model: 'gpt-test',
    proxyUrl: 'https://planner.example.com',
    apiKey: 'sk-secret-123456',
  );

  late AppDatabase db;
  late MemoryPlannerSettingsStore store;
  late FakePlannerApi api;
  late FakeSpeechInput speech;
  late FakeReminderScheduler scheduler;

  AiPlan examPlan() => AiPlan.fromJson({
    'summary': 'A week of revision',
    'tasks': [
      {
        'title': 'Revise chapter 1',
        'date': '2026-11-25',
        'time': '09:00',
        'priority': 'high',
        'category': 'study',
        'subtasks': ['summary', 'practice quiz'],
        'repeat': {'frequency': 'daily'},
        'reminderMinutesBefore': 15,
      },
      {'title': 'Mock exam', 'date': '2026-11-28'},
      {'title': 'Buy stationery'},
    ],
  });

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = MemoryPlannerSettingsStore(settings: ready, consent: true);
    api = FakePlannerApi(result: examPlan());
    speech = FakeSpeechInput();
    scheduler = FakeReminderScheduler();
  });

  Future<void> openPlanner(WidgetTester tester) async {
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
          reminderSchedulerProvider.overrideWithValue(scheduler),
          widgetGatewayProvider.overrideWithValue(FakeWidgetGateway()),
          plannerSettingsStoreProvider.overrideWithValue(store),
          plannerApiProvider.overrideWithValue(api),
          speechInputProvider.overrideWithValue(speech),
        ],
        child: const PlannerApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('AI planner'));
    await tester.pumpAndSettle();
  }

  Future<void> shutDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  }

  Future<void> typeGoal(
    WidgetTester tester, [
    String text = 'Prepare for my exam',
  ]) async {
    await tester.enterText(find.widgetWithText(TextField, '').first, text);
    await tester.pump();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<List<String>> titles() async => (await DriftTaskRepository(
    db,
  ).watchTasks().first).map((t) => t.title).toList();

  group('setup', () {
    testWidgets('unconfigured: card shown, Plan opens settings, saving works', (
      tester,
    ) async {
      store.settings = const PlannerSettings();
      await openPlanner(tester);
      expect(find.text('Set up the AI planner'), findsOneWidget);

      await typeGoal(tester);
      await tapText(tester, 'Plan');
      expect(find.text('AI planner settings'), findsOneWidget);
      expect(api.calls, isEmpty);

      // Anthropic is the default provider, with its default model pre-filled.
      expect(
        find.widgetWithText(TextFormField, 'claude-opus-5-5'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'API key'),
        'sk-ant-abcdef123456',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Proxy address'),
        'https://planner.example.com/',
      );
      await tapText(tester, 'Save');

      expect(store.settings.provider, AiProvider.anthropic);
      expect(store.settings.model, 'claude-opus-5-5');
      expect(store.settings.apiKey, 'sk-ant-abcdef123456');
      expect(store.settings.proxyUrl, 'https://planner.example.com');
      expect(find.text('AI planner settings'), findsNothing);
      expect(find.text('Set up the AI planner'), findsNothing);
      await shutDown(tester);
    });

    testWidgets('settings validate before saving', (tester) async {
      store.settings = const PlannerSettings();
      await openPlanner(tester);
      await tester.tap(find.byTooltip('AI planner settings'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'API key'),
        'short',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Proxy address'),
        'ftp://x',
      );
      await tapText(tester, 'Save');

      expect(find.text('Paste your API key.'), findsOneWidget);
      expect(find.textContaining('https://'), findsWidgets);
      expect(store.saves, 0);
      expect(find.text('AI planner settings'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('changing provider swaps the default model, not a typed one', (
      tester,
    ) async {
      store.settings = const PlannerSettings();
      await openPlanner(tester);
      await tester.tap(find.byTooltip('AI planner settings'));
      await tester.pumpAndSettle();

      Future<void> pick(String label) async {
        await tester.tap(find.byType(DropdownButtonFormField<AiProvider>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await pick('OpenAI');
      // Default model of Anthropic is gone; OpenAI has none.
      expect(
        find.widgetWithText(TextFormField, 'claude-opus-5-5'),
        findsNothing,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Model'),
        'gpt-4o-mini',
      );
      await pick('Google Gemini');
      expect(find.widgetWithText(TextFormField, 'gpt-4o-mini'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('the saved key can be removed', (tester) async {
      await openPlanner(tester);
      await tester.tap(find.byTooltip('AI planner settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Remove saved key'));
      await tapText(tester, 'Remove saved key');
      expect(store.settings.apiKey, isEmpty);
      expect(find.text('Set up the AI planner'), findsOneWidget);
      await shutDown(tester);
    });
  });

  group('planning', () {
    testWidgets('Plan is disabled until there is a goal', (tester) async {
      await openPlanner(tester);
      final button = find.widgetWithText(FilledButton, 'Plan');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await typeGoal(tester);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      await shutDown(tester);
    });

    testWidgets('first use asks for consent, then plans and adds the picks', (
      tester,
    ) async {
      store.consent = false;
      await openPlanner(tester);
      await typeGoal(tester, '  Prepare for my exam  ');
      await tapText(tester, 'Plan');

      expect(find.text('Send your goal to the AI?'), findsOneWidget);
      expect(find.textContaining('OpenAI'), findsWidgets);
      expect(
        find.textContaining('existing tasks are not sent'),
        findsOneWidget,
      );
      expect(api.calls, isEmpty);

      await tapText(tester, 'Continue');
      expect(store.consent, isTrue);

      // What was sent.
      expect(api.calls, hasLength(1));
      final call = api.calls.single;
      expect(call.text, 'Prepare for my exam');
      expect(call.settings.apiKey, 'sk-secret-123456');
      expect(call.timezone, 'UTC');
      expect(call.categories, ['Personal', 'Work', 'Study']);

      // Suggestions.
      expect(find.text('A week of revision'), findsOneWidget);
      expect(find.text('Revise chapter 1'), findsOneWidget);
      expect(find.text('Mock exam'), findsOneWidget);
      expect(find.text('Buy stationery'), findsOneWidget);
      expect(find.text('Add 3 tasks'), findsOneWidget);
      expect(find.textContaining('Every day'), findsOneWidget);
      expect(find.textContaining('high priority'), findsOneWidget);
      expect(find.textContaining('2 checklist items'), findsOneWidget);

      // Drop one, rename another.
      await tester.tap(find.byType(Checkbox).at(1)); // Mock exam
      await tester.pump();
      expect(find.text('Add 2 tasks'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit "Buy stationery"'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Buy stationery'),
        'Buy pens and paper',
      );
      await tester.ensureVisible(find.text('Done'));
      await tapText(tester, 'Done');
      expect(find.text('Buy pens and paper'), findsOneWidget);

      await tester.tap(find.text('Add 2 tasks'));
      // Not pumpAndSettle: the message popup closes itself after 2 s.
      await tester.pump(const Duration(milliseconds: 600));

      // Back on the task list with a confirmation.
      expect(find.text('Added 2 tasks.'), findsOneWidget);
      final tasks = await DriftTaskRepository(db).watchTasks().first;
      expect(tasks.map((t) => t.title).toSet(), {
        'Revise chapter 1',
        'Buy pens and paper',
      });

      final revise = tasks.firstWhere((t) => t.title == 'Revise chapter 1');
      expect(revise.isRecurring, isTrue);
      expect(revise.priority.name, 'high');
      expect(revise.reminders.map((r) => r.offsetMinutes), [15]);
      expect(revise.subtasks.map((s) => s.title), ['summary', 'practice quiz']);
      expect(revise.hasDueTime, isTrue);
      final study = (await db.select(db.categories).get()).firstWhere(
        (c) => c.name == 'Study',
      );
      expect(
        revise.categoryId,
        study.id,
        reason: '"study" matched ignoring case',
      );
      await shutDown(tester);
    });

    testWidgets('consent is asked once; declining sends nothing', (
      tester,
    ) async {
      store.consent = false;
      await openPlanner(tester);
      await typeGoal(tester);
      await tapText(tester, 'Plan');
      await tapText(tester, 'Cancel');
      expect(api.calls, isEmpty);
      expect(store.consent, isFalse);
      expect(find.text('What do you want to get done?'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('with consent already given there is no dialog', (
      tester,
    ) async {
      await openPlanner(tester);
      await typeGoal(tester);
      await tapText(tester, 'Plan');
      expect(find.text('Send your goal to the AI?'), findsNothing);
      expect(api.calls, hasLength(1));
      await shutDown(tester);
    });

    testWidgets('shows progress while waiting', (tester) async {
      api.gate = Completer<void>();
      await openPlanner(tester);
      await typeGoal(tester);
      await tester.tap(find.text('Plan'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Planning...'), findsOneWidget);
      api.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Planning...'), findsNothing);
      expect(find.text('Revise chapter 1'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets(
      'Back returns to the goal, text kept; nothing selected disables Add',
      (tester) async {
        await openPlanner(tester);
        await typeGoal(tester, 'My goal');
        await tapText(tester, 'Plan');

        for (var i = 0; i < 3; i++) {
          await tester.tap(find.byType(Checkbox).at(i));
        }
        await tester.pump();
        expect(find.text('Nothing selected'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Nothing selected'),
              )
              .onPressed,
          isNull,
        );

        await tapText(tester, 'Back');
        expect(find.text('My goal'), findsOneWidget);
        expect(await titles(), isEmpty);
        await shutDown(tester);
      },
    );

    testWidgets('a suggestion can be unticked by tapping its row', (
      tester,
    ) async {
      await openPlanner(tester);
      await typeGoal(tester);
      await tapText(tester, 'Plan');
      await tapText(tester, 'Mock exam');
      expect(find.text('Add 2 tasks'), findsOneWidget);
      await shutDown(tester);
    });
  });

  group('errors', () {
    testWidgets('a rejected key points to settings', (tester) async {
      api.error = const PlannerException(
        PlannerErrorKind.keyRejected,
        'The AI provider rejected your API key. Check the key and the provider in settings.',
      );
      await openPlanner(tester);
      await typeGoal(tester, 'Keep this text');
      await tapText(tester, 'Plan');

      expect(find.textContaining('rejected your API key'), findsOneWidget);
      expect(find.text('Keep this text'), findsOneWidget);
      await tapText(tester, 'Open settings');
      expect(find.text('AI planner settings'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('a network error can simply be retried', (tester) async {
      api.error = const PlannerException(
        PlannerErrorKind.network,
        'Could not reach the planner proxy.',
      );
      await openPlanner(tester);
      await typeGoal(tester);
      await tapText(tester, 'Plan');
      expect(find.textContaining('Could not reach'), findsOneWidget);
      expect(find.text('Open settings'), findsNothing);

      api.error = null;
      await tapText(tester, 'Plan');
      expect(find.textContaining('Could not reach'), findsNothing);
      expect(find.text('Revise chapter 1'), findsOneWidget);
      expect(api.calls, hasLength(2));
      await shutDown(tester);
    });

    testWidgets('an unexpected exception is shown, not swallowed', (
      tester,
    ) async {
      final broken = _ThrowingApi();
      await tester.pumpWidget(const SizedBox());
      // Reuse the standard setup but with an API that throws a non-Planner error.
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
            reminderSchedulerProvider.overrideWithValue(scheduler),
            widgetGatewayProvider.overrideWithValue(FakeWidgetGateway()),
            plannerSettingsStoreProvider.overrideWithValue(store),
            plannerApiProvider.overrideWithValue(broken),
            speechInputProvider.overrideWithValue(speech),
          ],
          child: const PlannerApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('AI planner'));
      await tester.pumpAndSettle();
      await typeGoal(tester);
      await tapText(tester, 'Plan');
      expect(find.textContaining('Something went wrong'), findsOneWidget);
      await shutDown(tester);
    });
  });

  group('voice', () {
    testWidgets('dictation fills the goal, appending to what is there', (
      tester,
    ) async {
      await openPlanner(tester);
      await typeGoal(tester, 'Exam prep.');

      await tester.tap(find.byTooltip('Speak your goal'));
      await tester.pumpAndSettle();
      expect(speech.starts, 1);
      expect(find.text('Listening...'), findsOneWidget);

      speech.say('study maths');
      await tester.pump();
      expect(find.text('Exam prep. study maths'), findsOneWidget);

      speech.say('study maths every evening', isFinal: true);
      await tester.pump();
      expect(find.text('Exam prep. study maths every evening'), findsOneWidget);

      speech.finish();
      await tester.pump();
      expect(find.text('Listening...'), findsNothing);
      await shutDown(tester);
    });

    testWidgets('tapping the mic again stops listening', (tester) async {
      await openPlanner(tester);
      await tester.tap(find.byTooltip('Speak your goal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Stop listening'));
      await tester.pumpAndSettle();
      expect(speech.stops, greaterThanOrEqualTo(1));
      expect(find.text('Listening...'), findsNothing);
      await shutDown(tester);
    });

    testWidgets('unavailable microphone explains itself', (tester) async {
      speech.available = false;
      await openPlanner(tester);
      await tester.tap(find.byTooltip('Speak your goal'));
      // Not pumpAndSettle: the message popup closes itself after 2 s.
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.textContaining('Voice input is not available'),
        findsOneWidget,
      );
      expect(find.text('Listening...'), findsNothing);
      await shutDown(tester);
    });

    testWidgets('planning stops dictation first', (tester) async {
      await openPlanner(tester);
      await tester.tap(find.byTooltip('Speak your goal'));
      await tester.pumpAndSettle();
      speech.say('plan a trip');
      await tester.pump();
      final before = speech.stops;

      await tapText(tester, 'Plan');
      expect(speech.stops, greaterThan(before));
      expect(api.calls.single.text, 'plan a trip');
      await shutDown(tester);
    });
  });
}

class _ThrowingApi extends FakePlannerApi {
  @override
  Future<AiPlan> plan({
    required PlannerSettings settings,
    required String text,
    required DateTime today,
    required String timezone,
    required List<String> categories,
  }) async => throw StateError('boom');
}
