import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/sleep_session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/section_card.dart';
import 'sleep_session_metrics.dart';

const _phaseNames = ['Бодрствование', 'REM', 'Базовый', 'Глубокий'];
const _phaseColors = [Color(0xFFE77D91), Color(0xFFD8A5F1), Color(0xFF91BFE9), Color(0xFF8277E0)];

/// Only actual, clipped, non-overlapping named stages. Unknown intervals are gaps.
List<({int phase, DateTime start, DateTime end})> nightPhaseSegments(
    SleepSession session, List<Map<String, Object?>> rows) {
  final intervals = <({int phase, DateTime start, DateTime end})>[];
  for (final row in rows) {
    final stage = (row['stage'] as String? ?? '').toLowerCase();
    final phase = stage.contains('awake') || stage.contains('бодр') ? 0
      : stage.contains('rem') || stage.contains('быстр') ? 1
      : stage.contains('deep') || stage.contains('глубок') ? 3
      : stage.contains('core') || stage.contains('основн') ? 2 : -1;
    final startRaw = row['started_at'], endRaw = row['ended_at'];
    if (phase < 0 || startRaw is! String || endRaw is! String) continue;
    var start = DateTime.tryParse(startRaw), end = DateTime.tryParse(endRaw);
    if (start == null || end == null) continue;
    if (start.isBefore(session.startedAt)) start = session.startedAt;
    if (session.endedAt != null && end.isAfter(session.endedAt!)) end = session.endedAt!;
    if (end.isAfter(start)) intervals.add((phase: phase, start: start, end: end));
  }
  final boundaries = intervals.expand((x) => [x.start, x.end]).toSet().toList()..sort();
  final result = <({int phase, DateTime start, DateTime end})>[];
  for (var i = 0; i + 1 < boundaries.length; i++) {
    final start = boundaries[i], end = boundaries[i+1];
    final active = intervals.where((x) => !x.start.isAfter(start) && !x.end.isBefore(end)).map((x) => x.phase).toSet();
    if (active.isEmpty) continue;
    final phase = const [0,1,3,2].firstWhere(active.contains);
    result.add((phase: phase, start: start, end: end));
  }
  return result;
}

class NightOverviewCard extends StatelessWidget {
  const NightOverviewCard({super.key, required this.session, required this.stagesFuture});
  final SleepSession session;
  final Future<List<Map<String, Object?>>> stagesFuture;
  String _duration(int? minutes) => minutes == null ? '—' : '${minutes ~/ 60} ч ${minutes % 60} мин';
  String _time(DateTime? time) => time == null ? '—' : DateFormat('HH:mm').format(time.toLocal());
  @override
  Widget build(BuildContext context) => SectionCard(child: FutureBuilder<List<Map<String, Object?>>>(
    future: stagesFuture, builder: (context, state) {
      if (state.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
      if (state.hasError) return const Text('Не удалось загрузить показатели сна.');
      final rows = state.data ?? const [];
      final m = SleepSessionMetrics.calculate(session: session, stages: rows);
      final segments = nightPhaseSegments(session, rows);
      final end = session.endedAt ?? (segments.isEmpty ? session.startedAt : segments.last.end);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Продолжительность сна', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted)),
        const SizedBox(height: 6),
        Text(_duration(m.sleepDurationMinutes), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _fact('Засыпание', _time(m.sleepOnsetAt))),
          Expanded(child: _fact('Пробуждение', _time(m.sleepEndAt))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _fact('В постели', _duration(m.timeInBedMinutes))),
          Expanded(child: _fact('Пробуждения', m.hasAwakeSamples ? '${m.awakeningCount}' : '—')),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          const Expanded(child: Text('Как прошла ночь', style: TextStyle(fontWeight: FontWeight.w600))),
          IconButton(tooltip: 'О данных фаз', icon: const Icon(Icons.info_outline, size: 19),
            onPressed: () => showDialog<void>(context: context, builder: (ctx) => AlertDialog(
              title: const Text('Фазы сна'),
              content: const Text('График показывает только предоставленные источником интервалы. Пропуски не заполняются, общие интервалы сна не выдаются за конкретную фазу.'),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть'))],
            ))),
        ]),
        if (segments.isEmpty || !end.isAfter(session.startedAt))
          const Text('Нет данных о фазах сна', style: TextStyle(color: AppTheme.muted))
        else ...[
          for (var i = 0; i < 4; i++) Row(children: [
            SizedBox(width: 82, child: Text(_phaseNames[i], style: const TextStyle(fontSize: 10, color: AppTheme.muted))),
            Expanded(child: SizedBox(height: 24, child: CustomPaint(painter: _PhaseLane(segments, i, session.startedAt, end)))),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_time(session.startedAt), style: const TextStyle(fontSize: 10)),
            Text(_time(end), style: const TextStyle(fontSize: 10)),
          ]),
        ],
      ]);
    }));
  Widget _fact(String label, String value) => Column(children: [
    Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
    Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
  ]);
}

class _PhaseLane extends CustomPainter {
  const _PhaseLane(this.segments, this.phase, this.start, this.end);
  final List<({int phase, DateTime start, DateTime end})> segments;
  final int phase;
  final DateTime start, end;
  @override
  void paint(Canvas canvas, Size size) {
    final duration = end.difference(start).inMicroseconds;
    if (duration <= 0) return;
    canvas.drawLine(Offset(0, size.height/2), Offset(size.width, size.height/2), Paint()..color = const Color(0x30D8C4FF));
    for (final segment in segments.where((s) => s.phase == phase)) {
      final left = (segment.start.difference(start).inMicroseconds / duration).clamp(0.0,1.0)*size.width;
      final right = (segment.end.difference(start).inMicroseconds / duration).clamp(0.0,1.0)*size.width;
      canvas.drawRect(Rect.fromLTRB(left, 4, right, size.height-4), Paint()..color = _phaseColors[phase]);
    }
  }
  @override
  bool shouldRepaint(covariant _PhaseLane oldDelegate) => oldDelegate.segments != segments || oldDelegate.phase != phase || oldDelegate.start != start || oldDelegate.end != end;
}
