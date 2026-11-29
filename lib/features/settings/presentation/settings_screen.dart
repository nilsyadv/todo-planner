import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/undo_popup.dart';
import '../../auth/data/saved_login.dart';
import '../../auth/domain/account.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/change_password_dialog.dart';
import '../../auth/presentation/sign_out.dart';
import '../../planner/presentation/planner_settings_sheet.dart';
import '../domain/app_settings.dart';
import 'settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Turning the lock on first proves the phone has a lock and that the
  /// person can pass it, so they cannot lock themselves out.
  Future<void> _toggleLock(BuildContext context, WidgetRef ref, bool on) async {
    final controller = ref.read(appSettingsControllerProvider.notifier);
    if (!on) return controller.setAppLock(false);
    final lock = ref.read(deviceLockProvider);
    if (!await lock.isAvailable()) {
      if (!context.mounted) return;
      showNoticePopup(
        context,
        'Set a screen lock (pattern, PIN or fingerprint) in the phone '
        'settings first.',
        duration: const Duration(seconds: 4),
      );
      return;
    }
    if (await lock.unlock('Confirm to turn on the app lock')) {
      await controller.setAppLock(true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsControllerProvider).value ?? const AppSettings();
    final controller = ref.read(appSettingsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _AccountSection(),
          const SizedBox(height: 12),
          _Section(
            title: 'Appearance',
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Theme'),
              subtitle: const Text(
                'Wallpaper, colors, font, app icon and the Jarvis look',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/theme'),
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Reminders',
            child: SwitchListTile(
              secondary: const Icon(Icons.alarm),
              title: const Text('Ring like an alarm'),
              subtitle: const Text(
                'Loud sound and vibration, full screen, until you stop or '
                'snooze it. Off = a quiet notification.',
              ),
              value: settings.alarmMode,
              onChanged: controller.setAlarmMode,
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Reminders and focus',
            child: Column(
              children: [
                _ChoiceTile<int>(
                  icon: Icons.notifications_active_outlined,
                  title: 'Ring again until done',
                  subtitle:
                      'With "Ring like an alarm" on, a reminder repeats until '
                      'you finish the task (3 more times at most).',
                  value: settings.nagMinutes,
                  options: const {
                    0: 'Off',
                    5: 'Every 5 min',
                    10: 'Every 10 min',
                    15: 'Every 15 min',
                  },
                  onChanged: controller.setNagMinutes,
                ),
                _ChoiceTile<int>(
                  icon: Icons.timer_outlined,
                  title: 'Focus block',
                  subtitle: 'Length of one Pomodoro.',
                  value: settings.focusMinutes,
                  options: const {
                    15: '15 min',
                    25: '25 min',
                    35: '35 min',
                    50: '50 min',
                  },
                  onChanged: controller.setFocusMinutes,
                ),
                _ChoiceTile<int>(
                  icon: Icons.free_breakfast_outlined,
                  title: 'Break',
                  subtitle: 'Rest between focus blocks.',
                  value: settings.breakMinutes,
                  options: const {5: '5 min', 10: '10 min', 15: '15 min'},
                  onChanged: controller.setBreakMinutes,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Focus',
            child: ListTile(
              leading: const Icon(Icons.block),
              title: const Text('Focus blocking'),
              subtitle: const Text(
                'Cover Instagram, WhatsApp and other apps while you focus.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/focus-blocking'),
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Privacy',
            child: SwitchListTile(
              secondary: const Icon(Icons.lock_outline),
              title: const Text('Lock the app'),
              subtitle: const Text(
                'Ask for your fingerprint or screen lock (pattern, PIN) when '
                'the app opens.',
              ),
              value: settings.appLock,
              onChanged: (on) => _toggleLock(context, ref, on),
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Your data',
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('Backup & restore'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/backup'),
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome),
                  title: const Text('AI planner settings'),
                  subtitle: const Text('Provider, model, API key and proxy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showPlannerSettings(context),
                ),
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Categories'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/categories'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        child,
      ],
    ),
  );
}

class _AccountSection extends ConsumerWidget {
  const _AccountSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authControllerProvider).value;
    if (account == null) return const SizedBox.shrink();
    final provider = switch (account.provider) {
      AuthProvider.google => 'Google',
      AuthProvider.microsoft => 'Microsoft',
      AuthProvider.email => 'Email',
      AuthProvider.local => 'This device only',
    };
    return _Section(
      title: 'Account',
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              child: Text(account.firstName.characters.first.toUpperCase()),
            ),
            title: Text(
              account.name.isEmpty ? account.email : account.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              account.email.isEmpty ? provider : '${account.email} · $provider',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: TextButton(
              onPressed: () => confirmSignOut(context, ref),
              child: const Text('Sign out'),
            ),
          ),
          if (account.provider == AuthProvider.email)
            ListTile(
              leading: const Icon(Icons.password),
              title: const Text('Change password'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showChangePasswordDialog(context, ref),
            ),
        ],
      ),
    );
  }
}

/// A row with a title and a dropdown of fixed choices. The dropdown sits
/// under the text so a large font never squeezes the row.
class _ChoiceTile<T> extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
        child: DropdownButton<T>(
          isExpanded: true,
          value: options.containsKey(value) ? value : options.keys.first,
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
          items: [
            for (final e in options.entries)
              DropdownMenuItem<T>(
                value: e.key,
                child: Text(
                  e.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
