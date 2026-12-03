import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/audio_observation_service.dart';
import '../../data/audio_file_path.dart';
import '../../data/notification_service.dart';
import '../../data/sleep_database.dart';
import '../../data/sound_classification_service.dart';
import '../../theme/weather_glass_palette.dart';
import '../../widgets/section_card.dart';

const _categories = <String, (String, IconData)>{
  'snore': ('Храп', Icons.nights_stay_outlined),
  'speech': ('Разговор', Icons.chat_bubble_outline),
  'cough': ('Кашель', Icons.graphic_eq),
  'laugh': ('Смех', Icons.sentiment_satisfied_alt_outlined),
  'noise': ('Посторонний шум', Icons.waves),
  'groan': ('Стон', Icons.air),
  'sobbing': ('Всхлипывания', Icons.water_drop_outlined),
  'unknown': ('Неопределённый звук', Icons.help_outline),
};

String formatAudioDuration(Object? raw) {
  if (raw is! num || !raw.isFinite || raw <= 0) return '—';
  final seconds = (raw / 1000).round();
  return seconds < 60 ? '$seconds с' : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

class NightAudioScreen extends StatelessWidget {
  const NightAudioScreen({super.key, required this.database, required this.sessionId, required this.date});
  final SleepDatabase database;
  final String sessionId;
  final DateTime date;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Звуки ночи')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      Text(DateFormat('d MMMM, yyyy', 'ru').format(date.toLocal()), style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      SleepNightAudioCard(database: database, sessionId: sessionId),
    ])),
  );
}

/// One shared presentation/interaction for the night report and the existing
/// global settings archive. A session ID never mixes other nights' events.
class SleepNightAudioCard extends StatefulWidget {
  const SleepNightAudioCard({super.key, required this.database, this.sessionId, this.title = 'Звуки этой ночи'});
  final SleepDatabase database;
  final String? sessionId;
  final String title;
  @override
  State<SleepNightAudioCard> createState() => _SleepNightAudioCardState();
}

