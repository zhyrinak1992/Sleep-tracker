import 'dart:math' as math;
import 'package:flutter/material.dart';

enum WeatherAtmosphere { unknown, clear, cloudy, overcast, fog, rain, snow, storm }

/// Open-Meteo WMO interpretation codes. Unknown codes never imply clear sky.
WeatherAtmosphere weatherAtmosphereForCode(Object? raw) {
  if (raw is! num || !raw.isFinite || raw != raw.round()) return WeatherAtmosphere.unknown;
  return switch (raw.toInt()) {
    0 => WeatherAtmosphere.clear,
    1 || 2 => WeatherAtmosphere.cloudy,
    3 => WeatherAtmosphere.overcast,
    45 || 48 => WeatherAtmosphere.fog,
    51 || 53 || 55 || 56 || 57 || 61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => WeatherAtmosphere.rain,
    71 || 73 || 75 || 77 || 85 || 86 => WeatherAtmosphere.snow,
    95 || 96 || 99 => WeatherAtmosphere.storm,
    _ => WeatherAtmosphere.unknown,
  };
}

String weatherLabel(WeatherAtmosphere weather) => switch (weather) {
  WeatherAtmosphere.unknown => '—', WeatherAtmosphere.clear => 'Ясно',
  WeatherAtmosphere.cloudy => 'Облачно', WeatherAtmosphere.overcast => 'Пасмурно',
  WeatherAtmosphere.fog => 'Туман',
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

/// Visual parameters only, not a meteorological blizzard warning.
double? _weatherNumber(Object? raw) =>
    raw is num && raw.isFinite && raw >= 0 ? raw.toDouble() : null;

@immutable
class SnowMotion {
  const SnowMotion({this.intensity=.45,this.windMs=0,this.drift=0,this.gust=0});
  final double intensity,windMs,drift,gust;

  factory SnowMotion.fromWeather({Object? code,Object? wind,Object? direction,Object? gusts}) {
    final intensity=switch(code) {
      71 => .22, 73 => .55, 75 => .95, 77 => .16, 85 => .48, 86 => .90, _ => .45,
    };
    final speed=(_weatherNumber(wind)??0).clamp(0.0,30.0).toDouble();
    final bearing=_weatherNumber(direction);
    // Meteorological bearing is where wind comes FROM. The scene uses
    // an illustrative east/right, west/left projection, not camera azimuth.
    final drift=bearing!=null&&bearing<=360
      ? -math.sin(bearing*math.pi/180)*speed : 0.0;
    final gust=(_weatherNumber(gusts)??speed)-speed;
    return SnowMotion(intensity:intensity,windMs:speed,drift:drift,
      gust:gust.clamp(0.0,20.0).toDouble());
  }
  int get particleCount => (32+intensity*175).round();
  double get haze => (intensity*((windMs-6)/18).clamp(0.0,1.0)*.20).toDouble();
  @override
  bool operator ==(Object other)=>other is SnowMotion&&other.intensity==intensity&&
    other.windMs==windMs&&other.drift==drift&&other.gust==gust;
  @override
  int get hashCode=>Object.hash(intensity,windMs,drift,gust);
}

class HomeSky {
  const HomeSky({required this.weather, required this.phase, this.windy = false, this.snowMotion=const SnowMotion()});
  factory HomeSky.fallback(DateTime now) => HomeSky(weather: WeatherAtmosphere.unknown, phase: homeDayPhase(now));
  final WeatherAtmosphere weather;
  final HomeDayPhase phase;
  final bool windy;
  final SnowMotion snowMotion;
  @override
  bool operator ==(Object other) => other is HomeSky && other.weather == weather && other.phase == phase && other.windy == windy && other.snowMotion == snowMotion;
  @override
  int get hashCode => Object.hash(weather, phase, windy, snowMotion);
}

/// The same live weather state is visible above the Navigator, including
/// full-screen observation routes. No second weather request or forced phase.
class HomeSkyScope extends InheritedNotifier<ValueNotifier<HomeSky>> {
  const HomeSkyScope({super.key, required ValueNotifier<HomeSky> weather, required super.child,
    this.sharedLandscape=false}) : super(notifier: weather);
  final bool sharedLandscape;
  static bool hasSharedLandscape(BuildContext context)=>
    context.dependOnInheritedWidgetOfExactType<HomeSkyScope>()?.sharedLandscape??false;

  static HomeSky of(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<HomeSkyScope>()?.notifier?.value
      ?? HomeSky.fallback(DateTime.now());
}

class WeatherAtmosphereLayer extends StatefulWidget {
  const WeatherAtmosphereLayer({super.key, required this.atmosphere, this.night = true, this.windy = false, this.snowMotion=const SnowMotion()});
  final WeatherAtmosphere atmosphere;
  final bool night, windy;
  final SnowMotion snowMotion;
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
        key: ValueKey((widget.atmosphere, widget.night, widget.windy, widget.snowMotion)),
        child: CustomPaint(painter: _WeatherPainter(widget.atmosphere, _motion, widget.night, widget.windy, !_still && _foreground,widget.snowMotion)),
      ),
    ),
  ));
}

