import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:ui' show FontFeature;
import 'dart:math' as math;
import '../../data/notification_service.dart';
import '../../data/night_start_service.dart';
import '../../data/audio_observation_service.dart';
import '../../data/night_live_activity_service.dart';
import '../../data/sleep_database.dart';
import '../../data/comparison_suggestion_store.dart';
import '../../models/sleep_tag.dart';
import '../analysis/tag_sleep_comparison.dart';
import '../analysis/periodic_report_service.dart';
import '../diary/sleep_session_metrics.dart';
import '../diary/morning_report_editor.dart';
import 'comparison_suggestion_analyzer.dart';
import 'comparison_suggestion_card.dart';
import '../../models/sleep_session.dart';
import '../diary/sleep_session_detail_screen.dart';
import '../diary/sleep_night_audio_card.dart';
import '../../theme/app_theme.dart';
import '../../theme/weather_glass_palette.dart';
import '../../widgets/storage_warning_banner.dart';
import 'home_environment_card.dart';
import 'daylight_lake.dart';
import '../../widgets/sleep_glow.dart';
import 'home_night_summary.dart';
import 'bedtime_orb.dart';
import 'weather_atmosphere.dart';
import 'weather_route_backdrop.dart';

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
      if (mounted) {
        setState(() => _now = DateTime.now());
        if (_now.second % 30 == 0) unawaited(_loadStats());
      }
    });
    NightLiveActivityService.instance.completedSession.addListener(_externalCompletion);
    _loadStats();
  }

  void _externalCompletion() {
    if (!mounted || _finishing || NightLiveActivityService.instance.completedSession.value != widget.session.id) return;
    if (ModalRoute.of(context)?.isCurrent == true) {
      _finishing = true;
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _loadStats() async {
    final rows = await widget.database.getAudioEvents(sessionId: widget.session.id);
    if (!mounted) return;
    _externalCompletion();
    if (!mounted || _finishing) return;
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
    final yes = await showDialog<bool>(context: context, builder: (_) => const SleepGlowDialog(
      title: 'Завершить эту ночь?', message: 'Аудионаблюдение остановится, а сессия сохранится в дневнике.',
      icon: Icons.nights_stay_outlined, primaryLabel: 'Завершить', primaryIcon: Icons.flag_outlined,
      secondaryLabel: 'Продолжить ночь', secondaryIcon: Icons.nightlight_round,
    ));
    if (yes != true || !mounted) return;
    setState(() => _finishing = true);
    try {
      await AudioObservationService.instance.stopObservation();
      await widget.database.finishSession(widget.session.id);
      NightLiveActivityService.instance.requestSync();
      await NotificationService.instance.reportReady();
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
    NightLiveActivityService.instance.completedSession.removeListener(_externalCompletion);
    super.dispose();
  }

  Widget _reveal(Widget child,double start,double end,{bool orb=false}) =>
    NightEntrance(enabled:widget.animateEntrance,start:start,end:end,orb:orb,child:child);

  @override
  Widget build(BuildContext context) {
    final elapsed = _now.difference(widget.session.startedAt);
    final shared = HomeSkyScope.hasSharedLandscape(context);
    return Scaffold(
      backgroundColor: shared ? Colors.transparent : AppTheme.background,
      body: Stack(fit: StackFit.expand, children: [
        if (!shared) const HomeWeatherLandscape(),
        // A gradual, borderless contrast veil, not a second landscape or card.
        const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter,
            end: Alignment.bottomCenter, colors: [
              Color(0x30110C2D), Color(0x08110C2D),
              Color(0x60110C2D), Color(0x78110C2D),
            ], stops: [0, .35, .63, 1]),
        ))),
        SafeArea(child: Column(children: [
          _reveal(Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                  color: _NightLook.ink, size: 26),
                tooltip: 'Свернуть ночной экран',
              ),
              Expanded(child: Text('Ночное наблюдение',
                textAlign: TextAlign.center, style: _NightLook.text(21))),
              const SizedBox(width: 48),
            ]),
          ), .19, .55),
          Expanded(child: LayoutBuilder(builder: (context, viewport) {
            return SingleChildScrollView(
              key: const ValueKey('night-dial-scroll'),
              primary: false,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: viewport.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const _NightStarDivider(width: 124),
                    const SizedBox(height: 16),
                    _reveal(_LunarDial(elapsed: _elapsed(elapsed)), .00, .65, orb: true),
                    const SizedBox(height: 18),
                    _reveal(Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.circle, color: _NightLook.ink, size: 6),
                      const SizedBox(width: 7),
                      Flexible(child: Text('Ночная сессия продолжается',
                        textAlign: TextAlign.center,
                        style: _NightLook.text(12, muted: true))),
                    ]), .24, .72),
                    const SizedBox(height: 20),
                    _reveal(LayoutBuilder(builder: (context, metrics) {
                      final items = <Widget>[
                        _NightMetric(icon: Icons.access_time_rounded,
                          label: 'Начало',
                          value: DateFormat('HH:mm').format(widget.session.startedAt)),
                        _NightMetric(icon: Icons.graphic_eq_rounded,
                          label: 'События', value: '$_eventCount'),
                        _NightMetric(icon: Icons.hourglass_bottom_rounded,
                          label: 'Длительность фрагментов', value: _audioDuration()),
                        _NightMetric(icon: Icons.calendar_today_outlined,
                          label: 'Дата',
                          value: DateFormat('d MMM', 'ru').format(widget.session.startedAt)),
                      ];
                      Widget line(List<Widget> children) => IntrinsicHeight(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < children.length; i++) ...[
                              if (i > 0) const VerticalDivider(
                                width: 7, thickness: .6,
                                color: Color(0x40E6D1FF), indent: 18, endIndent: 12),
                              Expanded(child: children[i]),
                            ],
                          ]),
                      );
                      if (metrics.maxWidth >= 340 &&
                          MediaQuery.textScalerOf(context).scale(12) <= 14) {
                        return line(items);
                      }
                      return Column(children: [
                        line(items.sublist(0, 2)),
                        const SizedBox(height: 12),
                        line(items.sublist(2)),
                      ]);
                    }), .36, .86),
                    const SizedBox(height: 18),
                    const _NightStarDivider(width: 220),
                    const SizedBox(height: 18),
                    _reveal(ValueListenableBuilder<bool>(
                      valueListenable: AudioObservationService.instance.observing,
                      builder: (context, observing, _) =>
                        ValueListenableBuilder<bool>(
                          valueListenable: AudioObservationService.instance.paused,
                          builder: (context, paused, _) => Column(children: [
                            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                              Container(
                                width: 48, height: 48,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(colors: [
                                    Color(0x18FFD99D), Color(0x00FFD99D),
                                  ]),
                                ),
                                child: CustomPaint(painter: const _NightAudioHalo(),
                                  child: Icon(observing && !paused
                                    ? Icons.graphic_eq_rounded : Icons.mic_off_rounded,
                                    size: 27, color: _NightLook.gold)),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(!observing ? 'Аудио не активно'
                                    : paused ? 'Аудио на паузе' : 'Аудионаблюдение активно',
                                    style: _NightLook.text(15)),
                                  const SizedBox(height: 5),
                                  Text('Сохраняются отдельные звуковые события. '
                                    'Тихие промежутки не записываются.',
                                    style: _NightLook.text(12, muted: true)),
                                ],
                              )),
                            ]),
                            const SizedBox(height: 18),
                            LayoutBuilder(builder: (context, buttons) {
                              final finish = _NightAction(
                                key: const ValueKey('night-finish-button'),
                                onPressed: _finishing ? null : _finish,
                                icon: Icons.flag_outlined,
                                label: _finishing ? 'Сохраняем ночь…' : 'Завершить',
                              );
                              if (!observing) {
                                return SizedBox(width: double.infinity, child: finish);
                              }
                              final pause = _NightAction(
                                key: const ValueKey('night-pause-button'),
                                onPressed: _finishing ? null : () => _pause(paused),
                                icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                                label: paused ? 'Возобновить аудио' : 'Пауза аудио',
                              );
                              if (buttons.maxWidth < 340 ||
                                  MediaQuery.textScalerOf(context).scale(12) > 14) {
                                return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [pause, const SizedBox(height: 10), finish]);
                              }
                              return Row(crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(child: pause),
                                  const SizedBox(width: 12),
                                  Expanded(child: finish),
                                ]);
                            }),
                          ]),
                        ),
                    ), .46, 1),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            );
          })),
        ])),
      ]),
    );
  }
}

