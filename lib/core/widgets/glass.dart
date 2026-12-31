import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/wallpaper.dart';

/// Whether the current theme draws frosted glass (every theme except the flat
/// Sendcircle and the neon Jarvis HUD, which bring their own card look).
bool isGlassy(BuildContext context) {
  final w = Theme.of(context).extension<WallpaperTheme>();
  return w != null &&
      w.motif != WallpaperMotif.plain &&
      w.motif != WallpaperMotif.hud;
}

/// Frosted glass: a light sheen from the top-left fading to clear, a bright
/// hairline edge and a soft shadow. Flat / HUD themes get their solid card.
BoxDecoration glassDecoration(
  BuildContext context, {
  double radius = 26,
  bool shadow = true,
  double strength = 1,
}) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  if (!isGlassy(context)) {
    return BoxDecoration(
      color: cardSurface(context),
      borderRadius: BorderRadius.circular(radius),
      border: Border.fromBorderSide(
        (cardShape(context, radius: radius) as RoundedRectangleBorder).side,
      ),
    );
  }
  if (theme.extension<WallpaperTheme>()?.motif == WallpaperMotif.daylight) {
    // Daylight: a soft white panel, a bright rim and a barely-there shadow.
    return BoxDecoration(
      color: dark
          ? Colors.white.withValues(alpha: 0.06 * strength)
          : Colors.white.withValues(alpha: 0.62 * strength),
      borderRadius: BorderRadius.circular(radius + 2),
      border: Border.all(
        color: Colors.white.withValues(alpha: dark ? 0.10 : 0.95),
      ),
      boxShadow: shadow
          ? [
              BoxShadow(
                color: const Color(0xFF1B2150).withValues(alpha: 0.05),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ]
          : null,
    );
  }
  final hi = dark ? 0.13 : 0.86;
  final lo = dark ? 0.05 : 0.40;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: hi * strength),
        Colors.white.withValues(alpha: lo * strength),
      ],
    ),
    border: Border.all(
      color: Colors.white.withValues(alpha: dark ? 0.16 : 0.95),
      width: 1,
    ),
    boxShadow: shadow
        ? [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.35 : 0.09),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ]
        : null,
  );
}

/// A card of frosted glass. [blur] smears what is behind it (use it on a few
/// big cards, not on every small tile in a long list).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 26,
    this.padding = const EdgeInsets.all(16),
    this.blur = true,
    this.shadow = true,
    this.strength = 1,
    this.tint,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool blur;
  final bool shadow;
  final double strength;

  /// A soft colour under the glass (a note's colour).
  final Color? tint;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    var decoration = glassDecoration(
      context,
      radius: radius,
      shadow: shadow,
      strength: strength,
    );
    if (tint != null) {
      decoration = decoration.copyWith(color: tint!.withValues(alpha: 0.26));
    }
    Widget body = Padding(padding: padding, child: child);
    if (onTap != null || onLongPress != null) {
      body = InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        onLongPress: onLongPress,
        child: body,
      );
    }
    Widget card = DecoratedBox(decoration: decoration, child: body);
    if (blur && isGlassy(context)) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: decoration.boxShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: DecoratedBox(
              decoration: decoration.copyWith(boxShadow: const []),
              child: body,
            ),
          ),
        ),
      );
    }
    return Material(type: MaterialType.transparency, child: card);
  }
}
