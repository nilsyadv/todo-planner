import 'package:planner/features/shell/presentation/pill_nav.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:planner/features/holidays/presentation/holiday_providers.dart';

import 'fake_holidays.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/app.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/core/notifications/notification_providers.dart';
import 'package:planner/core/providers/database_provider.dart';
import 'package:planner/features/attachments/presentation/attachment_providers.dart';
import 'package:planner/features/focus_blocking/presentation/focus_block_providers.dart';
import 'package:planner/features/auth/data/email_auth.dart';
import 'package:planner/features/auth/data/saved_login.dart';
import 'package:planner/features/auth/presentation/auth_providers.dart';
import 'package:planner/features/backup/presentation/backup_providers.dart';
import 'package:planner/features/clock/presentation/clock_screen.dart';
import 'package:planner/features/planner/domain/planner_settings.dart';
import 'package:planner/features/planner/presentation/planner_providers.dart';
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:planner/features/settings/presentation/settings_providers.dart';
import 'package:planner/features/widget/presentation/widget_providers.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'fake_attachments.dart';
import 'fake_auth.dart';
import 'fake_focus_block.dart';
import 'fake_focus_audio.dart';
import 'fake_media.dart';
import 'fake_backup_gateways.dart';
import 'fake_planner.dart';
import 'fake_settings.dart';
import 'fake_scheduler.dart';
import 'fake_widget_gateway.dart';
import 'memory_safety_store.dart';

/// The whole app on an in-memory database with every platform seam faked.
class TestApp {
  TestApp({
    AppSettings settings = const AppSettings(),
    bool signedIn = true,
    bool tour = false,
  }) : db = AppDatabase(NativeDatabase.memory()),
       accounts = MemoryAccountStore(signedIn ? testAccount : null),
       // The welcome tour is off in tests unless one asks for it.
       settingsStore = MemoryAppSettingsStore(
         tour ? settings : settings.copyWith(tourSeen: true),
       );

  final AppDatabase db;
  final MemoryAccountStore accounts;
  final auth = FakeAuthGateway();
  final emailAccounts = MemoryEmailCredentialStore();
  final mailer = FakeMailer();
  final deviceLock = FakeDeviceLock();
  final attachmentFiles = FakeAttachmentFiles();
  final focusBlock = FakeFocusBlockGateway();
  final savedLogin = MemorySavedLoginStore();
  final MemoryAppSettingsStore settingsStore;

  final focusAudio = FakeFocusAudio();
  final focusSongs = MemoryFocusSongStore();
  final media = FakeUserMedia();
  final scheduler = FakeReminderScheduler();
  final widgetGateway = FakeWidgetGateway();
  final backupFiles = FakeBackupFileGateway();
  final drive = FakeDriveGateway();
  final safety = MemorySafetyCopyStore();
  final plannerStore = MemoryPlannerSettingsStore(
    settings: const PlannerSettings(
      provider: AiProvider.openai,
      model: 'gpt-test',
      proxyUrl: 'https://planner.example.com',
      apiKey: 'sk-secret-123456',
    ),
    consent: true,
  );
  final plannerApi = FakePlannerApi();
  final speech = FakeSpeechInput();

  /// Tests of the dock's own auto-hide set this before pumping.
  bool dockAutoHide = false;

  List<Override> get overrides => [
    holidayGatewayProvider.overrideWithValue(FakeHolidayGateway()),
    if (!dockAutoHide) dockAutoHideProvider.overrideWith((ref) => false),
    appDatabaseProvider.overrideWithValue(db),
    reminderSchedulerProvider.overrideWithValue(scheduler),
    widgetGatewayProvider.overrideWithValue(widgetGateway),
    backupFileGatewayProvider.overrideWithValue(backupFiles),
    driveGatewayProvider.overrideWithValue(drive),
    safetyCopyStoreProvider.overrideWithValue(safety),
    plannerSettingsStoreProvider.overrideWithValue(plannerStore),
    plannerApiProvider.overrideWithValue(plannerApi),
    speechInputProvider.overrideWithValue(speech),
    appSettingsStoreProvider.overrideWithValue(settingsStore),
    focusAudioProvider.overrideWithValue(focusAudio),
    focusSongStoreProvider.overrideWithValue(focusSongs),
    userMediaProvider.overrideWithValue(media),
    accountStoreProvider.overrideWithValue(accounts),
    authGatewayProvider.overrideWithValue(auth),
    passwordResetMailerProvider.overrideWithValue(mailer),
    deviceLockProvider.overrideWithValue(deviceLock),
    attachmentFilesProvider.overrideWithValue(attachmentFiles),
    focusBlockGatewayProvider.overrideWithValue(focusBlock),
    savedLoginStoreProvider.overrideWithValue(savedLogin),
    // Few rounds: fast tests; the real count is covered by its own tests.
    emailAuthServiceProvider.overrideWithValue(
      EmailAuthService(emailAccounts, iterations: 50),
    ),
  ];

  static void setUpAll() {
    tz_data.initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  /// Pumps the app. [size] is a logical size at devicePixelRatio 1;
  /// [textScale] simulates the system font size setting.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(800, 2400),
    double textScale = 1.0,
    bool autoHideDock = false,
  }) async {
    dockAutoHide = autoHideDock;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...overrides,
          if (dockAutoHide) ...[
            dockIdleProvider.overrideWith((ref) => const Duration(hours: 1)),
          ],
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
}
