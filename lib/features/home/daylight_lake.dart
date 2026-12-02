import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'moonrise_backdrop.dart';
import 'weather_atmosphere.dart';

/// Lighting values are decorative; the astronomical phase and weather
/// still come from HomeSky. The night palette is deliberately unchanged.
typedef LakeLighting = ({double brightness, double saturation, double sepia,
  double hue, double redLift, double greenLift, double blueLift,
  LinearGradient sky, LinearGradient shade});

LakeLighting lakeLighting(HomeDayPhase phase, WeatherAtmosphere weather) {
  final (brightness, saturation, sepia, hue, redLift, greenLift, blueLift) = switch (phase) {
    HomeDayPhase.dawn => (2.05, .96, .18, 0.0, 20.0, 11.0, 15.0),
    HomeDayPhase.day => (2.9, .88, 0.0, -12.0, 19.0, 28.0, 38.0),
    HomeDayPhase.dusk => (1.75, 1.24, .12, 0.0, 18.0, 5.0, 8.0),
    HomeDayPhase.night => (.88, .88, 0.0, 0.0, 0.0, 0.0, 0.0),
  };
  final sky = switch (phase) {
    HomeDayPhase.dawn => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0x926C85C5), Color(0xA4F5B6CE), Color(0xA0FFCF9A), Color(0x18F1A8B5), Color(0x3DFFBA85)],
      stops: [0, .28, .43, .64, 1]),
    HomeDayPhase.day => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xBC58A9EA), Color(0xA0B2DCFF), Color(0x4CA3D3EE), Color(0x1A82C8D9), Color(0x3877C9F0)],
      stops: [0, .38, .55, .7, 1]),
    HomeDayPhase.dusk => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0x9B7460BA), Color(0xA8E5799D), Color(0xB6FFAA6C), Color(0x18A65A8C), Color(0x55F28A64)],
      stops: [0, .27, .43, .65, 1]),
    HomeDayPhase.night => const LinearGradient(colors: [Colors.transparent, Colors.transparent]),
  };
  final dark = phase == HomeDayPhase.night;
  final shade = switch (weather) {
    WeatherAtmosphere.overcast || WeatherAtmosphere.rain || WeatherAtmosphere.snow || WeatherAtmosphere.fog =>
      dark ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0x602C3C64), Color(0x28293B4B), Color(0x70101C39)], stops: [0, .5, 1])
      : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0x302C3C64), Color(0x14293B4B), Color(0x40101C39)], stops: [0, .5, 1]),
    WeatherAtmosphere.storm =>
      dark ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0x9414132F), Color(0x48252344), Color(0x730C142E)], stops: [0, .55, 1])
      : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0x6014132F), Color(0x28252344), Color(0x460C142E)], stops: [0, .55, 1]),
    _ => dark ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0x3007112A), Colors.transparent, Color(0x14101630), Color(0x4D0A1026)],
      stops: [0, .25, .55, 1])
    : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0x1207112A), Colors.transparent, Color(0x08101630), Color(0x300A1026)],
      stops: [0, .25, .55, 1]),
  };
  return (brightness: brightness, saturation: saturation, sepia: sepia, hue: hue,
    redLift: redLift, greenLift: greenLift, blueLift: blueLift, sky: sky, shade: shade);
}

/// Native decorative port of the approved "Живое озеро" preview.
/// Uses the existing animated water and still image, not demo sleep data.
/// Lighting is illustrative, not the measured position of the sun or moon.
class DaylightLake extends StatefulWidget {
  const DaylightLake({super.key, required this.sky});
  final HomeSky sky;

  @override
  State<DaylightLake> createState() => _DaylightLakeState();
}

