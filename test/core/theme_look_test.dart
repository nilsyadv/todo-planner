import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/theme/app_scroll.dart';
import 'package:planner/core/theme/app_theme.dart';
import 'package:planner/core/theme/wallpaper.dart';
import 'package:planner/core/widgets/pressable.dart';
import 'package:planner/features/settings/domain/app_settings.dart';

void main() {
  test('every theme is calm: soft text, muted colours, no neon', () {
    for (final o in appThemeOptions) {
      expect(o.motif, WallpaperMotif.calm, reason: o.id);
      for (final b in Brightness.values) {
        final t = b == Brightness.light ? AppTheme.light(o) : AppTheme.dark(o);
        final s = t.colorScheme;
        // Never pure black or pure white text.
        expect(s.onSurface, isNot(const Color(0xFF000000)), reason: o.id);
        expect(s.onSurface, isNot(const Color(0xFFFFFFFF)), reason: o.id);
        // Muted: low saturation accent (no neon).
        final sat = HSLColor.fromColor(s.primary).saturation;
        expect(sat, lessThan(0.5), reason: '${o.id} $b primary saturation');
        // Still readable: text on the page keeps real contrast.
        final page = t.extension<WallpaperTheme>()!.top;
        final lo = s.onSurface.computeLuminance();
        final hi = page.computeLuminance();
        final ratio = (math.max(lo, hi) + 0.05) / (math.min(lo, hi) + 0.05);
        expect(ratio, greaterThan(7), reason: '${o.id} $b text contrast');
      }
    }
  });

  test('Night shift is always dark and warm', () {
    final o = themeById('night');
    expect(o.forceDark, isTrue);
    final w = AppTheme.dark(o).extension<WallpaperTheme>()!;
    final hue = HSLColor.fromColor(w.accent).hue;
    expect(hue, inInclusiveRange(15, 60), reason: 'amber, not blue');
  });

  test('every theme: pill buttons, no ripple, iOS page transitions', () {
    for (final o in appThemeOptions) {
      final t = AppTheme.light(o);
      expect(t.splashFactory, NoSplash.splashFactory, reason: o.id);
      expect(
        t.filledButtonTheme.style?.shape?.resolve({}),
        isA<StadiumBorder>(),
        reason: o.id,
      );
      final android = t.pageTransitionsTheme.builders[TargetPlatform.android];
      expect(android.runtimeType.toString(), 'CupertinoPageTransitionsBuilder');
    }
  });

  testWidgets('card shape has a glass rim on every theme', (tester) async {
    for (final o in appThemeOptions) {
      late ShapeBorder shape;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(o),
          home: Builder(
            builder: (context) {
              shape = cardShape(context);
              return const SizedBox();
            },
          ),
        ),
      );
      final side = (shape as RoundedRectangleBorder).side;
      expect(side.style, BorderStyle.solid, reason: o.id);
      expect(side.color.a, greaterThan(0), reason: o.id);
    }
  });

  test('scrolling bounces like iOS, with no Android glow', () {
    const b = AppScrollBehavior();
    expect(b.getScrollPhysics(_FakeContext()), isA<BouncingScrollPhysics>());
  });

  testWidgets('Pressable shrinks while pressed and springs back', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: Pressable(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        ),
      ),
    );
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
    expect(scale(), 1);

    final g = await tester.startGesture(
      tester.getCenter(find.byType(SizedBox)),
    );
    await tester.pump();
    expect(scale(), lessThan(1));
    await g.up();
    await tester.pump();
    expect(scale(), 1);
    expect(taps, 1, reason: 'the tap still reaches the child');
    await tester.pumpAndSettle();
  });
}

class _FakeContext extends Fake implements BuildContext {}
