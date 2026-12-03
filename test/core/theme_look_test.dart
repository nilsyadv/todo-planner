import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/theme/app_scroll.dart';
import 'package:planner/core/theme/app_theme.dart';
import 'package:planner/core/theme/wallpaper.dart';
import 'package:planner/core/widgets/pressable.dart';
import 'package:planner/features/settings/domain/app_settings.dart';

void main() {
  final sendcircle = themeById('sendcircle');

  test('Sendcircle light: white page, black buttons, lime accent', () {
    final t = AppTheme.light(sendcircle);
    expect(t.colorScheme.primary, const Color(0xFF111111));
    expect(t.colorScheme.onPrimary, Colors.white);
    // Selected chips are lime-tinted, not Material's default blue.
    expect(t.colorScheme.secondaryContainer, const Color(0xFFEAF9B8));
    final w = t.extension<WallpaperTheme>()!;
    expect(w.motif, WallpaperMotif.plain);
    expect(w.top, const Color(0xFFFFFFFF));
    expect(w.accent, const Color(0xFFC8F23C));
    expect(w.cardBorder, isNotNull, reason: 'a hairline, no shadow');
    // The lime button carries dark text, not white.
    expect(
      t.floatingActionButtonTheme.foregroundColor,
      const Color(0xFF111111),
    );
    expect(t.floatingActionButtonTheme.elevation, 0);
  });

  test('Sendcircle dark: lime on black', () {
    final t = AppTheme.dark(sendcircle);
    expect(t.colorScheme.primary, const Color(0xFFC8F23C));
    expect(t.colorScheme.onPrimary, const Color(0xFF111111));
    expect(t.extension<WallpaperTheme>()!.top, const Color(0xFF0B0B0B));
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
