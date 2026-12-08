import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'moonrise_backdrop.dart';
import 'weather_atmosphere.dart';

/// Four independently painted versions of the same lake. No RGB boosting
/// or screen-blending of a night image into daytime.
String lakeAssetForPhase(HomeDayPhase phase) => 'assets/weather_lake/${phase.name}.webp';

double lakeCelestialOpacity(WeatherAtmosphere weather) => switch (weather) {
  WeatherAtmosphere.clear => 1,
  WeatherAtmosphere.cloudy => .30,
  _ => 0,
};

/// Clouds change the sky, not the saturation of the entire landscape.
LinearGradient lakeWeatherShade(WeatherAtmosphere weather, HomeDayPhase phase) {
  final night = phase == HomeDayPhase.night;
  final tint = switch (weather) {
    WeatherAtmosphere.storm => const Color(0xFF202C49),
    WeatherAtmosphere.overcast => night ? const Color(0xFF17253E) : const Color(0xFF52657D),
    WeatherAtmosphere.rain || WeatherAtmosphere.snow => const Color(0xFF485C73),
    WeatherAtmosphere.fog => const Color(0xFF8293A4),
    _ => const Color(0xFF26364C),
  };
  final strength = switch (weather) {
    WeatherAtmosphere.overcast => .48, WeatherAtmosphere.storm => .65,
    WeatherAtmosphere.rain => .40, WeatherAtmosphere.snow => .33,
    WeatherAtmosphere.fog => .25, WeatherAtmosphere.cloudy => .09,
    _ => 0.0,
  };
  return LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
    colors: [tint.withValues(alpha: strength), tint.withValues(alpha: strength * .70),
      tint.withValues(alpha: .02 * strength), tint.withValues(alpha: 0)],
    stops: const [0, .34, .57, 1]);
}

double _smooth(double a, double b, double x) {
  final v = ((x-a)/(b-a)).clamp(0.0,1.0).toDouble();
  return v*v*(3-2*v);
}

/// Local, looped texture displacement: mountains/sky/rocks remain fixed.
/// Normalized source coordinates, not screen coordinates.
Offset lakeMotionOffset(double x, double y, double t, {required bool windy}) {
  final angle = t * 2 * math.pi;
  final water = _smooth(.445,.49,y) * _smooth(.09,.30,x) *
    (1 - _smooth(.80,.96,y) * (1-_smooth(.36,.60,x)));
  final tree = (1-_smooth(.20,.42,x)) * (1-_smooth(.18,.31,y)) *
    _smooth(0,.08,x) * _smooth(0,.06,y);
  final edge = _smooth(0,.035,x)*(1-_smooth(.965,1,x)) *
    _smooth(0,.035,y)*(1-_smooth(.965,1,y));
  final amplitude = windy ? 1.65 : 1.0;
  return Offset(
    edge*amplitude*(water*.0045*math.sin(angle*2+y*65+x*12) +
      tree*.008*math.sin(angle+x*8+y*6)),
    edge*amplitude*(water*.0015*math.cos(angle*2+y*48+x*9) +
      tree*.003*math.sin(angle+x*5+y*9)));
}

/// Shared, unblurred live composition used by Home and night observation.
/// The optional explicit sky also supports standalone AppShell previews/tests.
class HomeWeatherLandscape extends StatelessWidget {
  const HomeWeatherLandscape({super.key, this.sky});
  final HomeSky? sky;

  @override
  Widget build(BuildContext context) {
    final current = sky ?? HomeSkyScope.of(context);
    return Stack(fit: StackFit.expand, children: [
      DaylightLake(sky: current),
      WeatherAtmosphereLayer(atmosphere: current.weather,
        night: current.phase == HomeDayPhase.night, windy: current.windy),
    ]);
  }
}

class DaylightLake extends StatefulWidget {
  const DaylightLake({super.key, required this.sky});
  final HomeSky sky;
  @override
  State<DaylightLake> createState() => _DaylightLakeState();
}

