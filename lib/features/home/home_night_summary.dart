import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const _lavender = Color(0xFFD8C4FF);
const _muted = Color(0xFFD0C8E6);

class BedtimeIllustration extends StatefulWidget {
  const BedtimeIllustration({super.key});
  @override
  State<BedtimeIllustration> createState() => _BedtimeIllustrationState();
}

class _BedtimeIllustrationState extends State<BedtimeIllustration>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion;
  bool _reduceMotion = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(vsync: this, duration: const Duration(seconds: 8));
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
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 210, height: 78,
      child: CustomPaint(painter: _BedtimePainter(_motion)),
    ),
  );
}

class _BedtimePainter extends CustomPainter {
  _BedtimePainter(this.motion) : super(repaint: motion);
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 210, size.height / 78);
    final t = motion.value * 2 * math.pi;
    final moon = Offset(111, 24 + 1.8 * math.sin(t));
    final glow = Paint()..shader = RadialGradient(
      colors: const [Color(0x44FFD8A8), Color(0x00FFD8A8)],
    ).createShader(Rect.fromCircle(center: moon, radius: 32));
    canvas.drawCircle(moon, 32, glow);
    final crescent = Path.combine(PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moon, radius: 16)),
      Path()..addOval(Rect.fromCircle(center: moon + const Offset(7, -5), radius: 15)),
    );
    canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFD8A8));
    const stars = [Offset(43, 16), Offset(70, 32), Offset(151, 14),
      Offset(169, 37), Offset(134, 35), Offset(83, 9), Offset(185, 16)];
    for (var i = 0; i < stars.length; i++) {
      final center = stars[i];
      final alpha = .40 + .55 * (math.sin(t + i * 1.8) + 1) / 2;
      final r = i.isEven ? 3.8 : 2.4;
      final p = Path()
        ..moveTo(center.dx, center.dy - r)
        ..quadraticBezierTo(center.dx + .7, center.dy - .7, center.dx + r, center.dy)
        ..quadraticBezierTo(center.dx + .7, center.dy + .7, center.dx, center.dy + r)
        ..quadraticBezierTo(center.dx - .7, center.dy + .7, center.dx - r, center.dy)
        ..quadraticBezierTo(center.dx - .7, center.dy - .7, center.dx, center.dy - r)
        ..close();
      canvas.drawPath(p, Paint()..color = _lavender.withValues(alpha: alpha));
    }
    final stroke = Paint()..color = _lavender..style = PaintingStyle.stroke
      ..strokeWidth = 2..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = const Color(0x887D68B9);
    final mattress = RRect.fromRectAndRadius(const Rect.fromLTWH(62, 53, 88, 12), const Radius.circular(5));
    canvas.drawRRect(mattress, fill);
    canvas.drawRRect(mattress, stroke);
    canvas.drawLine(const Offset(61, 43), const Offset(61, 71), stroke);
    canvas.drawLine(const Offset(151, 51), const Offset(151, 71), stroke);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(67, 45, 22, 8), const Radius.circular(4)),
      Paint()..color = const Color(0xFFD8C4FF));
    canvas.drawLine(const Offset(93, 53), const Offset(93, 64), stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BedtimePainter oldDelegate) => oldDelegate.motion != motion;
}

class LatestNightSummary extends StatelessWidget {
  const LatestNightSummary({super.key, required this.loading, required this.date,
    required this.isOpen, required this.sleepDuration, required this.inBed,
    required this.onset, required this.wake, required this.events,
    required this.rating, this.onMorningReport, this.onDetails});

  final bool loading;
  final DateTime? date;
  final bool isOpen;
  final String sleepDuration, inBed, onset, wake, events, rating;
  final VoidCallback? onMorningReport, onDetails;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('latest-night-summary'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const Expanded(child: Text('Последняя ночь', style: TextStyle(
            fontSize: 23, fontWeight: FontWeight.w700, color: Colors.white))),
          if (date != null) Text(DateFormat('d MMMM, HH:mm', 'ru').format(date!),
            style: const TextStyle(fontSize: 12, color: _muted)),
        ]),
        const SizedBox(height: 8),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (date == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 18),
            child: Text('Здесь появится первая сохранённая ночь.',
              textAlign: TextAlign.center, style: TextStyle(color: _muted)))
        else ...[
          SizedBox(
            height: 105,
            child: CustomPaint(
              painter: const _NightArcPainter(),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.nightlight_round, color: _lavender, size: 20),
                const SizedBox(height: 3),
                Text(isOpen ? 'Наблюдение идёт' : sleepDuration,
                  textAlign: TextAlign.center, style: TextStyle(
                    color: Colors.white, fontSize: isOpen ? 18 : 30, fontWeight: FontWeight.w600)),
                const Text('Продолжительность сна', style: TextStyle(color: _muted, fontSize: 11)),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            _NightFact(icon: Icons.bedtime_outlined, label: 'Засыпание', value: onset),
            _NightFact(icon: Icons.wb_sunny_outlined, label: 'Пробуждение', value: wake),
            _NightFact(icon: Icons.bed_outlined, label: 'В постели', value: inBed),
          ]),
          const SizedBox(height: 12),
          _line(Icons.graphic_eq_rounded, 'Звуковые события', events),
          _line(Icons.favorite_border_rounded, 'Самочувствие', rating),
          if (onMorningReport != null)
            TextButton.icon(onPressed: onMorningReport,
              icon: const Icon(Icons.wb_sunny_outlined, size: 17),
              label: const Text('Заполнить утренний отчёт')),
          if (onDetails != null)
            TextButton.icon(onPressed: onDetails,
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Подробный отчёт')),
        ],
      ],
    );
  }

  Widget _line(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
    child: Row(children: [
      Icon(icon, size: 19, color: _lavender),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: const TextStyle(color: _muted, fontSize: 13))),
      Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
    ]),
  );
}

class _NightFact extends StatelessWidget {
  const _NightFact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(children: [
      Icon(icon, color: _lavender, size: 22),
      const SizedBox(height: 4),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 3),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(value,
          maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)))),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 10)),
    ]),
  );
}

/// A decorative arc, not a goal, percentage, or estimated sleep metric.
class _NightArcPainter extends CustomPainter {
  const _NightArcPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width / 2 - 12, 104.0);
    final bounds = Rect.fromCircle(center: Offset(size.width / 2, size.height + 5), radius: r);
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round..color = const Color(0x99D8C4FF);
    canvas.drawArc(bounds, math.pi + .18, math.pi - .36, false, paint);
  }
  @override
  bool shouldRepaint(covariant _NightArcPainter oldDelegate) => false;
}
