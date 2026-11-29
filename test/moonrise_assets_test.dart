import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/moonrise_backdrop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('original water animation contains 72 looping frames', () async {
    final data = await rootBundle.load(MoonriseBackdrop.motionAsset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    try {
      expect(codec.frameCount, 72);
      expect(codec.repetitionCount, -1);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 480);
      expect(frame.image.height, 1040);
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
  });
  test('static lake and moon are bundled', () async {
    for (final asset in [MoonriseBackdrop.stillAsset, MoonriseBackdrop.moonAsset]) {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      try {
        expect(codec.frameCount, 1);
      } finally {
        codec.dispose();
      }
    }
  });
}
