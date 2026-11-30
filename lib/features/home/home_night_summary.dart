import 'dart:ui' show ImageFilter;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/appearance_settings.dart';

const _lavender = Color(0xFFD8C4FF);
const _muted = Color(0xFFD0C8E6);

class LatestNightSummary extends StatelessWidget {
  const LatestNightSummary({super.key, required this.loading, required this.date,
    required this.isOpen, required this.sleepDuration, required this.inBed,
    required this.onset, required this.wake, required this.events,
    required this.rating, this.onMorningReport, this.onDetails, this.onAudioEvents});

  final bool loading;
  final DateTime? date;
  final bool isOpen;
  final String sleepDuration, inBed, onset, wake, events, rating;
  final VoidCallback? onMorningReport, onDetails, onAudioEvents;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
        child: Container(
          key: const ValueKey('latest-night-glass'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0x66D8C4FF)),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x422C3458), Color(0x66171B3B)]),
          ),
          child: Column(
      key: const ValueKey('latest-night-summary'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('Последняя ночь', style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontSize: 23, color: Colors.white))),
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
                    color: Colors.white, fontSize: isOpen ? 18 : 30,
                    fontFamily: AppearanceSettings.instance.font.headingFamily,
                    fontWeight: AppearanceSettings.instance.font == InterfaceFont.notoLight ? FontWeight.w300 : FontWeight.w600)),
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
          Semantics(button: onAudioEvents != null, child: InkWell(
            key: const ValueKey('latest-night-audio'), borderRadius: BorderRadius.circular(12),
            onTap: onAudioEvents, child: _line(Icons.graphic_eq_rounded, 'Звуковые события', events, link: onAudioEvents != null))),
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
          ),
        ),
      ),
    );
  }

  Widget _line(IconData icon, String label, String value, {bool link = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
    child: Row(children: [
      Icon(icon, size: 19, color: _lavender),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: const TextStyle(color: _muted, fontSize: 13))),
      Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      if (link) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.chevron_right, size: 18, color: _lavender)),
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
