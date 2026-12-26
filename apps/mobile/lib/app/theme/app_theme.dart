import 'package:material_ui/material_ui.dart';

/// Colours taken from the GudVib logo.
abstract final class BrandColors {
  static const night = Color(0xFF15103A);
  static const electric = Color(0xFF2142FF);
  static const violet = Color(0xFF4A22DF);
  static const cyan = Color(0xFF1BB5FF);
  static const spark = Color(0xFFFFA800);
}

abstract final class Spacing {
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;
}

abstract final class AppTheme {
  static final light = _build(
    ColorScheme.fromSeed(seedColor: BrandColors.electric).copyWith(
      primary: BrandColors.violet,
      onPrimary: Colors.white,
      tertiary: BrandColors.electric,
      surface: Colors.white,
      onSurface: BrandColors.night,
    ),
  );

  static final dark = _build(
    ColorScheme.fromSeed(
      seedColor: BrandColors.electric,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFFB7B0FF),
      onPrimary: BrandColors.night,
      tertiary: BrandColors.cyan,
      surface: BrandColors.night,
      onSurface: const Color(0xFFF2F1FF),
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
      ),
    );
  }
}
