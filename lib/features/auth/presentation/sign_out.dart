import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('Sign out?'),
      content: Text(
        'Your tasks stay on this device. You will need to sign in again to '
        'use the app.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sign out'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;

  // The backup runs quietly inside sign-out: the person only sees this.
  final step = ValueNotifier<String>('Signing out…');
  final navigator = Navigator.of(context, rootNavigator: true);
  var open = true;
  // Not awaited: it stays up until sign-out is done.
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (_) => PopScope(
      canPop: false,
      // No box: the spinner and its message float on the dimmed page.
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
              const SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(() => open = false);
  try {
    await controller.signOut(onStep: (s) => step.value = s);
  } finally {
    if (open) navigator.pop();
    step.dispose();
  }
}
