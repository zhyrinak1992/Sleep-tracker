import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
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

/// Motion is confined to a conservative water-only region of the approved
/// 512×768 composition. The left bank, all foreground rocks, branches,
/// mountains and the distant shoreline must stay pixel-stationary.
double lakeWaterLeft(double y) => .12 + .42 * _smooth(.59, .83, y);

Offset lakeMotionOffset(double x, double y, double t, {required bool windy}) {
  final angle = t * 2 * math.pi;
  final water = _smooth(.46,.51,y) * _smooth(lakeWaterLeft(y),lakeWaterLeft(y)+.07,x);
  final edge = _smooth(0,.035,x)*(1-_smooth(.965,1,x)) *
    _smooth(0,.035,y)*(1-_smooth(.965,1,y));
  final amplitude = windy ? 1.65 : 1.0;
  return Offset(
    edge*amplitude*water*.0045*math.sin(angle*2+y*65+x*12),
    edge*amplitude*water*.0015*math.cos(angle*2+y*48+x*9));
}

/// Decorative snow coverage follows the fixed terrain of this composition.
/// Sky and water are excluded; the original texture and phase light remain.
double lakeSnowCoverage(double x, double y, int r, int g, int b) {
  final ridge = <(double,double)>[
    (0,.344),(.12,.352),(.23,.365),(.33,.344),(.43,.328),
    (.53,.305),(.61,.329),(.72,.283),(.81,.270),(.90,.286),(1,.278),
  ];
  var top = ridge.last.$2;
  for (var i=1;i<ridge.length;i++) {
    if (x<=ridge[i].$1) {
      final a=ridge[i-1], z=ridge[i];
      top=a.$2+(z.$2-a.$2)*(x-a.$1)/(z.$1-a.$1);
      break;
    }
  }
  final lum = (.2126*r+.7152*g+.0722*b)/255;
  final vegetation = _smooth(-.015,.13,(math.max(r,g)-b)/255);
  final mountain = _smooth(top+.005,top+.025,y)*(1-_smooth(.432,.445,y));
  final branchShape = (1-_smooth(.08,.14,x))*(1-_smooth(.46,.50,y)) +
    (1-_smooth(.40,.48,x))*(1-_smooth(.08,.22,y));
  final branch = branchShape.clamp(0.0,1.0).toDouble()*vegetation;
  final rockEdge = y < .90 ? .47 : .40;
  final foreground = _smooth(.835,.855,y)*(1-_smooth(rockEdge-.035,rockEdge+.01,x));
  final plants = _smooth(.60,.66,y)*(1-_smooth(.14,.20,x))*vegetation;
  final terrain = math.max(math.max(mountain*.76,branch),math.max(foreground,plants));
  // Prefer illuminated surfaces; dark recesses preserve depth rather than
  // turning the landscape into a uniform white silhouette.
  return (terrain*(.13+.83*_smooth(.035,.46,lum))).clamp(0.0,1.0).toDouble();
}

Uint8List winterLakePixels(Uint8List rgba, int width, int height, HomeDayPhase phase) {
  final out = Uint8List.fromList(rgba);
  final (snowR,snowG,snowB) = switch(phase) {
    HomeDayPhase.day => (238,246,253),
    HomeDayPhase.dawn => (240,220,232),
    HomeDayPhase.dusk => (218,211,237),
    HomeDayPhase.night => (122,145,192),
  };
  for(var y=0;y<height;y++) {
    for(var x=0;x<width;x++) {
      final i=(y*width+x)*4;
      final r=rgba[i], g=rgba[i+1], b=rgba[i+2];
      final a=lakeSnowCoverage(x/width,y/height,r,g,b);
      if(a<=0) continue;
      final lum=(.2126*r+.7152*g+.0722*b)/255;
      final texture=.65+.35*lum;
      out[i]=(r*(1-a)+snowR*texture*a).round().clamp(0,255).toInt();
      out[i+1]=(g*(1-a)+snowG*texture*a).round().clamp(0,255).toInt();
      out[i+2]=(b*(1-a)+snowB*texture*a).round().clamp(0,255).toInt();
    }
  }
  return out;
}

Uint8List _winterWorker((Uint8List,int,int,HomeDayPhase) data)=>
  winterLakePixels(data.$1,data.$2,data.$3,data.$4);

/// Shared, unblurred live composition used by Home and night observation.
/// The optional explicit sky also supports standalone AppShell previews/tests.
class HomeWeatherLandscape extends StatelessWidget {
  const HomeWeatherLandscape({super.key, this.sky,this.onReady});
  final HomeSky? sky;
  final ValueChanged<HomeSky>? onReady;