/// The approved serif treatment is local to this screen; global font
/// settings and the shared weather palette are unchanged.
class _NightLook {
  static const ink = Color(0xFFE6D1FF);
  static const mutedInk = Color(0xFFD8C3F7);
  static const gold = Color(0xFFFFD99D);
  static TextStyle text(double size, {
    bool muted = false, FontWeight weight = FontWeight.w300,
  }) => TextStyle(
    color: muted ? mutedInk : ink,
    fontFamily: 'NotoSerifUi',
    fontSize: size,
    fontWeight: weight,
    height: 1.28,
    shadows: const [Shadow(color: Color(0xB0120C30), blurRadius: 3, offset: Offset(0, 1))],
  );
}

class _NightStarDivider extends StatelessWidget {
  const _NightStarDivider({required this.width});
  final double width;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Row(children: [
      const Expanded(child: DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Color(0x00FFD99D), Color(0x9AFFD99D)]),
      ), child: SizedBox(height: .7))),
      const Padding(padding: EdgeInsets.symmetric(horizontal: 7),
        child: Icon(Icons.auto_awesome, color: _NightLook.gold, size: 12)),
      const Expanded(child: DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Color(0x9AFFD99D), Color(0x00FFD99D)]),
      ), child: SizedBox(height: .7))),
    ]),
  );
}

