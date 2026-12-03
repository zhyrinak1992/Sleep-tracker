import 'package:flutter/material.dart';
import '../features/home/weather_atmosphere.dart';

/// Decorative chrome follows the same HomeSky as the animated landscape.
@immutable
class WeatherGlassPalette extends ThemeExtension<WeatherGlassPalette> {
  const WeatherGlassPalette({required this.top, required this.middle,
    required this.bottom, required this.accent, required this.muted,
    required this.secondary, this.phase = HomeDayPhase.night});
  final HomeDayPhase phase;
  final Color top, middle, bottom, accent, muted, secondary;
  // Warm smoked beige glass, with reflected tones of the four landscapes.
  // Lower alpha than Build 47; white and cream text retain a dark backing.
  static const night = WeatherGlassPalette(
    top: Color(0xB34D4147), middle: Color(0xC23D343C), bottom: Color(0xB94F3B38),
    accent: Color(0xFFFFDDBF), muted: Color(0xFFF7E5D9), secondary: Color(0xFFFFD5BB));
  static const dawn = WeatherGlassPalette(
    phase: HomeDayPhase.dawn,
    top: Color(0xC4573B39), middle: Color(0xCA594039), bottom: Color(0xC4604439),
    accent: Color(0xFFFFDCC0), muted: Color(0xFFFFEDE4), secondary: Color(0xFFFFD7C2));
  static const day = WeatherGlassPalette(
    phase: HomeDayPhase.day,
    top: Color(0xC44C4C39), middle: Color(0xCA29474B), bottom: Color(0xC435504B),
    accent: Color(0xFFFFE2B9), muted: Color(0xFFFFF1D9), secondary: Color(0xFFFFDCB8));
  static const dusk = WeatherGlassPalette(
    phase: HomeDayPhase.dusk,
    top: Color(0xC45A3C3D), middle: Color(0xCA4E343B), bottom: Color(0xC4603F39),
    accent: Color(0xFFFFDCBF), muted: Color(0xFFFFE9DF), secondary: Color(0xFFFFCDB8));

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
      const Color(0xFF44484B).withValues(alpha: color.a), fraction * .55)!;
    return base.copyWith(top: cool(base.top), middle: cool(base.middle),
      bottom: cool(base.bottom),
      accent: Color.lerp(base.accent, const Color(0xFFFFE8D0), fraction));
  }

  Color get solid => middle.withValues(alpha: 1);
  Color get border => accent.withValues(alpha: .58);
  LinearGradient get gradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top, middle, bottom]);
  LinearGradient get opaqueGradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top.withValues(alpha: 1), solid, bottom.withValues(alpha: 1)]);
  LinearGradient get insetGradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top.withValues(alpha: .38),
      middle.withValues(alpha: .18), bottom.withValues(alpha: .28)]);
  LinearGradient get buttonGradient => LinearGradient(begin: Alignment.topLeft,
    end: Alignment.bottomRight, colors: [top.withValues(alpha: .65), bottom.withValues(alpha: .75)]);
  BoxDecoration decoration(BorderRadius radius) => BoxDecoration(
    borderRadius: radius, gradient: gradient, border: Border.all(color: border));

  @override
  WeatherGlassPalette copyWith({Color? top, Color? middle, Color? bottom,
    Color? accent, Color? muted, Color? secondary, HomeDayPhase? phase}) => WeatherGlassPalette(
      phase: phase ?? this.phase,
      top: top ?? this.top, middle: middle ?? this.middle, bottom: bottom ?? this.bottom,
      accent: accent ?? this.accent, muted: muted ?? this.muted, secondary: secondary ?? this.secondary);

  @override
  WeatherGlassPalette lerp(covariant WeatherGlassPalette? other, double t) {
    if (other == null) return this;
    return WeatherGlassPalette(phase: t < .5 ? phase : other.phase, top: Color.lerp(top, other.top, t)!,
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
      textTheme: base.textTheme.apply(bodyColor: muted, displayColor: Colors.white),
      iconTheme: base.iconTheme.copyWith(color: accent),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: accent, disabledForegroundColor: muted.withValues(alpha: .42))),
      listTileTheme: base.listTileTheme.copyWith(iconColor: accent, textColor: muted, selectedColor: accent),
      dividerTheme: base.dividerTheme.copyWith(color: border.withValues(alpha: .22)),
      popupMenuTheme: base.popupMenuTheme.copyWith(color: solid, surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: muted), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border))),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(backgroundColor: solid, modalBackgroundColor: solid, surfaceTintColor: Colors.transparent),
      expansionTileTheme: base.expansionTileTheme.copyWith(iconColor: accent, collapsedIconColor: accent,
        textColor: Colors.white, collapsedTextColor: muted),
      switchTheme: base.switchTheme.copyWith(thumbColor: WidgetStateProperty.resolveWith((states) =>
        states.contains(WidgetState.disabled) ? muted.withValues(alpha: .40) : states.contains(WidgetState.selected) ? accent : muted),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? accent.withValues(alpha: .35) : muted.withValues(alpha: .16))),
      cardTheme: base.cardTheme.copyWith(color: solid),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: solid.withValues(alpha: .78),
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
        hintStyle: base.inputDecorationTheme.hintStyle?.copyWith(color: muted),
        labelStyle: base.inputDecorationTheme.labelStyle?.copyWith(color: muted),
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
