import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/undo_popup.dart';
import '../../../core/widgets/popup.dart';
import '../../../core/widgets/ribbon_loader.dart';
import '../../backup/presentation/backup_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../domain/account.dart';
import 'auth_providers.dart';

/// Asks first, then signs out (the router then shows the login screen). The
/// wait is shown with what the app is doing: saving the backup, signing out.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final account = ref.read(authControllerProvider).value;
  final controller = ref.read(authControllerProvider.notifier);
  // A guest has no account to lose: just go back to the login page.
  if (account?.provider == AuthProvider.local) {
    await controller.signOut();
    return;
  }
  final ok = await askPopup(
    context,
    icon: CupertinoIcons.square_arrow_left,
    title: 'Sign out?',
    message:
        'Your tasks stay on this device. You will need to sign in again to '
        'use the app.',
    confirm: 'Sign out',
  );
  if (!ok || !context.mounted) return;
  // Its Undo would work on the data of the person who leaves.
  hideUndoPopup();

  // The backup runs quietly inside sign-out: the person only sees this.
  final step = ValueNotifier<String>('Signing out…');
  final navigator = Navigator.of(context, rootNavigator: true);
  var open = true;
  // Not awaited: it stays up until sign-out is done.
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    barrierColor: const Color(0xFF0A0E24).withValues(alpha: 0.72),
    builder: (_) => PopScope(
      canPop: false,
      // No box: the ribbon and its message float on the dimmed page.
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        child: ValueListenableBuilder<String>(
          valueListenable: step,
          builder: (context, text, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const RibbonLoader(),
              const SizedBox(height: 22),
              Semantics(
                liveRegion: true,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(() => open = false);
  try {
    // Google accounts: push to Drive, verify, then erase this device's copy
    // so nothing personal stays here while signed out. Never erases without a
    // verified cloud copy, and never throws, so a cloud problem cannot trap
    // the person in the app. The next login restores from Drive.
    final autoBackup =
        ref.read(appSettingsControllerProvider).value?.autoBackup ?? true;
    if (autoBackup && account?.provider == AuthProvider.google) {
      step.value = 'Backing up your data…';
      await ref.read(offloadServiceProvider).offloadOnSignOut();
    }
    await controller.signOut(onStep: (s) => step.value = s);
  } finally {
    if (open) navigator.pop();
    step.dispose();
  }
}
