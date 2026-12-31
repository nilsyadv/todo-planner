import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Procedural abstract wallpaper art. Each theme has one.
enum WallpaperMotif {
  mesh,
  aurora,
  waves,
  circles,
  rings,
  dots,
  diagonal,
  hud,

  /// No art: a flat, clean page (the Sendcircle theme).
  plain,

  /// Warm off-white page with soft blurred light blobs; cards are frosted
  /// glass (the Frost theme).
  frost,

  /// Eye-comfort themes: a flat, softly tinted page with no art, muted
  /// colours and no pure black or white.
  calm,

  /// Glassmorphism: periwinkle page with big soft colour blobs (indigo,
  /// violet, peach) behind frosted, translucent cards.
  glass,

  /// Daylight: a pale grey-lavender page with soft lavender and sky glows in
  /// the lower corners, white cards, navy ink, lime / periwinkle accents.
  daylight,
}

/// Everything a theme changes besides the Material color scheme: the
/// wallpaper (gradient + art, or the person's own photo), the card surface
/// and an optional glowing card border. A [ThemeExtension], so any widget can
/// read it from the current theme.
@immutable
class WallpaperTheme extends ThemeExtension<WallpaperTheme> {
  const WallpaperTheme({
    required this.top,
    required this.bottom,
    required this.card,
    required this.accent,
    required this.motif,
    this.cardBorder,
    this.photoPath,
  });

  final Color top;
  final Color bottom;

  /// Surface of cards and task rows.
  final Color card;

  /// Art color (drawn translucent).
  final Color accent;
  final WallpaperMotif motif;

  /// Glowing card outline (Jarvis); null = none.
  final Color? cardBorder;

  /// The person's own wallpaper photo, drawn instead of the art.
  final String? photoPath;