class _WeatherPainter extends CustomPainter {
  _WeatherPainter(this.atmosphere, this.motion, this.night, this.windy, this.animate,this.snowMotion) : super(repaint: motion);
  final bool night, windy, animate;
  final SnowMotion snowMotion;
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
    final storm = atmosphere == WeatherAtmosphere.storm;
    final overcast = atmosphere == WeatherAtmosphere.overcast;
    final count = atmosphere == WeatherAtmosphere.clear ? 0 : atmosphere == WeatherAtmosphere.cloudy ? 5 : overcast ? 16 : 10;
    final cloudColor = night ? const Color(0xFF9BA7D2)
        : storm ? const Color(0xFF35394F)
        : overcast ? const Color(0xFF8397AE) : fog ? const Color(0xFFAFBED1) : const Color(0xFFC5D4E5);
    for (var i = 0; i < count; i++) {
      final seedX = rng.nextDouble(), seedY = rng.nextDouble(), speed = rng.nextDouble(), radius = rng.nextDouble();
      final x = ((seedX + t * (.096 + speed * .072)) % 1.5 - .25) * w;
      final y = (fog ? .53 + seedY * .13 : .04 + seedY * .35) * h;
      final rect = Rect.fromCenter(center: Offset(x, y), width: w * (.46 + radius * .5), height: h * (fog ? .11 : .11 + speed * .09));
      final alpha = night ? (fog ? .35 : storm ? .5 : atmosphere == WeatherAtmosphere.cloudy ? .28 : .34)
        : (fog ? .28 : storm ? .5 : overcast ? .49 : atmosphere == WeatherAtmosphere.cloudy ? .23 : .29);
      canvas.drawOval(rect, Paint()..shader = RadialGradient(
        colors: [cloudColor.withValues(alpha: alpha), cloudColor.withValues(alpha: storm ? .32 : .16),
          cloudColor.withValues(alpha: 0)], stops: const [0, .55, 1],
      ).createShader(rect));
    }
    if(snow) {
      _paintSnow(canvas,size,t,night,snowMotion);
    } else if(rain) {
      for (var i=0;i<(storm?150:100);i++) {
        final seedX=rng.nextDouble(),seedY=rng.nextDouble(),speed=i%3+1;
        final y=((seedY+t*speed*7)%1)*h;
        final x=((seedX+.08*math.sin(t*2*math.pi*speed+i))%1)*w;
        canvas.drawLine(Offset(x,y),Offset(x-3,y+11+speed*3),
          Paint()..color=const Color(0xFFDEE5FF).withValues(alpha:.22)..strokeWidth=.7);
      }
    }
    if (rain || windy) {
      for (var i = 0; i < 25; i++) {
        final x = rng.nextDouble()*w, y = (.64 + rng.nextDouble()*.34)*h;
        final phase = (t*8 + i*.27)%1;
        canvas.drawOval(Rect.fromCenter(center: Offset(x,y), width: 4+phase*24, height: 1+phase*5),
          Paint()..style=PaintingStyle.stroke..strokeWidth=.7
          ..color=const Color(0xFFE0EBFF).withValues(alpha: .35*(1-phase)));
      }
    }
    // A single gentle sky illumination each 12 seconds; no strobe.
    // Never animate the illumination with reduced motion or in the background.
    if (storm && animate) {
      final v = (t * 24) % 12;
      if (v > 9.6 && v < 10.5) {
        final alpha = .13 * math.sin((v - 9.6) / .9 * math.pi);
        final rect = Rect.fromLTWH(0, 0, w, h * .72);
        canvas.drawRect(rect, Paint()..shader = LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [const Color(0xFFD2DEFF).withValues(alpha: alpha), const Color(0x00D2DEFF)],
        ).createShader(rect));
      }
    }
  }
  @override
  bool shouldRepaint(covariant _WeatherPainter oldDelegate) => oldDelegate.atmosphere != atmosphere || oldDelegate.motion != motion || oldDelegate.night != night || oldDelegate.windy != windy || oldDelegate.animate != animate || oldDelegate.snowMotion != snowMotion;
}


