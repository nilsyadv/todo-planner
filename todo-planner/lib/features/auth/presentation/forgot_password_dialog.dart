import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_providers.dart';

/// "Forgot password?": asks for the email and sends a temporary password. The
/// next login with it makes the app ask for a new password.
Future<void> showForgotPasswordDialog(BuildContext context, String email) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ForgotPasswordDialog(initialEmail: email),
  );
}

class _ForgotPasswordDialog extends ConsumerStatefulWidget {
  const _ForgotPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  ConsumerState<_ForgotPasswordDialog> createState() =>
      _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends ConsumerState<_ForgotPasswordDialog> {
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _busy = false;
  ResetOutcome? _outcome;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    final outcome = await ref
        .read(authControllerProvider.notifier)
        .requestPasswordReset(_email.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _outcome = outcome;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final outcome = _outcome;
    final done = outcome != null && outcome.status != ResetStatus.failed;

    return AlertDialog(
      scrollable: true,
      icon: Icon(
        done ? Icons.mark_email_read_outlined : Icons.lock_reset,
        color: scheme.primary,
        size: 32,
      ),
      title: Text(
        done ? 'Check your email' : 'Reset your password',
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!done) ...[
            Text(
              'We email you a temporary password. Log in with it and the app '
              'asks you to choose a new one.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
          ],
          if (outcome?.status == ResetStatus.failed) ...[
            const SizedBox(height: 12),
            Text(
              outcome!.message ?? 'The email could not be sent.',
              style: TextStyle(color: scheme.error),
            ),
          ],
          if (outcome?.status == ResetStatus.sent)
            Text(
              'If an account exists for ${_email.text.trim()}, a temporary '
              'password is on its way. It works for 30 minutes. Your current '
              'password keeps working until you use it.',
              textAlign: TextAlign.center,
            ),
          if (outcome?.status == ResetStatus.notConfigured)
            Text(
              'This build cannot send email yet: the app owner has to connect '
              'a mail service (see server/README.md). Until then, sign up with '
              'another email, or continue with Google.',
              textAlign: TextAlign.center,
            ),
          if (outcome?.status == ResetStatus.debugShown) ...[
            Text(
              'Debug build: no mail service is connected, so the temporary '
              'password is shown here instead of being emailed. Release '
              'builds never show it.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      outcome!.debugPassword!,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontFamily: 'monospace',
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy',
                    icon: const Icon(Icons.copy),
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: outcome.debugPassword!),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (!done)
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        done
            ? FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              )
            : FilledButton(
                onPressed: _busy ? null : _send,
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Send temporary password'),
              ),
      ],
    );
  }
}