  factory WallpaperTheme.of(
    Color seed,
    Brightness brightness,
    WallpaperMotif motif, {
    String? photoPath,
  }) {
    final h = HSLColor.fromColor(seed).hue;
    final dark = brightness == Brightness.dark;
    if (motif == WallpaperMotif.plain) {
      // Sendcircle: white page, light-grey cards with a hairline, lime accent.
      return WallpaperTheme(
        top: dark ? const Color(0xFF0B0B0B) : const Color(0xFFFFFFFF),
        bottom: dark ? const Color(0xFF111111) : const Color(0xFFF6F6F2),
        card: dark ? const Color(0xFF171717) : const Color(0xFFF4F4F0),
        accent: const Color(0xFFC8F23C),
        motif: motif,
        cardBorder: dark ? const Color(0xFF2A2A2A) : const Color(0xFFE6E6E0),
        photoPath: photoPath,
      );
    }
    if (motif == WallpaperMotif.calm) {
      // Muted, low-saturation page and card: restful for long use.
      return WallpaperTheme(
        top: HSLColor.fromAHSL(
          1,
          h,
          dark ? 0.10 : 0.24,
          dark ? 0.095 : 0.95,
        ).toColor(),
        bottom: HSLColor.fromAHSL(
          1,
          h,
          dark ? 0.12 : 0.20,
          dark ? 0.13 : 0.905,
        ).toColor(),
        card: dark
            ? HSLColor.fromAHSL(
                1,
                h,
                0.10,
                0.165,
              ).toColor().withValues(alpha: 0.9)
            : Colors.white.withValues(alpha: 0.74),
        accent: HSLColor.fromAHSL(
          1,
          h,
          dark ? 0.34 : 0.30,
          dark ? 0.66 : 0.36,
        ).toColor(),
        motif: motif,
        cardBorder: dark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.7),
        photoPath: photoPath,
      );
    }
    if (motif == WallpaperMotif.daylight) {
      return WallpaperTheme(
        top: dark ? const Color(0xFF0E1120) : const Color(0xFFF3F4F8),
        bottom: dark ? const Color(0xFF151935) : const Color(0xFFE6E8F4),
        card: dark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.62),
        accent: dark ? const Color(0xFFC5E36A) : const Color(0xFF151A3B),
        motif: motif,
        cardBorder: dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.95),
        photoPath: photoPath,
      );
    }
    if (motif == WallpaperMotif.glass) {
      return WallpaperTheme(
        top: dark ? const Color(0xFF14143A) : const Color(0xFFDCE2FF),
        bottom: dark ? const Color(0xFF1D1642) : const Color(0xFFEFEAFF),
        card: dark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.58),
        accent: dark ? const Color(0xFFA9A2FF) : const Color(0xFF5B4FCF),
        motif: motif,
        cardBorder: dark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.85),
        photoPath: photoPath,
      );
    }
    if (motif == WallpaperMotif.frost) {
      // Frost: warm cream page, white frosted cards, near-black accent.
      return WallpaperTheme(
        top: dark ? const Color(0xFF141312) : const Color(0xFFF6F2EC),
        bottom: dark ? const Color(0xFF1E1C1A) : const Color(0xFFDEDAD4),
        card: dark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.66),
        accent: dark ? const Color(0xFFF1EDE6) : const Color(0xFF151515),
        motif: motif,
        cardBorder: dark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.9),
        photoPath: photoPath,
      );
    }
    if (motif == WallpaperMotif.hud) {
      // Jarvis: near-black navy, neon cyan.
      return WallpaperTheme(
        top: const Color(0xFF030A14),
        bottom: const Color(0xFF071B2E),
        card: const Color(0xFF08182A).withValues(alpha: 0.88),
        accent: seed,
        motif: motif,
        cardBorder: seed.withValues(alpha: 0.45),
        photoPath: photoPath,
      );
    }
    return WallpaperTheme(
      top: HSLColor.fromAHSL(
        1,
        h,
        dark ? 0.50 : 0.70,
        dark ? 0.08 : 0.96,
      ).toColor(),
      bottom: HSLColor.fromAHSL(
        1,
        h,
        dark ? 0.55 : 0.60,
        dark ? 0.18 : 0.89,
      ).toColor(),
      card: dark
          ? HSLColor.fromAHSL(
              1,
              h,
              0.55,
              0.075,
            ).toColor().withValues(alpha: 0.92)
          : Colors.white.withValues(alpha: 0.72),
      accent: HSLColor.fromAHSL(1, h, 0.85, dark ? 0.60 : 0.50).toColor(),
      motif: motif,
      photoPath: photoPath,
    );
  }

  @override
  WallpaperTheme copyWith({
    Color? top,
    Color? bottom,
    Color? card,
    Color? accent,
    WallpaperMotif? motif,
    Color? cardBorder,
    String? photoPath,
  }) => WallpaperTheme(
    top: top ?? this.top,
    bottom: bottom ?? this.bottom,
    card: card ?? this.card,
    accent: accent ?? this.accent,
    motif: motif ?? this.motif,
    cardBorder: cardBorder ?? this.cardBorder,
    photoPath: photoPath ?? this.photoPath,
  );

  @override
  WallpaperTheme lerp(ThemeExtension<WallpaperTheme>? other, double t) {
    if (other is! WallpaperTheme) return this;
    return WallpaperTheme(
      top: Color.lerp(top, other.top, t)!,
      bottom: Color.lerp(bottom, other.bottom, t)!,
      card: Color.lerp(card, other.card, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      motif: t < 0.5 ? motif : other.motif,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t),
      photoPath: t < 0.5 ? photoPath : other.photoPath,
    );
  }
}

/// Card surface of the current theme (falls back to the Material card color).
Color cardSurface(BuildContext context) =>
    Theme.of(context).extension<WallpaperTheme>()?.card ??
    Theme.of(context).cardColor;

