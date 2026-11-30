import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SoundClassification {
  const SoundClassification({required this.category, required this.confidence, this.available = true});
  final String category;
  final double confidence;
  final bool available;
}

class SoundClassificationService {
  SoundClassificationService._();
  static final instance = SoundClassificationService._();
  static const _channel = MethodChannel('ru.sleeptracker/sound_classifier');
  static const _missing = SoundClassification(category: 'unknown', confidence: 0, available: false);
  static const _supported = {'snore','cough','speech','laugh','groan','sobbing','noise'};

  Future<SoundClassification> classifyFile(String path) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('classifyFile', {'path': path}).timeout(const Duration(seconds: 30));
      if (result == null) return _missing;
      final confidence = (result['confidence'] as num?)?.toDouble();
      if (confidence == null || !confidence.isFinite || confidence < 0 || confidence > 1) return _missing;
      final raw = result['category'] as String? ?? 'unknown';
      final category = confidence >= .55 && _supported.contains(raw) ? raw : 'unknown';
      return SoundClassification(category: category, confidence: confidence);
    } on TimeoutException {
      debugPrint('SoundAnalysis timed out.');
      return _missing;
    } on PlatformException catch (error) {
      debugPrint('SoundAnalysis native failure: ${error.code}');
      return _missing;
    } on MissingPluginException {
      debugPrint('SoundAnalysis native channel is not registered.');
      return _missing;
    }
  }
}
