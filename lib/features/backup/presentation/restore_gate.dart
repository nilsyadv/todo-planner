import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/ribbon_loader.dart';
import '../../auth/presentation/auth_providers.dart';
import 'backup_providers.dart';

/// Holds the app behind a loading screen while a device that offloaded its data
/// to the cloud on the last sign-out fetches it back. If the fetch fails the
/// data is safe in the cloud, so it offers a retry or a sign-out instead of
/// dropping the person into an empty app.
class RestoreGate extends ConsumerWidget {
  const RestoreGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Show the app unless we know this device was offloaded. The flag check is
    // cheap and, while it loads or is false, the app renders normally — so a
    // normal login never sees the loader (and tests never hang on it).
    final offloaded = ref.watch(deviceOffloadedProvider).value ?? false;
    if (!offloaded) return child;

    // Offloaded: hold the app behind the loader until the data is restored.
    final ready = ref.watch(appDataReadyProvider);
    return ready.when(
      data: (_) => child,
      loading: () => const _RestoreScreen(),
      error: (_, _) => _RestoreScreen(
        failed: true,
        onRetry: () => ref.invalidate(appDataReadyProvider),
        onSignOut: () => ref.read(authControllerProvider.notifier).signOut(),
      ),
    );
  }
}

class _RestoreScreen extends StatelessWidget {
  const _RestoreScreen({this.failed = false, this.onRetry, this.onSignOut});

  final bool failed;
  final VoidCallback? onRetry;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!failed) ...[
                const RibbonLoader(),
                const SizedBox(height: 20),
                Text(
                  'Loading your data…',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ] else ...[
                Icon(Icons.cloud_off, size: 48, color: cs.error),
                const SizedBox(height: 16),
                Text(
                  'Could not load your data',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your data is safe in the cloud. Check your connection and '
                  'try again.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: onSignOut, child: const Text('Sign out')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