class _LunarDial extends StatelessWidget {
  const _LunarDial({required this.elapsed});
  final String elapsed;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final scaler = MediaQuery.textScalerOf(context);
    // Expand the dial for accessibility, but never beyond the viewport.
    final desired = box.maxWidth * .77 + (scaler.scale(12) - 12) * 5;
    final diameter = desired.clamp(236.0, 310.0).toDouble()
        .clamp(0.0, box.maxWidth).toDouble();
    return Center(child: SizedBox.square(
      key: const ValueKey('night-lunar-dial'),
      dimension: diameter,
      child: CustomPaint(
        painter: const _LunarDialPainter(),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: diameter * .15, vertical: diameter * .11),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Flexible(
              flex: 3,
              child: FittedBox(fit: BoxFit.scaleDown,
                child: SizedBox(width: 166, height: 146,
                  child: BedtimeOrb.decorative())),
            ),
            const SizedBox(height: 2),
            Text('Время наблюдения', textAlign: TextAlign.center,
              style: _NightLook.text(11, muted: true)),
            const SizedBox(height: 2),
            // The lower chord of a circle is narrower than its diameter.
            // Reserve this width even for long sessions and wide font glyphs.
            SizedBox(width: diameter * .48, child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(elapsed,
                key: const ValueKey('night-elapsed-value'),
                style: _NightLook.text(19, weight: FontWeight.w300).copyWith(
                  color: _NightLook.gold,
                  letterSpacing: 1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )))),
          ]),
        ),
      ),
    ));
  });
}

