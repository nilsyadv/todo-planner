import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/fade_slide_in.dart';
import '../data/auth_gateway.dart' show microsoftClientId;
import '../data/email_auth.dart';
import '../domain/account.dart';
import 'auth_providers.dart';
import 'saved_login_providers.dart';
import 'forgot_password_dialog.dart';

/// First screen. Log in or sign up with an email and password (always works),
/// or continue with a Google account. A guest trial needs nothing. Wide
/// screens get a brand panel next to the form.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _signUp = false;
  bool _showPassword = false;
  AuthProvider? _busy; // a social provider
  bool _emailBusy = false;
  String? _error;
  String? _errorCode;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _mode(bool signUp) => setState(() {
    _signUp = signUp;
    _error = null;
    _errorCode = null;
  });

  Future<void> _social(AuthProvider p) async {
    setState(() {
      _busy = p;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).signIn(p);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _submitEmail() async {
    if (_emailBusy) return;
    setState(() {
      _error = null;
      _errorCode = null;
    });
    if (_signUp && _password.text != _confirm.text) {
      setState(() => _error = 'The two passwords are not the same.');
      return;
    }
    setState(() => _emailBusy = true);
    final auth = ref.read(authControllerProvider.notifier);
    // Captured now: this screen is gone as soon as the login succeeds.
    final offers = ref.read(saveOfferProvider.notifier);
    final emailText = _email.text;
    final passwordText = _password.text;
    try {
      if (_signUp) {
        await auth.signUpWithEmail(
          name: _name.text,
          email: _email.text,
          password: _password.text,
        );
      } else {
        await auth.logInWithEmail(email: _email.text, password: _password.text);
      }
      TextInput.finishAutofillContext();
      // Offer to keep this login on the device (asked on the home page).
      final account = ref.read(authControllerProvider).value;
      if (account != null && !account.needsPasswordReset) {
        await offers.offer(emailText, passwordText);
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _errorCode = e.code;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _emailBusy = false);
    }
  }

  void _forgot() => showForgotPasswordDialog(context, _email.text);

  Future<void> _unlock() async {
    if (_emailBusy) return;
    setState(() {
      _emailBusy = true;
      _error = null;
      _errorCode = null;
    });
    try {
      await ref.read(savedLoginProvider.notifier).unlockAndLogIn();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _emailBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authControllerProvider).isLoading;
    // Reading the saved account takes a moment: no form flashes by.
    if (loading && _busy == null && !_emailBusy) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 860;
          final form = _FormCard(
            signUp: _signUp,
            showPassword: _showPassword,
            busy: _busy != null || _emailBusy,
            emailBusy: _emailBusy,
            socialBusy: _busy,
            error: _error,
            offerSignUp: _errorCode == AuthException.noAccount,
            onSwitchToSignUp: () => _mode(true),
            name: _name,
            email: _email,
            password: _password,
            confirm: _confirm,
            onMode: _mode,
            onTogglePassword: () =>
                setState(() => _showPassword = !_showPassword),
            onSubmit: _submitEmail,
            onForgot: _forgot,
            savedEmail: ref.watch(savedLoginProvider).value,
            onUnlock: _unlock,
            onForgetSaved: () =>
                ref.read(savedLoginProvider.notifier).remove(),
            onGoogle: () => _social(AuthProvider.google),
            onMicrosoft: microsoftClientId.isEmpty
                ? null
                : () => _social(AuthProvider.microsoft),
            onGuest: ref.read(authControllerProvider.notifier).continueAsGuest,
          );
          if (!wide) {
            return SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _Brand(compact: true),
                        const SizedBox(height: 20),
                        FadeSlideIn(child: form),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          return Row(
            children: [
              const Expanded(flex: 5, child: _BrandPanel()),
              Expanded(
                flex: 6,
                child: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: FadeSlideIn(child: form),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Logo, name and one line about the app.
class _Brand extends StatelessWidget {
  const _Brand({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(compact ? 22 : 28),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(compact ? 22 : 28),
            child: Image.asset(
              'assets/icon/icon.png',
              width: compact ? 72 : 96,
              height: compact ? 72 : 96,
              semanticLabel: 'TODO Planner logo',
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'TODO Planner',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Plan your day. Keep your focus.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Wide screens: a colored panel that says what the app does.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const features = [
      (Icons.alarm, 'Alarms that really ring', 'Not a quiet notification.'),
      (
        Icons.calendar_month,
        'Calendar, tasks and notes',
        'Repeats, subtasks, reminders.',
      ),
      (
        Icons.self_improvement,
        'Focus clock with music',
        'Study, gym or meditation.',
      ),
      (Icons.backup_outlined, 'Backed up for you', 'Every 2 hours to Drive.'),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.85),
            scheme.tertiary.withValues(alpha: 0.75),
          ],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(48),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.asset(
                      'assets/icon/icon.png',
                      width: 88,
                      height: 88,
                      semanticLabel: 'TODO Planner logo',
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'TODO Planner',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Plan your day. Keep your focus.',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: scheme.onPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 32),
                  for (final f in features)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.onPrimary.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(f.$1, color: scheme.onPrimary),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.$2,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: scheme.onPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                Text(
                                  f.$3,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: scheme.onPrimary.withValues(
                                          alpha: 0.8,
                                        ),
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.signUp,
    required this.showPassword,
    required this.busy,
    required this.emailBusy,
    required this.socialBusy,
    required this.error,
    required this.offerSignUp,
    required this.onSwitchToSignUp,
    required this.name,
    required this.email,
    required this.password,
    required this.confirm,
    required this.onMode,
    required this.onTogglePassword,
    required this.onSubmit,
    required this.onForgot,
    required this.savedEmail,
    required this.onUnlock,
    required this.onForgetSaved,
    required this.onGoogle,
    required this.onMicrosoft,
    required this.onGuest,
  });

  final bool signUp;
  final bool showPassword;
  final bool busy;
  final bool emailBusy;
  final AuthProvider? socialBusy;
  final String? error;
  final bool offerSignUp;
  final VoidCallback onSwitchToSignUp;
  final TextEditingController name;
  final TextEditingController email;
  final TextEditingController password;
  final TextEditingController confirm;
  final ValueChanged<bool> onMode;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;
  final VoidCallback onForgot;
  final String? savedEmail;
  final VoidCallback onUnlock;
  final VoidCallback onForgetSaved;
  final VoidCallback onGoogle;
  final VoidCallback? onMicrosoft;
  final VoidCallback onGuest;

  InputDecoration _field(
    BuildContext context,
    String label,
    IconData icon, {
    Widget? suffix,
    String? helper,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      helperText: helper,
      prefixIcon: Icon(icon),
      suffixIcon: suffix,
      filled: true,
      fillColor: scheme.onSurface.withValues(alpha: 0.06),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                signUp ? 'Create your account' : 'Welcome back',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                signUp
                    ? 'Free, and it takes a minute.'
                    : 'Log in to see your day.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (!signUp && savedEmail != null) ...[
                const SizedBox(height: 18),
                _SavedLoginCard(
                  email: savedEmail!,
                  busy: busy,
                  onUnlock: onUnlock,
                  onForget: onForgetSaved,
                ),
              ],
              const SizedBox(height: 18),
              _ModeSwitch(signUp: signUp, onChanged: onMode),
              const SizedBox(height: 18),
              if (signUp) ...[
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  decoration: _field(
                    context,
                    'Your name',
                    Icons.person_outline,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: _field(context, 'Email', Icons.mail_outline),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: !showPassword,
                autofillHints: [
                  signUp ? AutofillHints.newPassword : AutofillHints.password,
                ],
                textInputAction: signUp
                    ? TextInputAction.next
                    : TextInputAction.done,
                onSubmitted: signUp ? null : (_) => onSubmit(),
                decoration: _field(
                  context,
                  'Password',
                  Icons.lock_outline,
                  helper: signUp
                      ? 'At least ${EmailAuthService.minPasswordLength} '
                            'characters'
                      : null,
                  suffix: IconButton(
                    tooltip: showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(
                      showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: onTogglePassword,
                  ),
                ),
              ),
              if (signUp) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: confirm,
                  obscureText: !showPassword,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => onSubmit(),
                  decoration: _field(
                    context,
                    'Confirm password',
                    Icons.lock_outline,
                  ),
                ),
              ],
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: error == null
                    ? const SizedBox(width: double.infinity)
                    : Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 18,
                                color: scheme.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  error!,
                                  style: TextStyle(color: scheme.error),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              if (offerSignUp)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.tonalIcon(
                    onPressed: onSwitchToSignUp,
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text('Create an account with this email'),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: busy ? null : onSubmit,
                child: emailBusy
                    ? const _Spinner()
                    : Text(signUp ? 'Create account' : 'Log in'),
              ),
              if (!signUp)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: onForgot,
                    child: const Text('Forgot password?'),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Your account stays on this device, protected by your '
                    'password.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'or',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: busy ? null : onGoogle,
                icon: socialBusy == AuthProvider.google
                    ? const _Spinner()
                    : const Icon(Icons.g_mobiledata, size: 28),
                label: Text(
                  signUp ? 'Sign up with Google' : 'Continue with Google',
                ),
              ),
              if (onMicrosoft != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: busy ? null : onMicrosoft,
                  icon: socialBusy == AuthProvider.microsoft
                      ? const _Spinner()
                      : const Icon(Icons.window),
                  label: const Text('Continue with Microsoft'),
                ),
              ],
              const SizedBox(height: 14),
              _GuestCard(busy: busy, onTap: onGuest),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Log in | Sign up" as one rounded switch with a sliding highlight.
/// "Log in with fingerprint / screen lock" for the login kept on this device.
class _SavedLoginCard extends StatelessWidget {
  const _SavedLoginCard({
    required this.email,
    required this.busy,
    required this.onUnlock,
    required this.onForget,
  });

  final String email;
  final bool busy;
  final VoidCallback onUnlock;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: busy ? null : onUnlock,
            icon: const Icon(Icons.fingerprint),
            label: const Text(
              'Unlock with fingerprint or screen lock',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Saved login: $email',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          TextButton(
            onPressed: busy ? null : onForget,
            child: const Text('Forget this saved login'),
          ),
        ],
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.signUp, required this.onChanged});

  final bool signUp;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tab(String label, bool value) {
      final on = signUp == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onChanged(value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: on ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: signUp ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Row(children: [tab('Log in', false), tab('Sign up', true)]),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 18,
    height: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

/// The trial path: no account, everything stays on this device.
class _GuestCard extends StatelessWidget {
  const _GuestCard({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.explore_outlined, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Just looking around?',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Try it as a guest. Your tasks stay on this device, and you can '
            'sign up later to back them up.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: busy ? null : onTap,
            child: const Text('Continue as guest'),
          ),
        ],
      ),
    );
  }
}
