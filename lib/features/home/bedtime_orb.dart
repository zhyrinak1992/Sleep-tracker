import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/weather_glass_palette.dart';

/// The approved golden liquid-glass sphere is real Flutter artwork over
/// the live landscape, not a second painted background or a screenshot.
class BedtimeOrb extends StatefulWidget {
  const BedtimeOrb({super.key, required this.onPressed});
  final VoidCallback? onPressed;

  @override
  State<BedtimeOrb> createState() => _BedtimeOrbState();
}

class _BedtimeOrbState extends State<BedtimeOrb>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion;
  bool _reduceMotion = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(vsync: this, duration: const Duration(seconds: 16));
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (_reduceMotion || !_foreground) {
      _motion.stop();
      if (_reduceMotion) _motion.value = 0;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final palette = WeatherGlassPalette.of(context);
    final diameter = math.min(146.0, math.max(0.0, constraints.maxWidth - 20));
    final enabled = widget.onPressed != null;
    return Center(child: Semantics(
      button: true, enabled: enabled, label: 'Ложусь спать', excludeSemantics: true,
      onTap: widget.onPressed,
      child: Material(color: Colors.transparent, child: InkWell(
        key: const ValueKey('bedtime-orb-button'),
        onTap: widget.onPressed,
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(30),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox.square(key: const ValueKey('bedtime-liquid-glass-sphere'), dimension: diameter,
              child: RepaintBoundary(child: CustomPaint(
                painter: _LiquidGlassPainter(_motion, palette.accent, enabled),
              ))),
            const SizedBox(height: 1),
            Text('Ложусь спать', textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 18, color: enabled ? const Color(0xFFFFF3DF) : palette.muted.withValues(alpha: .64),
                shadows: const [Shadow(color: Color(0xDD23180D), blurRadius: 9, offset: Offset(0,1))])),
          ]),
        ),
      )),
    ));
  });
}

/// All decorative motion is slow and periodic. The moon is a sleep symbol,
/// independent of real weather or astronomical measurements.
class _LiquidGlassPainter extends CustomPainter {
  _LiquidGlassPainter(this.motion, this.accent, this.enabled) : super(repaint: motion);
  final Animation<double> motion;
  final Color accent;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c = size.center(Offset.zero).translate(0,-size.height*.018);
    final r = size.shortestSide * .414;
    final rect = Rect.fromCircle(center: c, radius: r);
    final t = motion.value * math.pi * 2;
    final strength = enabled ? 1.0 : .46;
    final gold = Color.lerp(const Color(0xFFFFC45C), accent, .22)!;
    final cream = const Color(0xFFFFF1C8);
    Color glow(Color color, double alpha) => color.withValues(alpha: alpha * strength);

    // Low, soft halo and a reflected ellipse under the sphere.
    final halo = Rect.fromCircle(center: c, radius: r*1.17);
    canvas.drawCircle(c,r*1.17,Paint()..shader=RadialGradient(colors:[
      glow(gold,0),glow(gold,.10),glow(gold,.18),glow(gold,0),
    ],stops:const [0,.69,.85,1]).createShader(halo));
    final reflection = Rect.fromCenter(center: c.translate(0,r*1.04),width:r*1.78,height:r*.17);
    canvas.drawOval(reflection,Paint()..shader=RadialGradient(colors:[
      glow(gold,.48),glow(gold,.10),glow(gold,0),
    ]).createShader(reflection));

