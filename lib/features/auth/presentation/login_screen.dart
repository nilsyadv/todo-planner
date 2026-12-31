import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/pressable.dart';

import '../data/saved_login.dart' show deviceLockProvider;
import '../domain/account.dart';
import 'auth_providers.dart';

/// First screen: the app icon and one Google button. Someone who signed in
/// here before also gets a quick unlock (fingerprint, face or screen lock).
/// A first sign-in goes to the sign-up step, a returning one goes straight in.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _google() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final outcome = await ref
          .read(authControllerProvider.notifier)
          .signIn(AuthProvider.google);
      if (outcome == SignInOutcome.needsSignup && mounted) {
        context.go('/signup');
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _quick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await ref.read(authControllerProvider.notifier).quickLogin();
      if (!ok && mounted) setState(() => _error = 'Unlock was cancelled.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authControllerProvider).isLoading;
    // Reading the saved account takes a moment: no form flashes by.
    if (loading && !_busy) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final last = ref.watch(lastAccountProvider).value;
    final lockOk = ref.watch(_lockAvailableProvider).value ?? false;
    final card = _SignInCard(
      busy: _busy,
      error: _error,
      onGoogle: _google,
      last: lockOk ? last : null,
      onQuick: _quick,
      onNotYou: () async {
        await ref.read(authControllerProvider.notifier).forgetLast();
        ref.invalidate(lastAccountProvider);
      },
    );
    return Scaffold(
      // The wallpaper of the app theme is behind every page (see the router).
      body: Builder(
        builder: (context) => LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 860;
            Widget scroll(Widget child, double maxWidth, double pad) =>
                SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(pad),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: child,
                      ),
                    ),
                  ),
                );
            if (!wide) {
              return scroll(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const DialHero(),
                    const SizedBox(height: 8),
                    const _Title(),
                    const SizedBox(height: 28),
                    FadeSlideIn(child: card),
                    const SizedBox(height: 28),
                    const _FeatureList(),
                  ],
                ),
                400,
                24,
              );
            }
            return Row(
              children: [
                Expanded(
                  flex: 5,
                  child: scroll(
                    const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DialHero(size: 340),
                        SizedBox(height: 8),
                        _Title(),
                      ],
                    ),
                    420,
                    32,
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: scroll(
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FadeSlideIn(child: card),
                        const SizedBox(height: 32),
                        const _FeatureList(),
                      ],
                    ),
                    420,
                    32,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

final _lockAvailableProvider = FutureProvider<bool>(
  (ref) => ref.read(deviceLockProvider).isAvailable(),
);

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'TODO Planner',
          textAlign: TextAlign.center,
          style: t.headlineMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Plan your day. Keep your focus.',
          textAlign: TextAlign.center,
          style: t.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// The app icon inside a day dial: 60 ticks, a progress arc that fills in,
/// and three small task markers orbiting slowly (a tiny clock of your day).
class DialHero extends StatefulWidget {
  const DialHero({super.key, this.size = 270});

  final double size;

  @override
  State<DialHero> createState() => _DialHeroState();
}

class _DialHeroState extends State<DialHero>
    with SingleTickerProviderStateMixin {
  // One slow run (not an endless loop), so tests can settle.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 120),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final size = math.min(widget.size, width - 48);
    final icon = size * 0.40;
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1600),
          curve: Curves.easeOutCubic,
          builder: (context, fill, _) => AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(
              painter: _DialPainter(
                fill: fill,
                orbit: _c.value * 120,
                colors: colors,
              ),
              child: Center(
                child: Transform.scale(
                  scale: 0.8 + 0.2 * fill,
                  child: Opacity(
                    opacity: fill,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(icon * 0.23),
                        boxShadow: [
                          BoxShadow(
                            color: colors.tertiary.withValues(alpha: 0.45),
                            blurRadius: 36,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(icon * 0.23),
                        child: Image.asset(
                          'assets/icon/icon.png',
                          width: icon,
                          height: icon,
                        ),
                      ),
                    ),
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

class _DialPainter extends CustomPainter {
  _DialPainter({required this.fill, required this.orbit, required this.colors});

  final ColorScheme colors;

  /// 0..1 entrance.
  final double fill;

  /// Seconds into the slow orbit.
  final double orbit;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;

    // Glow.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            colors.tertiary.withValues(alpha: 0.26 * fill),
            colors.tertiary.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // 60 ticks, every fifth longer. They light up as the arc passes them.
    final shown = (60 * fill).round();
    for (var i = 0; i < 60; i++) {
      final a = -math.pi / 2 + i * math.pi / 30;
      final big = i % 5 == 0;
      final len = big ? 12.0 : 6.0;
      final lit = i < shown && i < 43;
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * (r - len),
        c + Offset(math.cos(a), math.sin(a)) * r,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = big ? 2.4 : 1.4
          ..color = (lit ? colors.primary : colors.onSurface).withValues(
            alpha: lit ? (big ? 0.95 : 0.6) : 0.16,
          ),
      );
    }

    // Progress arc (about 72% of a day), growing in.
    final arcR = r - 26;
    final sweep = 2 * math.pi * 0.72 * fill;
    final rect = Rect.fromCircle(center: c, radius: arcR);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = colors.onSurface.withValues(alpha: 0.07),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: -math.pi / 2 + 2 * math.pi * 0.72,
          colors: [colors.tertiary, colors.primary],
          transform: const GradientRotation(0),
        ).createShader(rect),
    );
    // The bright "now" dot at the arc's head.
    final head = -math.pi / 2 + sweep;
    final headPos = c + Offset(math.cos(head), math.sin(head)) * arcR;
    canvas.drawCircle(
      headPos,
      9,
      Paint()..color = colors.primary.withValues(alpha: 0.30 * fill),
    );
    canvas.drawCircle(headPos, 4.5, Paint()..color = colors.primary);

    // Three task markers orbiting at different speeds.
    const orbits = [
      (0.62, 0.012, 0.0),
      (0.74, -0.008, 2.1),
      (0.54, 0.018, 4.2),
    ];
    for (final (k, speed, phase) in orbits) {
      final a = phase + orbit * speed * 2 * math.pi;
      final p = c + Offset(math.cos(a), math.sin(a)) * (arcR * k);
      canvas.drawCircle(
        p,
        3,
        Paint()..color = colors.primary.withValues(alpha: 0.7 * fill),
      );
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.fill != fill || old.orbit != orbit || old.colors != colors;
}

class _FeatureList extends StatelessWidget {
  const _FeatureList();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    Widget point(IconData icon, String title, String sub) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.primary.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, color: colors.primary, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: t.titleSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  sub,
                  style: t.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        point(
          CupertinoIcons.alarm,
          'Alarms that really ring',
          'Not a quiet notification.',
        ),
        point(
          CupertinoIcons.calendar,
          'Calendar, tasks and notes',
          'Repeats, subtasks, reminders.',
        ),
        point(
          CupertinoIcons.flame,
          'Habits and focus',
          'Streaks, a calm focus clock.',
        ),
        point(
          CupertinoIcons.cloud_upload,
          'Backed up for you',
          'Saved to your own Google Drive.',
        ),
      ],
    );
  }
}

