import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'dart:async';
import '../../data/notification_service.dart';
import '../../data/audio_observation_service.dart';
import '../../data/sleep_database.dart';
import '../../data/comparison_suggestion_store.dart';
import '../../models/sleep_tag.dart';
import '../analysis/tag_sleep_comparison.dart';
import '../analysis/periodic_report_service.dart';
import '../diary/sleep_session_metrics.dart';
import 'comparison_suggestion_analyzer.dart';
import 'comparison_suggestion_card.dart';
import '../../models/sleep_session.dart';
import '../diary/sleep_session_detail_screen.dart';
import '../../theme/app_theme.dart';
import '../../widgets/section_card.dart';
import '../../widgets/storage_warning_banner.dart';
import 'home_environment_card.dart';
import 'moonrise_backdrop.dart';

class NightSessionScreen extends StatefulWidget {
  const NightSessionScreen({super.key, required this.database, required this.session, this.animateEntrance = true});
  final bool animateEntrance;
  final SleepDatabase database;
  final SleepSession session;
  @override
  State<NightSessionScreen> createState() => _NightSessionScreenState();
}

class _NightSessionScreenState extends State<NightSessionScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();
  int _eventCount = 0;
  int _audioSeconds = 0;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _loadStats();
  }

  Future<void> _loadStats() async {
    final rows = await widget.database.getAudioEvents(sessionId: widget.session.id);
    if (!mounted) return;
    setState(() {
      _eventCount = rows.length;
      _audioSeconds = rows.fold<int>(0, (sum, row) => sum + (((row['duration_ms'] as int?) ?? 0) ~/ 1000));
    });
  }

  String _elapsed(Duration d) =>
      '${d.inHours.toString().padLeft(2, '0')}:${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  String _audioDuration() {
    final m = _audioSeconds ~/ 60;
    final s = _audioSeconds % 60;
    return m == 0 ? '$s с' : '$m мин ${s.toString().padLeft(2, '0')} с';
  }

  Future<void> _pause(bool paused) async {
    try {
      if (paused) {
        await AudioObservationService.instance.resumeObservation();
      } else {
        await AudioObservationService.instance.pauseObservation();
      }
      await _loadStats();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось изменить аудио: $e')));
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Завершить эту ночь?'),
      content: const Text('Аудионаблюдение остановится, а сессия сохранится в дневнике.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Продолжить ночь')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Завершить')),
      ],
    ));
    if (yes != true || !mounted) return;
    setState(() => _finishing = true);
    try {
      await AudioObservationService.instance.stopObservation();
      await widget.database.finishSession(widget.session.id);
      await NotificationService.instance.reportReady();
      await NotificationService.instance.scheduleNightReminders();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _finishing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось завершить сессию: $e')));
      }
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _now.difference(widget.session.startedAt);
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        MoonriseBackdrop(night: true, animateEntrance: widget.animateEntrance),
        SafeArea(child: MoonriseControls(animateEntrance: widget.animateEntrance, child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
          children: [
            Align(alignment: Alignment.centerLeft, child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
              tooltip: 'Свернуть ночной экран',
            )),
            const SizedBox(height: 10),
            const Center(child: Text('Ночное наблюдение', style: TextStyle(
              letterSpacing: -.4, fontSize: 29, color: Color(0xFFFAF8FF), fontWeight: FontWeight.w700))),
            const SizedBox(height: 8),
            const Center(child: Text('Пусть эта ночь будет\nспокойной', textAlign: TextAlign.center,
              style: TextStyle(fontSize: 25, height: 1.25, fontWeight: FontWeight.w600))),
            SizedBox(height: (MediaQuery.sizeOf(context).height * .17).clamp(100.0, 150.0).toDouble()),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0x5E2A3655), Color(0x6B0E1833)]),
                border: Border.all(color: const Color(0xFF9B8DE0).withValues(alpha: .45)),
                boxShadow: [BoxShadow(color: const Color(0xFF8D83D5).withValues(alpha: .16), blurRadius: 38, spreadRadius: 2)],
              ),
              child: Column(children: [
                const Text('ВРЕМЯ НАБЛЮДЕНИЯ', style: TextStyle(letterSpacing: 2, fontSize: 11, color: Color(0xFFAABBD5))),
                const SizedBox(height: 10),
                Text(_elapsed(elapsed), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w300, letterSpacing: 2)),
                const SizedBox(height: 8),
                const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.circle, color: AppTheme.teal, size: 8),
                  SizedBox(width: 8),
                  Text('Ночная сессия продолжается', style: TextStyle(color: AppTheme.teal, fontSize: 12)),
                ]),
                const SizedBox(height: 12),
                Divider(color: Colors.white.withValues(alpha: .12)),
                Row(children: [
                  Expanded(child: _NightMetric(label: 'Начало', value: DateFormat('HH:mm').format(widget.session.startedAt))),
                  Expanded(child: _NightMetric(label: 'События', value: '$_eventCount')),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: _NightMetric(label: 'Длительность фрагментов', value: _audioDuration())),
                  Expanded(child: _NightMetric(label: 'Дата', value: DateFormat('d MMM', 'ru').format(widget.session.startedAt))),
                ]),
              ]),
            ),
            const SizedBox(height: 20),
            ValueListenableBuilder<bool>(
              valueListenable: AudioObservationService.instance.observing,
              builder: (context, observing, _) => ValueListenableBuilder<bool>(
                valueListenable: AudioObservationService.instance.paused,
                builder: (context, paused, _) => Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .045),
                    borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .09))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(observing && !paused ? Icons.graphic_eq_rounded : Icons.mic_off_rounded, color: AppTheme.teal),
                      const SizedBox(width: 10),
                      Expanded(child: Text(!observing ? 'Аудио не активно' : paused ? 'Аудио на паузе' : 'Аудионаблюдение активно',
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                    ]),
                    const SizedBox(height: 8),
                    const Text('Сохраняются отдельные звуковые события. Тихие промежутки не записываются.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.4)),
                    if (observing) ...[
                      const SizedBox(height: 14),
                      SizedBox(width: double.infinity, child: OutlinedButton.icon(
                        onPressed: () => _pause(paused),
                        icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                        label: Text(paused ? 'Возобновить аудио' : 'Пауза аудио'),
                      )),
                    ],
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _finishing ? null : _finish,
              icon: const Icon(Icons.wb_sunny_outlined),
              label: Text(_finishing ? 'Сохраняем ночь…' : 'Я проснулась'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFBAA8FA), foregroundColor: const Color(0xFF201A3D),
                padding: const EdgeInsets.symmetric(vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
            )),
            const SizedBox(height: 12),
            const Text('Фазы сна и физиологические показатели появятся при наличии данных Apple Health.',
              textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted, fontSize: 11, height: 1.4)),
          ],
        ))),
      ]),
    );
  }
}

