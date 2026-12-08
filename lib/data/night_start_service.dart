import '../models/sleep_session.dart';
import 'audio_observation_service.dart';
import 'sleep_database.dart';

/// Manual observation only. No timer, reminder or shortcut can start recording.
class NightStartService {
  NightStartService._();
  static final instance=NightStartService._();
  bool _busy=false;

  Future<SleepSession> startManual() async {
    if(_busy) throw StateError('Наблюдение уже запускается.');
    _busy=true;
    try {
      final db=SleepDatabase.instance;
      final existing=await db.getOpenSession();
      if(existing!=null) return existing;
      final audio=AudioObservationService.instance;
      if(audio.observing.value||audio.paused.value) {
        throw StateError('Сначала завершите другое аудионаблюдение.');
      }
      final session=await db.startSession(automatic:false);
      try {
        await audio.startObservation(requestPermission:true);
      } catch(error) {
        await db.discardUnstartedSession(session.id);
        rethrow;
      }
      return session;
    } finally {
      _busy=false;
    }
  }
}
