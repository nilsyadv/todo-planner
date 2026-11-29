import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/theme/wallpaper.dart';
import '../domain/app_features.dart';

/// "1.0.0 (10032)", or empty when the platform cannot say (tests).
final appVersionProvider = FutureProvider.autoDispose<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  } catch (_) {
    return '';
  }
});

/// About: what the app is, its version, and everything it can do.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final version = ref.watch(appVersionProvider).value ?? '';

    Widget card(List<Widget> children) => Material(
      color: cardSurface(context),
      shape: cardShape(context),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Image.asset(
                  'assets/icon/icon.png',
                  width: 88,
                  height: 88,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.check_circle, size: 88, color: scheme.primary),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'TODO Planner',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (version.isNotEmpty)
                Text(
                  'Version $version',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Plan your day. Keep your focus.\n'
                'Offline-first, private, free: no ads and no subscription.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.play_circle_outline, size: 18),
                    label: const Text('Take the tour'),
                    onPressed: () => context.push('/welcome'),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.support_agent, size: 18),
                    label: const Text('Help & contact'),
                    onPressed: () => context.push('/contact'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Text(
              'EVERYTHING IT CAN DO  ·  $featureCount FEATURES',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ),
          for (final group in appFeatureGroups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
              child: Row(
                children: [
                  Icon(group.icon, size: 20, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      group.title,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
            card([
              for (final f in group.features)
                ListTile(
                  leading: Icon(f.icon),
                  title: Text(f.title),
                  subtitle: Text(f.description),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}