/// All markings are decorative, not a clock, moon-phase calculation or
/// measured sleep-stage progress. Static art adds no animation workload.
class _LunarDialPainter extends CustomPainter {
  const _LunarDialPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 12;
    const gold = _NightLook.gold;
    canvas.drawCircle(center, r, Paint()
      ..color = const Color(0x68FFB84F)
      ..style = PaintingStyle.stroke..strokeWidth = 5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawCircle(center, r, Paint()
      ..color = const Color(0x66FFD99D)
      ..style = PaintingStyle.stroke..strokeWidth = 2.4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    final ring = Paint()..color = const Color(0xD4FFD99D)
      ..style = PaintingStyle.stroke..strokeWidth = .95;
    canvas.drawCircle(center, r, ring);
    final ringRect = Rect.fromCircle(center: center, radius: r);
    for (final angle in [-2.7, -.95, .65]) {
      canvas.drawArc(ringRect, angle, .38, false, Paint()
        ..color = const Color(0xB0FFCA75)
        ..style = PaintingStyle.stroke..strokeWidth = 3.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      canvas.drawArc(ringRect, angle, .38, false, Paint()..color = const Color(0xFFFFE7B8)
        ..style = PaintingStyle.stroke..strokeWidth = 1.15);
    }
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi / 30 - math.pi / 2;
      if (i % 15 == 0) continue;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final outer = center + direction * (r - 5);
      final inner = center + direction * (r - (i % 5 == 0 ? 11 : 8));
      canvas.drawLine(inner, outer, Paint()
        ..color = gold.withValues(alpha: i % 5 == 0 ? .58 : .25)
        ..strokeWidth = .7);
    }
    for (var i = 0; i < 4; i++) {
      final angle = i * math.pi / 2 - math.pi / 2;
      final p = center + Offset(math.cos(angle), math.sin(angle)) * r;
      canvas.drawCircle(p, 6, Paint()..color = const Color(0xFF242044));
      final moon = Path()..addOval(Rect.fromCircle(center: p, radius: 5));
      final shift = Offset(math.cos(angle), math.sin(angle)) * 3;
      final cut = Path()..addOval(Rect.fromCircle(center: p + shift, radius: 4.7));
      canvas.drawPath(Path.combine(PathOperation.difference, moon, cut),
        Paint()..color = gold);
      canvas.drawCircle(p, 6, Paint()..color = const Color(0x90FFD99D)
        ..strokeWidth = .5..style = PaintingStyle.stroke);
    }
    final spark = center + Offset(math.cos(-.55), math.sin(-.55)) * r;
    canvas.drawCircle(spark, 10, Paint()
      ..shader = const RadialGradient(colors: [
        Color(0xB0FFD99D), Color(0x00FFD99D),
      ]).createShader(Rect.fromCircle(center: spark, radius: 10)));
    canvas.drawCircle(spark, 2.8, Paint()..color = const Color(0xFFFFE9C0));
  }

  @override
  bool shouldRepaint(covariant _LunarDialPainter oldDelegate) => false;
}

class _NightAudioHalo extends CustomPainter {
  const _NightAudioHalo();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - 3);
    final shader = const SweepGradient(startAngle: 0, endAngle: math.pi * 2,
      colors: [Color(0x00FFD99D), Color(0x00FFD99D), Color(0xE0FFD99D), Color(0x00FFD99D)],
      stops: [0, .45, .68, 1]).createShader(rect);
    canvas.drawArc(rect, math.pi, math.pi * .78, false, Paint()
      ..shader = shader..style = PaintingStyle.stroke..strokeWidth = 3
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawArc(rect, math.pi, math.pi * .78, false, Paint()
      ..shader = shader..style = PaintingStyle.stroke..strokeWidth = .8);
  }
  @override
  bool shouldRepaint(covariant _NightAudioHalo oldDelegate) => false;
}

class _NightAction extends StatelessWidget {
  const _NightAction({
    super.key, required this.onPressed, required this.icon, required this.label,
  });
  final VoidCallback? onPressed;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: onPressed == null ? null : const _NightButtonGleam(),
    child: TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: _NightLook.ink,
      disabledForegroundColor: const Color(0x70D8C3F7),
      backgroundColor: const Color(0x162E214A),
      side: const BorderSide(color: Color(0xB0FFD99D), width: .8),
      shape: const StadiumBorder(),
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      textStyle: _NightLook.text(13),
    ),
    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 17, color: onPressed == null ? const Color(0x70D8C3F7) : _NightLook.gold),
      const SizedBox(width: 6),
      Flexible(child: Text(label, textAlign: TextAlign.center,
        style: _NightLook.text(13).copyWith(color: onPressed == null
          ? const Color(0x70D8C3F7) : _NightLook.ink))),
    ]),
  ));
}

/// Static highlights at the middle of the stadium outline. No animation,
/// extra gesture area or semantic element.
class _NightButtonGleam extends CustomPainter {
  const _NightButtonGleam();
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 48 || size.height < 12) return;
    final x = size.width / 2;
    final half = math.min(20.0, size.width * .15);
    for (final y in [1.0, size.height - 1]) {
      final rect = Rect.fromLTRB(x - half, y - 2, x + half, y + 2);
      final shader = const LinearGradient(colors: [
        Color(0x00FFD99D), Color(0xFFFFEDCC), Color(0x00FFD99D),
      ]).createShader(rect);
      canvas.drawLine(Offset(x - half, y), Offset(x + half, y), Paint()
        ..shader = shader..strokeWidth = 3
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
      canvas.drawLine(Offset(x - half, y), Offset(x + half, y), Paint()
        ..shader = shader..strokeWidth = .9);
    }
  }
  @override
  bool shouldRepaint(covariant _NightButtonGleam oldDelegate) => false;
}

