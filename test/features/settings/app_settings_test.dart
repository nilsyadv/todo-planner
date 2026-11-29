import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/theme/wallpaper.dart';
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
    test('twelve themes, unique ids, the default exists', () {
      final ids = appThemeOptions.map((t) => t.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids, hasLength(12));
      expect(ids, contains(defaultThemeId));
    });

    test('Sendcircle: flat white, black and lime, with a borrowed icon', () {
      final t = themeById('sendcircle');
      expect(t.name, 'Sendcircle');
      expect(t.motif, WallpaperMotif.plain);
      expect(t.font, 'Inter');
      // It has no launcher alias of its own: it uses another theme's icon.
      expect(t.iconId, isNotNull);
      expect(const AppSettings(themeId: 'sendcircle').launcherIconId, t.iconId);
      expect(
        appThemeOptions.where((o) => o.iconId == null).map((o) => o.id),
        isNot(contains('sendcircle')),
        reason: 'only themes with an icon alias are offered as icons',
      );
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
        const AppSettings(themeId: 'forest', themeMode: AppThemeMode.dark),
      );
      final s = await PrefsAppSettingsStore().load();
      expect(s.themeId, 'forest');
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
  });
}
