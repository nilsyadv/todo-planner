import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/domain/app_settings.dart';
import 'wallpaper.dart';

class AppTheme {
  static ThemeData light([AppThemeOption? t, AppSettings? s]) =>
      _build(t?.forceDark == true ? Brightness.dark : Brightness.light, t, s);
  static ThemeData dark([AppThemeOption? t, AppSettings? s]) =>
      _build(Brightness.dark, t, s);

  /// Black and lime, like the Sendcircle template: black buttons and text on
  /// white, lime for highlights (and the reverse in the dark).
  static ColorScheme _sendcircle(Brightness b) {
    const lime = Color(0xFFC8F23C);
    const ink = Color(0xFF111111);
    final base = ColorScheme.fromSeed(seedColor: ink, brightness: b);
    return b == Brightness.light
        ? base.copyWith(
            primary: ink,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFEAF9B8),
            onPrimaryContainer: ink,
            secondaryContainer: const Color(0xFFEAF9B8),
            onSecondaryContainer: ink,
            tertiaryContainer: const Color(0xFFEAF9B8),
            onTertiaryContainer: ink,
            secondary: lime,
            onSecondary: ink,
            tertiary: const Color(0xFF6B7A12),
            surface: Colors.white,
            onSurface: ink,
            onSurfaceVariant: const Color(0xFF6B6B66),
            outline: const Color(0xFFD9D9D2),
          )
        : base.copyWith(
            primary: lime,
            onPrimary: ink,
            primaryContainer: const Color(0xFF2B3410),
            onPrimaryContainer: lime,
            secondaryContainer: const Color(0xFF2B3410),
            onSecondaryContainer: lime,
            tertiaryContainer: const Color(0xFF2B3410),
            onTertiaryContainer: lime,
            secondary: lime,
            onSecondary: ink,
            tertiary: lime,
            surface: const Color(0xFF0B0B0B),
            onSurface: Colors.white,
            onSurfaceVariant: const Color(0xFF9A9A94),
            outline: const Color(0xFF2A2A2A),
          );
  }

  static ThemeData _build(
    Brightness brightness,
    AppThemeOption? option,
    AppSettings? settings,
  ) {
    final t = option ?? themeById(defaultThemeId);
    final flat = t.motif == WallpaperMotif.plain;
    final scheme = flat
        ? _sendcircle(brightness)
        : ColorScheme.fromSeed(seedColor: t.seed, brightness: brightness);
    final wall = WallpaperTheme.of(
      t.seed,
      brightness,
      t.motif,
      photoPath: settings?.wallpaperPath,
    );
    final dark = brightness == Brightness.dark;
    final base = ThemeData(brightness: brightness, colorScheme: scheme);
    final family = settings?.fontFamily ?? t.font;
    // Text on the accent (FAB): dark on light accents, white on dark ones.
    final onAccent =
        ThemeData.estimateBrightnessForColor(wall.accent) == Brightness.dark
        ? Colors.white
        : const Color(0xFF111111);
    final pill = StadiumBorder();
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: _text(
        family == null
            ? base.textTheme
            : GoogleFonts.getTextTheme(family, base.textTheme),
      ),
      extensions: [wall],
      // iOS feel on every device: pages slide in from the right with the
      // old page moving back a little, and swiping from the left edge goes
      // back.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      // No Material ripple: a soft press highlight, like iOS.
      splashFactory: NoSplash.splashFactory,
      highlightColor: scheme.primary.withValues(alpha: dark ? 0.12 : 0.06),
      hoverColor: scheme.primary.withValues(alpha: 0.04),
      // Pages paint the wallpaper (see Wallpaper); scaffolds stay see-through.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: wall.bottom,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: wall.card,
        elevation: flat ? 0 : (dark ? 0 : 3),
        shadowColor: flat
            ? Colors.transparent
            : wall.accent.withValues(alpha: 0.28),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color:
                wall.cardBorder ??
                (dark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.white.withValues(alpha: 0.85)),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: const CircleBorder(),
        backgroundColor: wall.accent,
        foregroundColor: onAccent,
        elevation: flat ? 0 : 10,
        highlightElevation: flat ? 0 : 4,
      ),
      // Pill buttons, like the template and like iOS.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: pill,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: pill,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          side: BorderSide(color: scheme.outline),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: pill,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide(
          color: wall.cardBorder ?? scheme.outline.withValues(alpha: 0.5),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: flat ? scheme.surface : wall.bottom,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(
            color:
                wall.cardBorder ??
                (dark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.white.withValues(alpha: 0.9)),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: wall.bottom,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.primary, width: 1.8),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
    );
  }

  /// Heavier, slightly tighter headings: the "app" look of iOS titles.
  static TextTheme _text(TextTheme t) => t.copyWith(
    headlineSmall: t.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
    ),
    titleLarge: t.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
    ),
    titleMedium: t.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.15,
    ),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  static ThemeMode mode(AppThemeMode m) => switch (m) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };
}

/// Palette offered when creating or editing a category.
const categoryColors = <int>[
  0xFF1E88E5,
  0xFF43A047,
  0xFFFB8C00,
  0xFFE53935,
  0xFF8E24AA,
  0xFF00ACC1,
  0xFF6D4C41,
  0xFF546E7A,
  0xFFD81B60,
  0xFF3949AB,
  0xFF00897B,
  0xFFFFB300,
];
