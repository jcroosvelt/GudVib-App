import 'package:material_ui/material_ui.dart';

/// Colours of the interface mock-ups (royal blue) and of the logo.
abstract final class BrandColors {
  static const night = Color(0xFF101A45);
  static const nightSurface = Color(0xFF121214);
  static const royal = Color(0xFF0B45E6);
  static const royalDeep = Color(0xFF0A31B8);
  static const sky = Color(0xFFA9C1FF);
}

abstract final class Spacing {
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;
}

/// Gradient of the blue headers. It is horizontal so that the header and the
/// backdrop of the rounded sheet below it join without a seam.
LinearGradient brandGradient(Brightness brightness) => LinearGradient(
  colors: brightness == Brightness.light
      ? const [BrandColors.royalDeep, BrandColors.royal]
      : const [Color(0xFF0A2278), BrandColors.royalDeep],
);

abstract final class AppTheme {
  static final light = _build(
    ColorScheme.fromSeed(seedColor: BrandColors.royal).copyWith(
      primary: BrandColors.royal,
      onPrimary: Colors.white,
      surface: const Color(0xFFF9FAFF),
      surfaceContainerHigh: const Color(0xFFE9EBF7),
      surfaceContainerLowest: Colors.white,
      onSurfaceVariant: const Color(0xFF55608A),
      outlineVariant: const Color(0xFFE3E6F3),
      onSurface: BrandColors.night,
    ),
  );

  static final dark = _build(
    ColorScheme.fromSeed(
      seedColor: BrandColors.royal,
      brightness: Brightness.dark,
    ).copyWith(
      primary: BrandColors.sky,
      onPrimary: BrandColors.night,
      // Neutral blacks, those of the dark wallpaper.
      surface: BrandColors.nightSurface,
      surfaceContainerLowest: const Color(0xFF1A1A1E),
      surfaceContainerLow: const Color(0xFF1B1B1F),
      surfaceContainer: const Color(0xFF1F1F23),
      surfaceContainerHigh: const Color(0xFF27272C),
      surfaceContainerHighest: const Color(0xFF313137),
      onSurfaceVariant: const Color(0xFFB4B6C4),
      outlineVariant: const Color(0xFF2C2C30),
      onSurface: const Color(0xFFF1F3FF),
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    Color tabColor(Set<WidgetState> states) =>
        states.contains(WidgetState.selected)
        ? scheme.primary
        : scheme.onSurfaceVariant;

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      drawerTheme: DrawerThemeData(backgroundColor: scheme.surface),
      // Short confirmations float above the bottom bar, in the brand colour.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.primary,
        contentTextStyle: TextStyle(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Spacing.m),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(color: tabColor(states), size: 27),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            color: tabColor(states),
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
