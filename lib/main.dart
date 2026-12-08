import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'app.dart';
import 'data/notification_service.dart';
import 'data/night_start_service.dart';
import 'data/sleep_database.dart';
import 'data/appearance_settings.dart';
import 'data/retired_yandex_credentials.dart';
import 'data/audio_file_path.dart';
import 'data/night_live_activity_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // DateFormat with the Russian locale requires locale symbols to be loaded first.
  await initializeDateFormatting('ru');
  await AppearanceSettings.instance.load();
  await clearRetiredYandexCredentials();
  await NotificationService.instance.initialize();
  await NightStartService.instance.initialize();
  try { await repairAudioEventPaths(SleepDatabase.instance); } catch (_) { debugPrint('Audio path repair will be retried on playback.'); }
  await SleepDatabase.instance.deleteExpiredAudioEvents(DateTime.now());
  final openSession = await SleepDatabase.instance.getOpenSession();
  if (openSession == null) await NotificationService.instance.scheduleNightReminders();
  final events = await SleepDatabase.instance.getAudioEvents();
  await NotificationService.instance.scheduleAudioExpiry(events.map((event) => DateTime.parse(event['expires_at']! as String)));
  await NightLiveActivityService.instance.initialize();
  runApp(const SleepTrackerApp());
}
