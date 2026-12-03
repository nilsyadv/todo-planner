import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/notifications/notification_providers.dart';
import 'core/platform/fullscreen.dart';
import 'core/router/app_router.dart';
import 'features/auth/presentation/app_lock.dart';
import 'core/theme/app_scroll.dart';
import 'core/theme/app_theme.dart';
import 'features/backup/presentation/backup_providers.dart';
import 'features/focus_blocking/presentation/focus_block_providers.dart';
import 'features/settings/domain/app_settings.dart';
import 'features/settings/presentation/settings_providers.dart';
import 'features/widget/presentation/widget_providers.dart';

class PlannerApp extends ConsumerWidget {
  const PlannerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Starts notification scheduling; failures must not break the UI.
    ref.watch(reminderSyncProvider);
    ref.watch(widgetSyncProvider);
    ref.watch(autoBackupRunnerProvider);
    ref.watch(focusScheduleSyncProvider);
    final settings =
        ref.watch(appSettingsControllerProvider).value ?? const AppSettings();
    final option = themeById(settings.themeId);
    // The launcher icon follows the theme (when the user allows it).
    ref.listen(appSettingsControllerProvider, (prev, next) {
      final v = next.value;
      if (v == null) return;
      // The icon picked on the theme screen, else the theme's own (if the
      // person lets the icon follow the theme).
      final wants = v.appIconId != null || v.themeAppIcon;
      final p = prev?.value;
      if (!wants ||
          (p != null &&
              p.launcherIconId == v.launcherIconId &&
              p.themeAppIcon == v.themeAppIcon)) {
        return;
      }
      // Applied when the app goes to the background (see AppIconSync).
      ref.read(appIconSyncProvider).request(v.launcherIconId, [
        // Only themes with an icon of their own have a launcher alias.
        for (final t in appThemeOptions)
          if (t.iconId == null) t.id,
      ]);
    });
    ref.watch(fullscreenProvider);
    return MaterialApp.router(
      title: 'TODO Planner',
      theme: AppTheme.light(option, settings),
      darkTheme: AppTheme.dark(option, settings),
      themeMode: option.forceDark
          ? ThemeMode.dark
          : AppTheme.mode(settings.themeMode),
      routerConfig: ref.watch(appRouterProvider),
      scrollBehavior: const AppScrollBehavior(),
      // Themes glide into each other instead of snapping.
      themeAnimationDuration: const Duration(milliseconds: 450),
      themeAnimationCurve: Curves.easeInOutCubic,
      // Bar icons follow the theme: light icons on dark, dark on light.
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final icons = dark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: const Color(0x00000000),
            statusBarIconBrightness: icons,
            systemNavigationBarColor: const Color(0x00000000),
            systemNavigationBarIconBrightness: icons,
            systemNavigationBarContrastEnforced: false,
          ),
          child: AppLockGate(
            rebuildOn: ref.read(appRouterProvider).routeInformationProvider,
            ringing: () =>
                ref
                    .read(appRouterProvider)
                    .routeInformationProvider
                    .value
                    .uri
                    .path ==
                '/ring',
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
