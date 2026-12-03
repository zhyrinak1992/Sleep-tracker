import 'package:flutter/material.dart';
import '../data/appearance_settings.dart';

class AppTheme {
  static const background = Color(0xFF090D25);
  static const surface = Color(0xFF171B3B);
  static const surfaceLight = Color(0xFF28234F);
  static const teal = Color(0xFFD5A5F4);
  static const muted = Color(0xFFB7B2D1);
  static const accentPink = Color(0xFFFFC6D9);
  static const border = Color(0xFFC5A5F2);
  // Fixed warm fallback for constant decorative widgets. Data-series colors
  // keep their original tokens; runtime chrome uses WeatherGlassPalette.
  static const chromeAccent = Color(0xFFFFDDBF);
  static const chromeMuted = Color(0xFFF6E5D9);
  static const chromeSecondary = Color(0xFFFFD5BB);

  static ThemeData get dark {
    final scheme = const ColorScheme.dark(
      primary: teal,
      secondary: accentPink,
      surface: surface,
      error: Color(0xFFFF8A8A),
    );

    final appearance = AppearanceSettings.instance;
    final family = appearance.font.family;
    final heading = appearance.font.headingFamily;
    final base = ThemeData(
      fontFamily: family,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: Colors.white,
          fontSize: 30,
          height: 1.15,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.7,
        ),
        headlineMedium: TextStyle(
          color: Colors.white,
          fontSize: 25,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.45,
        ),
        titleLarge: TextStyle(
          color: Colors.white,
          fontSize: 19,
          height: 1.25,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(
          color: Colors.white,
          fontSize: 16,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: Color(0xFFF0EFFA),
          fontSize: 15,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          color: Color(0xFFD0CDE2),
          fontSize: 14,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          color: muted,
          fontSize: 12,
          height: 1.4,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: const Color(0xFF0A1029),
        indicatorColor: teal.withValues(alpha: 0.16),
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontSize: 10.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? teal : muted,
        )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          size: 22,
          color: states.contains(WidgetState.selected) ? teal : muted,
        )),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: border.withValues(alpha: 0.42)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accentPink,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceLight.withValues(alpha: 0.7),
        selectedColor: teal.withValues(alpha: 0.2),
        side: BorderSide(color: border.withValues(alpha: 0.18)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelStyle: const TextStyle(fontSize: 12, color: Color(0xFFE8E4F5)),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.09),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: const TextStyle(color: muted, fontSize: 13),
        labelStyle: const TextStyle(color: muted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: border.withValues(alpha: 0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: teal, width: 1.2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF293653),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0x88D8C4FF))),
        titleTextStyle: const TextStyle(
          color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF242849),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      useMaterial3: true,
    );
    final text = base.textTheme;
    TextStyle? head(TextStyle? style) => style?.copyWith(fontFamily: heading,
      fontWeight: appearance.font == InterfaceFont.notoLight ? FontWeight.w300 : FontWeight.w600,
      letterSpacing: appearance.font == InterfaceFont.notoLight ? .1 : -.3);
    TextStyle? body(TextStyle? style) => style?.copyWith(fontFamily: family,
      fontWeight: appearance.font == InterfaceFont.notoLight ? FontWeight.w300 : FontWeight.w400,
      letterSpacing: 0);
    return base.copyWith(textTheme: text.copyWith(
      displayLarge: head(text.displayLarge), displayMedium: head(text.displayMedium), displaySmall: head(text.displaySmall),
      headlineLarge: head(text.headlineLarge), headlineMedium: head(text.headlineMedium), headlineSmall: head(text.headlineSmall),
      titleLarge: head(text.titleLarge), titleMedium: head(text.titleMedium),
      bodyLarge: body(text.bodyLarge), bodyMedium: body(text.bodyMedium), bodySmall: body(text.bodySmall),
    ));
  }
}
