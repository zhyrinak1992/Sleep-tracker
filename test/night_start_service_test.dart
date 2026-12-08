import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/data/night_start_service.dart';

void main() {
  test('auto attempts only in the approved night window and respects deferral', () {
    final midnight=DateTime(2026,12,9);
    expect(automaticNightWindow(midnight),isTrue);
    expect(automaticNightWindow(DateTime(2026,12,9,6)),isFalse);
    expect(automaticNightWindow(DateTime(2026,12,8,23,55)),isFalse);
    expect(automaticNightWindow(midnight,deferredUntil:midnight.add(const Duration(minutes:30))),isFalse);
    expect(automaticNightWindow(midnight.add(const Duration(minutes:30)),deferredUntil:midnight.add(const Duration(minutes:30))),isTrue);
  });
  test('already completed night prevents duplicate recording', () {
    final now=DateTime(2026,12,9,3);
    expect(automaticNightWindow(now,latestStarted:DateTime(2026,12,8,23)),isFalse);
    expect(automaticNightWindow(now,latestStarted:DateTime(2026,12,8,1),latestEnded:DateTime(2026,12,8,7)),isTrue);
    expect(automaticNightWindow(now,latestEnded:DateTime(2026,12,9,1)),isFalse);
  });
}
