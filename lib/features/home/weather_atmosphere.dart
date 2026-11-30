import 'dart:math' as math;
import 'package:flutter/material.dart';

enum WeatherAtmosphere { unknown, clear, cloudy, fog, rain, snow, storm }

/// Open-Meteo WMO interpretation codes. Unknown codes never imply clear sky.
WeatherAtmosphere weatherAtmosphereForCode(Object? raw) {
  if (raw is! num || !raw.isFinite || raw != raw.round()) return WeatherAtmosphere.unknown;
  return switch (raw.toInt()) {
    0 => WeatherAtmosphere.clear,
    1 || 2 || 3 => WeatherAtmosphere.cloudy,
    45 || 48 => WeatherAtmosphere.fog,
    51 || 53 || 55 || 56 || 57 || 61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => WeatherAtmosphere.rain,
    71 || 73 || 75 || 77 || 85 || 86 => WeatherAtmosphere.snow,
    95 || 96 || 99 => WeatherAtmosphere.storm,
    _ => WeatherAtmosphere.unknown,
  };
}

String weatherLabel(WeatherAtmosphere weather) => switch (weather) {
  WeatherAtmosphere.unknown => '—', WeatherAtmosphere.clear => 'Ясно',
  WeatherAtmosphere.cloudy => 'Облачно', WeatherAtmosphere.fog => 'Туман',
  WeatherAtmosphere.rain => 'Дождь', WeatherAtmosphere.snow => 'Снег',
  WeatherAtmosphere.storm => 'Гроза',
};

enum HomeDayPhase { night, dawn, day, dusk }

DateTime? epochWeatherTime(Object? raw) {
  if (raw is! num || !raw.isFinite || raw < 0 || raw > 4102444800) return null;
  return DateTime.fromMillisecondsSinceEpoch((raw * 1000).round(), isUtc: true);
}

HomeDayPhase homeDayPhase(DateTime now, {DateTime? sunrise, DateTime? sunset, bool? isDay}) {
  final utc = now.toUtc();
  if (sunrise != null && sunset != null && sunset.isAfter(sunrise)) {
    if (utc.difference(sunrise).abs() <= const Duration(minutes: 45)) return HomeDayPhase.dawn;
    if (utc.difference(sunset).abs() <= const Duration(minutes: 45)) return HomeDayPhase.dusk;
    if (utc.isAfter(sunrise) && utc.isBefore(sunset)) return HomeDayPhase.day;
    return HomeDayPhase.night;
  }
  if (isDay != null) return isDay ? HomeDayPhase.day : HomeDayPhase.night;
  // Approximate decorative lighting only, not a reported solar measurement.
  final h = now.toLocal().hour;
  return h < 6 || h >= 21 ? HomeDayPhase.night : h < 8 ? HomeDayPhase.dawn : h < 18 ? HomeDayPhase.day : HomeDayPhase.dusk;
}

class HomeSky {
  const HomeSky({required this.weather, required this.phase, this.windy = false});
  factory HomeSky.fallback(DateTime now) => HomeSky(weather: WeatherAtmosphere.unknown, phase: homeDayPhase(now));
  final WeatherAtmosphere weather;
  final HomeDayPhase phase;
  final bool windy;
  @override
  bool operator ==(Object other) => other is HomeSky && other.weather == weather && other.phase == phase && other.windy == windy;
  @override
  int get hashCode => Object.hash(weather, phase, windy);
}

class WeatherAtmosphereLayer extends StatefulWidget {
  const WeatherAtmosphereLayer({super.key, required this.atmosphere, this.night = true, this.windy = false});
  final WeatherAtmosphere atmosphere;
  final bool night, windy;
  @override
  State<WeatherAtmosphereLayer> createState() => _WeatherAtmosphereLayerState();
}

