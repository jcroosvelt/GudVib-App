import 'package:material_ui/material_ui.dart';

/// Colours of the interface mock-ups (royal blue) and of the logo.
abstract final class BrandColors {
  static const night = Color(0xFF101A45);
  static const nightSurface = Color(0xFF121214);
  static const royal = Color(0xFF0B45E6);
  static const royalDeep = Color(0xFF0A31B8);
  static const sky = Color(0xFFA9C1FF);
}

/// A main colour of the application: the header gradient and, in dark mode,
/// its pale tint.
typedef Accent = ({Color main, Color deep, Color pale});

const accents = <Accent>[
  (main: BrandColors.royal, deep: BrandColors.royalDeep, pale: BrandColors.sky),
  (main: Color(0xFF7B2FF7), deep: Color(0xFF5B1FC4), pale: Color(0xFFD2B8FF)),
  (main: Color(0xFF0B8A6F), deep: Color(0xFF07634F), pale: Color(0xFF9FE5D1)),
  (main: Color(0xFFD6246E), deep: Color(0xFFA81A55), pale: Color(0xFFFFB0CF)),
  (main: Color(0xFFD9600A), deep: Color(0xFFAA4A05), pale: Color(0xFFFFC59A)),
  (main: Color(0xFFC62828), deep: Color(0xFF931C1C), pale: Color(0xFFFFB4AB)),
  (main: Color(0xFF00798C), deep: Color(0xFF005866), pale: Color(0xFF9BE3F0)),
  (main: Color(0xFF37474F), deep: Color(0xFF232E33), pale: Color(0xFFC3D0D6)),
];

/// The one in use, set by the application from the preferences.
var accent = accents.first;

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
      ? [accent.deep, accent.main]
      : [Color.lerp(accent.deep, Colors.black, 0.3)!, accent.deep],
);

abstract final class AppTheme {
  static ThemeData light() => _build(
    ColorScheme.fromSeed(seedColor: accent.main).copyWith(
      primary: accent.main,
      onPrimary: Colors.white,
      surface: const Color(0xFFF9FAFF),
      // Plain greys with a touch of blue: the generated tints turn mauve.
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF2F4FB),
      surfaceContainer: const Color(0xFFEEF0F8),
      surfaceContainerHigh: const Color(0xFFE9EBF7),
      surfaceContainerHighest: const Color(0xFFE3E6F3),
      secondaryContainer: const Color(0xFFDFE7FF),
      onSecondaryContainer: BrandColors.night,
      onSurfaceVariant: const Color(0xFF55608A),
      outlineVariant: const Color(0xFFE3E6F3),
      onSurface: BrandColors.night,
    ),
  );

  static ThemeData dark() => _build(
    ColorScheme.fromSeed(
      seedColor: accent.main,
      brightness: Brightness.dark,
    ).copyWith(
      primary: accent.pale,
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
      // Without it, an emoji newer than the phone shows as an empty box.
      fontFamilyFallback: const ['EmojiRecents'],
      scaffoldBackgroundColor: scheme.surface,
      drawerTheme: DrawerThemeData(backgroundColor: scheme.surface),
      popupMenuTheme: PopupMenuThemeData(
        position: PopupMenuPosition.under,
        color: scheme.brightness == Brightness.light
            ? Colors.white
            : scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
          ),
        ),
      ),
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
