import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/notification_service.dart';
import 'data/audio_observation_service.dart';
import 'data/night_live_activity_service.dart';
import 'data/sleep_database.dart';
import 'data/appearance_settings.dart';
import 'features/home/home_screen.dart';
import 'features/home/daylight_lake.dart';
import 'features/home/weather_atmosphere.dart';
import 'features/home/weather_route_backdrop.dart';
import 'features/diary/diary_screen.dart';
import 'features/analysis/analysis_screen.dart';
import 'features/health/health_screen.dart';
import 'features/health/health_day_tag_monthly_report.dart';
import 'features/analysis/periodic_report_service.dart';
import 'features/notes/notes_screen.dart';
import 'features/settings/settings_screen.dart';
import 'theme/app_theme.dart';
import 'theme/weather_glass_palette.dart';
import 'features/security/app_lock_gate.dart';

class SleepTrackerApp extends StatefulWidget {
  const SleepTrackerApp({super.key});

  @override
  State<SleepTrackerApp> createState() => _SleepTrackerAppState();
}

class _SleepTrackerAppState extends State<SleepTrackerApp> {
  final _weather = ValueNotifier<HomeSky>(HomeSky.fallback(DateTime.now()));
  final _routeObserver = WeatherBackdropObserver();
  final _weatherResolved = ValueNotifier<bool>(false);
  final _startupReady = ValueNotifier<bool>(false);
  final _rootBlur = ValueNotifier<bool>(false);
  Timer? _minimumSplashTimer;
  bool _minimumSplashElapsed=false;
  bool _firstLandscapeReady=false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if(!mounted) return;
      _minimumSplashTimer=Timer(const Duration(seconds:5),() {
        if(!mounted) return;
        _minimumSplashElapsed=true;
        _revealHomeIfReady();
      });
    });
  }

  void _revealHomeIfReady() {
    if(mounted&&_minimumSplashElapsed&&_firstLandscapeReady) _startupReady.value=true;
  }

  void _acceptWeather(HomeSky sky) {
    if (!mounted) return;
    _weather.value=sky;
    _weatherResolved.value=true;
  }
  void _landscapeReady(HomeSky sky) {
    if (mounted && _weatherResolved.value && sky==_weather.value) {
      _firstLandscapeReady=true;
      _revealHomeIfReady();
    }
  }

  @override
  void dispose() {
    _minimumSplashTimer?.cancel();
    _routeObserver.dispose();
    _weather.dispose();
    _weatherResolved.dispose();
    _startupReady.dispose();
    _rootBlur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // In release builds Flutter's default error widget can appear as a
    // featureless grey rectangle. Show the actual exception instead.
    ErrorWidget.builder = (details) => Material(
      color: AppTheme.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: SelectableText(
            'Не удалось отобразить этот экран.\n\n${details.exceptionAsString()}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      ),
    );

    return ListenableBuilder(listenable: AppearanceSettings.instance, builder: (context, _) => ValueListenableBuilder<HomeSky>(
      valueListenable: _weather,
      builder: (context, sky, _) => MaterialApp(
      title: 'Трекер сна',
      debugShowCheckedModeBanner: false,
      theme: weatherPageTheme(WeatherGlassPalette.forSky(sky).applyTo(AppTheme.dark)),
      navigatorObservers: [_routeObserver],
      builder: (context, navigator) => HomeSkyScope(
        weather: _weather, sharedLandscape:true,
        child: WeatherRouteBackdrop(weather: _weather, active: _routeObserver.active,
          nightActive:_routeObserver.nightActive, rootBlur:_rootBlur,
          showLandscape:_weatherResolved,onLandscapeReady:_landscapeReady,
          child: navigator ?? const SizedBox.shrink()),
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ru', 'RU'), Locale('en', 'US')],
      locale: const Locale('ru', 'RU'),
      home: AppLockGate(child: AppShell(sky: sky, onWeatherChanged: _acceptWeather,
        startupReady:_startupReady,onRootBlurChanged:(value)=>_rootBlur.value=value)),
    )));
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.onWeatherChanged, this.sky,
    this.startupReady,this.onRootBlurChanged});
  final ValueChanged<HomeSky>? onWeatherChanged;
  final HomeSky? sky;
  final ValueListenable<bool>? startupReady;
  final ValueChanged<bool>? onRootBlurChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int _index = 0;
  HomeSky _weather = HomeSky.fallback(DateTime.now());

  void _updateWeather(HomeSky value) {
    if (!mounted) return;
    if (widget.sky == null && value != _weather) setState(() => _weather = value);
    widget.onWeatherChanged?.call(value);
  }
  final _database = SleepDatabase.instance;
  final List<Widget?> _pages = List<Widget?>.filled(6, null);
  Timer? _cleanupTimer;
  late final AnimationController _homeForeground=AnimationController(vsync:this,
    duration:const Duration(milliseconds:520),value:1);
  Offset? _nightWaveOrigin;

  Future<void> _hideHomeForNight(Offset? origin) async {
    if(!mounted||widget.startupReady==null) return;
    setState(()=>_nightWaveOrigin=origin);
    if(MediaQuery.disableAnimationsOf(context)) {
      _homeForeground.value=0;
    } else {
      await _homeForeground.reverse().orCancel;
    }
  }

  void _restoreHomeAfterNight() {
    if(!mounted) return;
    setState(()=>_nightWaveOrigin=null);
    if(MediaQuery.disableAnimationsOf(context)) {
      _homeForeground.value=1;
    } else {
      _homeForeground.forward();
    }
  }

  Widget _createPage(int index) {
    switch (index) {
      case 0:
        return HomeScreen(database: _database, onWeatherChanged: _updateWeather,
          beforeNightRoute:_hideHomeForNight,afterNightRoute:_restoreHomeAfterNight);
      case 1:
        return AnalysisScreen(database: _database);
      case 2:
        return DiaryScreen(database: _database);
      case 3:
        return NotesScreen(database: _database);
      case 4:
        return HealthScreen(database: _database);
      case 5:
        return const SettingsScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cleanupTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      _cleanupAudio();
      _cleanupTrash();
      _generateClosedHealthTagReports();
      _generateClosedPeriodicReports();
    });
    _cleanupTrash();
    _recoverNightObservation();
    _generateClosedHealthTagReports();
    _generateClosedPeriodicReports();
  }

  Future<void> _recoverNightObservation() async {
    try {
      final openSession = await _database.getOpenSession();
      if (openSession != null) {
        try {
          if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
            await AudioObservationService.instance.recoverObservationIfNeeded();
          }
        } catch (error, stackTrace) {
          debugPrint('Could not recover active night audio: $error\\n$stackTrace');
        }
      }
    } catch (error, stackTrace) {
      debugPrint('Night observation recovery failed: $error\\n$stackTrace');
    }
  }

  @override
  void dispose() {
    _homeForeground.dispose();
    _cleanupTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _cleanupAudio() async {
    try {
      await _database.deleteExpiredAudioEvents(DateTime.now());
      final events = await _database.getAudioEvents();
      await NotificationService.instance.scheduleAudioExpiry(
        events.map((row) => DateTime.parse(row['expires_at']! as String)),
      );
    } catch (error, stackTrace) {
      debugPrint('Audio cleanup failed: $error\n$stackTrace');
    }
  }

  Future<void> _cleanupTrash() async {
    try {
      await _database.purgeExpiredTrash();
      final expiries = await _database.getTrashExpiryDates();
      await NotificationService.instance.scheduleTrashExpiry(expiries);
    } catch (error, stackTrace) {
      debugPrint('Trash cleanup failed: $error\\n$stackTrace');
    }
  }

  Future<void> _generateClosedHealthTagReports() async {
    try {
      await HealthDayTagMonthlyReportService(_database).generateClosedReports();
    } catch (error, stackTrace) {
      debugPrint('Monthly health tag report generation failed: $error\\n$stackTrace');
    }
  }

  Future<void> _generateClosedPeriodicReports() async {
    try {
      await PeriodicReportService(_database).generateClosedReports();
    } catch (error, stackTrace) {
      debugPrint('Periodic report generation failed: $error\\n$stackTrace');
    }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _cleanupAudio();
      _cleanupTrash();
      _recoverNightObservation();
      NightLiveActivityService.instance.requestSync();
      _generateClosedHealthTagReports();
      _generateClosedPeriodicReports();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sky = widget.sky ?? _weather;
    _pages[_index] ??= _createPage(_index);
    final pages = List<Widget>.generate(
      _pages.length,
      (index) => TickerMode(enabled: index == _index, child: _pages[index] ?? const SizedBox.shrink()),
    );

    final shared=widget.startupReady!=null;
    final page=Scaffold(
      // A single backdrop behind the navigator survives route transitions.
      backgroundColor: shared?Colors.transparent:AppTheme.background,
      extendBody: true,
      body: shared ? SafeArea(child:IndexedStack(index:_index,children:pages)) : DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF10132F),
              AppTheme.background,
              Color(0xFF11152F),
            ],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Stack(fit: StackFit.expand, children: [
          // Keep the landscape mounted across all six tabs; only the
          // decorative layer is blurred away from Home, not text or controls.
          Positioned.fill(
            child: ClipRect(
              child: ImageFiltered(
                enabled: _index != 0,
                imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: Transform.scale(
                  scale: _index == 0 ? 1 : 1.035,
                  child: HomeWeatherLandscape(sky: sky),
                ),
              ),
            ),
          ),
          SafeArea(child: IndexedStack(index: _index, children: pages)),
        ]),
      ),
      bottomNavigationBar: SafeArea(top: false, minimum: const EdgeInsets.fromLTRB(8,0,8,8),
        child: ClipRRect(borderRadius: BorderRadius.circular(26), child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8), child: NavigationBar(
        backgroundColor: WeatherGlassPalette.of(context).solid.withValues(alpha: .78),
        selectedIndex: _index,
        onDestinationSelected: (value) {
          setState(() => _index = value);
          widget.onRootBlurChanged?.call(value!=0);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Главная'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), label: 'Анализ'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Дневник'),
          NavigationDestination(icon: Icon(Icons.sticky_note_2_outlined), label: 'Заметки'),
          NavigationDestination(icon: Icon(Icons.favorite_outline_rounded), label: 'Здоровье'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Настройки'),
        ],
      )))),
    );
    return shared?WeatherStartupCover(ready:widget.startupReady!,
      child:NightForegroundGate(visibility:_homeForeground,waveOrigin:_nightWaveOrigin,child:page)):page;
  }
}
