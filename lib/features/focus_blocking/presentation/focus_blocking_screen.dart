import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/wallpaper.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../domain/focus_block.dart';
import 'focus_block_providers.dart';

/// How many times "I need it" was used on the Stay focused screen.
final _bypassCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(focusBlockGatewayProvider).bypassCount(),
);

/// Settings > Focus blocking: pick the apps to cover while you focus, and
/// give the permissions that make it work.
class FocusBlockingScreen extends ConsumerStatefulWidget {
  const FocusBlockingScreen({super.key});

  @override
  ConsumerState<FocusBlockingScreen> createState() =>
      _FocusBlockingScreenState();
}

class _FocusBlockingScreenState extends ConsumerState<FocusBlockingScreen> {
  late final AppLifecycleListener _lifecycle;
  final _icons = <String, Future<Uint8List?>>{};
  String _query = '';

  @override
  void initState() {
    super.initState();
    // Back from a system settings screen: look at the permissions again.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(focusBlockStatusProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<Uint8List?> _icon(String package) => _icons.putIfAbsent(
    package,
    () => ref.read(focusBlockGatewayProvider).appIcon(package),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings =
        ref.watch(appSettingsControllerProvider).value ?? const AppSettings();
    final controller = ref.read(appSettingsControllerProvider.notifier);
    final status =
        ref.watch(focusBlockStatusProvider).value ?? const FocusBlockStatus();
    final gateway = ref.read(focusBlockGatewayProvider);
    final apps = ref.watch(installedAppsProvider);
    final chosen = settings.blockedApps.toSet();
    final bypassed = ref.watch(_bypassCountProvider).value ?? 0;

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.primary,
        ),
      ),
    );

    // A Material, not a coloured box: list tiles paint their ink on it.
    Widget card(List<Widget> children) => Material(
      color: cardSurface(context),
      shape: cardShape(context),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );

    Widget permission({
      required IconData icon,
      required String title,
      required String subtitle,
      required bool granted,
      required String kind,
      bool required = false,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: Icon(
            granted
                ? Icons.check_circle
                : (required ? Icons.error_outline : Icons.circle_outlined),
            color: granted
                ? theme.colorScheme.primary
                : (required ? theme.colorScheme.error : null),
          ),
          title: Text(required ? '$title (needed)' : title),
          subtitle: Text(subtitle),
        ),
        if (!granted)
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
            child: OutlinedButton.icon(
              icon: Icon(icon, size: 18),
              label: const Text('Allow in settings'),
              onPressed: () => gateway.openSettings(kind),
            ),
          ),
      ],
    );

    // Suggested apps first (when installed), then everything else.
    final all = apps.value ?? const <InstalledApp>[];
    final q = _query.trim().toLowerCase();
    bool matches(InstalledApp a) =>
        q.isEmpty ||
        a.label.toLowerCase().contains(q) ||
        a.package.toLowerCase().contains(q);
    final suggested = [
      for (final a in all)
        if (suggestedBlockPackages.containsKey(a.package) && matches(a)) a,
    ];
    final others = [
      for (final a in all)
        if (!suggestedBlockPackages.containsKey(a.package) && matches(a)) a,
    ];
    final rows = <Object>[
      if (suggested.isNotEmpty) 'Suggested',
      ...suggested,
      if (others.isNotEmpty) 'All apps',
      ...others,
    ];

    Widget appTile(InstalledApp a) => CheckboxListTile(
      value: chosen.contains(a.package),
      secondary: FutureBuilder<Uint8List?>(
        future: _icon(a.package),
        builder: (context, snap) => snap.data == null
            ? const SizedBox(width: 40, height: 40, child: Icon(Icons.apps))
            : Image.memory(snap.data!, width: 40, height: 40),
      ),
      title: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis),
      onChanged: (on) {
        final next = {...chosen};
        (on ?? false) ? next.add(a.package) : next.remove(a.package);
        controller.setBlockedApps(next.toList()..sort());
      },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Focus blocking')),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(
                  'While you focus, the apps you pick are covered by a Stay '
                  'focused screen. The phone, settings and this app always '
                  'stay available.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                card([
                  SwitchListTile(
                    secondary: const Icon(Icons.block),
                    title: const Text('Block apps while I focus'),
                    subtitle: Text(
                      settings.blockedApps.isEmpty
                          ? 'Choose the apps below first.'
                          : '${settings.blockedApps.length} '
                                '${settings.blockedApps.length == 1 ? 'app' : 'apps'} '
                                'chosen',
                    ),
                    value: settings.focusBlocking,
                    onChanged: controller.setFocusBlocking,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.timer_outlined),
                    title: const Text('During Pomodoro focus blocks'),
                    value: settings.blockWithPomodoro,
                    onChanged: controller.setBlockWithPomodoro,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.self_improvement),
                    title: const Text('In the Focus clock'),
                    subtitle: const Text('Study, gym and meditation modes'),
                    value: settings.blockWithClock,
                    onChanged: controller.setBlockWithClock,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_off_outlined),
                    title: const Text('Silence their notifications'),
                    subtitle: Text(
                      status.notificationAccess
                          ? 'Removed while you focus. Only the app name is '
                                'read, never the message.'
                          : 'Needs notification access (below).',
                    ),
                    value: settings.blockSilence,
                    onChanged: controller.setBlockSilence,
                  ),
                ]),
                section('Permissions'),
                if (!status.ready)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Allow the two needed ones, or nothing can be blocked.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                card([
                  permission(
                    icon: Icons.visibility_outlined,
                    title: 'Usage access',
                    subtitle: 'Lets the app see which app is open.',
                    granted: status.usageAccess,
                    kind: 'usage',
                    required: true,
                  ),
                  permission(
                    icon: Icons.layers_outlined,
                    title: 'Display over other apps',
                    subtitle: 'Shows the Stay focused screen.',
                    granted: status.overlay,
                    kind: 'overlay',
                    required: true,
                  ),
                  permission(
                    icon: Icons.notifications_outlined,
                    title: 'Notification access',
                    subtitle: 'Optional: silences notifications of blocked apps.',
                    granted: status.notificationAccess,
                    kind: 'notification',
                  ),
                  permission(
                    icon: Icons.battery_charging_full_outlined,
                    title: 'Keep running in the background',
                    subtitle:
                        'Recommended: some phones stop the blocker to save battery.',
                    granted: status.batteryExempt,
                    kind: 'battery',
                  ),
                ]),
                section('Apps to block'),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search apps',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                if (apps.isLoading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (!apps.isLoading && all.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No apps found on this device.'),
                  ),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final row = rows[i];
                if (row is String) return section(row);
                return appTile(row as InstalledApp);
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Text(
                bypassed == 0
                    ? 'On the Stay focused screen, "I need it" waits 15 '
                          'seconds, then opens the app for 5 minutes.'
                    : 'You used "I need it" $bypassed '
                          '${bypassed == 1 ? 'time' : 'times'}. It waits 15 '
                          'seconds, then opens the app for 5 minutes.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