class _SleepNightAudioCardState extends State<SleepNightAudioCard> with WidgetsBindingObserver {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<void>? _complete;
  late Future<List<Map<String, Object?>>> _events;
  final Set<String> _attempted = {};
  String? _current;
  bool _paused = false, _busy = false, _visible = true, _classifying = false;
  int _playGeneration = 0;
  bool get _recording => AudioObservationService.instance.observing.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AudioObservationService.instance.observing.addListener(_observationChanged);
    _complete = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() { _current = null; _paused = false; });
    });
    _events = _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.of(context);
    if (_visible && !visible) unawaited(_stop());
    if (!_visible && visible) _events = _load();
    _visible = visible;
  }

  @override
  void didUpdateWidget(covariant SleepNightAudioCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.database != widget.database || oldWidget.sessionId != widget.sessionId) {
      _attempted.clear();
      unawaited(_stop());
      _events = _load();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_stop());
  }
  void _observationChanged() {
    if (_recording) unawaited(_stop());
    if (mounted) setState(() {});
  }

  Future<List<Map<String, Object?>>> _load({bool retry = true}) async {
    final rows = await widget.database.getAudioEvents(sessionId: widget.sessionId);
    if (retry && mounted && _visible && !_recording) unawaited(_retryUnknown(rows));
    return rows;
  }

  Future<void> _retryUnknown(List<Map<String, Object?>> rows) async {
    if (_classifying || !Platform.isIOS) return;
    _classifying = true;
    if (mounted) setState(() {});
    var changed = false;
    try {
      // Limit automatic old-file reanalysis per visit, keep manual labels.
      for (final row in rows.where((r) => r['category'] == 'unknown' && r['user_corrected'] != 1 && r['file_path'] is String && !_attempted.contains(r['id'])).take(20)) {
        if (!mounted || !_visible || _recording) break;
        final id = row['id'] as String;
        _attempted.add(id);
        final expiry = DateTime.tryParse(row['expires_at'] as String? ?? '');
        if (expiry == null || !expiry.isAfter(DateTime.now())) continue;
        final path = await resolveAudioEventPath(row['file_path'] as String?);
        if (path == null) continue;
        if (path != row['file_path']) await widget.database.updateAudioFilePath(id, path);
        final result = await SoundClassificationService.instance.classifyFile(path);
        if (result.available) {
          await widget.database.updateAudioClassification(id, result.category, result.confidence);
          changed = true;
        }
      }
    } catch (e) {
      debugPrint('Audio reclassification failed: ${e.runtimeType}');
    } finally {
      _classifying = false;
      if (mounted) setState(() { if (changed) _events = _load(retry: false); });
    }
  }

  Future<void> _stop() async {
    _playGeneration++;
    try { await _player.stop(); } catch (_) {}
    if (mounted) setState(() { _current = null; _paused = false; });
  }

  void _message(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _play(Map<String, Object?> event) async {
    if (_busy || !_visible) return;
    if (_recording) { _message('Завершите аудионаблюдение перед прослушиванием.'); return; }
    final id = event['id'] as String;
    final expiry = DateTime.tryParse(event['expires_at'] as String? ?? '');
    if (expiry == null || !expiry.isAfter(DateTime.now())) { _message('Срок хранения аудиофайла истёк (7 дней).'); return; }
    final generation = ++_playGeneration;
    setState(() => _busy = true);
    try {
      if (_current == id) {
        if (_paused) { await _player.resume(); if (mounted) setState(() => _paused = false); }
        else { await _player.pause(); if (mounted) setState(() => _paused = true); }
        return;
      }
      final path = await resolveAudioEventPath(event['file_path'] as String?);
      if (path == null) { _message('Аудиофайл не найден. История события сохранена.'); return; }
      if (path != event['file_path']) await widget.database.updateAudioFilePath(id, path);
      if (!mounted || !_visible || _recording || generation != _playGeneration) return;
      await _player.stop();
      if (Platform.isIOS) {
        await _player.setAudioContext(AudioContext(iOS: AudioContextIOS(category: AVAudioSessionCategory.playback)));
      }
      if (!mounted || !_visible || _recording || generation != _playGeneration) return;
      await _player.setVolume(1);
      await _player.play(DeviceFileSource(path));
      if (!mounted || !_visible || _recording || generation != _playGeneration) { await _player.stop(); return; }
      setState(() { _current = id; _paused = false; });
    } catch (_) {
      await _stop();
      _message('Не удалось воспроизвести файл. Проверьте громкость и повторите.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(Map<String, Object?> event, String value) async {
    final id = event['id'] as String;
    try {
      if (value == 'delete') {
        final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
          title: const Text('Удалить звуковое событие?'),
          content: const Text('Будут удалены запись и событие из истории.'),
          actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Удалить'))],
        ));
        if (confirmed != true) return;
        if (_current == id) await _stop();
        final path = await resolveAudioEventPath(event['file_path'] as String?);
        if (path != null && path != event['file_path']) await widget.database.updateAudioFilePath(id, path);
        await widget.database.deleteAudioEvent(id);
        final remaining = await widget.database.getAudioEvents();
        await NotificationService.instance.scheduleAudioExpiry(remaining.map((r) => DateTime.parse(r['expires_at'] as String)));
      } else {
        await widget.database.updateAudioCategory(id, value);
      }
      if (mounted) setState(() => _events = _load(retry: false));
    } catch (_) { _message('Не удалось изменить звуковое событие.'); }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AudioObservationService.instance.observing.removeListener(_observationChanged);
    _playGeneration++;
    _visible = false;
    _complete?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, Object?>>>(
    future: _events,
    builder: (context, snapshot) {
      if (snapshot.hasError) return SectionCard(child: Column(children: [
        const Text('Не удалось загрузить звуковые события.'),
        TextButton(onPressed: () => setState(() => _events = _load()), child: const Text('Повторить')),
      ]));
      if (!snapshot.hasData) return const SectionCard(child: LinearProgressIndicator());
      final palette = WeatherGlassPalette.of(context);
      final events = snapshot.data!;
      final totalMs = events.fold<int>(0, (sum, e) => sum + ((e['duration_ms'] as num?)?.toInt() ?? 0));
      final snores = events.where((e) => e['category'] == 'snore').length;
      return SectionCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Row(children: [
          _stat('${events.length}', 'Событий'),
          _stat('$snores', 'Храп'),
          _stat(totalMs == 0 ? '—' : formatAudioDuration(totalMs), 'Записи'),
        ]),
        if (_classifying) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator()),
        if (_recording) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('Прослушивание доступно после завершения аудионаблюдения.', style: TextStyle(color: palette.muted, fontSize: 12))),
        const SizedBox(height: 8),
        if (events.isEmpty) Text('Сохранённых звуковых событий нет.', style: TextStyle(color: palette.muted))
        else for (final event in events) ...[
          Divider(color: palette.border.withValues(alpha: .22)),
          _eventRow(event),
        ],
        if (_current != null) TextButton.icon(onPressed: _busy ? null : _stop, icon: const Icon(Icons.stop_circle_outlined), label: const Text('Остановить запись')),
        if (events.any((e) => e['category'] == 'unknown' && e['file_path'] is String && e['user_corrected'] != 1))
          TextButton(onPressed: _classifying || _recording ? null : () {
            _attempted.clear();
            unawaited(_retryUnknown(events));
          }, child: const Text('Повторить распознавание')),
        Text('Аудиофайлы хранятся 7 дней. История событий сохраняется.', style: TextStyle(color: palette.muted, fontSize: 11)),
      ]));
    },
  );

  Widget _stat(String value, String label) => Expanded(child: Column(children: [
    Text(value, style: Theme.of(context).textTheme.titleLarge),
    Text(label, style: TextStyle(color: WeatherGlassPalette.of(context).muted, fontSize: 11)),
  ]));

  Widget _eventRow(Map<String, Object?> event) {
    final palette = WeatherGlassPalette.of(context);
    final category = _categories[event['category']] ?? _categories['unknown']!;
    final captured = DateTime.tryParse(event['captured_at'] as String? ?? '')?.toLocal();
    final expiry = DateTime.tryParse(event['expires_at'] as String? ?? '');
    final expired = expiry == null || !expiry.isAfter(DateTime.now());
    final available = !expired && (event['file_path'] as String?)?.isNotEmpty == true;
    final id = event['id'] as String;
    final playing = _current == id && !_paused;
    final duration = formatAudioDuration(event['duration_ms']);
    final state = expired ? 'Срок хранения истёк' : !available ? 'Файл недоступен' : event['user_corrected'] == 1
      ? 'Исправлено вручную' : event['confidence'] is num
      ? (event['category'] == 'unknown'
        ? ((event['confidence'] as num) == 0 ? 'Нет подходящей категории' : 'Недостаточная уверенность: ${((event['confidence'] as num) * 100).round()}%')
        : 'Уверенность ${((event['confidence'] as num) * 100).round()}%')
      : 'Нет результата анализа';
    return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      SizedBox(width: 43, child: Text(captured == null ? '—' : DateFormat('HH:mm').format(captured), style: const TextStyle(fontSize: 12))),
      Icon(category.$2, color: palette.accent, size: 23),
      const SizedBox(width: 7),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(category.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        Text('${widget.sessionId == null && captured != null ? '${DateFormat('dd.MM').format(captured)} · ' : ''}$duration · $state', style: TextStyle(color: palette.muted, fontSize: 11)),
      ])),
      IconButton(tooltip: !available ? 'Аудиофайл недоступен' : playing ? 'Пауза' : 'Воспроизвести',
        onPressed: !available || _recording || _busy ? null : () => _play(event),
        color: palette.accent, disabledColor: palette.muted.withValues(alpha: .42),
        icon: Icon(playing ? Icons.pause_circle_outline : Icons.play_circle_outline, size: 30)),
      PopupMenuButton<String>(color: palette.solid, iconColor: palette.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: palette.border)),
        tooltip: 'Изменить категорию или удалить', onSelected: (value) => _edit(event, value),
        itemBuilder: (_) => [
          for (final entry in _categories.entries) PopupMenuItem(value: entry.key, child: Text(entry.value.$1)),
          const PopupMenuDivider(),
          const PopupMenuItem(value: 'delete', child: Text('Удалить событие')),
        ]),
    ]));
  }
}