class _SignInCard extends StatelessWidget {
  const _SignInCard({
    required this.busy,
    required this.error,
    required this.onGoogle,
    required this.last,
    required this.onQuick,
    required this.onNotYou,
  });

  final bool busy;
  final String? error;
  final VoidCallback onGoogle;
  final Account? last;
  final VoidCallback onQuick;
  final VoidCallback onNotYou;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final person = last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (person != null) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            decoration: glassDecoration(context, radius: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [colors.primary, colors.tertiary],
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: colors.primaryContainer,
                        foregroundImage: _photo(person),
                        child: Text(
                          (person.name.isNotEmpty ? person.name : person.email)
                              .characters
                              .first
                              .toUpperCase(),
                          style: TextStyle(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            person.name.isNotEmpty
                                ? 'Welcome back, ${person.firstName}'
                                : 'Welcome back',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            person.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _PillButton(
                  label: 'Unlock with fingerprint or face',
                  leading: Icon(
                    Icons.fingerprint,
                    size: 28,
                    color: colors.onPrimary,
                  ),
                  filled: true,
                  busy: busy,
                  onTap: onQuick,
                ),
                TextButton(
                  onPressed: busy ? null : onNotYou,
                  child: const Text('Not you? Use another account'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Divider(color: colors.outlineVariant)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'or',
                  style: t.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
              Expanded(child: Divider(color: colors.outlineVariant)),
            ],
          ),
          const SizedBox(height: 16),
        ],
        _PillButton(
          label: 'Continue with Google',
          leading: const _GoogleG(),
          filled: person == null,
          busy: busy && person == null,
          onTap: onGoogle,
        ),
        if (error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              error!,
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: colors.onErrorContainer),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.lock_shield,
              size: 14,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Your tasks stay on your device.',
                textAlign: TextAlign.center,
                style: t.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
    );
  }

  ImageProvider? _photo(Account a) {
    final path = a.photoPath;
    if (path == null || kIsWeb) return null;
    final f = File(path);
    return f.existsSync() ? FileImage(f) : null;
  }
}

/// A full-width pill: filled (the main action) or an outline.
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.leading,
    required this.onTap,
    this.filled = false,
    this.busy = false,
  });

  final String label;
  final Widget leading;
  final VoidCallback? onTap;
  final bool filled;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final fg = filled ? colors.onPrimary : colors.onSurface;
    return Semantics(
      button: true,
      enabled: !busy,
      label: label,
      child: Pressable(
        scale: 0.98,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: StadiumBorder(
              side: filled
                  ? BorderSide.none
                  : BorderSide(color: colors.outlineVariant),
            ),
            color: filled
                ? colors.primary
                : colors.surface.withValues(alpha: 0.5),
            shadows: filled
                ? [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.22),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: busy ? null : onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 30,
                          height: 30,
                          child: Center(child: leading),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleSmall?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (busy)
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: fg,
                            ),
                          )
                        else
                          Icon(
                            CupertinoIcons.chevron_right,
                            size: 16,
                            color: fg.withValues(alpha: 0.6),
                          ),
                      ],
                    ),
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

/// The multi-colour Google "G".
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) {
    // On a white disc: its colours stay readable on every theme.
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: ShaderMask(
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color(0xFFEA4335),
            Color(0xFFFBBC05),
            Color(0xFF34A853),
            Color(0xFF4285F4),
          ],
          stops: [0.15, 0.4, 0.65, 0.9],
        ).createShader(r),
        child: const Text(
          'G',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            height: 1,
          ),
        ),
      ),
    );
  }
}
