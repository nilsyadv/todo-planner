import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/settings/data/app_settings_store.dart';
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('themes', () {
    test('eleven themes, unique ids, the default exists', () {
      final ids = appThemeOptions.map((t) => t.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids, hasLength(11));
      expect(ids, contains(defaultThemeId));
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
