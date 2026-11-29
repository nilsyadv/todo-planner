import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/domain/app_settings.dart';
import 'wallpaper.dart';

class AppTheme {
  static ThemeData light([AppThemeOption? t, AppSettings? s]) =>
      _build(t?.forceDark == true ? Brightness.dark : Brightness.light, t, s);
  static ThemeData dark([AppThemeOption? t, AppSettings? s]) =>
      _build(Brightness.dark, t, s);

  static ThemeData _build(
    Brightness brightness,
    AppThemeOption? option,
    AppSettings? settings,
  ) {
    final t = option ?? themeById(defaultThemeId);
    final scheme = ColorScheme.fromSeed(
      seedColor: t.seed,
      brightness: brightness,
    );
    final wall = WallpaperTheme.of(
      t.seed,
      brightness,
      t.motif,
      photoPath: settings?.wallpaperPath,
    );
    final dark = brightness == Brightness.dark;
    final base = ThemeData(brightness: brightness, colorScheme: scheme);
    final family = settings?.fontFamily ?? t.font;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: family == null
          ? null
          : GoogleFonts.getTextTheme(family, base.textTheme),
      extensions: [wall],
      // One smooth, consistent page transition on every platform.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      // Pages paint the wallpaper (see Wallpaper); scaffolds stay see-through.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: wall.bottom,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: wall.card,
        elevation: dark ? 0 : 1,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: wall.cardBorder == null
              ? BorderSide.none
              : BorderSide(color: wall.cardBorder!),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: const CircleBorder(),
        backgroundColor: wall.accent,
        foregroundColor: Colors.white,
        elevation: 8,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(backgroundColor: wall.bottom),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: wall.bottom),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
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
];
