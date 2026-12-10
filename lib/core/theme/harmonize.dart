import 'package:material_ui/material_ui.dart';

/// Brings a stored colour (a category, a priority, a spending category) in
/// line with the current calm theme: less saturated, lightness that reads on
/// the page, and a touch of the theme's own accent so it does not clash.
/// The stored value never changes; only what is drawn.
Color harmonize(Color c, ColorScheme scheme) {
  final hsl = HSLColor.fromColor(c);
  final dark = scheme.brightness == Brightness.dark;
  final tuned = hsl
      .withSaturation((hsl.saturation * 0.62).clamp(0.0, 0.46))
      .withLightness(
        dark
            ? hsl.lightness.clamp(0.62, 0.74)
            : hsl.lightness.clamp(0.36, 0.52),
      )
      .toColor();
  return Color.lerp(tuned, scheme.primary, 0.14)!;
}
