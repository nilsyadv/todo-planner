import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/email_auth.dart';
import '../domain/account.dart';
import 'auth_providers.dart';

/// Settings > Change password: the current password, then a new one.
Future<void> showChangePasswordDialog(BuildContext context, WidgetRef ref) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ChangePasswordDialog(),
  );
}

class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_current, _new, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_new.text != _confirm.text) {
      setState(() => _error = 'The two new passwords are not the same.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .changePassword(current: _current.text, newPassword: _new.text);
      if (mounted) setState(() => _done = true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    InputDecoration field(String label) => InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.lock_outline),
    );
    return AlertDialog(
      scrollable: true,
      title: Text(_done ? 'Password changed' : 'Change password'),
      content: _done
          ? const Text('Use the new password next time you log in.')
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _current,
                  obscureText: true,
                  decoration: field('Current password'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _new,
                  obscureText: true,
                  decoration: field('New password').copyWith(
                    helperText:
                        'At least ${EmailAuthService.minPasswordLength} '
                        'characters',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _confirm,
                  obscureText: true,
                  decoration: field('Confirm new password'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: scheme.error)),
                ],
              ],
            ),
      actions: [
        if (!_done)
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        FilledButton(
          onPressed: _busy
              ? null
              : (_done ? () => Navigator.pop(context) : _save),
          child: Text(_done ? 'OK' : 'Save'),
        ),
      ],
    );
  }
}