    // The center stays transparent so the current lake shows through.
    canvas.drawCircle(c,r,Paint()..shader=RadialGradient(
      center: const Alignment(-.28,-.38), radius: 1.05,
      colors:[glow(cream,.12),glow(const Color(0xFF493425),.12),glow(gold,.34)],
      stops:const [0,.64,1]).createShader(rect));
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));

    // Liquid glass edge and two slowly drifting golden ribbons.
    final ringPaint=Paint()..style=PaintingStyle.stroke..strokeWidth=r*.023
      ..shader=SweepGradient(colors:[glow(cream,.14),glow(gold,.8),
        glow(cream,.18),glow(cream,.94),glow(cream,.14)],
        stops:const [0,.25,.49,.77,1],transform:GradientRotation(t)).createShader(rect);
    canvas.drawCircle(c,r*.969,ringPaint);
    for(var k=0;k<3;k++){
      canvas.save();
      canvas.translate(c.dx,c.dy+r*(.29+k*.095));
      canvas.rotate(-.27+.18*k+.13*math.sin(t+k));
      final band=Rect.fromCenter(center:Offset.zero,width:r*1.82,height:r*(.48+k*.07));
      final start=.12+k*.54+.24*math.sin(t+k);
      final paint=Paint()..style=PaintingStyle.stroke..strokeWidth=r*.014
        ..shader=SweepGradient(colors:[glow(gold,.05),glow(gold,.23),
          glow(cream,.91),glow(gold,.05)],stops:const [0,.28,.63,1]).createShader(band);
      canvas.drawArc(band,start,math.pi*1.65,false,paint);
      canvas.restore();
    }

    // Seeded particles follow continuous closed paths, never random flashes.
    final random=math.Random(49);
    for(var i=0;i<45;i++){
      final a=random.nextDouble()*2*math.pi;
      final radius=(.25+.66*random.nextDouble())*r;
      final speed=i%2==0?1:-1;
      final p=c+Offset(math.cos(a+t*speed)*radius,
        math.sin(a+t*speed)*radius*.68+r*.15);
      final dot=r*(.008+random.nextDouble()*.012);
      final light=.27+.38*(.5+.5*math.sin(t+a));
      canvas.drawCircle(p,dot*2.7,Paint()..color=glow(gold,light*.24)
        ..maskFilter=const MaskFilter.blur(BlurStyle.normal,1.8));
      canvas.drawCircle(p,dot,Paint()..color=glow(cream,light));
    }

    // A soft specular highlight, not an opaque interior illustration.
    final shine=Rect.fromCenter(center:c.translate(-r*.36,-r*.68),width:r*.88,height:r*.23);
    canvas.save();
    canvas.translate(shine.center.dx,shine.center.dy);
    canvas.rotate(-.42);
    final sh=Rect.fromCenter(center:Offset.zero,width:shine.width,height:shine.height);
    canvas.drawOval(sh,Paint()..shader=RadialGradient(colors:[
      glow(cream,.76),glow(cream,.09),glow(cream,0),
    ]).createShader(sh));
    canvas.restore();
    canvas.restore();

    final edge=Paint()..style=PaintingStyle.stroke..strokeWidth=r*.018
      ..shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[glow(cream,.95),glow(gold,.42),glow(cream,.87)]).createShader(rect);
    canvas.drawCircle(c,r,edge);

    // Centered golden crescent and little four-point stars.
    final moon=c.translate(-r*.07,-r*.08);
    final mr=r*.30;
    final disc=Path()..addOval(Rect.fromCircle(center:moon,radius:mr));
    final cut=Path()..addOval(Rect.fromCircle(center:moon.translate(mr*.53,-mr*.39),radius:mr*.96));
    final crescent=Path.combine(PathOperation.difference,disc,cut);
    canvas.drawPath(crescent,Paint()..color=glow(gold,.63)
      ..maskFilter=const MaskFilter.blur(BlurStyle.normal,7));
    canvas.drawPath(crescent,Paint()..shader=LinearGradient(
      begin:Alignment.topLeft,end:Alignment.bottomRight,
      colors:[glow(cream,1),glow(gold,1)]).createShader(Rect.fromCircle(center:moon,radius:mr)));
    canvas.drawPath(crescent,Paint()..style=PaintingStyle.stroke..strokeWidth=.7
      ..color=glow(cream,.85));
    for(final (dx,dy,f) in [( .33,-.27,.13),(.52,-.47,.075),(.48,-.02,.067)]){
      final p=c.translate(r*dx,r*dy), z=r*f;
      final star=Path()..moveTo(p.dx,p.dy-z)
        ..quadraticBezierTo(p.dx+z*.18,p.dy-z*.18,p.dx+z,p.dy)
        ..quadraticBezierTo(p.dx+z*.18,p.dy+z*.18,p.dx,p.dy+z)
        ..quadraticBezierTo(p.dx-z*.18,p.dy+z*.18,p.dx-z,p.dy)
        ..quadraticBezierTo(p.dx-z*.18,p.dy-z*.18,p.dx,p.dy-z)..close();
      canvas.drawPath(star,Paint()..color=glow(gold,.55)
        ..maskFilter=const MaskFilter.blur(BlurStyle.normal,4));
      canvas.drawPath(star,Paint()..color=glow(cream,.91));
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassPainter old) =>
    old.motion != motion || old.accent != accent || old.enabled != enabled;
}
