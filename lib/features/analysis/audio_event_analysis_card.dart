import 'analysis_navigation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/sleep_database.dart';
import '../../models/sleep_session.dart';
import '../../theme/app_theme.dart';
import '../../theme/weather_glass_palette.dart';
import '../../widgets/section_card.dart';
import 'audio_event_analysis.dart';

class AudioEventAnalysisCard extends StatefulWidget {
  const AudioEventAnalysisCard({
    super.key,
    required this.database,
    required this.currentSessions,
    required this.previousSessions,
  });

  final SleepDatabase database;
  final List<SleepSession> currentSessions;
  final List<SleepSession> previousSessions;

  @override
  State<AudioEventAnalysisCard> createState() => _AudioEventAnalysisCardState();
}

class _AudioEventAnalysisCardState extends State<AudioEventAnalysisCard> {
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.database.getAudioEvents();
  }

  @override
  void didUpdateWidget(covariant AudioEventAnalysisCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.database != widget.database ||
        !identical(oldWidget.currentSessions, widget.currentSessions) ||
        !identical(oldWidget.previousSessions, widget.previousSessions)) {
      _future = widget.database.getAudioEvents();
    }
  }

  String _duration(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    if (minutes == 0) return '$remainder с';
    return '$minutes мин ${remainder.toString().padLeft(2, '0')} с';
  }

  String _categoryLabel(String value) => switch (value) {
    'snore' || 'snoring' => 'Храп',
    'speech' || 'talking' => 'Разговоры во сне',
    'cough' => 'Кашель',
    'laugh' || 'laughter' => 'Смех',
    'groan' || 'moan' => 'Стоны',
    'sobbing' || 'crying' => 'Всхлипывания',
    'noise' => 'Другие звуки',
    'unknown' => 'Неопределённый звук',
    _ => value,
  };

  IconData _categoryIcon(String value)=>switch(value) {
    'snore'||'snoring'=>Icons.bedtime_outlined,
    'speech'||'talking'=>Icons.chat_bubble_outline_rounded,
    'cough'=>Icons.air_rounded,
    'laugh'||'laughter'=>Icons.sentiment_satisfied_alt_rounded,
    'groan'||'moan'||'sobbing'||'crying'=>Icons.record_voice_over_outlined,
    _=>Icons.graphic_eq_rounded,
  };

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, Object?>>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const SectionCard(child: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return SectionCard(child: Text('Не удалось загрузить звуковые события: ${snapshot.error}'));
      }
      final events = snapshot.data ?? const <Map<String, Object?>>[];
      final currentIds = widget.currentSessions.map((item) => item.id).toSet();
      final previousIds = widget.previousSessions.map((item) => item.id).toSet();
      final sessionsById = {for (final session in widget.currentSessions) session.id: session};
      final current = AudioEventPeriodSummary.summarize(events: events, sessionIds: currentIds);
      final previous = AudioEventPeriodSummary.summarize(events: events, sessionIds: previousIds);
      if (current.eventCount == 0 && previous.eventCount == 0) {
        return const SectionCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Звуковые события', style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text('В выбранном и предыдущем периодах зарегистрированных событий нет. Это не означает, что наблюдение не велось.', style: TextStyle(color: AppTheme.chromeMuted, height: 1.4)),
          ],
        ));
      }
      final categories = current.categoryCounts.keys.toSet().union(previous.categoryCounts.keys.toSet()).toList()
        ..sort((a, b) {
          final byCount = (current.categoryCounts[b] ?? 0).compareTo(current.categoryCounts[a] ?? 0);
          if (byCount != 0) return byCount;
          return a.compareTo(b);
        });
      return SectionCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Звуковые события', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Зарегистрированные звуковые события по ночам выбранного периода', style: TextStyle(color: AppTheme.chromeMuted, fontSize: 12)),
          const SizedBox(height: 12),
          AnalysisDetailMetric(title:'Всего звуковых событий',value:'${current.eventCount}',
            detail:'В прошлом периоде: ${previous.eventCount}',icon:Icons.graphic_eq_rounded),
          const SizedBox(height:8),
          AnalysisDetailMetric(title:'Ночей со звуками',value:'${current.nightsWithEvents}',
            detail:'В прошлом периоде: ${previous.nightsWithEvents}',icon:Icons.nights_stay_outlined),
          const SizedBox(height:8),
          AnalysisDetailMetric(title:'Длительность фрагментов',value:_duration(current.savedDurationMs),
            detail:'В прошлом периоде: ${_duration(previous.savedDurationMs)}',icon:Icons.timer_outlined),
          const SizedBox(height:16),
          const Text('Виды звуков',style:TextStyle(fontWeight:FontWeight.w600)),
          const SizedBox(height:4),
          const Text('Нажми на категорию, чтобы увидеть отдельные события.',style:TextStyle(fontSize:12,color:AppTheme.chromeMuted)),
          for (final category in categories)
            Container(margin:const EdgeInsets.only(top:8),decoration:BoxDecoration(
              gradient:WeatherGlassPalette.of(context).insetGradient,
              borderRadius:BorderRadius.circular(16),
              border:Border.all(color:WeatherGlassPalette.of(context).border.withValues(alpha:.35))),
              child:ExpansionTile(
              key:PageStorageKey('audio-analysis-$category'),
              shape:const Border(),collapsedShape:const Border(),
              leading:Icon(_categoryIcon(category),color:WeatherGlassPalette.of(context).accent),
              tilePadding: const EdgeInsets.symmetric(horizontal:10,vertical:3),
              childrenPadding: const EdgeInsets.fromLTRB(12,0,12,8),
              title: Text(_categoryLabel(category), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Сейчас: ${current.categoryCounts[category] ?? 0} · ${_duration(current.categoryDurationMs[category] ?? 0)}\n'
                'Раньше: ${previous.categoryCounts[category] ?? 0} · ${_duration(previous.categoryDurationMs[category] ?? 0)}',
                style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11),
              ),
              children: [
                if ((current.categoryEvents[category] ?? const []).isEmpty)
                  const ListTile(
                    dense: true,
                    title: Text('В выбранном периоде событий этой категории нет.',
                      style: TextStyle(color: AppTheme.chromeMuted, fontSize: 12)),
                  )
                else
                  ...(current.categoryEvents[category] ?? const []).map((event) {
                    final captured = DateTime.tryParse(event['captured_at'] as String? ?? '');
                    final sessionId = event['session_id'] as String?;
                    final session = sessionId == null ? null : sessionsById[sessionId];
                    final rawDuration = event['duration_ms'];
                    final duration = rawDuration is int && rawDuration > 0 ? rawDuration : 0;
                    final confidence = event['confidence'];
                    final corrected = event['user_corrected'] == 1;
                    final details = <String>[
                      if (session != null) 'Ночь ${DateFormat('dd.MM.yyyy').format(session.startedAt)}',
                      _duration(duration),
                      if (confidence is num && confidence.isFinite && !corrected)
                        'уверенность ${(confidence * 100).round()}%',
                      if (corrected) 'категория исправлена вручную',
                    ];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        captured == null ? 'Время события не указано' : DateFormat('dd.MM.yyyy · HH:mm').format(captured.toLocal()),
                        style: const TextStyle(fontSize: 12),
                      ),
                      subtitle: Text(details.join(' · '),
                        style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11)),
                    );
                  }),
              ],
            )),
          const SizedBox(height: 8),
          const AnalysisInfo(title:'Как учитываются звуковые события',message:'Длительность рассчитывается по метаданным зарегистрированных коротких сегментов, а не по общему времени работы микрофона. Сами аудиофайлы хранятся 7 дней; статистика событий остаётся в истории. Категории берутся из фактических меток классификатора.'),
        ],
      ));
    },
  );
}

