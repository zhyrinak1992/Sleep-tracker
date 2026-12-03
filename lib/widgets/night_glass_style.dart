import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/weather_glass_palette.dart';

/// Exact surface treatment approved for "Последняя ночь".
/// Callers retain their own layout, corner radius and padding.
class NightGlassStyle {
  NightGlassStyle._();

  static const double blurSigma = 8;
  static const Color borderColor = Color(0x88D8C4FF);
  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x90404B83), Color(0xA01C234B), Color(0x904C3D7E)],
  );

  static ImageFilter get filter =>
      ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma);

  static BoxDecoration decoration(BorderRadius radius, {BuildContext? context}) =>
    context != null && Theme.of(context).extension<WeatherGlassPalette>() != null
      ? WeatherGlassPalette.of(context).decoration(radius)
      : BoxDecoration(
    borderRadius: radius,
    border: Border.all(color: borderColor, width: 1),
    gradient: gradient,
  );
}