  @override
  Widget build(BuildContext context) {
    final current = sky ?? HomeSkyScope.of(context);
    return Stack(fit: StackFit.expand, children: [
      DaylightLake(sky: current,onReady:onReady),
      WeatherAtmosphereLayer(atmosphere: current.weather,
        night: current.phase == HomeDayPhase.night, windy: current.windy,snowMotion:current.snowMotion),
    ]);
  }
}

class DaylightLake extends StatefulWidget {
  const DaylightLake({super.key, required this.sky,this.onReady});
  final HomeSky sky;
  final ValueChanged<HomeSky>? onReady;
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
  ui.Image? _winter;
  int _winterRevision=0;
  String? _asset,_frameAsset;
  HomeSky? _reportedSky;
  bool _assetFailed=false;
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
    _assetFailed=false;
    _invalidateWinter();
    _stream?.removeListener(_listener);
    _stream = AssetImage(asset).resolve(createLocalImageConfiguration(context));
    _stream!.addListener(_listener);
  }
  void _onImage(ImageInfo info, bool synchronous) {
    if (!mounted) { info.dispose(); return; }
    final previous = _frame;
    _frame = info;
    _frameAsset=_asset;
    // Keep the previous handle alive through this frame's old painter.
    if (previous != null) WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    if (!synchronous) setState(() {});
    if (widget.sky.weather == WeatherAtmosphere.snow) _prepareWinter();
  }
  void _invalidateWinter() {
    _winterRevision++;
    final old=_winter;
    _winter=null;
    if(old!=null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _prepareWinter() async {
    final original=_frame?.image;
    if(original==null || _winter!=null) return;
    final revision=++_winterRevision;
    final phase=widget.sky.phase;
    final image=original.clone();
    try {
      final bytes=await image.toByteData(format:ui.ImageByteFormat.rawRgba);
      if(!mounted||revision!=_winterRevision) return;
      if(bytes==null) throw StateError('Winter source image has no pixels');
      final pixels=await compute(_winterWorker,(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),image.width,image.height,phase));
      if(!mounted||revision!=_winterRevision) return;
      ui.decodeImageFromPixels(pixels,image.width,image.height,ui.PixelFormat.rgba8888,(winter) {
        if(!mounted || revision!=_winterRevision) { winter.dispose(); return; }
        setState(() => _winter=winter);
      });
    } catch(error) {
      debugPrint('Winter lake unavailable: ${error.runtimeType}');
      if(mounted&&revision==_winterRevision) setState(()=>_assetFailed=true);
    } finally { image.dispose(); }
  }

  void _onError(Object error, StackTrace? stack) {
    debugPrint('Lake image unavailable: ${error.runtimeType}');
    if(mounted) setState(()=>_assetFailed=true);
  }

  void _reportReady(HomeSky sky) {
    if(widget.onReady==null||_reportedSky==sky) return;
    _reportedSky=sky;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if(mounted&&widget.sky==sky) widget.onReady?.call(sky);
    });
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
    if (oldWidget.sky.phase != widget.sky.phase) {
      _resolve();
    } else if (oldWidget.sky.weather != widget.sky.weather) {
      _invalidateWinter();
      if(widget.sky.weather==WeatherAtmosphere.snow) _prepareWinter();
    }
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
    _winterRevision++;
    _winter?.dispose();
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
    final image = sky.weather==WeatherAtmosphere.snow ? (_winter ?? _frame?.image) : _frame?.image;
    if(_assetFailed||(_frameAsset==lakeAssetForPhase(sky.phase)&&_frame!=null&&
      (sky.weather!=WeatherAtmosphere.snow||_winter!=null))) _reportReady(sky);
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
    // Paint an immutable full image first. The moving mesh is then clipped
    // to the water-only polygon, so a mesh cell cannot deform the rocks.
    canvas.drawImageRect(image,crop,dest,Paint()..filterQuality=FilterQuality.medium);
    if (still) return;
    Offset project(double x,double y) => Offset(
      (x*source.width-crop.left)/crop.width*size.width,
      (y*source.height-crop.top)/crop.height*size.height);
    final waterClip=Path();
    final first=project(lakeWaterLeft(.46),.46);
    waterClip.moveTo(first.dx,first.dy);
    for(var i=1;i<=54;i++) {
      final y=.46+i*.01;
      final p=project(lakeWaterLeft(y),y);
      waterClip.lineTo(p.dx,p.dy);
    }
    final bottomRight=project(1,1), topRight=project(1,.46);
    waterClip.lineTo(bottomRight.dx,bottomRight.dy);
    waterClip.lineTo(topRight.dx,topRight.dy);
    waterClip.close();
    canvas.save();
    canvas.clipPath(waterClip);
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
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _LakePainter old) => old.image!=image || old.still!=still || old.windy!=windy || old.motion!=motion;
}