/// Shape for cards/rows: rounded, with a thin edge. Jarvis and Sendcircle
/// bring their own outline; every other theme gets a faint "glass" rim, which
/// is what makes a translucent card look like frosted glass.
ShapeBorder cardShape(BuildContext context, {double radius = 20}) {
  final theme = Theme.of(context);
  final own = theme.extension<WallpaperTheme>()?.cardBorder;
  final dark = theme.brightness == Brightness.dark;
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
    side: BorderSide(
      color:
          own ??
          (dark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.85)),
    ),
  );
}

/// Soft shadow under cards: tinted with the theme's accent, not grey, so it
/// reads as light rather than dirt. Flat themes (Sendcircle) have none.
Color cardShadow(BuildContext context) {
  final theme = Theme.of(context);
  final w = theme.extension<WallpaperTheme>();
  if (w == null) return Colors.black.withValues(alpha: 0.2);
  if (w.motif == WallpaperMotif.plain) return Colors.transparent;
  final dark = theme.brightness == Brightness.dark;
  if (w.motif == WallpaperMotif.calm) {
    return Colors.black.withValues(alpha: dark ? 0.35 : 0.08);
  }
  if (w.motif == WallpaperMotif.frost) {
    return Colors.black.withValues(alpha: dark ? 0.4 : 0.10);
  }
  if (w.motif == WallpaperMotif.daylight) {
    return dark
        ? Colors.black.withValues(alpha: 0.4)
        : const Color(0xFF1B2150).withValues(alpha: 0.06);
  }
  if (w.motif == WallpaperMotif.glass) {
    return dark
        ? Colors.black.withValues(alpha: 0.45)
        : const Color(0xFF3B3B98).withValues(alpha: 0.12);
  }
  return (dark ? Colors.black : w.accent).withValues(alpha: dark ? 0.5 : 0.28);
}

/// Paints the theme wallpaper behind [child]. Every page is wrapped in one, so
/// pages are opaque and transitions never show two pages through each other.
class Wallpaper extends StatelessWidget {
  const Wallpaper({super.key, required this.child, this.ignorePhoto = false});

  final Widget child;

  /// Theme previews show the theme's own art, not the person's photo.
  final bool ignorePhoto;

  @override
  Widget build(BuildContext context) {
    final w = Theme.of(context).extension<WallpaperTheme>();
    if (w == null) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: child,
      );
    }
    final photo = ignorePhoto ? null : w.photoPath;
    if (photo != null && File(photo).existsSync()) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            File(photo),
            fit: BoxFit.cover,
            cacheWidth: 1400,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          // Keeps text readable on any photo.
          ColoredBox(
            color: (dark ? Colors.black : Colors.white).withValues(
              alpha: dark ? 0.55 : 0.45,
            ),
          ),
          child,
        ],
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        // Three stops on a slight diagonal: more depth than two flat ends.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [w.top, Color.lerp(w.top, w.bottom, 0.55)!, w.bottom],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
      child: CustomPaint(
        painter: _MotifPainter(w.motif, w.accent, dark),
        child: child,
      ),
    );
  }
}

class _MotifPainter extends CustomPainter {
  _MotifPainter(this.motif, this.accent, this.dark);

  final WallpaperMotif motif;
  final Color accent;
  final bool dark;

  double get _a => dark ? 0.38 : 0.30;

  void _glow(Canvas c, Offset center, double r, Color color) {
    final shader = ui.Gradient.radial(center, r, [
      color.withValues(alpha: _a),
      color.withValues(alpha: 0),
    ]);
    c.drawCircle(center, r, Paint()..shader = shader);
  }

