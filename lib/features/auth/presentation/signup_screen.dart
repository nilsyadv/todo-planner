import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/fade_slide_in.dart';
import 'auth_providers.dart';
import 'login_screen.dart' show DialHero, LoginBackdrop, LoginColors;

/// The step a first-time sign-in lands on: create the account on this device.
/// Someone who has been here before never sees it.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  late final TextEditingController _name = TextEditingController(
    text: ref.read(pendingSignupProvider)?.name ?? '',
  );
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .completeSignup(name: _name.text);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _other() async {
    await ref.read(authControllerProvider.notifier).cancelSignup();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(pendingSignupProvider);
    // Same warm dark look as the login page.
    final base = Theme.of(context);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: LoginColors.gold,
          brightness: Brightness.dark,
        ).copyWith(
          primary: LoginColors.sand,
          onPrimary: LoginColors.deep,
          onSurfaceVariant: LoginColors.muted,
          primaryContainer: LoginColors.gold,
          onPrimaryContainer: LoginColors.deep,
        );
    final theme = base.copyWith(
      brightness: Brightness.dark,
      colorScheme: scheme,
      textTheme: base.textTheme.apply(
        bodyColor: LoginColors.cream,
        displayColor: LoginColors.cream,
      ),
    );
    if (account == null) {
      // Nothing waiting (for example after a restart): back to the start.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/login');
      });
      return const Scaffold(body: SizedBox.shrink());
    }
    final photo = account.photoPath;
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: LoginColors.deep,
        body: LoginBackdrop(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DialHero(size: 200),
                      const SizedBox(height: 22),
                      FadeSlideIn(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                          decoration: BoxDecoration(
                            color: LoginColors.cream.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(32),
                            border: Border.all(
                              color: LoginColors.cream.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Create your account',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'First time here. Check your details, then '
                                'we are ready.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 22),
                              Center(
                                child: CircleAvatar(
                                  radius: 38,
                                  backgroundColor: scheme.primaryContainer,
                                  foregroundImage:
                                      photo != null &&
                                          !kIsWeb &&
                                          File(photo).existsSync()
                                      ? FileImage(File(photo))
                                      : null,
                                  child: Text(
                                    (account.name.isNotEmpty
                                            ? account.name
                                            : account.email)
                                        .characters
                                        .first
                                        .toUpperCase(),
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              TextField(
                                controller: _name,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Your name',
                                  prefixIcon: Icon(CupertinoIcons.person),
                                ),
                              ),
                              const SizedBox(height: 12),
                              InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(CupertinoIcons.mail),
                                ),
                                child: Text(account.email),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    CupertinoIcons.cloud_upload,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Your tasks live on this device. When you '
                                      'close the app or sign out, one backup is '
                                      'saved to your Google Drive.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              FilledButton(
                                onPressed: _busy ? null : _create,
                                child: _busy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : const Text('Create account'),
                              ),
                              const SizedBox(height: 4),
                              TextButton(
                                onPressed: _busy ? null : _other,
                                child: const Text('Use a different account'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
