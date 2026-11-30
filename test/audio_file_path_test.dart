import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sleep_tracker/data/audio_file_path.dart';

void main() {
  test('recovers only matching existing files after container relocation', () async {
    final dir = await Directory.systemTemp.createTemp('audio-path-test');
    try {
      final audio = await Directory(p.join(dir.path, 'audio_events')).create();
      final file = await File(p.join(audio.path, 'event_test.wav')).writeAsBytes([1,2,3]);
      expect(await resolveAudioEventPath(file.path, documents: dir), file.path);
      expect(await resolveAudioEventPath('/old/container/Documents/audio_events/event_test.wav', documents: dir), file.path);
      expect(await resolveAudioEventPath('/old/container/other/event_test.wav', documents: dir), isNull);
      expect(await resolveAudioEventPath('/old/container/audio_events/missing.wav', documents: dir), isNull);
      expect(await resolveAudioEventPath(null, documents: dir), isNull);
    } finally { await dir.delete(recursive: true); }
  });
}