  Color _shift(double hue) {
    final h = HSLColor.fromColor(accent);
    return h.withHue((h.hue + hue) % 360).toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final u = math.min(w, h);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    switch (motif) {
      case WallpaperMotif.plain:
      case WallpaperMotif.calm:
        break; // a clean page: no art
      case WallpaperMotif.daylight:
        // Quiet light: lavender low on the left, sky blue low on the right.
        final k = dark ? 0.30 : 0.70;
        void glow(Offset c, double r, Color color) {
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..shader = ui.Gradient.radial(c, r, [
                color.withValues(alpha: k),
                color.withValues(alpha: 0),
              ]),
          );
        }

        glow(
          Offset(w * -0.05, h * 0.95),
          u * 0.95,
          dark ? const Color(0xFF3A3F9A) : const Color(0xFFC3C7F4),
        );
        glow(
          Offset(w * 1.05, h * 1.0),
          u * 0.85,
          dark ? const Color(0xFF1F4E7A) : const Color(0xFFCBE2F2),
        );
        glow(
          Offset(w * 0.5, h * -0.1),
          u * 0.7,
          dark ? const Color(0xFF1A1E3A) : Colors.white,
        );
      case WallpaperMotif.glass:
        // Big soft colour blobs: what the frosted cards blur.
        final blobs = dark
            ? const [
                Color(0xFF4B3FD0),
                Color(0xFF8A3FC0),
                Color(0xFFB8603A),
                Color(0xFF2F6BD8),
              ]
            : const [
                Color(0xFF7F8CFF),
                Color(0xFFB79CFF),
                Color(0xFFFFB38A),
                Color(0xFF8CC4FF),
              ];
        final k = dark ? 0.55 : 0.75;
        void blob(Offset c, double r, Color color) {
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..shader = ui.Gradient.radial(c, r, [
                color.withValues(alpha: k),
                color.withValues(alpha: 0),
              ]),
          );
        }

