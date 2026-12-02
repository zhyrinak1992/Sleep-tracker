import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/data/night_live_activity_service.dart';

void main() {
  test('mic label requires recent real PCM and respects pause', () {
    final now = DateTime.utc(2026, 12, 2, 12);
    String state(bool observing, bool paused, DateTime? last) =>
      liveMicrophoneState(observing: observing, paused: paused, lastPcm: last, now: now);
    expect(state(true, false, now), 'active');
    expect(state(true, false, now.subtract(const Duration(seconds: 11))), 'unknown');
    expect(state(true, false, now.add(const Duration(seconds: 1))), 'unknown');
    expect(state(true, false, null), 'unknown');
    expect(state(false, false, now), 'unknown');
    expect(state(true, true, now), 'paused');
  });
}
