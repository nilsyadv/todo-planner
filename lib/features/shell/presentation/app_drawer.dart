import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/wallpaper.dart';
import '../../auth/domain/account.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/sign_out.dart';
import 'profile_dialog.dart';

/// Side bar: who is signed in (name, email, birthday, gender), every
/// destination, help and sign out.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authControllerProvider).value;
    final scheme = Theme.of(context).colorScheme;

    void close() => Navigator.of(context).pop();

    Widget branch(int i, IconData icon, IconData selected, String label) {
      final on = shell.currentIndex == i;
      return ListTile(
        leading: Icon(on ? selected : icon),
        title: Text(label),
        selected: on,
        selectedTileColor: scheme.primary.withValues(alpha: 0.14),
        shape: const StadiumBorder(),
        onTap: () {
          close();
          shell.goBranch(i, initialLocation: on);
        },
      );
    }

    Widget route(IconData icon, String label, String path) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      shape: const StadiumBorder(),
      onTap: () {
        close();
        context.push(path);
      },
    );

    final wall = Theme.of(context).extension<WallpaperTheme>();
    // One scroll view: with a big font or a small screen everything stays
    // reachable (and the profile header scrolls away).
    final body = SafeArea(
      child: SingleChildScrollView(
        child: Column(
          children: [
            if (account != null) _Header(account: account),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  branch(
                    0,
                    CupertinoIcons.checkmark_circle,
                    CupertinoIcons.checkmark_circle_fill,
                    'Tasks',
                  ),
                  branch(
                    1,
                    CupertinoIcons.calendar,
                    CupertinoIcons.calendar,
                    'Calendar',
                  ),
                  branch(
                    2,
                    CupertinoIcons.chart_bar_alt_fill,
                    CupertinoIcons.chart_bar_alt_fill,
                    'Progress',
                  ),
                  route(CupertinoIcons.flame, 'Habits', '/habits'),
                  route(CupertinoIcons.doc_text, 'Notes', '/notes'),
                  route(CupertinoIcons.creditcard, 'Money', '/money'),
                  route(CupertinoIcons.moon_stars, 'Focus clock', '/focus'),
                  route(CupertinoIcons.timer, 'Pomodoro', '/pomodoro'),
                  const Divider(height: 24),
                  route(
                    CupertinoIcons.square_grid_2x2,
                    'Categories & templates',
                    '/library',
                  ),
                  route(
                    CupertinoIcons.cloud_upload,
                    'Backup & restore',
                    '/backup',
                  ),
                  route(CupertinoIcons.trash, 'Recently deleted', '/trash'),
                  route(CupertinoIcons.gear, 'Settings', '/settings'),
                  route(CupertinoIcons.paintbrush, 'Theme', '/theme'),
                  route(
                    CupertinoIcons.question_circle,
                    'Help & contact',
                    '/contact',
                  ),
                  route(CupertinoIcons.info_circle, 'About', '/about'),
                  if (account != null) ...[
                    const Divider(height: 24),
                    ListTile(
                      leading: const Icon(CupertinoIcons.square_arrow_right),
                      title: Text(
                        account.provider == AuthProvider.local
                            ? 'Sign in or sign up'
                            : 'Sign out',
                      ),
                      shape: const StadiumBorder(),
                      // No close() first: the dialog needs this context.
                      // Signing out replaces the page with the login screen.
                      onTap: () => confirmSignOut(context, ref),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Drawer(backgroundColor: wall?.bottom ?? scheme.surface, child: body);
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.account});

  final Account account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final provider = switch (account.provider) {
      AuthProvider.google => 'Google',
      AuthProvider.microsoft => 'Microsoft',
      AuthProvider.email => 'Email',
      AuthProvider.local => 'This device',
    };

    Widget fact(IconData icon, String? value, String missing) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value ?? missing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: value == null ? muted : theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 8, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            scheme.primary.withValues(alpha: 0.35),
            scheme.primary.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(account: account),
              const Spacer(),
              IconButton(
                tooltip: 'Edit profile',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showProfileDialog(context, ref, account),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            account.name.isEmpty ? 'Welcome' : account.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (account.email.isNotEmpty)
                  fact(Icons.mail_outline, account.email, ''),
                fact(
                  Icons.cake_outlined,
                  account.birthday == null
                      ? null
                      : DateFormat.yMMMMd().format(account.birthday!),
                  'Add birthday',
                ),
                fact(Icons.person_outline, account.gender, 'Add gender'),
                fact(
                  Icons.verified_user_outlined,
                  'Signed in with $provider',
                  '',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.account});

  final Account account;

  @override
  Widget build(BuildContext context) {
    final initial = account.firstName.characters.first.toUpperCase();
    final fallback = Text(
      initial,
      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    );
    final path = account.photoPath;
    final url = account.photoUrl;
    final ImageProvider? image = path != null && File(path).existsSync()
        ? FileImage(File(path))
        : (url == null ? null : NetworkImage(url));
    return CircleAvatar(
      radius: 34,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: fallback,
    );
  }
}