class _NightMetric extends StatelessWidget {
  const _NightMetric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
    const SizedBox(height: 5),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
  ]);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.database});
  final SleepDatabase database;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  SleepSession? _open;
  SleepSession? _latest;
  SleepSessionMetrics? _latestMetrics;
  int _latestAudioEventCount = 0;
  bool _loading = true;
  bool _refreshing = false;
  bool _refreshRequested = false;
  ComparisonSuggestionRecord? _comparisonSuggestion;
  Map<String, String> _suggestionTagLabels = const {};
  Timer? _suggestionExpiryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationService.instance.sleepStartRequested.addListener(_onSleepStartRequested);
    _refresh();
    if (NotificationService.instance.sleepStartRequested.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showSleepStartPrompt());
    }
  }

  void _onSleepStartRequested() {
    if (!mounted || !NotificationService.instance.sleepStartRequested.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSleepStartPrompt());
  }

  Future<void> _showSleepStartPrompt() async {
    if (!mounted || !NotificationService.instance.sleepStartRequested.value) return;
    NotificationService.instance.sleepStartRequested.value = false;
    if (_open != null) return;

    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Начинаем ночное наблюдение?'),
        content: const Text(
          'Пора подготовиться ко сну. Включить наблюдение сейчас или отложить напоминание?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'later'),
            child: const Text('Отложить'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'start'),
            child: const Text('Включаем'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (choice == 'start') {
      await _toggleSession();
    } else if (choice == 'later') {
      await NotificationService.instance.deferSleepStart();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Напомним ещё раз через 30 минут.')),
        );
      }
    }
  }

  Future<void> _refresh() async {
    if (_refreshing) {
      _refreshRequested = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshRequested = false;
        await _refreshInternal();
      } while (_refreshRequested && mounted);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _refreshInternal() async {
    final open = await widget.database.getOpenSession();
    final sessions = await widget.database.getSessions(limit: null);
    SleepSessionMetrics? latestMetrics;
    var latestAudioEventCount = 0;
    if (sessions.isNotEmpty) {
      final latest = sessions.first;
      final latestEvents = await widget.database.getAudioEvents(sessionId: latest.id);
      latestAudioEventCount = latestEvents.length;
      if (!latest.isOpen) {
        final latestStages = await widget.database.getStages(latest.id);
        latestMetrics = SleepSessionMetrics.calculate(
          session: latest,
          stages: latestStages,
        );
      }
    }
    ComparisonSuggestionRecord? suggestion;
    Map<String, String> labels = const {};
    try {
      final now = DateTime.now();
      final dayStart = DateTime(now.year, now.month, now.day);
      final start = DateTime(now.year, now.month, now.day - 89);
      final end = dayStart.add(const Duration(days: 1));
      final relevant = sessions.where((session) =>
        !session.startedAt.isBefore(start) && session.startedAt.isBefore(end) &&
        session.endedAt != null && session.endedAt!.isAfter(session.startedAt)).toList();
      final ids = relevant.map((session) => session.id).toList();
      final tags = await widget.database.getTagsForSessions(ids);
      final stages = await widget.database.getStagesForSessions(ids);
      final awakenings = <String, int>{};
      for (final session in relevant) {
        final rows = stages[session.id] ?? const <Map<String, Object?>>[];
        final metrics = SleepSessionMetrics.calculate(
          session: session,
          stages: rows,
        );
        // A zero awakening count is meaningful only with confirmed awake
        // samples and sufficient stage coverage.
        if (metrics.hasAwakeSamples &&
            metrics.stageCoveragePercent != null &&
            metrics.stageCoveragePercent! >= 80) {
          awakenings[session.id] = metrics.awakeningCount;
        }
      }
      final customTags = await CustomSleepTagStore(
        widget.database.getAppMetadata,
        widget.database.setAppMetadata,
      ).load();
      labels = {
        for (final tag in [...SleepTag.catalog, ...customTags]) tag.key: tag.label,
      };
      final templates = await TagComparisonTemplateStore(
        widget.database.getAppMetadata,
        widget.database.setAppMetadata,
      ).load();
      final candidates = ComparisonSuggestionAnalyzer.analyze(
        sessions: relevant,
        tagsBySession: tags,
        awakeningCountsBySession: awakenings,
        now: now,
        existingCombinations: templates.map((item) => item.tagKeys),
      );
      suggestion = await ComparisonSuggestionStore(
        widget.database.getAppMetadata,
        widget.database.setAppMetadata,
      ).currentOrCreate(candidates: candidates, now: now);
    } catch (_) {
      // Suggestion generation is optional; failures never block the sleep tracker home.
      suggestion = null;
    }
    if (!mounted) return;
    setState(() {
      _open = open;
      _latest = sessions.isEmpty ? null : sessions.first;
      _latestMetrics = latestMetrics;
      _latestAudioEventCount = latestAudioEventCount;
      _comparisonSuggestion = suggestion;
      _suggestionTagLabels = labels;
      _loading = false;
    });
    _scheduleSuggestionExpiryRefresh();
  }

  void _scheduleSuggestionExpiryRefresh() {
    _suggestionExpiryTimer?.cancel();
    final now = DateTime.now();
    DateTime due;
    if (_comparisonSuggestion != null) {
      due = _comparisonSuggestion!.expiresAt;
    } else {
      due = DateTime(now.year, now.month, now.day, 8);
      if (!due.isAfter(now)) due = due.add(const Duration(days: 1));
    }
    final delay = due.difference(now);
    _suggestionExpiryTimer = Timer(
      delay.isNegative ? Duration.zero : delay,
      () async {
        if (!mounted) return;
        await _refresh();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _toggleSession() async {
    try {
      if (_open == null) {
        await NotificationService.instance.cancelNightReminders();
        final session = await widget.database.startSession();
        try {
          // Audio must be active for a manual night session. If iOS denies
          // microphone access or stream startup fails, do not leave a false
          // "recording" session in the diary.
          await AudioObservationService.instance.startObservation();
        } catch (audioError) {
          await widget.database.discardUnstartedSession(session.id);
          // Starting the night cancels queued reminders. If microphone
          // permission or recorder startup fails, restore the reminder queue.
          await NotificationService.instance.scheduleNightReminders();
          await _refresh();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Не удалось включить аудионаблюдение. Ночная запись не начата. Проверь разрешение на микрофон. $audioError'),
              duration: const Duration(seconds: 6),
            ));
          }
          return;
        }
        await _refresh();
        if (!mounted) return;
        final completed = await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) => NightSessionScreen(database: widget.database, session: session),
          fullscreenDialog: true,
        ));
        await _refresh();
        if (completed == true) {
          await _offerMorningReport(session.id);
        }
        return;
      } else {
        final completedSessionId = _open!.id;
        await AudioObservationService.instance.stopObservation();
        await widget.database.finishSession(completedSessionId);
        await NotificationService.instance.reportReady();
        await NotificationService.instance.scheduleNightReminders();
        await _refresh();
        await _offerMorningReport(completedSessionId);
        return;
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось изменить ночную сессию: $error')),
      );
    }
  }

  Future<void> _returnToNight() async {
    final session = _open;
    if (session == null || !mounted) return;
    final completed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => NightSessionScreen(database: widget.database, session: session, animateEntrance: false),
      fullscreenDialog: true,
    ));
    await _refresh();
    if (completed == true) await _offerMorningReport(session.id);
  }

  Future<void> _toggleAudioPause(bool isPaused) async {
    try {
      if (isPaused) {
        await AudioObservationService.instance.resumeObservation();
      } else {
        await AudioObservationService.instance.pauseObservation();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось изменить состояние аудио: $error')),
        );
      }
    }
  }


  Future<void> _offerMorningReport(String sessionId) async {
    if (!mounted) return;
    final existing = await widget.database.getMorningReport(sessionId);
    if (existing != null || !mounted) return;

    final choice = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ночь завершена'),
        content: const Text(
          'Ночная запись сохранена. Можно сразу открыть подробный отчёт по этой ночи и заполнить утреннюю оценку самочувствия.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Позже'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.summarize_outlined),
            label: const Text('Сформировать утренний отчёт'),
          ),
        ],
      ),
    );

    if (choice != true || !mounted) return;
    final session = await widget.database.getSessionById(sessionId);
    if (session == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SleepSessionDetailScreen(
        database: widget.database,
        session: session,
      ),
    ));
    await _refresh();
  }

  Future<void> _createMorningReport() async {
    final session = _latest;
    if (session == null || session.isOpen) return;
    var wellbeing = 3;
    var quality = 3;
    var sleepiness = 3;
    final comment = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Утренний отчёт'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Насколько хорошо вы спали?'),
              Text('$quality из 5', style: const TextStyle(color: AppTheme.teal, fontWeight: FontWeight.w700)),
              Slider(min: 1, max: 5, divisions: 4, value: quality.toDouble(), onChanged: (v) => setDialogState(() => quality = v.round())),
              const Text('1 — очень плохо · 5 — отлично', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
              const SizedBox(height: 14),
              const Text('Насколько вы чувствуете себя отдохнувшей?'),
              Text('$wellbeing из 5', style: const TextStyle(color: AppTheme.teal, fontWeight: FontWeight.w700)),
              Slider(min: 1, max: 5, divisions: 4, value: wellbeing.toDouble(), onChanged: (v) => setDialogState(() => wellbeing = v.round())),
              const Text('1 — совсем не отдохнула · 5 — полностью отдохнула', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
              const SizedBox(height: 14),
              const Text('Насколько сильно хочется спать сейчас?'),
              Text('$sleepiness из 5', style: const TextStyle(color: AppTheme.teal, fontWeight: FontWeight.w700)),
              Slider(min: 1, max: 5, divisions: 4, value: sleepiness.toDouble(), onChanged: (v) => setDialogState(() => sleepiness = v.round())),
              const Text('1 — совсем не хочется · 5 — очень сильная сонливость', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
              const SizedBox(height: 10),
              TextField(controller: comment, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'Комментарий (необязательно)')),
              const SizedBox(height: 8),
              const Text('Оценки субъективные и сохраняются отдельно для этой ночи.', style: TextStyle(fontSize: 12, color: AppTheme.muted)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, 'cancel'), child: const Text('Отмена')),
            TextButton(onPressed: () => Navigator.pop(dialogContext, 'skip'), child: const Text('Пропустить')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, 'save'), child: const Text('Сохранить')),
          ],
        ),
      ),
    );
    if (!mounted) { comment.dispose(); return; }
    if (result == 'skip') {
      await widget.database.saveMorningReport(sessionId: session.id, wellbeing: null, quality: null, answersJson: jsonEncode({'skipped': true}));
      await _refreshTagInsightHistoryAfterMorningReport(session.id);
      comment.dispose();
      await _refresh();
      return;
    }
    if (result != 'save') { comment.dispose(); return; }
    await widget.database.saveMorningReport(
      sessionId: session.id, wellbeing: wellbeing, quality: quality,
      answersJson: jsonEncode({'wellbeing': wellbeing, 'sleepQuality': quality, 'sleepiness': sleepiness, 'comment': comment.text.trim(), 'skipped': false}),
    );
    await widget.database.updateMorningRating(session.id, wellbeing);
    await _refreshTagInsightHistoryAfterMorningReport(session.id);
    comment.dispose();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Утренний отчёт сохранён.')));
    await _refresh();
  }

  Future<void> _refreshTagInsightHistoryAfterMorningReport(String sessionId) async {
    try {
      await PeriodicReportService(
        widget.database,
      ).refreshCurrentTagInsightHistory(sessionId: sessionId);
    } catch (_) {
      // The morning report is already saved; analytics must not undo or block it.
    }
  }

  String _duration(Duration? duration) {
    if (duration == null || duration.isNegative) return '—';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return '$hours ч ${minutes.toString().padLeft(2, '0')} мин';
  }

  String _sleepMinutes(int? minutes) {
    if (minutes == null || minutes <= 0) return 'Нет достоверных данных';
    return '${minutes ~/ 60} ч ${minutes.remainder(60).toString().padLeft(2, '0')} мин';
  }

  String _sleepTime(DateTime? value) => value == null
      ? 'Нет подтверждённых данных'
      : DateFormat('HH:mm').format(value);

  @override
  void dispose() {
    _suggestionExpiryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    NotificationService.instance.sleepStartRequested.removeListener(_onSleepStartRequested);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          HomeEnvironmentCard(database: widget.database),
          const StorageWarningBanner(),
          if (_comparisonSuggestion != null) ...[
            const SizedBox(height: 12),
            ComparisonSuggestionCard(
              database: widget.database,
              record: _comparisonSuggestion!,
              tagLabels: _suggestionTagLabels,
              onProcessed: () {
                if (mounted) setState(() => _comparisonSuggestion = null);
                _refresh();
              },
            ),
          ],
          const Text('Последняя ночь', style: TextStyle(fontSize: 29, letterSpacing: -.6, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          SectionCard(
            translucent: true,
            child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _latest == null
                ? const Text('Здесь появится первая сохранённая ночь. Пока данных нет.',
                    style: TextStyle(color: AppTheme.muted))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(DateFormat('d MMMM yyyy, HH:mm').format(_latest!.startedAt),
                        style: const TextStyle(color: AppTheme.muted)),
                      const SizedBox(height: 10),
                      Text(
                        _latest!.isOpen
                            ? 'Наблюдение продолжается'
                            : _sleepMinutes(_latestMetrics?.sleepDurationMinutes),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'В постели: ${_duration(_latest!.duration)}',
                        style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 18,
                        runSpacing: 8,
                        children: [
                          _LatestSleepFact(
                            label: 'Засыпание',
                            value: _sleepTime(
                              _latestMetrics?.sleepOnsetAt ?? _latest!.actualSleepStartedAt,
                            ),
                          ),
                          _LatestSleepFact(
                            label: 'Пробуждение',
                            value: _sleepTime(
                              _latestMetrics?.sleepEndAt ?? _latest!.actualSleepEndedAt,
                            ),
                          ),
                          _LatestSleepFact(
                            label: 'Звуковые события',
                            value: _latestAudioEventCount.toString(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(_latest!.morningRating == null
                        ? 'Утренняя оценка ещё не добавлена'
                        : 'Самочувствие: ${_latest!.morningRating}/5',
                        style: const TextStyle(color: AppTheme.muted)),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SleepSessionDetailScreen(
                                database: widget.database,
                                session: _latest!,
                              ),
                            ),
                          ).then((_) => _refresh()),
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('Подробный отчёт'),
                        ),
                      ),
                    ],
                  ),
          ),
          if (_latest != null && !_latest!.isOpen) ...[
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: _createMorningReport,
              icon: const Icon(Icons.wb_sunny_outlined),
              label: const Text('Заполнить утренний отчёт'),
            )),
          ],
          const SizedBox(height: 16),
          Container(
            constraints: const BoxConstraints(minHeight: 160),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Color(0x5E2A3655), Color(0x6B0E1833)]),
              border: Border.all(color: const Color(0xFF8170B5).withValues(alpha: .28)),
              boxShadow: [BoxShadow(color: const Color(0xFF8E67C9).withValues(alpha: .13), blurRadius: 32, spreadRadius: 1)],
            ),
            child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 2),
                        Text(_open == null ? 'Готовы ко сну?' : 'Ночная запись идёт',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w700,
                            letterSpacing: .1, color: Colors.white)),
                        const SizedBox(height: 8),
                        Text(_open == null
                            ? 'Запустите наблюдение, чтобы отслеживать ваш сон'
                            : 'Начало: ${DateFormat('HH:mm').format(_open!.startedAt)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFC8BEDF), fontSize: 13, height: 1.45)),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 58,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(30),
                              gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight,
                                colors: [Color(0xFFEEE1FF), Color(0xFFBAA8FA), Color(0xFFA29CE9)]),
                              boxShadow: [BoxShadow(color: const Color(0xFFC18CF3).withValues(alpha: .32),
                                blurRadius: 24, offset: const Offset(0, 7))],
                            ),
                            child: FilledButton.icon(
                              onPressed: _loading ? null : _toggleSession,
                              icon: Icon(_open == null ? Icons.bed_outlined : Icons.stop_rounded, size: 24),
                              label: Text(_open == null ? 'Ложусь спать' : 'Завершить запись'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                disabledBackgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: const Color(0xFF211638),
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: .2),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ),
          ),
          if (_open == null && (now.hour == 23 && now.minute >= 55 || now.hour >= 0 && now.hour < 6)) ...[
            const SizedBox(height: 10),
            Center(child: TextButton(
              onPressed: () async { await NotificationService.instance.cancelNextMidnightAttempt(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ближайшая проверка отменена. Последующие проверки останутся активными.'))); },
              child: const Text('Я ещё не сплю — пропустить ближайший запуск'),
            )),
          ],
          const SizedBox(height: 16),
          Center(
            child: Text(
              _open == null ? 'Ночная сессия не начата' :
                'Начало: ${DateFormat('HH:mm').format(_open!.startedAt)}',
              style: const TextStyle(color: AppTheme.muted),
            ),
          ),
          if (_open != null) ...[
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: _loading ? null : _returnToNight,
              icon: const Icon(Icons.open_in_full_rounded),
              label: const Text('Вернуться к наблюдению'),
            )),
            const SizedBox(height: 18),
            ValueListenableBuilder<bool>(
              valueListenable: AudioObservationService.instance.observing,
              builder: (context, observing, _) => ValueListenableBuilder<bool>(
                valueListenable: AudioObservationService.instance.paused,
                builder: (context, paused, _) => Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xA0163B52), Color(0xA00D2036)],
                    ),
                    border: Border.all(color: AppTheme.teal.withValues(alpha: .35)),
                    boxShadow: [BoxShadow(
                      color: AppTheme.teal.withValues(alpha: .08),
                      blurRadius: 24,
                      spreadRadius: 1,
                    )],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          width: 42, height: 42,
                          decoration: BoxDecoration(
                            color: AppTheme.teal.withValues(alpha: .12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            observing && !paused ? Icons.graphic_eq_rounded : Icons.mic_off_outlined,
                            color: AppTheme.teal,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('НОЧНОЕ НАБЛЮДЕНИЕ',
                              style: TextStyle(fontSize: 11, letterSpacing: 1.5,
                                color: AppTheme.muted, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 3),
                            Text(
                              !observing ? 'Аудио не активно' : paused ? 'Аудио на паузе' : 'Аудионаблюдение активно',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                          ],
                        )),
                        if (observing && !paused)
                          const Icon(Icons.circle, size: 10, color: AppTheme.teal),
                      ]),
                      const SizedBox(height: 14),
                      Text(
                        observing
                          ? (paused ? 'Микрофон временно приостановлен.' : 'Сохраняются отдельные звуковые события. Тихие промежутки не записываются.')
                          : 'Проверь разрешение на микрофон. Ночная сессия остаётся активной.',
                        style: const TextStyle(color: AppTheme.muted, height: 1.4, fontSize: 12),
                      ),
                      if (observing || paused) ...[
                        const SizedBox(height: 14),
                        SizedBox(width: double.infinity, child: OutlinedButton.icon(
                          onPressed: () => _toggleAudioPause(paused),
                          icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                          label: Text(paused ? 'Возобновить аудио' : 'Приостановить аудио'),
                        )),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          const SectionCard(
            translucent: true,
            child: Row(children: [
              Icon(Icons.info_outline, color: AppTheme.teal),
              SizedBox(width: 12),
              Expanded(child: Text(
                'Сон и доступные фазы импортируются из Apple Health. При начале ночной сессии запускается событийное аудионаблюдение: сохраняются только отдельные звуковые фрагменты. Фоновую работу микрофона нужно проверить на iPhone; запуск из полностью закрытого приложения не гарантируется.',
                style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.45),
              )),
            ]),
          ),
        ],
      ),
    );
  }
}

class _LatestSleepFact extends StatelessWidget {
  const _LatestSleepFact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      const SizedBox(height: 3),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
    ],
  );
}
