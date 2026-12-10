import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/fade_slide_in.dart';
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
      return const Scaffold(
        backgroundColor: LoginColors.deep,
        body: Center(child: CircularProgressIndicator(color: LoginColors.sand)),
      );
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
      backgroundColor: LoginColors.deep,
      body: LoginBackdrop(
        child: LayoutBuilder(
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

/// The login page is always the same warm dark, whatever theme the app uses:
/// it matches the app icon.
class LoginColors {
  static const deep = Color(0xFF1B1511);
  static const brown = Color(0xFF3A2D23);
  static const sand = Color(0xFFE8C99A);
  static const gold = Color(0xFFC49A5E);
  static const cream = Color(0xFFF6EBD9);
  static const muted = Color(0xFFB9A892);
}

/// Warm gradient with a soft glow behind the dial.
class LoginBackdrop extends StatelessWidget {
  const LoginBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A3A2E), LoginColors.brown, LoginColors.deep],
          stops: [0, 0.35, 1],
        ),
      ),
      child: child,
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'TODO Planner',
          textAlign: TextAlign.center,
          style: t.headlineMedium?.copyWith(
            color: LoginColors.cream,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Plan your day. Keep your focus.',
          textAlign: TextAlign.center,
          style: t.bodyMedium?.copyWith(color: LoginColors.muted),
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
              painter: _DialPainter(fill: fill, orbit: _c.value * 120),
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
                            color: LoginColors.gold.withValues(alpha: 0.45),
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
  _DialPainter({required this.fill, required this.orbit});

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
            LoginColors.gold.withValues(alpha: 0.26 * fill),
            LoginColors.gold.withValues(alpha: 0),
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
          ..color = (lit ? LoginColors.sand : LoginColors.cream).withValues(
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
        ..color = LoginColors.cream.withValues(alpha: 0.07),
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
          colors: const [LoginColors.gold, LoginColors.sand],
          transform: const GradientRotation(0),
        ).createShader(rect),
    );
    // The bright "now" dot at the arc's head.
    final head = -math.pi / 2 + sweep;
    final headPos = c + Offset(math.cos(head), math.sin(head)) * arcR;
    canvas.drawCircle(
      headPos,
      9,
      Paint()..color = LoginColors.sand.withValues(alpha: 0.30 * fill),
    );
    canvas.drawCircle(headPos, 4.5, Paint()..color = LoginColors.cream);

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
        Paint()..color = LoginColors.sand.withValues(alpha: 0.7 * fill),
      );
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.fill != fill || old.orbit != orbit;
}

class _FeatureList extends StatelessWidget {
  const _FeatureList();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget point(IconData icon, String title, String sub) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: LoginColors.sand.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: LoginColors.sand.withValues(alpha: 0.18),
              ),
            ),
            child: Icon(icon, color: LoginColors.sand, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: t.titleSmall?.copyWith(
                    color: LoginColors.cream,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  sub,
                  style: t.bodySmall?.copyWith(color: LoginColors.muted),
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
    final person = last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (person != null) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            decoration: BoxDecoration(
              color: LoginColors.cream.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: LoginColors.cream.withValues(alpha: 0.14),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [LoginColors.sand, LoginColors.gold],
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: LoginColors.brown,
                        foregroundImage: _photo(person),
                        child: Text(
                          (person.name.isNotEmpty ? person.name : person.email)
                              .characters
                              .first
                              .toUpperCase(),
                          style: const TextStyle(
                            color: LoginColors.sand,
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
                              color: LoginColors.cream,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            person.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall?.copyWith(
                              color: LoginColors.muted,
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
                  leading: const Icon(
                    Icons.fingerprint,
                    size: 28,
                    color: LoginColors.deep,
                  ),
                  style: _PillStyle.gold,
                  busy: busy,
                  onTap: onQuick,
                ),
                TextButton(
                  onPressed: busy ? null : onNotYou,
                  style: TextButton.styleFrom(
                    foregroundColor: LoginColors.sand,
                  ),
                  child: const Text('Not you? Use another account'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: LoginColors.cream.withValues(alpha: 0.15),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'or',
                  style: t.bodySmall?.copyWith(color: LoginColors.muted),
                ),
              ),
              Expanded(
                child: Divider(
                  color: LoginColors.cream.withValues(alpha: 0.15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        _PillButton(
          label: 'Continue with Google',
          leading: const _GoogleG(),
          style: person == null ? _PillStyle.cream : _PillStyle.glass,
          busy: busy && person == null,
          onTap: onGoogle,
        ),
        if (error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE57373).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              error!,
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: const Color(0xFFFFB4AB)),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              CupertinoIcons.lock_shield,
              size: 14,
              color: LoginColors.muted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Your tasks stay on your device.',
                textAlign: TextAlign.center,
                style: t.bodySmall?.copyWith(color: LoginColors.muted),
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

enum _PillStyle { gold, cream, glass }

/// A full-width pill: gold (unlock), cream (main sign-in) or glass outline.
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.leading,
    required this.onTap,
    this.style = _PillStyle.glass,
    this.busy = false,
  });

  final String label;
  final Widget leading;
  final VoidCallback? onTap;
  final _PillStyle style;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final filled = style != _PillStyle.glass;
    final fg = filled ? LoginColors.deep : LoginColors.cream;
    final glow = style == _PillStyle.gold ? LoginColors.gold : LoginColors.sand;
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
                  : BorderSide(
                      color: LoginColors.cream.withValues(alpha: 0.28),
                    ),
            ),
            gradient: switch (style) {
              _PillStyle.gold => const LinearGradient(
                colors: [LoginColors.sand, LoginColors.gold],
              ),
              _PillStyle.cream => const LinearGradient(
                colors: [Color(0xFFFFFBF3), LoginColors.cream],
              ),
              _PillStyle.glass => null,
            },
            color: filled ? null : LoginColors.cream.withValues(alpha: 0.06),
            shadows: filled
                ? [
                    BoxShadow(
                      color: glow.withValues(alpha: 0.32),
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
    return ShaderMask(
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
          fontSize: 24,
          height: 1,
        ),
      ),
    );
  }
}
