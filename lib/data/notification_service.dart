import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_timezone/flutter_local_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Future<void> initialize() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    final zoneName = LocalTimezone.getTimeZoneName();
    tz.setLocalLocation(tz.getLocation(zoneName));
    const settings = InitializationSettings(
      iOS: DarwinInitializationSettings(requestAlertPermission:true,requestBadgePermission:true,requestSoundPermission:true),
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
      ?.requestPermissions(alert: true, badge: true, sound: true);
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

  // Build 58 migration: remove only former bedtime offers, not reports,
  // audio expiry, trash expiry, or other notification categories.
  static bool isRetiredNightReminderId(int id)=>
    (id>=1000000000&&id<1500000000)||id==5099||
    (id>=5000&&id<5060)||(id>=4200&&id<=4213);

  Future<void> cancelRetiredNightReminders() async {
    await initialize();
    try {
      final pending=await _plugin.pendingNotificationRequests();
      for(final request in pending) {
        if(isRetiredNightReminderId(request.id)) await _plugin.cancel(request.id);
      }
    } catch(error) {
      debugPrint('Retired night reminder cleanup (pending): ${error.runtimeType}');
    }
    try {
      final active=await _plugin.getActiveNotifications();
      for(final request in active) {
        final id=request.id;
        if(id!=null&&isRetiredNightReminderId(id)) await _plugin.cancel(id);
      }
    } catch(error) {
      debugPrint('Retired night reminder cleanup (delivered): ${error.runtimeType}');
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
}
