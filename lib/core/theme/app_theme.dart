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
      _build(t?.forceLight == true ? Brightness.light : Brightness.dark, t, s);

  /// Off in tests (test/flutter_test_config.dart): a theme's own Google font
  /// would be fetched from the network there.
  static bool themeFonts = true;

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

  /// Frost: black ink on warm cream, white frosted cards (and the reverse in
  /// the dark).
  static ColorScheme _frost(Brightness b) {
    const ink = Color(0xFF151515);
    final base = ColorScheme.fromSeed(seedColor: ink, brightness: b);
    return b == Brightness.light
        ? base.copyWith(
            primary: ink,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFEDE6DB),
            onPrimaryContainer: ink,
            secondaryContainer: const Color(0xFFEDE6DB),
            onSecondaryContainer: ink,
            tertiaryContainer: const Color(0xFFEDE6DB),
            onTertiaryContainer: ink,
            surface: const Color(0xFFF6F2EC),
            onSurface: ink,
            onSurfaceVariant: const Color(0xFF6E6A64),
            outline: const Color(0xFFD6D0C6),
          )
        : base.copyWith(
            primary: const Color(0xFFF1EDE6),
            onPrimary: ink,
            primaryContainer: const Color(0xFF34302B),
            onPrimaryContainer: const Color(0xFFF1EDE6),
            secondaryContainer: const Color(0xFF34302B),
            onSecondaryContainer: const Color(0xFFF1EDE6),
            tertiaryContainer: const Color(0xFF34302B),
            onTertiaryContainer: const Color(0xFFF1EDE6),
            surface: const Color(0xFF141312),
            onSurface: const Color(0xFFF1EDE6),
            onSurfaceVariant: const Color(0xFFA39E96),
            outline: const Color(0xFF3A3733),
          );
  }

  /// Glass: deep indigo ink and an orange accent on periwinkle (white ink on
  /// a deep night-blue in the dark).
  static ColorScheme _glass(Brightness b) {
    const indigo = Color(0xFF5B4FCF);
    const orange = Color(0xFFF08A4B);
    final base = ColorScheme.fromSeed(seedColor: indigo, brightness: b);
    return b == Brightness.light
        ? base.copyWith(
            primary: indigo,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFDCD8FF),
            onPrimaryContainer: const Color(0xFF241C7A),
            secondary: orange,
            onSecondary: Colors.white,
            secondaryContainer: const Color(0xFFDCD8FF),
            onSecondaryContainer: const Color(0xFF241C7A),
            tertiary: const Color(0xFF3F8CE0),
            tertiaryContainer: const Color(0xFFD6E8FF),
            onTertiaryContainer: const Color(0xFF0E3A6A),
            surface: const Color(0xFFEEF0FF),
            onSurface: const Color(0xFF1E1B3A),
            onSurfaceVariant: const Color(0xFF5E5B7A),
            outline: const Color(0xFFC9C7E6),
            outlineVariant: const Color(0xFFDEDCF2),
          )
        : base.copyWith(
            primary: const Color(0xFFA9A2FF),
            onPrimary: const Color(0xFF1A1450),
            primaryContainer: const Color(0xFF332C7A),
            onPrimaryContainer: const Color(0xFFE2DFFF),
            secondary: const Color(0xFFFFA877),
            onSecondary: const Color(0xFF3A1A06),
            // Selected chips / segments: lavender glass, not muddy orange.
            secondaryContainer: const Color(0xFF3F3896),
            onSecondaryContainer: const Color(0xFFE8E5FF),
            tertiary: const Color(0xFF8CC4FF),
            tertiaryContainer: const Color(0xFF1B3E66),
            onTertiaryContainer: const Color(0xFFD6E8FF),
            surface: const Color(0xFF14143A),
            onSurface: const Color(0xFFECEAFF),
            onSurfaceVariant: const Color(0xFFADA9D6),
            outline: const Color(0xFF3E3A6E),
            outlineVariant: const Color(0xFF2E2A5A),
          );
  }

  /// Daylight: navy ink and buttons on near-white, lime for "done",
  /// periwinkle for "upcoming", red for "late" (light only).
  static ColorScheme _daylight(Brightness b) {
    const navy = Color(0xFF151A3B);
    final base = ColorScheme.fromSeed(seedColor: navy, brightness: b);
    return base.copyWith(
      primary: navy,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE9EBFA),
      onPrimaryContainer: navy,
      secondary: const Color(0xFFC5E36A),
      onSecondary: navy,
      // Tonal buttons and selected chips: a quiet grey-lavender pill.
      secondaryContainer: const Color(0xFFEEF0F6),
      onSecondaryContainer: navy,
      tertiary: const Color(0xFF7C8CF2),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFE6E9FD),
      onTertiaryContainer: const Color(0xFF2B357A),
      error: const Color(0xFFE5484D),
      onError: Colors.white,
      errorContainer: const Color(0xFFFDECEC),
      onErrorContainer: const Color(0xFF9A1C20),
      surface: const Color(0xFFF7F8FB),
      onSurface: const Color(0xFF14182F),
      onSurfaceVariant: const Color(0xFF6A6E85),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF7F8FB),
      surfaceContainer: const Color(0xFFF1F2F7),
      surfaceContainerHigh: const Color(0xFFECEEF4),
      surfaceContainerHighest: const Color(0xFFE6E8F0),
      outline: const Color(0xFFDDE0EA),
      outlineVariant: const Color(0xFFECEEF3),
    );
  }

  /// Eye-comfort scheme: muted tones from the theme's hue, text that is soft
  /// (never pure black or white) but still passes contrast.
  static ColorScheme _calm(Color seed, Brightness b) {
    final h = HSLColor.fromColor(seed).hue;
    Color hsl(double s, double l) => HSLColor.fromAHSL(1, h, s, l).toColor();
    final base = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: b,
      dynamicSchemeVariant: DynamicSchemeVariant.neutral,
    );
    if (b == Brightness.light) {
      final primary = hsl(0.30, 0.34);
      return base.copyWith(
        primary: primary,
        onPrimary: hsl(0.20, 0.97),
        primaryContainer: hsl(0.28, 0.86),
        onPrimaryContainer: hsl(0.30, 0.18),
        secondaryContainer: hsl(0.24, 0.88),
        onSecondaryContainer: hsl(0.28, 0.20),
        tertiaryContainer: hsl(0.22, 0.88),
        surface: hsl(0.22, 0.95),
        onSurface: hsl(0.14, 0.19),
        onSurfaceVariant: hsl(0.10, 0.38),
        outline: hsl(0.14, 0.72),
      );
    }
    return base.copyWith(
      primary: hsl(0.34, 0.68),
      onPrimary: hsl(0.20, 0.12),
      primaryContainer: hsl(0.18, 0.22),
      onPrimaryContainer: hsl(0.30, 0.86),
      secondaryContainer: hsl(0.14, 0.20),
      onSecondaryContainer: hsl(0.20, 0.84),
      tertiaryContainer: hsl(0.14, 0.20),
      surface: hsl(0.10, 0.11),
      onSurface: hsl(0.12, 0.85),
      onSurfaceVariant: hsl(0.10, 0.66),
      outline: hsl(0.08, 0.26),
    );
  }

  static ThemeData _build(
    Brightness brightness,
    AppThemeOption? option,
    AppSettings? settings,
  ) {
    final t = option ?? themeById(defaultThemeId);
    final flat = t.motif == WallpaperMotif.plain;
    final frost = t.motif == WallpaperMotif.frost;
    final calm = t.motif == WallpaperMotif.calm;
    final glass = t.motif == WallpaperMotif.glass;
    final daylight = t.motif == WallpaperMotif.daylight;
    final scheme = daylight
        ? _daylight(brightness)
        : flat
        ? _sendcircle(brightness)
        : glass
        ? _glass(brightness)
        : frost
        ? _frost(brightness)
        : calm
        ? _calm(t.seed, brightness)
        : ColorScheme.fromSeed(seedColor: t.seed, brightness: brightness);
    final wall = WallpaperTheme.of(
      t.seed,
      brightness,
      t.motif,
      photoPath: settings?.wallpaperPath,
    );
    final dark = brightness == Brightness.dark;
    final base = ThemeData(brightness: brightness, colorScheme: scheme);
    final family = settings?.fontFamily ?? (themeFonts ? t.font : null);
    // Text on the accent (FAB): dark on light accents, white on dark ones.
    final onAccent =
        ThemeData.estimateBrightnessForColor(wall.accent) == Brightness.dark
        ? Colors.white
        : const Color(0xFF111111);
    final pill = StadiumBorder();
    final body = _text(
      family == null
          ? base.textTheme
          : GoogleFonts.getTextTheme(family, base.textTheme),
    );
    // Titles, buttons and chips take the person's font too: a bare TextStyle
    // would fall back to the system font.
    TextStyle label(FontWeight weight) =>
        (body.labelLarge ?? const TextStyle()).copyWith(fontWeight: weight);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: _display(body, t.displayFont),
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
        titleTextStyle: (body.titleLarge ?? const TextStyle()).copyWith(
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
          textStyle: label(FontWeight.w700).copyWith(letterSpacing: -0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: pill,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          side: BorderSide(color: scheme.outline),
          textStyle: label(FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: pill,
          textStyle: label(FontWeight.w600),
        ),
      ),
      chipTheme: daylight
          ? ChipThemeData(
              shape: pill,
              side: BorderSide.none,
              backgroundColor: Colors.white.withValues(alpha: 0.85),
              selectedColor: scheme.primary,
              secondarySelectedColor: scheme.primary,
              checkmarkColor: scheme.onPrimary,
              labelStyle: label(FontWeight.w500).copyWith(
                color: WidgetStateColor.resolveWith(
                  (s) => s.contains(WidgetState.selected)
                      ? scheme.onPrimary
                      : scheme.onSurface,
                ),
              ),
            )
          : ChipThemeData(
              shape: pill,
              side: BorderSide(
                color: wall.cardBorder ?? scheme.outline.withValues(alpha: 0.5),
              ),
            ),
      // Daylight: every icon button is a white circle (menu, search, more).
      iconButtonTheme: daylight
          ? IconButtonThemeData(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.9),
                foregroundColor: scheme.onSurface,
                shape: const CircleBorder(),
                minimumSize: const Size(44, 44),
              ),
            )
          : null,
      segmentedButtonTheme: daylight
          ? SegmentedButtonThemeData(
              style: SegmentedButton.styleFrom(
                backgroundColor: scheme.surfaceContainerHigh.withValues(
                  alpha: 0.7,
                ),
                selectedBackgroundColor: Colors.white,
                selectedForegroundColor: scheme.onSurface,
                foregroundColor: scheme.onSurfaceVariant,
                side: BorderSide.none,
                shape: pill,
              ),
            )
          : null,
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: flat ? scheme.surface : wall.bottom,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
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

  /// Big headlines in the theme's display font (Frost: a serif).
  static TextTheme _display(TextTheme t, String? family) {
    if (family == null) return t;
    TextStyle? serif(TextStyle? s) =>
        s == null ? null : GoogleFonts.getFont(family, textStyle: s);
    return t.copyWith(
      displayLarge: serif(t.displayLarge),
      displayMedium: serif(t.displayMedium),
      displaySmall: serif(t.displaySmall),
    );
  }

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
