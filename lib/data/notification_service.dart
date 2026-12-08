import 'dart:async';
import 'package:flutter/foundation.dart';
import 'night_auto_settings.dart';
import 'sleep_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_timezone/flutter_local_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  static const String _sleepStartPayload = 'sleep_start_offer';
  static const int _deferredSleepOfferId = 5099;
  final ValueNotifier<bool> sleepStartRequested = ValueNotifier<bool>(false);
  String? sleepStartAction;
  bool _answerPending=false;
  Future<void> _nightQueue=Future.value();

  void _handleNotificationResponse(NotificationResponse response) {
    if (response.payload == _sleepStartPayload) {
      if(response.actionId=='night_later') {
        _answerPending=true;
        unawaited(deferSleepStart().catchError((Object error) {
          debugPrint('Night answer could not be saved: ${error.runtimeType}');
        }).whenComplete(()=>_answerPending=false));
        return;
      }
      sleepStartAction=response.actionId;
      sleepStartRequested.value = true;
    }
  }

  Future<void> initialize() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    final zoneName = LocalTimezone.getTimeZoneName();
    tz.setLocalLocation(tz.getLocation(zoneName));
    final settings = InitializationSettings(
      iOS: DarwinInitializationSettings(requestAlertPermission: true, requestBadgePermission: true, requestSoundPermission: true,
        notificationCategories:[DarwinNotificationCategory('night_offer_v2',actions:[
          DarwinNotificationAction.plain('night_start','Начать наблюдение',options:{DarwinNotificationActionOption.foreground}),
          DarwinNotificationAction.plain('night_later','Я ещё не сплю',options:{DarwinNotificationActionOption.foreground}),
        ])]),
      android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
    await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
      ?.requestPermissions(alert: true, badge: true, sound: true);
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final launchResponse = launchDetails?.notificationResponse;
    if (launchDetails?.didNotificationLaunchApp == true &&
        launchResponse?.payload == _sleepStartPayload) {
      if(launchResponse?.actionId=='night_later') {
        await resetNightAnswers();
      } else {
        sleepStartAction=launchResponse?.actionId;
        sleepStartRequested.value=true;
      }
    }
    _ready = true;
  }

  Future<void> reportReady() async {
    await initialize();
    await _plugin.show(4101, 'Утренний отчёт готов',
      'Откройте «Трекер сна», чтобы посмотреть и сохранить оценку самочувствия и качества сна.',
      const NotificationDetails(
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        android: AndroidNotificationDetails('sleep_reports', 'Отчёты сна', importance: Importance.defaultImportance, priority: Priority.defaultPriority),
      ));
  }

  Future<void> healthDayTagMonthlyReportReady(String monthKey) async {
    await initialize();
    const monthNames = [
      'январь', 'февраль', 'март', 'апрель', 'май', 'июнь',
      'июль', 'август', 'сентябрь', 'октябрь', 'ноябрь', 'декабрь',
    ];
    final parts = monthKey.split('-');
    final month = parts.length == 2 ? int.tryParse(parts[1]) : null;
    final monthLabel = month != null && month >= 1 && month <= 12 && parts.length == 2
        ? '${monthNames[month - 1]} ${parts[0]}'
        : monthKey;
    final numericMonth = int.tryParse(monthKey.replaceAll('-', '')) ?? 0;
    final notificationId = 6200000 + numericMonth;
    await _plugin.show(
      notificationId,
      'Месячный отчёт по отметкам готов',
      'Сохранён обзор дневных отметок за $monthLabel. Откройте «Моё здоровье», чтобы посмотреть частоту и изменения.',
      const NotificationDetails(
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        android: AndroidNotificationDetails(
          'health_tag_reports',
          'Отчёты по дневным отметкам',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      payload: 'health_day_tag_month:$monthKey',
    );
  }

  static bool hasPendingNightReminderIds(Iterable<int> ids)=>ids.any((id)=>
    isConfiguredNightReminderId(id)||id==5099||(id>=5000&&id<5060));

  Future<void> _serializeNight(Future<void> Function() work) {
    final next=_nightQueue.then((_)=>work());
    _nightQueue=next.catchError((Object error) {
      debugPrint('Night schedule update failed: ${error.runtimeType}');
    });
    return next;
  }

  Future<void> resetNightAnswers() async {
    final p=await SharedPreferences.getInstance();
    if(!await p.setInt('night_last_answer_ms',DateTime.now().millisecondsSinceEpoch)) {
      throw StateError('Не удалось сохранить ответ.');
    }
  }

  Future<void> deferSleepStart() => resetNightAnswers();

  Future<int> unansweredNightOffers(DateTime now,NightAutoSettings settings) async {
    if(_answerPending||sleepStartRequested.value) return 0;
    final p=await SharedPreferences.getInstance();
    final reset=p.getInt('night_last_answer_ms');
    final active=await _plugin.getActiveNotifications();
    if(_answerPending||sleepStartRequested.value) return 0;
    final latest=p.getInt('night_last_answer_ms');
    final resetMs=latest??reset;
    final ids=active.map((item)=>item.id).whereType<int>().toSet();
    return settings.unanswered(now,deliveredIds:ids,
      resetAt:resetMs==null?null:DateTime.fromMillisecondsSinceEpoch(resetMs));
  }

  Future<void> scheduleNightReminders()=>_serializeNight(_scheduleConfigured);
  Future<void> rebuildNightReminders()=>_serializeNight(() async {
    await initialize();
    await _cancelConfigured();
    await _scheduleConfigured();
  });
  Future<void> _scheduleConfigured() async {
    await initialize();
    final db=SleepDatabase.instance;
    if(await db.getOpenSession()!=null) return;
    final p=await SharedPreferences.getInstance();
    final config=NightAutoSettings.load(p);
    final now=DateTime.now();
    final sessions=await db.getSessions(limit:1);
    final latest=sessions.isEmpty?null:sessions.first;
    var pending=await _plugin.pendingNotificationRequests();
    // Migrate old fixed-hour reminders only, without touching report/trash/audio notifications.
    final legacy=pending.where((r)=>r.id==5099||(r.id>=5000&&r.id<5060)||(r.id>=4200&&r.id<=4213));
    for(final r in legacy) {await _plugin.cancel(r.id);}
    pending=await _plugin.pendingNotificationRequests();
    final existing=pending.map((r)=>r.id).toSet();
    var available=48-pending.length;
    final today=config.startFor(now);
    for(var day=0;day<4 && available>0;day++) {
      final start=DateTime(today.year,today.month,today.day+day,config.firstMinute~/60,config.firstMinute%60);
      if((latest?.startedAt!=null&&!latest!.startedAt.isBefore(start)) ||
          (latest?.endedAt!=null&&!latest!.endedAt!.isBefore(start))) continue;
      for(final at in config.slots(start)) {
        if(available<=0) break;
        if(!at.isAfter(now)||existing.contains(nightReminderId(at))) continue;
        if(await db.getOpenSession()!=null) return;
        await _plugin.zonedSchedule(nightReminderId(at),
          'Начинаем ночное наблюдение?',
          'Ты уже ложишься спать? Начни наблюдение или отметь, что ещё не спишь.',
          tz.TZDateTime.from(at,tz.local),
          const NotificationDetails(
            iOS:DarwinNotificationDetails(presentAlert:true,presentSound:true,categoryIdentifier:'night_offer_v2'),
            android:AndroidNotificationDetails('sleep_night','Ночное наблюдение',importance:Importance.defaultImportance,
              priority:Priority.defaultPriority)),
          androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,payload:_sleepStartPayload);
        available--;
      }
    }
  }

  Future<void> scheduleAudioExpiry(Iterable<DateTime> expiries) async {
    await initialize();
    const notificationId = 4300;
    await _plugin.cancel(notificationId);
    final future = expiries.toList()..sort();
    if (future.isEmpty) return;
    final expiry = future.first;
    final reminderAt = expiry.subtract(const Duration(hours: 24));
    final now = tz.TZDateTime.now(tz.local);
    if (!expiry.isAfter(now)) return;
    if (!reminderAt.isAfter(now)) {
      await _plugin.show(notificationId, 'Скоро удаление аудиофрагментов',
        'Один или несколько аудиофрагментов будут удалены в ближайшие 24 часа.',
        const NotificationDetails(
          iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
          android: AndroidNotificationDetails('sleep_audio', 'Аудиофрагменты', importance: Importance.defaultImportance, priority: Priority.defaultPriority),
        ));
      return;
    }
    await _plugin.zonedSchedule(notificationId, 'Скоро удаление аудиофрагментов',
      'Один или несколько аудиофрагментов будут автоматически удалены через 24 часа.',
      tz.TZDateTime.from(reminderAt, tz.local),
      const NotificationDetails(
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        android: AndroidNotificationDetails('sleep_audio', 'Аудиофрагменты', importance: Importance.defaultImportance, priority: Priority.defaultPriority),
      ), androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle);
  }

  /// Напоминает за 24 часа до ближайшего окончательного удаления ночи.
  Future<void> scheduleTrashExpiry(Iterable<DateTime> expiries) async {
    await initialize();
    const notificationId = 4301;
    await _plugin.cancel(notificationId);
    final future = expiries.toList()..sort();
    if (future.isEmpty) return;
    final expiry = future.first;
    final reminderAt = expiry.subtract(const Duration(hours: 24));
    final now = tz.TZDateTime.now(tz.local);
    if (!expiry.isAfter(now)) return;
    const details = NotificationDetails(
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
      android: AndroidNotificationDetails('sleep_trash', 'Корзина записей сна', importance: Importance.defaultImportance, priority: Priority.defaultPriority),
    );
    if (!reminderAt.isAfter(now)) {
      await _plugin.show(notificationId, 'Скоро очистка корзины', 'Одна или несколько удалённых ночей будут окончательно удалены в ближайшие 24 часа. Их ещё можно восстановить.', details);
      return;
    }
    await _plugin.zonedSchedule(notificationId, 'Скоро очистка корзины', 'Через 24 часа одна или несколько ночей будут удалены из корзины окончательно.', tz.TZDateTime.from(reminderAt, tz.local), details, androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle);
  }
  Future<void> cancelNightReminders()=>_serializeNight(() async {
    await initialize();
    await _cancelConfigured();
  });
  Future<void> _cancelConfigured() async {
    final pending=await _plugin.pendingNotificationRequests();
    final active=await _plugin.getActiveNotifications();
    final ids={...pending.map((r)=>r.id),...active.map((r)=>r.id).whereType<int>()};
    for(final id in ids) {
      if(isConfiguredNightReminderId(id)||id==5099||(id>=5000&&id<5060)||(id>=4200&&id<=4213)) {
        await _plugin.cancel(id);
      }
    }
  }
}
