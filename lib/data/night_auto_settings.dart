import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local preferences. An overnight window crosses midnight; clock times
/// refer to local time and never indicate actual sleep.
@immutable
class NightAutoSettings {
  const NightAutoSettings({this.firstMinute=22*60,this.endMinute=6*60,
    this.intervalMinutes=30,this.missedLimit=2});
  final int firstMinute,endMinute,intervalMinutes,missedLimit;
  static const intervals=[15,30,45,60];
  static const limits=[1,2,3,4];
  int get windowMinutes=>1440-firstMinute+endMinute;
  bool get valid=>firstMinute>=0 && firstMinute<1440 && endMinute>=0 &&
    endMinute<firstMinute && intervals.contains(intervalMinutes) &&
    limits.contains(missedLimit) && windowMinutes>=intervalMinutes*missedLimit;
  NightAutoSettings copyWith({int? firstMinute,int? endMinute,int? intervalMinutes,int? missedLimit}) =>
    NightAutoSettings(firstMinute:firstMinute??this.firstMinute,endMinute:endMinute??this.endMinute,
      intervalMinutes:intervalMinutes??this.intervalMinutes,missedLimit:missedLimit??this.missedLimit);
  static NightAutoSettings load(SharedPreferences p) {
    final s=NightAutoSettings(firstMinute:p.getInt('night_first_minute')??1320,
      endMinute:p.getInt('night_end_minute')??360,intervalMinutes:p.getInt('night_interval_minutes')??30,
      missedLimit:p.getInt('night_missed_limit')??2);
    return s.valid?s:const NightAutoSettings();
  }
  Future<void> save(SharedPreferences p) async {
    if(!valid) throw ArgumentError('Начало должно быть вечером, окончание после полуночи; интервал должен помещаться в окно.');
    final results=await Future.wait([
      p.setInt('night_first_minute',firstMinute),p.setInt('night_end_minute',endMinute),
      p.setInt('night_interval_minutes',intervalMinutes),p.setInt('night_missed_limit',missedLimit)]);
    if(results.contains(false)) throw StateError('Не удалось сохранить параметры.');
  }
  DateTime startFor(DateTime now) {
    final minute=now.hour*60+now.minute;
    return DateTime(now.year,now.month,now.day-(minute<firstMinute?1:0),firstMinute~/60,firstMinute%60);
  }
  DateTime endFor(DateTime start)=>DateTime(start.year,start.month,start.day+1,endMinute~/60,endMinute%60);
  bool inWindow(DateTime now) {
    final start=startFor(now);
    return !now.isBefore(start)&&now.isBefore(endFor(start));
  }
  List<DateTime> slots(DateTime start) {
    final end=endFor(start);
    return [for(var at=start;at.isBefore(end);at=at.add(Duration(minutes:intervalMinutes))) at];
  }
  /// Only consecutive, fully elapsed slots after the last explicit answer
  /// count. The caller supplies notifications still visible in the OS;
  /// an unknown/dismissed slot breaks the chain rather than guessing.
  int unanswered(DateTime now,{required Set<int> deliveredIds,DateTime? resetAt}) {
    if(!inWindow(now)) return 0;
    var count=0;
    for(final at in slots(startFor(now))) {
      if(at.add(Duration(minutes:intervalMinutes)).isAfter(now)) break;
      if(resetAt!=null && !at.isAfter(resetAt)) {count=0;continue;}
      count=deliveredIds.contains(nightReminderId(at))?count+1:0;
    }
    return count;
  }
}
const nightReminderIdBase=1000000000;
int nightReminderId(DateTime at)=>nightReminderIdBase+at.millisecondsSinceEpoch~/60000;
bool isConfiguredNightReminderId(int id)=>id>=nightReminderIdBase&&id<1500000000;
