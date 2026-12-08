import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/sleep_session.dart';
import 'audio_observation_service.dart';
import 'app_lock_service.dart';
import 'notification_service.dart';
import 'night_auto_settings.dart';
import 'sleep_database.dart';

/// A completed session in this overnight window prevents a duplicate.
bool automaticNightWindow(DateTime now,{NightAutoSettings settings=const NightAutoSettings(),
    DateTime? latestStarted,DateTime? latestEnded}) {
  if(!settings.inWindow(now)) return false;
  final start=settings.startFor(now);
  if(latestStarted!=null&&!latestStarted.isBefore(start)) return false;
  if(latestEnded!=null&&!latestEnded.isBefore(start)) return false;
  return true;
}

class NightStartService {
  NightStartService._();
  static final instance=NightStartService._();
  static const _enabledKey='night_auto_start_enabled_v1';
  final enabled=ValueNotifier<bool>(false);
  final settings=ValueNotifier<NightAutoSettings>(const NightAutoSettings());
  final startedRevision=ValueNotifier<int>(0);
  bool _busy=false;
  String? _lastAttempt;

  Future<void> initialize() async {
    final prefs=await SharedPreferences.getInstance();
    enabled.value=prefs.getBool(_enabledKey) ?? false;
    settings.value=NightAutoSettings.load(prefs);
  }

  Future<void> setEnabled(bool value) async {
    final prefs=await SharedPreferences.getInstance();
    if(!await prefs.setBool(_enabledKey,value)) throw StateError('Не удалось сохранить настройку.');
    enabled.value=value;
    await NotificationService.instance.resetNightAnswers();
  }

  Future<void> saveSettings(NightAutoSettings value) async {
    final prefs=await SharedPreferences.getInstance();
    await value.save(prefs);
    settings.value=value;
    await NotificationService.instance.resetNightAnswers();
    await NotificationService.instance.rebuildNightReminders();
  }

  Future<SleepSession> startManual() async {
    if(_busy) throw StateError('Наблюдение уже запускается.');
    _busy=true;
    try {
      final existing=await SleepDatabase.instance.getOpenSession();
      if(existing!=null) return existing;
      return await _start(automatic:false);
    } finally { _busy=false; }
  }

  /// No background audio trick: start only when iOS actually allows an active
  /// Flutter app, and only after explicit device-local consent and permission.
  Future<bool> tryAutomaticStart({bool shortcut=false}) async {
    if(!enabled.value || _busy ||
      WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed ||
      AppLockService.instance.enabled.value) return false;
    _busy=true;
    try {
      final prefs=await SharedPreferences.getInstance();
      if(prefs.getBool(_enabledKey)!=true || prefs.getBool('app_lock_enabled')==true) return false;
      final now=DateTime.now();
      final config=NightAutoSettings.load(prefs);
      if(!automaticNightWindow(now,settings:config)) return false;
      final slot=config.slots(config.startFor(now)).where((at)=>!at.isAfter(now)).last.millisecondsSinceEpoch.toString();
      if(_lastAttempt==slot) return false;
      final db=SleepDatabase.instance;
      final existing=await db.getOpenSession();
      if(existing!=null) return AudioObservationService.instance.observing.value &&
        !AudioObservationService.instance.paused.value &&
        AudioObservationService.instance.observationSessionId==existing.id;
      final sessions=await db.getSessions(limit:1);
      final latest=sessions.isEmpty ? null : sessions.first;
      if(!automaticNightWindow(now,settings:config,latestStarted:latest?.startedAt,latestEnded:latest?.endedAt)) return false;
      if(await NotificationService.instance.unansweredNightOffers(now,config)<config.missedLimit) return false;
      if(!enabled.value || WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed ||
        AppLockService.instance.enabled.value) return false;
      _lastAttempt=slot;
      await _start(automatic:true);
      startedRevision.value++;
      return true;
    } catch(error) {
      debugPrint('Automatic night start failed: ${error.runtimeType}');
      return false;
    } finally { _busy=false; }
  }

  Future<SleepSession> _start({required bool automatic}) async {
    final db=SleepDatabase.instance;
    final audio=AudioObservationService.instance;
    final notifications=NotificationService.instance;
    if(audio.observing.value || audio.paused.value) {
      throw StateError('Сначала завершите другое аудионаблюдение.');
    }
    final session=await db.startSession(automatic:automatic);
    try {
      if(automatic && (!enabled.value || WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed ||
        AppLockService.instance.enabled.value)) throw StateError('Автозапуск отменён.');
      await audio.startObservation(requestPermission:!automatic);
    } catch(error) {
      await db.discardUnstartedSession(session.id);
      rethrow;
    }
    // Recording already started. Notification failures must not erase the night.
    // Cancellation is serialized by NotificationService. Queue it now,
    // before any later finish/re-schedule, but do not block UI on system I/O.
    unawaited(notifications.cancelNightReminders().catchError((Object error) {
      debugPrint('Night reminder cancellation failed: ${error.runtimeType}');
    }));
    return session;
  }
}
