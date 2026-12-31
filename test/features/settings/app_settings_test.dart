import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/focus_blocking/domain/block_schedule.dart';
import 'package:planner/features/settings/data/app_settings_store.dart';
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('copyWith keeps and changes every focus and summary field', () {
    const s = AppSettings();
    final t = s.copyWith(
      focusBlocking: true,
      blockedApps: ['a'],
      blockSilence: false,
      blockWithPomodoro: false,
      blockWithClock: false,
      summaryMorning: true,
      summaryMorningMinutes: 500,
      summaryEvening: true,
      summaryEveningMinutes: 1300,
      blockSchedules: const [
        BlockSchedule(id: 'x', days: 1, startMinutes: 1, endMinutes: 2),
      ],
    );
    expect(t.focusBlocking, isTrue);
    expect(t.blockedApps, ['a']);
    expect(t.blockSilence, isFalse);
    expect(t.blockWithPomodoro, isFalse);
    expect(t.blockWithClock, isFalse);
    expect(t.summaryMorning, isTrue);
    expect(t.summaryMorningMinutes, 500);
    expect(t.summaryEvening, isTrue);
    expect(t.summaryEveningMinutes, 1300);
    expect(t.blockSchedules.single.id, 'x');
    // Changing one field keeps the rest.
    final u = t.copyWith(nagMinutes: 5);
    expect(u.blockSchedules.single.id, 'x');
    expect(u.summaryEveningMinutes, 1300);
  });

  group('themes', () {
    test(
      'Daylight, Glass and five calm themes, unique ids, the default exists',
      () {
        final ids = appThemeOptions.map((t) => t.id).toList();
        expect(ids.toSet(), hasLength(ids.length));
        expect(ids, hasLength(7));
        expect(ids, contains(defaultThemeId));
      },
    );

    test('an unknown or retired theme id falls back to the default', () {
      expect(themeById('jarvis').id, defaultThemeId);
      expect(themeById(null).id, defaultThemeId);
      expect(themeById('sage').id, 'sage');
    });

    test('every theme without an own icon points at one that has it', () {
      final withIcon = {
        for (final t in appThemeOptions)
          if (t.iconId == null) t.id,
      };
      for (final t in appThemeOptions) {
        expect(withIcon, contains(t.launcherIcon), reason: t.id);
      }
    });

    test('unknown ids fall back to the default', () {
      expect(themeById('nope').id, defaultThemeId);
      expect(themeById(null).id, defaultThemeId);
    });
  });

  group('PrefsAppSettingsStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('defaults when nothing is saved', () async {
      final s = await PrefsAppSettingsStore().load();
      expect(s.themeId, defaultThemeId);
      expect(s.themeMode, AppThemeMode.system);
    });

    test('round trip', () async {
      final store = PrefsAppSettingsStore();
      await store.save(
        const AppSettings(themeId: 'sage', themeMode: AppThemeMode.dark),
      );
      final s = await PrefsAppSettingsStore().load();
      expect(s.themeId, 'sage');
      expect(s.themeMode, AppThemeMode.dark);
    });

    test('garbage values fall back to defaults', () async {
      SharedPreferences.setMockInitialValues({
        'settings.themeId': 'removed-theme',
        'settings.themeMode': 'sepia',
      });
      final s = await PrefsAppSettingsStore().load();
      expect(s.themeId, defaultThemeId);
      expect(s.themeMode, AppThemeMode.system);
    });

    test('signed out: the look used last on this device, no photo', () async {
      Future<AppSettings> out() =>
          PrefsAppSettingsStore(prefix: 'u.none.', signedOut: true).load();
      expect((await out()).themeId, defaultThemeId);

      final sam = PrefsAppSettingsStore(prefix: 'u.sam.');
      final kim = PrefsAppSettingsStore(prefix: 'u.kim.');
      await sam.save(
        const AppSettings(
          themeId: 'sage',
          themeMode: AppThemeMode.dark,
          fontId: 'poppins',
          wallpaperPath: '/private/photo.jpg',
          appLock: true,
        ),
      );
      final look = await out();
      expect(look.themeId, 'sage');
      expect(look.themeMode, AppThemeMode.dark);
      expect(look.fontId, 'poppins');
      expect(look.wallpaperPath, isNull);
      expect(look.appLock, isFalse);

      await kim.save(const AppSettings(themeId: 'night'));
      expect((await out()).themeId, 'night');
      expect((await out()).fontId, isNull);
      // Signing in again is enough, without changing anything.
      await sam.load();
      expect((await out()).themeId, 'sage');
    });
  });
}