/// Three depth layers. Integer traversal counts keep the 24-second animation
/// continuous at its loop boundary; wrapped particles are outside the viewport.
void _paintSnow(Canvas canvas,Size size,double t,bool night,SnowMotion profile) {
  final rng=math.Random(93258);
  final w=size.width,h=size.height;
  final tint=night?const Color(0xFFE2ECFF):const Color(0xFFF9FCFF);
  final paint=Paint();
  if(profile.haze>0) {
    final rect=Offset.zero&size;
    canvas.drawRect(rect,paint..shader=LinearGradient(
      begin:Alignment.topCenter,end:Alignment.bottomCenter,
      colors:[tint.withValues(alpha:profile.haze*.25),tint.withValues(alpha:profile.haze),
        tint.withValues(alpha:profile.haze*.6)],
    ).createShader(rect));
    paint.shader=null;
  }
  final total=profile.particleCount;
  for(var layer=0;layer<3;layer++) {
    final count=layer==0?(total*.48).round():layer==1?(total*.38).round():(total*.14).round();
    final depth=const [.48,1.0,1.55][layer];
    for(var i=0;i<count;i++) {
      final sx=rng.nextDouble(),sy=rng.nextDouble(),variation=rng.nextDouble(),phase=rng.nextDouble()*2*math.pi;
      final fall=math.max(1,(depth*(.8+variation*.8+profile.windMs*.08)).round());
      final sideways=(profile.drift*depth*.24).round();
      // Gusts give smooth, periodic lateral eddies even with north/south wind.
      final wobble=(.008+profile.windMs*.0014+profile.gust*.0018)*depth;
      final x=((sx+t*sideways+wobble*math.sin(t*2*math.pi*(layer+1)+phase))%1)*(w+36)-18;
      final y=((sy+t*fall+.012*math.sin(t*2*math.pi+phase))%1)*(h+36)-18;
      final radius=(.48+variation*.9)*depth;
      final alpha=(night ? .60 : .72)*(layer==0 ? .50 : layer==1 ? .76 : 1.0)*(.55+variation*.45);
      paint.color=tint.withValues(alpha:alpha);
      paint.maskFilter=layer==2?const MaskFilter.blur(BlurStyle.normal,1.3):null;
      canvas.drawOval(Rect.fromCenter(center:Offset(x,y),
        width:radius*2*(1+profile.windMs*.012),height:radius*2),paint);
    }
  }
}
