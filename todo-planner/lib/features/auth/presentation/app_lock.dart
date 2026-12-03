import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/settings_providers.dart';
import '../data/saved_login.dart';
import 'auth_providers.dart';

/// How long the app may stay in the background before it locks again.
const appLockGrace = Duration(seconds: 30);

/// Covers the app with a lock screen until the person passes the phone's
/// fingerprint / screen lock, when "Lock the app" is on. Alarms are never
/// blocked: the ring screen sits above the lock.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({
    super.key,
    required this.child,
    this.ringing,
    this.rebuildOn,
  });

  final Widget child;

  /// True while the alarm screen shows (it must stay reachable).
  final bool Function()? ringing;

  /// Changes here re-check [ringing] (the router's location).
  final Listenable? rebuildOn;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  late final AppLifecycleListener _lifecycle;
  bool _locked = true; // a cold start is locked (if the setting is on)
  bool _asking = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _leftAt = DateTime.now(),
      onShow: () {
        final left = _leftAt;
        _leftAt = null;
        if (left != null && DateTime.now().difference(left) > appLockGrace) {
          setState(() => _locked = true);
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await ref.read(deviceLockProvider).unlock('Unlock TODO Planner');
    _asking = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    // Switching the lock on in Settings (the person just passed it there)
    // must not lock the app straight away.
    ref.listen(appSettingsControllerProvider, (prev, next) {
      if (prev?.value?.appLock == false && next.value?.appLock == true) {
        _locked = false;
      }
    });
    final listenable = widget.rebuildOn;
    if (listenable == null) return _gate(context);
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) => _gate(context),
    );
  }

  Widget _gate(BuildContext context) {
    final enabled =
        ref.watch(appSettingsControllerProvider).value?.appLock ?? false;
    final signedIn = ref.watch(authControllerProvider).value != null;
    final show =
        enabled && signedIn && _locked && !(widget.ringing?.call() ?? false);

    if (show) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());

    return Stack(
      children: [
        widget.child,
        if (show)
          Positioned.fill(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: _LockScreen(onUnlock: _unlock),
            ),
          ),
      ],
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.onUnlock});

  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text('TODO Planner is locked', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Use your fingerprint or screen lock to continue.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onUnlock,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Unlock'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
