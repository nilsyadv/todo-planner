import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/account.dart';
import 'auth_providers.dart';

/// Asks first, then signs out (the router then shows the login screen).
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final account = ref.read(authControllerProvider).value;
  // A guest has no account to lose: just go back to the login page.
  if (account?.provider == AuthProvider.local) {
    await ref.read(authControllerProvider.notifier).signOut();
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('Sign out?'),
      content: const Text(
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
  if (ok == true) await ref.read(authControllerProvider.notifier).signOut();
}
