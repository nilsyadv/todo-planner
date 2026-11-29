import 'package:planner/features/settings/data/app_settings_store.dart';
import 'package:planner/features/settings/domain/app_settings.dart';

class MemoryAppSettingsStore implements AppSettingsStore {
  MemoryAppSettingsStore([this.settings = const AppSettings()]);

  AppSettings settings;

  @override
  Future<AppSettings> load() async => settings;

  @override
  Future<void> save(AppSettings s) async => settings = s;
}
