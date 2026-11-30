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
    required this.rating, this.phaseMinutes = const {}, this.phaseCoverage, this.onMorningReport, this.onDetails, this.onAudioEvents});

  final Map<String, int> phaseMinutes;
  final double? phaseCoverage;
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
            border: Border.all(color: const Color(0x40D8C4FF)),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x362C3458), Color(0x58171B3B)]),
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
          _PhaseArc(
            sleepDuration: isOpen ? 'Наблюдение идёт' : sleepDuration,
            isOpen: isOpen, minutes: phaseMinutes, coverage: phaseCoverage,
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
          const Divider(height: 10, color: Color(0x20D8C4FF)),
          _line(Icons.favorite_border_rounded, 'Самочувствие', rating),
          const SizedBox(height: 8),
          if (onMorningReport != null)
            OutlinedButton.icon(onPressed: onMorningReport,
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

/// Uses the existing non-overlapping stage totals. Generic/unknown sleep
/// is never relabelled as a named stage.
const phaseKeys = ['Бодрствование', 'REM', 'Глубокий', 'Основной'];
const _phaseLabels = ['Бодрствование', 'Быстрый сон (REM)', 'Глубокий сон', 'Базовый сон'];
const _phaseColors = [Color(0xFFE77D91), Color(0xFFD8A5F1), Color(0xFF8277E0), Color(0xFF91BFE9)];

Map<String, int> classifiedPhaseMinutes(Map<String, int> source) => {
  for (final key in phaseKeys)
    if (source.containsKey(key) && source[key]! >= 0) key: source[key]!,
};

/// Whole percentages using largest remainders, so displayed known shares sum to 100.
Map<String, int> phasePercentages(Map<String, int> minutes) {
  final values = classifiedPhaseMinutes(minutes);
  final total = values.values.fold<int>(0, (a, b) => a + b);
  if (total == 0) return const {};
  final result = {for (final e in values.entries) e.key: e.value * 100 ~/ total};
  final order = values.keys.toList()..sort((a, b) {
    final cmp = (values[b]! * 100 % total).compareTo(values[a]! * 100 % total);
    return cmp == 0 ? phaseKeys.indexOf(a).compareTo(phaseKeys.indexOf(b)) : cmp;
  });
  final remainder = 100 - result.values.fold<int>(0, (a, b) => a + b);
  for (var i = 0; i < remainder; i++) {
    result[order[i]] = result[order[i]]! + 1;
  }
  return result;
}

class _PhaseArc extends StatelessWidget {
  const _PhaseArc({required this.sleepDuration, required this.isOpen, required this.minutes, required this.coverage});
  final String sleepDuration;
  final bool isOpen;
  final Map<String, int> minutes;
  final double? coverage;

  String _duration(int? value) => value == null ? '—' : '${value ~/ 60} ч ${value % 60} мин';

  void _showInfo(BuildContext context) {
    final classified = classifiedPhaseMinutes(minutes);
    final shares = phasePercentages(classified);
    final total = classified.values.fold<int>(0, (a, b) => a + b);
    final incomplete = coverage == null || coverage! < 100 || minutes.entries.any((e) => !phaseKeys.contains(e.key) && e.value > 0) || classified.length < 4;
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
        title: Row(children: [
          const Expanded(child: Text('Фазы сна')),
          IconButton(tooltip: 'Закрыть', onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close, size: 19)),
        ]),
        content: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < phaseKeys.length; i++) ...[
              if (i > 0) const Divider(height: 16, color: Color(0x25D8C4FF)),
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: _phaseColors[i], shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Expanded(flex: 4, child: Text(_phaseLabels[i], style: const TextStyle(fontSize: 12))),
                const SizedBox(width: 5),
                Expanded(flex: 3, child: Text(_duration(classified[phaseKeys[i]]), textAlign: TextAlign.end, style: const TextStyle(fontSize: 12))),
                const SizedBox(width: 5),
                SizedBox(width: 38, child: Text(shares.containsKey(phaseKeys[i]) ? '${shares[phaseKeys[i]]}%' : '—',
                  textAlign: TextAlign.end, style: TextStyle(fontSize: 12, color: _phaseColors[i]))),
              ]),
            ],
            const SizedBox(height: 14),
            Text(total == 0 ? 'Нет доступных данных о фазах сна.' :
              incomplete ? 'Данные неполные. Доли рассчитаны только по доступным определённым фазам, включая бодрствование.' :
              'Доли от общего времени определённых фаз, включая бодрствование.',
              style: const TextStyle(color: _muted, fontSize: 11)),
          ],
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final values = classifiedPhaseMinutes(minutes);
    return Column(children: [
      LayoutBuilder(builder: (context, constraints) {
        final diameter = math.min(constraints.maxWidth - 16, 236.0).clamp(0.0, 236.0).toDouble();
        return SizedBox(width: diameter, height: diameter / 2 + 20,
          child: CustomPaint(
            key: const ValueKey('sleep-phase-semicircle'),
            painter: _NightArcPainter(values),
            child: Padding(padding: const EdgeInsets.fromLTRB(17, 15, 17, 6), child: Column(
              mainAxisAlignment: MainAxisAlignment.end, children: [
                const Icon(Icons.nightlight_round, color: _lavender, size: 20),
                const SizedBox(height: 5),
                FittedBox(fit: BoxFit.scaleDown, child: Text(sleepDuration,
                  style: TextStyle(color: Colors.white, fontSize: isOpen ? 18 : 30,
                    fontFamily: AppearanceSettings.instance.font.headingFamily,
                    fontWeight: AppearanceSettings.instance.font == InterfaceFont.notoLight ? FontWeight.w300 : FontWeight.w600))),
              ],
            )),
          ),
        );
      }),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Flexible(child: Text('Продолжительность сна', textAlign: TextAlign.center, style: TextStyle(color: _muted, fontSize: 11))),
        IconButton(
          key: const ValueKey('sleep-phase-info'),
          tooltip: 'Информация о фазах сна',
          onPressed: () => _showInfo(context),
          icon: const Icon(Icons.info_outline, color: _muted, size: 15),
        ),
      ]),
    ]);
  }
}

class _NightArcPainter extends CustomPainter {
  const _NightArcPainter(this.minutes);
  final Map<String, int> minutes;
  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width / 2 - 9, size.height - 18);
    if (radius <= 0) return;
    final bounds = Rect.fromCircle(center: Offset(size.width / 2, radius + 9), radius: radius);
    final total = minutes.values.fold<int>(0, (a, b) => a + b);
    if (total <= 0) {
      canvas.drawArc(bounds, math.pi, math.pi, false, Paint()
        ..style = PaintingStyle.stroke..strokeWidth = 2
        ..strokeCap = StrokeCap.round..color = const Color(0x66D8C4FF));
      return;
    }
    var angle = math.pi;
    for (var i = 0; i < phaseKeys.length; i++) {
      final sweep = math.pi * (minutes[phaseKeys[i]] ?? 0) / total;
      if (sweep <= 0) continue;
      final color = _phaseColors[i];
      canvas.drawArc(bounds, angle, sweep, false, Paint()
        ..style = PaintingStyle.stroke..strokeWidth = 6
        ..color = color.withValues(alpha: .38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      canvas.drawArc(bounds, angle, sweep, false, Paint()
        ..style = PaintingStyle.stroke..strokeWidth = 3..color = color);
      angle += sweep;
    }
  }
  @override
  bool shouldRepaint(covariant _NightArcPainter oldDelegate) => oldDelegate.minutes != minutes;
}
