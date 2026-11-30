import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/data/acoustic_epoch_collector.dart';

void main() {
  test('complete acoustic epoch stores features, not a phase or raw audio', () {
    final collector = AcousticEpochCollector(sampleRate: 100, epochSeconds: 30);
    final pcm = ByteData(6000);
    for (var i = 0; i < 3000; i++) { pcm.setInt16(i * 2, i.isEven ? 16384 : -16384, Endian.little); }
    final end = DateTime.utc(2026, 11, 30, 21, 0, 30);
    final output = collector.consume(pcm.buffer.asUint8List(), end);
    expect(output.length, 1);
    expect(output.single.endedAt, end);
    expect(output.single.features['rms'], closeTo(.5, .0001));
    expect(output.single.features['duration_seconds'], 30);
    expect(output.single.features.containsKey('stage'), isFalse);
  });
  test('gap and explicit reset do not count missing audio as sleep', () {
    final collector = AcousticEpochCollector(sampleRate: 100, epochSeconds: 30);
    final part = Uint8List(3000);
    final start = DateTime.utc(2026, 11, 30, 21);
    expect(collector.consume(part, start.add(const Duration(seconds: 15))), isEmpty);
    expect(collector.consume(part, start.add(const Duration(seconds: 45))), isEmpty);
    collector.reset();
    expect(collector.consume(part, start.add(const Duration(seconds: 60))), isEmpty);
    final output = collector.consume(part, start.add(const Duration(seconds: 75)));
    expect(output.length, 1);
    expect(output.single.features['rms'], 0);
    expect(output.single.features.containsKey('periodicity'), isFalse);
  });
}
