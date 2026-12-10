import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/theme/harmonize.dart';

void main() {
  for (final b in Brightness.values) {
    test('a loud blue is calmed on a ${b.name} page', () {
      final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF6F8F76),
        brightness: b,
      );
      const loud = Color(0xFF1E88E5);
      final out = HSLColor.fromColor(harmonize(loud, scheme));
      expect(out.saturation, lessThan(0.5));
      if (b == Brightness.dark) {
        expect(out.lightness, greaterThan(0.55));
      } else {
        expect(out.lightness, lessThan(0.56));
      }
    });
  }

  test('different categories stay different', () {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF6F8F76));
    final a = harmonize(const Color(0xFFE53935), scheme);
    final b = harmonize(const Color(0xFF43A047), scheme);
    expect(a, isNot(b));
  });
}
