import 'dart:math' as math;
import 'dart:typed_data';

/// Research-only acoustic features. No sleep-stage inference, no raw audio
/// retention, and no claim that an acoustic rhythm is human breathing.
class AcousticEpoch {
  const AcousticEpoch(this.startedAt, this.endedAt, this.features);
  final DateTime startedAt, endedAt;
  final Map<String, double> features;
}

class AcousticEpochCollector {
  AcousticEpochCollector({this.sampleRate = 16000, this.epochSeconds = 30})
    : assert(sampleRate >= 10 && sampleRate % 10 == 0),
      assert(epochSeconds >= 1);
  final int sampleRate, epochSeconds;
  final List<double> _envelope = [];
  int _samples = 0, _binSamples = 0, _clipped = 0, _crossings = 0;
  double _power = 0, _binPower = 0, _previous = 0;
  DateTime? _start, _lastChunkEnd;

  void reset() {
    _resetEpoch();
    _lastChunkEnd = null;
  }

  void _resetEpoch() {
    _envelope.clear();
    _samples = 0;
    _binSamples = 0;
    _clipped = 0;
    _crossings = 0;
    _power = 0;
    _binPower = 0;
    _previous = 0;
    _start = null;
  }

  List<AcousticEpoch> consume(Uint8List pcm, DateTime chunkEnd) {
    final count = pcm.length ~/ 2;
    if (count == 0) return const [];
    final chunkStart = chunkEnd.subtract(Duration(microseconds: count * 1000000 ~/ sampleRate));
    final last = _lastChunkEnd;
    // Do not fill a recorder interruption or a user pause with synthetic silence.
    if (last != null && chunkStart.difference(last).abs() > const Duration(seconds: 2)) {
      _resetEpoch();
    }
    _lastChunkEnd = chunkEnd;
    final data = ByteData.sublistView(pcm);
    final output = <AcousticEpoch>[];
    for (var i = 0; i < count; i++) {
      _start ??= chunkStart.add(Duration(microseconds: i * 1000000 ~/ sampleRate));
      final x = data.getInt16(i * 2, Endian.little) / 32768.0;
      final square = x * x;
      _power += square;
      _binPower += square;
      if (x.abs() >= .995) _clipped++;
      if (_samples > 0 && ((x < 0 && _previous >= 0) || (x >= 0 && _previous < 0))) _crossings++;
      _previous = x;
      _samples++;
      _binSamples++;
      if (_binSamples == sampleRate ~/ 10) {
        _envelope.add(math.sqrt(_binPower / _binSamples));
        _binPower = 0;
        _binSamples = 0;
      }
      if (_samples == sampleRate * epochSeconds) {
        final mean = _envelope.reduce((a, b) => a + b) / _envelope.length;
        final variance = _envelope.fold<double>(0, (a, b) => a + (b - mean) * (b - mean)) / _envelope.length;
        final end = _start!.add(Duration(seconds: epochSeconds));
        final measurements = <String, double>{
          'rms': math.sqrt(_power / _samples),
          'envelope_sd': math.sqrt(variance),
          'clipped_fraction': _clipped / _samples,
          'zero_crossings_hz': _crossings / epochSeconds,
          'activity_fraction': _envelope.where((x) => x >= .025).length / _envelope.length,
          'duration_seconds': epochSeconds.toDouble(),
        };
        // A periodic acoustic envelope is only a feature candidate, not an
        // identified person, respiration rate, or sleep phase.
        if (variance > 1e-10 && _envelope.length >= 100) {
          var best = 0.0;
          for (var lag = 20; lag <= 75 && lag < _envelope.length ~/ 2; lag++) {
            var a2 = 0.0, b2 = 0.0, ab = 0.0;
            for (var j = lag; j < _envelope.length; j++) {
              final a = _envelope[j] - mean, b = _envelope[j - lag] - mean;
              a2 += a * a;
              b2 += b * b;
              ab += a * b;
            }
            if (a2 > 0 && b2 > 0) best = math.max(best, ab / math.sqrt(a2 * b2));
          }
          measurements['periodicity'] = best.clamp(0.0, 1.0).toDouble();
        }
        output.add(AcousticEpoch(_start!, end, Map.unmodifiable(measurements)));
        _resetEpoch();
      }
    }
    return output;
  }
}
