import 'package:flutter/material.dart';
import '../features/home/weather_atmosphere.dart';

/// Decorative chrome follows the same HomeSky as the animated landscape.
@immutable
class WeatherGlassPalette extends ThemeExtension<WeatherGlassPalette> {
  const WeatherGlassPalette({required this.top, required this.middle,
    required this.bottom, required this.accent, required this.muted,
    required this.secondary});
  final Color top, middle, bottom, accent, muted, secondary;
  static const night = WeatherGlassPalette(
    top: Color(0x90404B83), middle: Color(0xA01C234B), bottom: Color(0x904C3D7E),
    accent: Color(0xFFD8C4FF), muted: Color(0xFFD0C8E6), secondary: Color(0xFFFFC6D9));
  static const dawn = WeatherGlassPalette(
    top: Color(0xDA624765), middle: Color(0xE44C3558), bottom: Color(0xD96B465F),
    accent: Color(0xFFF4C8D1), muted: Color(0xFFF2DCE8), secondary: Color(0xFFFFDCB9));
  static const day = WeatherGlassPalette(
    top: Color(0xD42C597B), middle: Color(0xE31A3E5D), bottom: Color(0xD52C6177),
    accent: Color(0xFFC0E5FF), muted: Color(0xFFE0EEF9), secondary: Color(0xFFBDEDDD));
  static const dusk = WeatherGlassPalette(
    top: Color(0xD65D436E), middle: Color(0xE5422B55), bottom: Color(0xDA75485D),
    accent: Color(0xFFF4C3D7), muted: Color(0xFFF3DEED), secondary: Color(0xFFFFD5AC));

  static WeatherGlassPalette of(BuildContext context) =>
    Theme.of(context).extension<WeatherGlassPalette>() ?? night;

  factory WeatherGlassPalette.forSky(HomeSky sky) {
    final base = switch (sky.phase) {
      HomeDayPhase.dawn => dawn, HomeDayPhase.day => day,
      HomeDayPhase.dusk => dusk, HomeDayPhase.night => night,
    };
    final fraction = switch (sky.weather) {
      WeatherAtmosphere.overcast => .18, WeatherAtmosphere.fog => .14,
      WeatherAtmosphere.rain => .21, WeatherAtmosphere.snow => .12,
      WeatherAtmosphere.storm => .30, WeatherAtmosphere.cloudy => .07,
      _ => 0.0,
    };
    if (fraction == 0) return base;
    Color cool(Color color) => Color.lerp(color,
      const Color(0xFF344C69).withValues(alpha: color.a), fraction)!;
    return base.copyWith(top: cool(base.top), middle: cool(base.middle),
      bottom: cool(base.bottom),
      accent: Color.lerp(base.accent, const Color(0xFFC8DBF6), fraction));
  }

  Color get solid => middle.withValues(alpha: 1);
  Color get border => accent.withValues(alpha: .53);
  LinearGradient get gradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top, middle, bottom]);
  LinearGradient get opaqueGradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top.withValues(alpha: 1), solid, bottom.withValues(alpha: 1)]);
  LinearGradient get insetGradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top.withValues(alpha: .38),
      middle.withValues(alpha: .23), bottom.withValues(alpha: .38)]);
  LinearGradient get buttonGradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top.withValues(alpha: .65), bottom.withValues(alpha: .75)]);
  BoxDecoration decoration(BorderRadius radius) => BoxDecoration(
    borderRadius: radius, gradient: gradient, border: Border.all(color: border));

  @override
  WeatherGlassPalette copyWith({Color? top, Color? middle, Color? bottom,
    Color? accent, Color? muted, Color? secondary}) => WeatherGlassPalette(
      top: top ?? this.top, middle: middle ?? this.middle, bottom: bottom ?? this.bottom,
      accent: accent ?? this.accent, muted: muted ?? this.muted, secondary: secondary ?? this.secondary);

  @override
  WeatherGlassPalette lerp(covariant WeatherGlassPalette? other, double t) {
    if (other == null) return this;
    return WeatherGlassPalette(top: Color.lerp(top, other.top, t)!,
      middle: Color.lerp(middle, other.middle, t)!, bottom: Color.lerp(bottom, other.bottom, t)!,
      accent: Color.lerp(accent, other.accent, t)!, muted: Color.lerp(muted, other.muted, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!);
  }

  ThemeData applyTo(ThemeData base) {
    final scheme = base.colorScheme.copyWith(primary: accent, onPrimary: solid,
      secondary: secondary, surface: solid, onSurface: Colors.white);
    return base.copyWith(
      extensions: [...base.extensions.values.where((e) => e is! WeatherGlassPalette), this],
      colorScheme: scheme,
      cardTheme: base.cardTheme.copyWith(color: solid),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: solid.withValues(alpha: .94),
        indicatorColor: accent.withValues(alpha: .18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontSize: 10.5, fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? accent : muted)),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(size: 22,
          color: states.contains(WidgetState.selected) ? accent : muted))),
      dialogTheme: base.dialogTheme.copyWith(backgroundColor: solid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: border))),
      snackBarTheme: base.snackBarTheme.copyWith(backgroundColor: solid),
      chipTheme: base.chipTheme.copyWith(backgroundColor: top.withValues(alpha: .68),
        selectedColor: accent.withValues(alpha: .25), side: BorderSide(color: border.withValues(alpha: .30))),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(fillColor: solid,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: border.withValues(alpha: .25))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: accent, width: 1.2))),
      textButtonTheme: TextButtonThemeData(style: base.textButtonTheme.style?.copyWith(
        foregroundColor: WidgetStatePropertyAll(secondary))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: base.outlinedButtonTheme.style?.copyWith(
        side: WidgetStatePropertyAll(BorderSide(color: border)))),
    );
  }
}