class _DaylightLakeState extends State<DaylightLake> with WidgetsBindingObserver {
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted) setState(() => _foreground = state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sky = widget.sky;
    final reduced = MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context) || !_foreground;
    final lighting = lakeLighting(sky.phase, sky.weather);
    final brightness = lighting.brightness;
    final gradient = lighting.sky;
    final shade = lighting.shade;
    final night = sky.phase == HomeDayPhase.night;
    final celestialOpacity = switch (sky.weather) {
      WeatherAtmosphere.clear => 1.0,
      WeatherAtmosphere.cloudy => night ? .42 : .5,
      _ => 0.0,
    };
    final (x, y, fraction) = switch (sky.phase) {
      HomeDayPhase.dawn => (.60, .38, .11),
      HomeDayPhase.day => (.63, .12, .13),
      HomeDayPhase.dusk => (.30, .39, .12),
      HomeDayPhase.night => (.60, .18, .12),
    };
    final sunColor = switch (sky.phase) {
      HomeDayPhase.dawn => const Color(0xFFFFDBB4),
      HomeDayPhase.dusk => const Color(0xFFFFB46F),
      _ => const Color(0xFFFFF2C0),
    };
    return IgnorePointer(child: ExcludeSemantics(child: RepaintBoundary(
      child: Stack(fit: StackFit.expand, children: [
        ShaderMask(
          shaderCallback: gradient.createShader,
          blendMode: BlendMode.screen,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: brightness),
            duration: reduced ? Duration.zero : const Duration(milliseconds: 1400),
            child: Image.asset(reduced ? MoonriseBackdrop.stillAsset : MoonriseBackdrop.motionAsset,
              key: ValueKey(reduced ? 'daylight-still' : 'daylight-motion'),
              fit: BoxFit.fill, gaplessPlayback: true,
              errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF101832))),
            builder: (_, value, child) => ColorFiltered(
              colorFilter: ColorFilter.matrix(_lakeColorMatrix(value, lighting.saturation, lighting.sepia, lighting.hue,
                lighting.redLift, lighting.greenLift, lighting.blueLift)),
              child: child!,
            ),
          ),
        ),
        LayoutBuilder(builder: (_, size) {
          final d = size.maxWidth * fraction;
          return Stack(children: [
            AnimatedPositioned(
              duration: reduced ? Duration.zero : const Duration(seconds: 1),
              left: size.maxWidth * x, top: size.maxHeight * y, width: d, height: d,
              child: AnimatedOpacity(
                duration: reduced ? Duration.zero : const Duration(seconds: 1),
                opacity: celestialOpacity,
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                    BoxShadow(color: night ? const Color(0x80DACFFF) : const Color(0xB0FFF3A9),
                      blurRadius: night ? 30 : 20),
                    if (!night) const BoxShadow(color: Color(0x52FFD19A), blurRadius: 58, spreadRadius: 25),
                  ]),
                  child: night
                    ? ClipOval(child: Image.asset(MoonriseBackdrop.moonAsset, fit: BoxFit.cover))
                    : DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: sunColor)),
                ),
              ),
            ),
          ]);
        }),
        AnimatedContainer(duration: reduced ? Duration.zero : const Duration(milliseconds: 1200),
          decoration: BoxDecoration(gradient: shade)),
      ]),
    )));
  }
}

/// CSS-style brightness, saturation, sepia and hue rotation as an RGB matrix.
List<double> _lakeColorMatrix(double brightness, double saturation, double sepia, double hue,
    double redLift, double greenLift, double blueLift) {
  List<double> multiply(List<double> a, List<double> b) => List<double>.generate(9, (i) {
    final row = i ~/ 3, col = i % 3;
    return a[row * 3] * b[col] + a[row * 3 + 1] * b[col + 3] + a[row * 3 + 2] * b[col + 6];
  });
  final s = saturation, p = sepia;
  final a = hue * math.pi / 180, c = math.cos(a), t = math.sin(a);
  final sat = <double>[
    .213 + .787*s, .715 - .715*s, .072 - .072*s,
    .213 - .213*s, .715 + .285*s, .072 - .072*s,
    .213 - .213*s, .715 - .715*s, .072 + .928*s,
  ];
  final sep = <double>[
    1 - .607*p, .769*p, .189*p, .349*p, 1 - .314*p, .168*p, .272*p, .534*p, 1 - .869*p,
  ];
  final rotation = <double>[
    .213+.787*c-.213*t, .715-.715*c-.715*t, .072-.072*c+.928*t,
    .213-.213*c+.143*t, .715+.285*c+.140*t, .072-.072*c-.283*t,
    .213-.213*c-.787*t, .715-.715*c+.715*t, .072+.928*c+.072*t,
  ];
  final m = multiply(rotation, multiply(sep, sat)).map((v) => v * brightness).toList();
  return [m[0],m[1],m[2],0,redLift, m[3],m[4],m[5],0,greenLift, m[6],m[7],m[8],0,blueLift, 0,0,0,1,0];
}
