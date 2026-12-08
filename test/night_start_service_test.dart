import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/data/night_start_service.dart';
import 'package:sleep_tracker/data/night_auto_settings.dart';

void main() {
  const config=NightAutoSettings();
  final evening=DateTime(2026,12,8,22);
  Set<int> delivered(List<DateTime> slots)=>slots.map(nightReminderId).toSet();
  test('two full unanswered offers before first attempt',(){
    final slots=config.slots(evening);
    final ids=delivered(slots.take(2).toList());
    expect(config.unanswered(evening.add(const Duration(minutes:59)),deliveredIds:ids),1);
    expect(config.unanswered(evening.add(const Duration(hours:1)),deliveredIds:ids),2);
    expect(config.unanswered(evening.add(const Duration(hours:1)),deliveredIds:{nightReminderId(slots[1])}),1);
  });
  test('explicit answer resets the counter across midnight without changing slots',(){
    final slots=config.slots(evening);
    final ids=delivered(slots);
    final reset=DateTime(2026,12,9,0,1);
    expect(config.unanswered(DateTime(2026,12,9,1),deliveredIds:ids,resetAt:reset),1);
    expect(config.unanswered(DateTime(2026,12,9,1,30),deliveredIds:ids,resetAt:reset),2);
    expect(config.unanswered(DateTime(2026,12,9,6),deliveredIds:ids),0);
  });
  test('config validation and night duplicate guard',(){
    expect(config.copyWith(intervalMinutes:15,missedLimit:4).valid,isTrue);
    expect(config.copyWith(firstMinute:100,endMinute:360).valid,isFalse);
    expect(automaticNightWindow(DateTime(2026,12,9,3),latestStarted:DateTime(2026,12,8,23)),isFalse);
    expect(automaticNightWindow(DateTime(2026,12,9,3),latestEnded:DateTime(2026,12,8,7)),isTrue);
    expect(automaticNightWindow(DateTime(2026,12,8,22)),isTrue);
    expect(automaticNightWindow(DateTime(2026,12,9,6)),isFalse);
  });
}