        blob(Offset(w * 0.08, h * 0.10), u * 0.85, blobs[0]);
        blob(Offset(w * 0.98, h * 0.30), u * 0.75, blobs[1]);
        blob(Offset(w * 0.15, h * 0.88), u * 0.80, blobs[2]);
        blob(Offset(w * 0.85, h * 0.95), u * 0.70, blobs[3]);
      case WallpaperMotif.frost:
        // Soft warm light, like a lamp on a wall.
        _glow(
          canvas,
          Offset(w * 0.95, h * 0.08),
          u * 0.9,
          dark ? const Color(0xFF8A5A20) : const Color(0xFFFFC27A),
        );
        _glow(
          canvas,
          Offset(w * 0.05, h * 0.6),
          u * 0.8,
          dark ? const Color(0xFF3A3A44) : const Color(0xFFFFFFFF),
        );
        _glow(
          canvas,
          Offset(w * 0.7, h * 1.0),
          u * 0.8,
          dark ? const Color(0xFF4A3A2A) : const Color(0xFFE9D3BC),
        );
      case WallpaperMotif.mesh:
        _glow(canvas, Offset(w * 0.1, h * 0.05), u * 0.9, accent);
        _glow(canvas, Offset(w * 0.95, h * 0.35), u * 0.8, _shift(40));
        _glow(canvas, Offset(w * 0.2, h * 0.95), u * 0.9, _shift(-40));
      case WallpaperMotif.aurora:
        for (var k = 0; k < 3; k++) {
          final color = _shift(k * 35.0);
          final path = Path()..moveTo(-20, h * (0.25 + k * 0.18));
          for (var x = 0.0; x <= w + 20; x += 10) {
            path.lineTo(
              x,
              h * (0.25 + k * 0.18) +
                  math.sin(x / w * 2.4 * math.pi + k * 1.7) * u * 0.1,
            );
          }
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = u * 0.16
              ..color = color.withValues(alpha: _a * 0.7)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, u * 0.08),
          );
        }
      case WallpaperMotif.waves:
        for (var k = 0; k < 4; k++) {
          final base = h * (0.62 + k * 0.09);
          final path = Path()..moveTo(0, base);
          for (var x = 0.0; x <= w; x += 8) {
            path.lineTo(
              x,
              base + math.sin(x / w * 2 * math.pi + k) * u * 0.045,
            );
          }
          path
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close();
          canvas.drawPath(
            path,
            Paint()..color = _shift(k * 12.0).withValues(alpha: _a * 0.6),
          );
        }
      case WallpaperMotif.circles:
        _glow(canvas, Offset(w * 0.9, h * 0.1), u * 0.7, accent);
        _glow(canvas, Offset(w * 0.1, h * 0.7), u * 0.6, _shift(25));
        _glow(canvas, Offset(w * 0.75, h * 1.0), u * 0.5, _shift(-25));
        canvas.drawCircle(
          Offset(w * 0.9, h * 0.1),
          u * 0.45,
          Paint()..color = accent.withValues(alpha: _a * 0.4),
        );
      case WallpaperMotif.rings:
        line.color = accent.withValues(alpha: _a * 1.3);
        for (var k = 1; k <= 7; k++) {
          canvas.drawCircle(Offset(w * 0.92, h * 0.1), u * 0.13 * k, line);
        }
        _glow(canvas, Offset(w * 0.05, h * 0.9), u * 0.7, _shift(30));
      case WallpaperMotif.dots:
        const gap = 30.0;
        for (var y = gap / 2; y < h; y += gap) {
          for (var x = gap / 2; x < w; x += gap) {
            final fade = (1 - y / h).clamp(0.0, 1.0);
            canvas.drawCircle(
              Offset(x, y),
              2.0,
              Paint()..color = accent.withValues(alpha: _a * (0.25 + fade)),
            );
          }
        }
        _glow(canvas, Offset(w * 0.8, h * 0.15), u * 0.6, accent);
      case WallpaperMotif.diagonal:
        // Low-poly feel: translucent triangles.
        final rnd = math.Random(5);
        for (var i = 0; i < 18; i++) {
          final x = rnd.nextDouble() * w, y = rnd.nextDouble() * h;
          final s = u * (0.15 + rnd.nextDouble() * 0.3);
          final path = Path()
            ..moveTo(x, y)
            ..lineTo(x + s, y + s * 0.4)
            ..lineTo(x + s * 0.3, y + s)
            ..close();
          canvas.drawPath(
            path,
            Paint()
              ..color = _shift(rnd.nextDouble() * 50)
                  .withValues(alpha: _a * (0.2 + rnd.nextDouble() * 0.5)),
          );
        }
      case WallpaperMotif.hud:
        // Faint grid + an arc reactor in the corner.
        line
          ..strokeWidth = 1
          ..color = accent.withValues(alpha: 0.07);
        for (var x = 0.0; x < w; x += 48) {
          canvas.drawLine(Offset(x, 0), Offset(x, h), line);
        }
        for (var y = 0.0; y < h; y += 48) {
          canvas.drawLine(Offset(0, y), Offset(w, y), line);
        }
        final c = Offset(w * 0.86, h * 0.14);
        _glow(canvas, c, u * 0.55, accent);
        line
          ..strokeWidth = 2
          ..color = accent.withValues(alpha: 0.35);
        for (var k = 1; k <= 4; k++) {
          canvas.drawCircle(c, u * 0.09 * k, line);
        }
        // Tick marks on the outer ring.
        line
          ..strokeWidth = 3
          ..color = accent.withValues(alpha: 0.5);
        for (var i = 0; i < 36; i++) {
          final a = i * math.pi / 18;
          final r1 = u * 0.36, r2 = u * (i % 3 == 0 ? 0.405 : 0.385);
          canvas.drawLine(
            c + Offset(math.cos(a) * r1, math.sin(a) * r1),
            c + Offset(math.cos(a) * r2, math.sin(a) * r2),
            line,
          );
        }
        canvas.drawCircle(
          c,
          u * 0.05,
          Paint()..color = accent.withValues(alpha: 0.55),
        );
    }
  }

  @override
  bool shouldRepaint(_MotifPainter old) =>
      old.motif != motif || old.accent != accent || old.dark != dark;
}
