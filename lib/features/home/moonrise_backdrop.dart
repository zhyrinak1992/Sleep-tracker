import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Decorative layers from the approved original Moonrise HTML.
class MoonriseBackdrop extends StatefulWidget {
  const MoonriseBackdrop({super.key, this.night = false, this.animateEntrance = true});
  final bool night;
  final bool animateEntrance;
  static const stillAsset = 'assets/moonrise/lake-still.webp';
  static const motionAsset = 'assets/moonrise/lake-motion.webp';
  static const moonAsset = 'assets/moonrise/moon.webp';
  @override
  State<MoonriseBackdrop> createState() => _MoonriseBackdropState();
}

class _MoonriseBackdropState extends State<MoonriseBackdrop>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _rise = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 3800),
  );
  late final AnimationController _stars = AnimationController(
    vsync: this, duration: const Duration(seconds: 8),
  );
  bool _still = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    if (!widget.animateEntrance) _rise.value = 1;
  }
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context);
    _sync();
  }
  @override
  void didUpdateWidget(covariant MoonriseBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.night != oldWidget.night) {
      _rise.value = widget.animateEntrance ? 0 : 1;
      _sync();
    }
  }
  void _sync() {
    if (!widget.night) {
      _rise.stop();
      _stars.stop();
    } else if (_still) {
      _rise.value = 1;
      _stars.stop();
    } else if (_foreground) {
      if (_rise.value < 1 && !_rise.isAnimating) _rise.forward();
      if (!_stars.isAnimating) _stars.repeat();
    } else {
      _rise.stop();
      _stars.stop();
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
    _rise.dispose();
    _stars.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final still = _still || !_foreground;
    return ExcludeSemantics(child: IgnorePointer(child: RepaintBoundary(
      child: Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xFF0A1635)),
        Image.asset(still ? MoonriseBackdrop.stillAsset : MoonriseBackdrop.motionAsset,
          key: ValueKey(still ? 'moonrise-still' : 'moonrise-water'),
          fit: BoxFit.fill, gaplessPlayback: true,
          errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF101832))),
        if (widget.night)
          AnimatedBuilder(
            animation: Listenable.merge([_rise, _stars]),
            builder: (context, _) => LayoutBuilder(builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              final p = Curves.easeOutCubic.transform(_rise.value);
              final d = (h * .12).clamp(82.0, 125.0).toDouble();
              final starOpacity = ((_rise.value - .15) / .85).clamp(0.0, 1.0).toDouble();
              return Stack(fit: StackFit.expand, children: [
                CustomPaint(painter: _StarsPainter(starOpacity, _stars.value)),
                ClipPath(clipper: const _MountainHorizon(), child: Stack(children: [
                  Positioned(left: w * .55 - d / 2, top: h * (.47 - .24 * p) + d * (.12 - .38 * p),
                    width: d, height: d,
                    child: Opacity(opacity: p, child: DecoratedBox(
                      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [
                        BoxShadow(color: Color(0x5CFFF1C6), blurRadius: 15),
                        BoxShadow(color: Color(0x669591FF), blurRadius: 65, spreadRadius: 7),
                      ]),
                      child: ClipOval(child: Image.asset(MoonriseBackdrop.moonAsset,
                        key: const ValueKey('moonrise-moon'), fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFFFEBD0)))),
                    )),
                  ),
                ])),
                Opacity(opacity: .52 * p, child: const DecoratedBox(decoration: BoxDecoration(
                  gradient: RadialGradient(center: Alignment(.08, -.22), radius: .75,
                    colors: [Color(0x4FFFEBD3), Color(0x27A8B4FF), Color(0x00A8B4FF)]),
                ))),
              ]);
            }),
          ),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0x38080D21), Color(0x00080D21), Color(0x0510172A), Color(0x50091126), Color(0xA6080E21)],
          stops: [0, .32, .52, .78, 1],
        ))),
      ]),
    )));
  }
}

class _MountainHorizon extends CustomClipper<Path> {
  const _MountainHorizon();
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()..moveTo(0, 0)..lineTo(w, 0)..lineTo(w, h * .48)
      ..lineTo(w * .81, h * .46)..lineTo(w * .66, h * .47)
      ..lineTo(w * .59, h * .458)..lineTo(w * .51, h * .478)
      ..lineTo(w * .44, h * .473)..lineTo(w * .36, h * .469)
      ..lineTo(w * .21, h * .482)..lineTo(w * .08, h * .49)
      ..lineTo(0, h * .48)..close();
  }
  @override
  bool shouldReclip(covariant _MountainHorizon oldClipper) => false;
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter(this.opacity, this.phase);
  final double opacity;
  final double phase;
  @override
  void paint(Canvas canvas, Size size) {
    if (opacity == 0) return;
    final random = math.Random(258);
    for (var i = 0; i < 100; i++) {
      final point = Offset(random.nextDouble() * size.width, random.nextDouble() * size.height * .45);
      final radius = i % 12 == 0 ? 1.5 : .5 + random.nextDouble() * .5;
      final offset = random.nextDouble() * math.pi * 2;
      final alpha = (.15 + .83 * (.5 + .5 * math.sin(phase * math.pi * 2 * (i % 3 + 1) + offset))) * opacity;
      final paint = Paint()..color = const Color(0xFFFFF3E3).withValues(alpha: alpha);
      canvas.drawCircle(point, radius, paint);
      if (i % 12 == 0) {
        canvas.drawLine(point.translate(-2.5, 0), point.translate(2.5, 0), paint..strokeWidth = .7);
        canvas.drawLine(point.translate(0, -2.5), point.translate(0, 2.5), paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _StarsPainter oldDelegate) =>
      opacity != oldDelegate.opacity || phase != oldDelegate.phase;
}

class MoonriseControls extends StatelessWidget {
  const MoonriseControls({super.key, required this.child, required this.animateEntrance});
  final Widget child;
  final bool animateEntrance;
  @override
  Widget build(BuildContext context) {
    if (!animateEntrance || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 3000),
      curve: const Interval(1.9 / 3, 1, curve: Curves.easeOut),
      child: child,
      builder: (context, value, child) => IgnorePointer(ignoring: value < .1,
        child: ExcludeSemantics(excluding: value < .1,
          child: Opacity(opacity: value, child: Transform.translate(
            offset: Offset(0, 9 * (1 - value)), child: child,
          )),
        ),
      ),
    );
  }
}
