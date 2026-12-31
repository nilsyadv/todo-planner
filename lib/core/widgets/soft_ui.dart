import 'package:material_ui/material_ui.dart';

/// Small building blocks of the Daylight look, usable on every theme.

/// A solid card that sits inside a [GlassCard] panel (white in light themes).
class InnerCard extends StatelessWidget {
  const InnerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF1B2150).withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// A pastel pill: tinted background, text (and an optional icon) in the
/// colour itself. For dates, amounts and states.
class TagPill extends StatelessWidget {
  const TagPill(this.text, {super.key, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final ink = _ink(color, t.brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: ink),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.textTheme.labelMedium?.copyWith(
                color: ink,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Readable text colour for a pastel pill of [c]: a darker shade in light
/// mode (lime text would vanish on white), a lighter one in dark mode.
Color _ink(Color c, Brightness b) {
  final h = HSLColor.fromColor(c);
  return b == Brightness.dark
      ? h.withLightness(h.lightness.clamp(0.70, 0.82)).toColor()
      : h
            .withLightness(h.lightness.clamp(0.0, 0.38))
            .withSaturation(h.saturation.clamp(0.0, 0.75))
            .toColor();
}

/// A round pastel badge with an icon (left of a row in a list).
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.color, this.size = 44});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        size: size * 0.45,
        color: _ink(color, Theme.of(context).brightness),
      ),
    );
  }
}

/// Count bubble next to a title ("Needs attention  4").
class CountBubble extends StatelessWidget {
  const CountBubble(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: t.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$count', style: t.textTheme.labelMedium),
    );
  }
}

/// "All 7 alerts >" style link.
class MoreLink extends StatelessWidget {
  const MoreLink(this.text, {super.key, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 18),
          ],
        ),
      ),
    );
  }
}

/// One wide bar split into coloured parts with small gaps (done / upcoming /
/// late), and a legend of dots under it.
class StatusBar extends StatelessWidget {
  const StatusBar({super.key, required this.parts});

  final List<(String, int, Color)> parts;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final shown = [
      for (final p in parts)
        if (p.$2 > 0) p,
    ];
    return Semantics(
      label: [for (final p in parts) '${p.$1} ${p.$2}'].join(', '),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 10,
              child: shown.isEmpty
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        color: t.colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < shown.length; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            flex: shown[i].$2,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: shown[i].$3,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final (name, n, c) in parts)
                  Text.rich(
                    TextSpan(
                      children: [
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        TextSpan(text: '$name $n'),
                      ],
                    ),
                    style: t.textTheme.labelMedium?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