class _NightMetric extends StatelessWidget {
  const _NightMetric({
    required this.icon, required this.label, required this.value,
  });
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, size: 19, color: _NightLook.gold),
    const SizedBox(height: 5),
    ConstrainedBox(
      constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(11) * 2.6),
      child: Center(child: Text(label, textAlign: TextAlign.center,
        style: _NightLook.text(11, muted: true))),
    ),
    const SizedBox(height: 3),
    Text(value, textAlign: TextAlign.center, style: _NightLook.text(15)),
  ]);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.database, this.onWeatherChanged,
    this.beforeNightRoute,this.afterNightRoute});
  final SleepDatabase database;
  final ValueChanged<HomeSky>? onWeatherChanged;
  final Future<void> Function(Offset? origin)? beforeNightRoute;
  final VoidCallback? afterNightRoute;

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
  bool _sessionChanging=false;
  bool _startingNight=false;
  final _bedtimeOrbKey=GlobalKey();


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NightLiveActivityService.instance.completedSession.addListener(_onLiveActivityCompleted);
    _refresh();
  }

  void _onLiveActivityCompleted() { if (mounted) unawaited(_refresh()); }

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
    if(_sessionChanging) return;
    _sessionChanging=true;
    try {
      if (_open == null) {
        // Give immediate visual feedback while the real microphone starts.
        // Do not wait for a full diary/analytics reload before navigation.
        setState(()=>_startingNight=true);
        final reduceMotion=MediaQuery.disableAnimationsOf(context);
        final start=NightStartService.instance.startManual();
        final minimumPulse=reduceMotion?Future<void>.value():Future<void>.delayed(const Duration(milliseconds:260));
        final session=await start;
        await minimumPulse;
        if (!mounted) return;
        bool? completed;
        try {
          // The entire outgoing foreground (including navigation) must
          // finish fading before inserting the transparent night route.
          final render=_bedtimeOrbKey.currentContext?.findRenderObject();
          final viewport=MediaQuery.sizeOf(context);
          Offset? origin;
          if(render is RenderBox&&render.hasSize&&viewport.width>0&&viewport.height>0) {
            final center=render.localToGlobal(render.size.center(Offset.zero));
            origin=Offset((center.dx/viewport.width).clamp(0.0,1.0).toDouble(),
              (center.dy/viewport.height).clamp(0.0,1.0).toDouble());
          }
          await widget.beforeNightRoute?.call(origin);
          if(!mounted) return;
          completed=await Navigator.of(context).push<bool>(NightObservationRoute(
            animate:!reduceMotion,
            builder: (_) => NightSessionScreen(database: widget.database, session: session),
          ));
        } finally {
          widget.afterNightRoute?.call();
        }
        if(mounted) setState(()=>_startingNight=false);
        await _refresh();
        if (completed == true) {
          await _offerMorningReport(session.id);
        }
        return;
      } else {
        final completedSessionId = _open!.id;
        await AudioObservationService.instance.stopObservation();
        await widget.database.finishSession(completedSessionId);
        NightLiveActivityService.instance.requestSync();
        await NotificationService.instance.reportReady();
        await _refresh();
        await _offerMorningReport(completedSessionId);
        return;
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось изменить ночную сессию: $error')),
      );
    } finally {
      _sessionChanging=false;
      if(mounted&&_startingNight) setState(()=>_startingNight=false);
    }
  }

  Future<void> _returnToNight() async {
    final session = _open;
    if (session == null || !mounted) return;
    final completed = await Navigator.of(context).push<bool>(NightObservationRoute(
      animate:false,
      builder: (_) => NightSessionScreen(database: widget.database, session: session, animateEntrance: false),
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
      builder: (_) => const SleepGlowDialog(
        title:'Ночь завершена',
        message:'Ночная запись сохранена. Можно сразу открыть подробный отчёт по этой ночи и заполнить утреннюю оценку самочувствия.',
        icon:Icons.assignment_turned_in_outlined,primaryLabel:'Сформировать утренний отчёт',
        primaryIcon:Icons.summarize_outlined,secondaryLabel:'Позже',secondaryIcon:Icons.access_time,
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
    final existing = await widget.database.getMorningReport(session.id);
    final savedTags = await widget.database.getMorningTagSuggestions();
    if (!mounted) return;
    final result = await showMorningReportEditor(context, existing: existing, previousRating: session.morningRating, savedTags: savedTags);
    if (result == null || !mounted) return;
    await widget.database.saveMorningReport(sessionId: session.id, wellbeing: result.wellbeing,
      quality: result.quality, answersJson: result.json);
    await widget.database.updateMorningRating(session.id, result.wellbeing);
    await _refreshTagInsightHistoryAfterMorningReport(session.id);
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
    if (minutes == null || minutes <= 0) return '—';
    return '${minutes ~/ 60} ч ${minutes.remainder(60).toString().padLeft(2, '0')} мин';
  }

  String _sleepTime(DateTime? value) => value == null
      ? '—'
      : DateFormat('HH:mm').format(value);

  @override
  void dispose() {
    _suggestionExpiryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    NightLiveActivityService.instance.completedSession.removeListener(_onLiveActivityCompleted);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = WeatherGlassPalette.of(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          HomeEnvironmentCard(database: widget.database, onWeatherChanged: widget.onWeatherChanged),
          const StorageWarningBanner(),
          if (_open == null)
            BedtimeOrb(key:_bedtimeOrbKey,onPressed: _loading||_startingNight ? null : _toggleSession,starting:_startingNight)
          else
          Container(
            constraints: const BoxConstraints(minHeight: 130),
            decoration: palette.decoration(BorderRadius.circular(32)),
            child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 2),
                        const Text('Ночная запись идёт',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700,
                            letterSpacing: .1, color: Colors.white)),
                        const SizedBox(height: 8),
                        Text('Начало: ${DateFormat('HH:mm').format(_open!.startedAt)}',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.muted, fontSize: 13)),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 58,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(30),
                              gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight,
                                colors: [palette.muted, palette.accent, palette.secondary]),
                              boxShadow: [BoxShadow(color: palette.accent.withValues(alpha: .32),
                                blurRadius: 24, offset: const Offset(0, 7))],
                            ),
                            child: FilledButton.icon(
                              onPressed: _loading ? null : _toggleSession,
                              icon: const Icon(Icons.stop_rounded, size: 24),
                              label: const Text('Завершить запись'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                disabledBackgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: palette.solid,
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
                  decoration: palette.decoration(BorderRadius.circular(24)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          width: 42, height: 42,
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: .12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            observing && !paused ? Icons.graphic_eq_rounded : Icons.mic_off_outlined,
                            color: palette.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('НОЧНОЕ НАБЛЮДЕНИЕ',
                              style: TextStyle(fontSize: 11, letterSpacing: 1.5,
                                color: AppTheme.chromeMuted, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 3),
                            Text(
                              !observing ? 'Аудио не активно' : paused ? 'Аудио на паузе' : 'Аудионаблюдение активно',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                          ],
                        )),
                        if (observing && !paused)
                          Icon(Icons.circle, size: 10, color: palette.accent),
                      ]),
                      const SizedBox(height: 14),
                      Text(
                        observing
                          ? (paused ? 'Микрофон временно приостановлен.' : 'Сохраняются отдельные звуковые события. Тихие промежутки не записываются.')
                          : 'Проверь разрешение на микрофон. Ночная сессия остаётся активной.',
                        style: const TextStyle(color: AppTheme.chromeMuted, height: 1.4, fontSize: 12),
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
          const SizedBox(height: 20),
          LatestNightSummary(
            loading: _loading,
            date: _latest?.startedAt,
            isOpen: _latest?.isOpen ?? false,
            sleepDuration: _sleepMinutes(_latestMetrics?.sleepDurationMinutes),
            phaseMinutes: _latestMetrics?.stageBreakdownMinutes ?? const {},
            phaseCoverage: _latestMetrics?.stageCoveragePercent,
            inBed: _duration(_latest?.duration),
            onset: _sleepTime(_latestMetrics?.sleepOnsetAt ?? _latest?.actualSleepStartedAt),
            wake: _sleepTime(_latestMetrics?.sleepEndAt ?? _latest?.actualSleepEndedAt),
            events: _latest == null ? '—' : _latestAudioEventCount.toString(),
            rating: _latest?.morningRating == null ? '—' : '${_latest!.morningRating}/5',
            onMorningReport: _latest != null && !_latest!.isOpen ? _createMorningReport : null,
            onAudioEvents: _latest == null ? null : () {
              final session = _latest!;
              Navigator.of(context).push(WeatherImmediateRoute(builder: (_) => NightAudioScreen(database: widget.database, sessionId: session.id, date: session.startedAt))).then((_) => _refresh());
            },
            onDetails: _latest == null ? null : () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SleepSessionDetailScreen(
                  database: widget.database, session: _latest!,
                ),
              )).then((_) => _refresh());
            },
          ),

        ],
      ),
    );
  }
}

