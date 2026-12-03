import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/weather_glass_palette.dart';
import 'daylight_lake.dart';
import 'weather_atmosphere.dart';

/// A phase-matched decorative landscape and moon; the text and button
/// remain live Flutter controls and use the existing observation callback.
class BedtimeOrb extends StatefulWidget {
  const BedtimeOrb({super.key, required this.onPressed});
  final VoidCallback? onPressed;
  static const sceneAsset = 'assets/moonrise/bedtime-scene.webp';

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
    _motion = AnimationController(vsync: this, duration: const Duration(seconds: 12));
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
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      LayoutBuilder(builder: (context, constraints) {
        final palette = WeatherGlassPalette.of(context);
        final diameter = math.min(176.0, constraints.maxWidth);
        return SizedBox.square(
          dimension: diameter,
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
              BoxShadow(color: palette.accent.withValues(alpha: .16), blurRadius: 16, spreadRadius: 2),
            ]),
            child: Material(
              color: Colors.transparent,
              shape: CircleBorder(side: BorderSide(color: palette.border, width: 1)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('bedtime-orb-button'),
                onTap: widget.onPressed,
                customBorder: const CircleBorder(),
                child: Semantics(
                  button: true,
                  enabled: widget.onPressed != null,
                  label: 'Ложусь спать',
                  excludeSemantics: true,
                  child: Stack(fit: StackFit.expand, children: [
                    DecoratedBox(decoration: BoxDecoration(
                      gradient: RadialGradient(center: Alignment.topCenter, radius: 1.15,
                        colors: [palette.top.withValues(alpha: .28), palette.middle.withValues(alpha: .70), palette.bottom.withValues(alpha: .86)]),
                    )),
                    Positioned(top: 0, left: 0, right: 0, height: diameter * 172 / 256,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter,
                          colors: [Color(0xDDFFFFFF), Color(0xDDFFFFFF), Color(0x00FFFFFF)],
                          stops: [0, .83, 1],
                        ).createShader(bounds),
                        child: Image.asset(lakeAssetForPhase(palette.phase), fit: BoxFit.cover,
                          alignment: const Alignment(0, -.75), excludeFromSemantics: true),
                      ),
                    ),
                    IgnorePointer(child: CustomPaint(painter: _OrbAtmosphere(_motion, palette.phase))),
                    Align(alignment: const Alignment(0, .77),
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.bed_outlined, size: 23, color: palette.accent),
                          const SizedBox(height: 3),
                          FittedBox(fit: BoxFit.scaleDown, child: Text('Ложусь спать',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600,
                              color: widget.onPressed == null ? const Color(0xFFAAA2C0) : Colors.white,
                              shadows: const [Shadow(color: Color(0xBB15142B), blurRadius: 7)]))),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
      }),
    ],
  );
}

/// The moon inside the button is a decorative sleep symbol, not a weather report.
class _OrbAtmosphere extends CustomPainter {
  _OrbAtmosphere(this.motion, this.phase) : super(repaint: motion);
  final Animation<double> motion;
  final HomeDayPhase phase;
  @override
  void paint(Canvas canvas, Size size) {
    final t = motion.value * 2 * math.pi;
    final moon = Offset(size.width * .705, size.height * .215);
    final moonRadius = size.width * .074;
    final disc = Path()..addOval(Rect.fromCircle(center: moon, radius: moonRadius));
    final cut = Path()..addOval(Rect.fromCircle(center: moon.translate(moonRadius*.62,-moonRadius*.28), radius: moonRadius*.96));
    canvas.drawPath(phase == HomeDayPhase.night ? disc : Path.combine(PathOperation.difference, disc, cut),
      Paint()..color = const Color(0xFFFFE8C8));
    final radius = size.width * .14;
    canvas.drawCircle(moon, radius, Paint()..shader = RadialGradient(colors: [
      const Color(0xFFFFE6C7).withValues(alpha: .025 + .04 * (1 + math.sin(t)) / 2),
      const Color(0x00FFE6C7),
    ]).createShader(Rect.fromCircle(center: moon, radius: radius)));
    const stars = [Offset(.56,.12), Offset(.64,.10), Offset(.81,.17),
      Offset(.59,.24), Offset(.87,.25), Offset(.77,.31), Offset(.51,.32)];
    for (var i = 0; phase == HomeDayPhase.night && i < stars.length; i++) {
      final point = Offset(stars[i].dx * size.width, stars[i].dy * size.height);
      canvas.drawCircle(point, .55 + (i.isEven ? .3 : 0), Paint()
        ..color = Colors.white.withValues(alpha: .15 + .35 * (1 + math.sin(t + i * 1.7)) / 2));
    }
    // A very faint cloud of reflected light drifts within the window.
    final cloud = Offset(size.width * (.70 + .05 * math.sin(t)), size.height * .36);
    final bounds = Rect.fromCenter(center: cloud, width: size.width * .34, height: size.height * .07);
    canvas.drawOval(bounds, Paint()..shader = const RadialGradient(
      colors: [Color(0x0FFFE2C1), Color(0x00FFE2C1)],
    ).createShader(bounds));
  }
  @override
  bool shouldRepaint(covariant _OrbAtmosphere oldDelegate) => oldDelegate.motion != motion || oldDelegate.phase != phase;
}