class _WeatherAtmosphereLayerState extends State<WeatherAtmosphereLayer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  bool _still = false;
  bool _foreground = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context);
    _sync();
  }
  @override
  void didUpdateWidget(covariant WeatherAtmosphereLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }
  void _sync() {
    if (_still || !_foreground || widget.atmosphere == WeatherAtmosphere.unknown) {
      _motion.stop();
      if (_still) _motion.value = 0;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
    if (mounted) setState(() {});
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _motion.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => IgnorePointer(child: ExcludeSemantics(
    child: AnimatedSwitcher(
      duration: _still || !_foreground ? Duration.zero : const Duration(seconds: 2),
      layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
      child: RepaintBoundary(
        key: ValueKey((widget.atmosphere, widget.night, widget.windy)),
        child: CustomPaint(painter: _WeatherPainter(widget.atmosphere, _motion, widget.night, widget.windy)),
      ),
    ),
  ));
}

class _WeatherPainter extends CustomPainter {
  _WeatherPainter(this.atmosphere, this.motion, this.night, this.windy) : super(repaint: motion);
  final bool night, windy;
  final WeatherAtmosphere atmosphere;
  final Animation<double> motion;
  @override
  void paint(Canvas canvas, Size size) {
    if (atmosphere == WeatherAtmosphere.unknown || size.isEmpty) return;
    final w = size.width, h = size.height, t = motion.value;
    final rng = math.Random(258);
    if (atmosphere == WeatherAtmosphere.clear && night) {
      for (var i = 0; i < 38; i++) {
        final x = rng.nextDouble() * w, y = rng.nextDouble() * h * .38;
        final a = .12 + .36 * (.5 + .5 * math.sin(t * math.pi * 2 * (i % 5 + 1) + i));
        canvas.drawCircle(Offset(x,y), i % 9 == 0 ? 1.15 : .6,
          Paint()..color = const Color(0xFFEDE4FF).withValues(alpha: a));
      }
    }
    final fog = atmosphere == WeatherAtmosphere.fog;
    final snow = atmosphere == WeatherAtmosphere.snow;
    final rain = atmosphere == WeatherAtmosphere.rain || atmosphere == WeatherAtmosphere.storm;
    // Soft cloud bands keep the original landscape visible.
    for (var i = 0; i < (atmosphere == WeatherAtmosphere.clear ? 0 : 6); i++) {
      final x = ((i / 6 + t * .12) % 1.25 - .12) * w;
      final y = (fog ? .52 + .035 * (i % 3) : .12 + .047 * (i % 4)) * h;
      final rect = Rect.fromCenter(center: Offset(x,y), width: w * .78, height: h * (fog ? .13 : .18));
      canvas.drawOval(rect, Paint()..shader = RadialGradient(
        colors: [Color(fog ? 0x426F789B : 0x43646A90), const Color(0x00646A90)],
      ).createShader(rect));
    }
    for (var i = 0; i < (snow ? 76 : rain ? 90 : 0); i++) {
      final seedX = rng.nextDouble(), seedY = rng.nextDouble(), speed = i % 3 + 1;
      final y = ((seedY + t * speed * (snow ? 1 : 7)) % 1) * h;
      final x = ((seedX + (snow ? .023 : .08) * math.sin(t * 2 * math.pi * speed + i)) % 1) * w;
      final p = Paint()..color = const Color(0xFFDEE5FF).withValues(alpha: snow ? .4 : .22);
      if (snow) {
        canvas.drawCircle(Offset(x,y), .6 + rng.nextDouble() * 1.4, p);
      } else {
        canvas.drawLine(Offset(x,y), Offset(x-3,y+11+speed*3), p..strokeWidth = .7);
      }
    }
    if (rain || windy) {
      for (var i = 0; i < 12; i++) {
        final x = rng.nextDouble()*w, y = (.57 + rng.nextDouble()*.35)*h;
        final phase = (t*8 + i*.27)%1;
        canvas.drawOval(Rect.fromCenter(center: Offset(x,y), width: 4+phase*24, height: 1+phase*5),
          Paint()..style=PaintingStyle.stroke..strokeWidth=.7
          ..color=const Color(0xFFD8CCFF).withValues(alpha: .17*(1-phase)));
      }
    }
  }
  @override
  bool shouldRepaint(covariant _WeatherPainter oldDelegate) => oldDelegate.atmosphere != atmosphere || oldDelegate.motion != motion || oldDelegate.night != night || oldDelegate.windy != windy;
}