class _DaylightLakeState extends State<DaylightLake>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion = AnimationController(vsync: this,
    duration: const Duration(seconds: 9));
  bool _foreground = true, _still = false;
  ImageStream? _stream;
  ImageInfo? _frame;
  String? _asset;
  late final ImageStreamListener _listener = ImageStreamListener(_onImage, onError: _onError);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  void _resolve() {
    final asset = lakeAssetForPhase(widget.sky.phase);
    if (_asset == asset) return;
    _asset = asset;
    _stream?.removeListener(_listener);
    _stream = AssetImage(asset).resolve(createLocalImageConfiguration(context));
    _stream!.addListener(_listener);
  }
  void _onImage(ImageInfo info, bool synchronous) {
    if (!mounted) { info.dispose(); return; }
    final previous = _frame;
    _frame = info;
    // Keep the previous handle alive through this frame's old painter.
    if (previous != null) WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    if (!synchronous) setState(() {});
  }
  void _onError(Object error, StackTrace? stack) {
    debugPrint('Lake image unavailable: ${error.runtimeType}');
  }
  void _sync() {
    if (!_foreground || _still) {
      _motion.stop();
      if (_still) _motion.value = 0;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context);
    _resolve();
    _sync();
  }
  @override
  void didUpdateWidget(covariant DaylightLake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sky.phase != widget.sky.phase) _resolve();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() => _foreground = state == AppLifecycleState.resumed);
    _sync();
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stream?.removeListener(_listener);
    _frame?.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sky = widget.sky;
    final reduced = _still || !_foreground;
    final night = sky.phase == HomeDayPhase.night;
    final opacity = lakeCelestialOpacity(sky.weather);
    final (x,y,fraction) = switch (sky.phase) {
      HomeDayPhase.dawn => (.57,.26,.085), HomeDayPhase.day => (.70,.10,.10),
      HomeDayPhase.dusk => (.49,.29,.085), HomeDayPhase.night => (.68,.14,.12),
    };
    final image = _frame?.image;
    return IgnorePointer(child: ExcludeSemantics(child: RepaintBoundary(
      child: Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xFF101832)),
        if (image != null)
          CustomPaint(key: ValueKey('living-lake-${sky.phase.name}'),
            painter: _LakePainter(image, _motion, reduced, sky.windy))
        else Image.asset(lakeAssetForPhase(sky.phase), fit: BoxFit.cover,
          alignment: const Alignment(-.45,0), gaplessPlayback: true,
          errorBuilder: (_,_,_) => Image.asset(MoonriseBackdrop.stillAsset, fit: BoxFit.cover)),
        if (opacity > 0) LayoutBuilder(builder: (_, size) {
          final d = size.maxWidth * fraction;
          return Stack(children: [Positioned(left: size.maxWidth*x, top: size.maxHeight*y,
            width: d, height: d, child: Opacity(opacity: opacity,
              child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                BoxShadow(color: night ? const Color(0x72D9D3FF) : const Color(0x80FFE2AB), blurRadius: 22),
              ]), child: night ? ClipOval(child: Image.asset(MoonriseBackdrop.moonAsset, fit: BoxFit.cover))
                : const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFE6B1))))),
          )]);
        }),
        DecoratedBox(decoration: BoxDecoration(gradient: lakeWeatherShade(sky.weather, sky.phase))),
      ]),
    )));
  }
}

class _LakePainter extends CustomPainter {
  _LakePainter(this.image,this.motion,this.still,this.windy) : super(repaint: motion);
  final ui.Image image;
  final Animation<double> motion;
  final bool still, windy;
  static const _cols = 24, _rows = 48;
  static final _indices = Uint16List.fromList([
    for (var y=0;y<_rows;y++)
      for (var x=0;x<_cols;x++) ...[
        y*(_cols+1)+x, y*(_cols+1)+x+1, (y+1)*(_cols+1)+x,
        y*(_cols+1)+x+1, (y+1)*(_cols+1)+x+1, (y+1)*(_cols+1)+x,
      ],
  ]);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final source = Size(image.width.toDouble(),image.height.toDouble());
    final crop = const Alignment(-.45,0).inscribe(applyBoxFit(BoxFit.cover,source,size).source, Offset.zero & source);
    final dest = Offset.zero & size;
    if (still) {
      canvas.drawImageRect(image,crop,dest,Paint()..filterQuality=FilterQuality.medium);
      return;
    }
    final pos = Float32List((_cols+1)*(_rows+1)*2);
    final uv = Float32List(pos.length);
    var i=0;
    for (var row=0;row<=_rows;row++) {
      for (var col=0;col<=_cols;col++) {
        final x = col/_cols, y = row/_rows;
        final sx = (crop.left+x*crop.width)/source.width;
        final sy = (crop.top+y*crop.height)/source.height;
        final delta = lakeMotionOffset(sx,sy,motion.value,windy:windy);
        pos[i]=x*size.width; uv[i++]=(sx+delta.dx).clamp(0.0,1.0).toDouble()*source.width;
        pos[i]=y*size.height; uv[i++]=(sy+delta.dy).clamp(0.0,1.0).toDouble()*source.height;
      }
    }
    final vertices=ui.Vertices.raw(ui.VertexMode.triangles,pos,textureCoordinates:uv,indices:_indices);
    final shader=ui.ImageShader(image,TileMode.clamp,TileMode.clamp,Float64List.fromList([
      1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1,
    ]),filterQuality:FilterQuality.medium);
    canvas.drawVertices(vertices,BlendMode.src,Paint()..shader=shader);
    shader.dispose();
  }
  @override
  bool shouldRepaint(covariant _LakePainter old) => old.image!=image || old.still!=still || old.windy!=windy || old.motion!=motion;
}
