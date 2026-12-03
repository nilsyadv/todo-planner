import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/undo_popup.dart';

/// Where people write for help.
const supportEmail = 'nilsh.ydav@gmail.com';

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key, this.launcher});

  /// Tests replace the mail launch.
  final Future<bool> Function(Uri uri)? launcher;

  Future<void> _mail(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      queryParameters: {'subject': 'TODO Planner help'},
    );
    var ok = false;
    try {
      ok = await (launcher ?? launchUrl)(uri);
    } catch (_) {}
    if (!ok && context.mounted) {
      await Clipboard.setData(const ClipboardData(text: supportEmail));
      if (context.mounted) {
        showNoticePopup(context, 'No mail app found. Address copied instead.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Help & contact')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.support_agent, size: 40, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text('Need help?', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    'Questions, a bug, or an idea? Write to us and we will '
                    'answer as soon as we can.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SelectableText(
                    supportEmail,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _mail(context),
                        icon: const Icon(Icons.mail_outline),
                        label: const Text('Send email'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            const ClipboardData(text: supportEmail),
                          );
                          if (context.mounted) {
                            showNoticePopup(context, 'Address copied');
                          }
                        },
                        icon: const Icon(Icons.copy),
                        label: const Text('Copy address'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reminders not ringing?',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '1. Allow notifications and "Alarms & reminders" for this '
                    'app in system settings.\n'
                    '2. Set the app battery use to "Unrestricted" (Samsung, '
                    'Xiaomi, Oppo, Vivo, OnePlus stop background apps).\n'
                    '3. Turn the phone\'s alarm volume up: the app rings on '
                    'the alarm channel.\n'
                    '4. After changing time zone, open the app once.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
