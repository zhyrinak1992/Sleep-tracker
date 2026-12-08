import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_observation_service.dart';
import 'sleep_database.dart';
import 'notification_service.dart';
import 'night_start_service.dart';

String liveMicrophoneState({required bool observing, required bool paused,
    required DateTime? lastPcm, required DateTime now}) {
  if (paused) return 'paused';
  if (!observing || lastPcm == null) return 'unknown';
  final age = now.difference(lastPcm);
  return !age.isNegative && age <= const Duration(seconds: 10) ? 'active' : 'unknown';
}

/// Optional display only. ActivityKit never owns or starts a recording.
class NightLiveActivityService with WidgetsBindingObserver {
  NightLiveActivityService._();
  static final instance = NightLiveActivityService._();
  static const _channel = MethodChannel('ru.sleeptracker/live_activity');
  static const _key = 'live_activity_enabled_v1';
  final enabled = ValueNotifier<bool>(true);
  final supported = ValueNotifier<bool>(false);
  final completedSession = ValueNotifier<String?>(null);
  bool _ready = false, _syncing = false, _pending = false, _commandBusy = false;
  final _audio = AudioObservationService.instance;
  final _db = SleepDatabase.instance;

  Future<void> initialize() async {
    if (!Platform.isIOS || _ready) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_key) ?? true;
      supported.value = await _channel.invokeMethod<bool>('supported') ?? false;
      if (!supported.value) return;
      _channel.setMethodCallHandler(_command);
      WidgetsBinding.instance.addObserver(this);
      _audio.observing.addListener(requestSync);
      _audio.paused.addListener(requestSync);
      _audio.savedEventRevision.addListener(requestSync);
      _ready = true;
      Timer.periodic(const Duration(seconds: 30), (_) => requestSync());
      requestSync();
    } catch (error) {
      debugPrint('Live Activity initialization unavailable: ${error.runtimeType}');
    }
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_key, value)) throw StateError('Не удалось сохранить настройку.');
    enabled.value = value;
    if (_ready) {
      // Reset the native suppression for a previously dismissed activity
      // only when the user explicitly turns the feature back on.
      if (value) {
        try { await _channel.invokeMethod<void>('allowNew'); }
        catch (error) { debugPrint('Live Activity allowNew: ${error.runtimeType}'); }
      }
      requestSync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) requestSync();
  }

  void requestSync() {
    if (!_ready) return;
    _pending = true;
    if (!_syncing) unawaited(_drain());
  }

  Future<void> _drain() async {
    _syncing = true;
    try {
      while (_pending) {
        _pending = false;
        try {
          final session = enabled.value ? await _db.getOpenSession() : null;
          if (!enabled.value || session == null) {
            await _channel.invokeMethod<void>('end');
            continue;
          }
          final rows = await _db.getAudioEvents(sessionId: session.id);
          // Check again after awaits; never start an activity after disabling.
          if (!enabled.value) { _pending = true; continue; }
          final now = DateTime.now();
          final matches = _audio.observationSessionId == session.id;
          final mic = liveMicrophoneState(
            observing: matches && _audio.observing.value,
            paused: _audio.paused.value,
            lastPcm: matches ? _audio.lastPcmAt : null, now: now);
          await _channel.invokeMethod<void>('sync', {
            'sessionId': session.id,
            'startedAtMs': session.startedAt.millisecondsSinceEpoch,
            'events': rows.length,
            'microphone': mic,
            'allowStart': WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
          });
        } catch (error) {
          debugPrint('Live Activity sync failed: ${error.runtimeType}');
        }
      }
    } finally { _syncing = false; }
  }

  Future<Object?> _command(MethodCall call) async {
    if (call.method != 'control') throw MissingPluginException();
    if(call.arguments is Map && (call.arguments as Map)['action']=='autoStart') {
      final started=await NightStartService.instance.tryAutomaticStart(shortcut:true);
      if(!started) throw PlatformException(code:'not_started',message:'Наблюдение не началось. Проверьте ночное время, разрешение автозапуска, микрофон и блокировку приложения.');
      return true;
    }
    final args = call.arguments;
    if (args is! Map || args['sessionId'] is! String || args['action'] is! String) {
      throw PlatformException(code:'invalid', message:'Некорректная команда.');
    }
    if (_commandBusy || !enabled.value) {
      throw PlatformException(code:'busy', message:'Откройте Sleep Tracker.');
    }
    _commandBusy = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      // The app-specific biometric gate is separate from system authentication
      // for App Intents. Never bypass it from a widget.
      if (prefs.getBool('app_lock_enabled') == true) {
        throw PlatformException(code:'locked', message:'Откройте и разблокируйте Sleep Tracker.');
      }
      final session = await _db.getOpenSession();
      if (session == null || session.id != args['sessionId'] ||
          _audio.observationSessionId != session.id) {
        throw PlatformException(code:'stale', message:'Откройте актуальную сессию в Sleep Tracker.');
      }
      switch (args['action']) {
        case 'pause':
          if (!_audio.observing.value || _audio.paused.value) {
            throw PlatformException(code:'stale', message:'Микрофон не активен.');
          }
          await _audio.pauseObservation();
          break;
        case 'resume':
          if (!_audio.observing.value || !_audio.paused.value) {
            throw PlatformException(code:'stale', message:'Откройте Sleep Tracker для возобновления.');
          }
          await _audio.resumeObservation();
          break;
        case 'finish':
          await _audio.stopObservation();
          await _db.finishSession(session.id);
          completedSession.value = session.id;
          // Completion persists before best-effort notifications.
          try {
            await NotificationService.instance.reportReady();
            await NotificationService.instance.scheduleNightReminders();
          } catch (error) {
            debugPrint('Live Activity finish notification: ${error.runtimeType}');
          }
          break;
        default: throw PlatformException(code:'invalid',message:'Неизвестная команда.');
      }
      return true;
    } finally {
      _commandBusy = false;
      requestSync();
    }
  }
}
