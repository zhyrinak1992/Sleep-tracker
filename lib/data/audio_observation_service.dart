import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';
import 'sleep_database.dart';
import 'notification_service.dart';
import 'sound_classification_service.dart';
import 'acoustic_epoch_collector.dart';

/// Event-based microphone monitor. PCM is held in memory only while a sound
/// event is detected; quiet periods are not written to disk. iOS background
/// capture still requires a real-device test and may be interrupted by iOS.
class AudioObservationService {
  AudioObservationService._();
  static final instance = AudioObservationService._();
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _subscription;
  final List<Uint8List> _preRoll = [];
  final AcousticEpochCollector _acoustics = AcousticEpochCollector();
  final Set<Future<void>> _pendingSaves = {};
  String? _observationSessionId;
  String? get observationSessionId => _observationSessionId;
  DateTime? _lastPcmAt;
  DateTime? get lastPcmAt => _lastPcmAt;
  final savedEventRevision = ValueNotifier<int>(0);
  BytesBuilder? _eventBytes;
  DateTime? _eventStartedAt;
  DateTime? _lastLoudAt;
  bool _observing = false;
  final ValueNotifier<bool> observing = ValueNotifier<bool>(false);
  final ValueNotifier<bool> paused = ValueNotifier<bool>(false);
  bool _paused = false;
  bool get isRecording => _observing;
  int detectedEvents = 0;
  static const int _sampleRate = 16000;
  static const double _rmsThreshold = 0.025;
  static const Duration _silenceToEnd = Duration(milliseconds: 1200);
  static const Duration _maxClip = Duration(seconds: 12);

  Future<void> startObservation({bool requestPermission=true}) async {
    if (_observing) return;
    if (!await _recorder.hasPermission(request:requestPermission)) {
      throw StateError('Нет разрешения на использование микрофона.');
    }
    _observationSessionId = (await SleepDatabase.instance.getOpenSession())?.id;
    _lastPcmAt = null;
    _acoustics.reset();
    _preRoll.clear();
    _eventBytes = null;
    _eventStartedAt = null;
    _lastLoudAt = null;
    _observing = true;
    _paused = false;
    await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'false');
    observing.value = true;
    paused.value = false;
    try {
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits, sampleRate: _sampleRate,
        numChannels: 1, echoCancel: false, noiseSuppress: false,
      ));
      _subscription = stream.listen(
        _consume,
        onError: (Object error, StackTrace stackTrace) {
          unawaited(_handleStreamError(error, stackTrace));
        },
        onDone: () {
          if (_observing && !_paused) {
            unawaited(_handleStreamError(StateError('PCM stream ended'), StackTrace.current));
          }
        },
      );
    } catch (_) {
      _observing = false;
      observing.value = false;
      _paused = false;
      paused.value = false;
      await _subscription?.cancel();
      _subscription = null;
      try {
        await _recorder.stop();
      } catch (cleanupError) {
        debugPrint('Audio recorder cleanup after start failure failed: $cleanupError');
      }
      await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'false');
      rethrow;
    }
  }

  /// Reconnects the microphone after iOS interrupts the native recorder.
  /// A user-requested pause is respected and is never auto-resumed.
  Future<void> recoverObservationIfNeeded() async {
    // A pause is a user privacy decision and must survive process termination.
    // Never reopen the microphone automatically after such a pause.
    final userPaused = await SleepDatabase.instance.getAppMetadata('audio_observation_user_paused') == 'true';
    if (userPaused) {
      _paused = true;
      paused.value = true;
      _observing = false;
      observing.value = false;
      return;
    }
    if (_paused) return;
    var nativeRecording = false;
    try {
      nativeRecording = await _recorder.isRecording();
    } catch (error) {
      debugPrint('Could not inspect native recorder state: $error');
    }
    final last = _lastPcmAt;
    if (_observing && nativeRecording && last != null &&
        DateTime.now().difference(last).abs() <= const Duration(seconds: 10)) return;
    if (_observing || nativeRecording) {
      _observing = false;
      observing.value = false;
      await _subscription?.cancel();
      _subscription = null;
      // Clear a possibly half-alive native recorder before opening a new stream.
      try {
        await _recorder.stop();
      } catch (error) {
        debugPrint('Stopping interrupted native recorder failed: $error');
      }
      await _saveCurrentEvent();
      _preRoll.clear();
    }
    await startObservation();
  }

  Future<void> _handleStreamError(Object error, StackTrace stackTrace) async {
    _lastPcmAt = null;
    _acoustics.reset();
    debugPrint('Audio observation stream failed: $error\\n$stackTrace');
    _observing = false;
    observing.value = false;
    _paused = false;
    paused.value = false;
    await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'false');
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _recorder.stop();
    } catch (stopError) {
      debugPrint('Audio recorder stop after stream failure failed: $stopError');
    }
    await _saveCurrentEvent();
    _preRoll.clear();
  }

  void _consume(Uint8List chunk) {
    if (!_observing || _paused || chunk.length < 2) return;
    final now = DateTime.now();
    _lastPcmAt = now;
    final sessionId = _observationSessionId;
    if (sessionId != null) {
      for (final epoch in _acoustics.consume(chunk, now)) {
        unawaited(_saveAcousticEpoch(sessionId, epoch));
      }
    }
    final samples = chunk.length ~/ 2;
    var sumSquares = 0.0;
    final data = ByteData.sublistView(chunk);
    for (var i = 0; i < samples; i++) {
      final sample = data.getInt16(i * 2, Endian.little) / 32768.0;
      sumSquares += sample * sample;
    }
    final rms = math.sqrt(sumSquares / samples);
    final loud = rms >= _rmsThreshold;

    if (_eventBytes == null && loud) {
      final preRollMicros = _preRoll.fold<int>(0, (total, part) => total + (part.length ~/ 2) * 1000000 ~/ _sampleRate);
      _eventStartedAt = now.subtract(Duration(microseconds: preRollMicros));
      _lastLoudAt = now;
      _eventBytes = BytesBuilder();
      for (final previous in _preRoll) { _eventBytes!.add(previous); }
      _eventBytes!.add(chunk);
      _preRoll.clear();
      return;
    }

    if (_eventBytes == null) {
      _preRoll.add(Uint8List.fromList(chunk));
      // Keep about one second of actual audio rather than five
      // platform-dependent stream chunks; preserve short cough onsets.
      var bytes = _preRoll.fold<int>(0, (sum, part) => sum + part.length);
      while (_preRoll.length > 1 && bytes - _preRoll.first.length >= _sampleRate * 2) {
        bytes -= _preRoll.removeAt(0).length;
      }
      return;
    }

    _eventBytes!.add(chunk);
    if (loud) _lastLoudAt = now;
    final eventDuration = now.difference(_eventStartedAt!);
    final silenceDuration = now.difference(_lastLoudAt!);
    if (silenceDuration >= _silenceToEnd || eventDuration >= _maxClip) {
      unawaited(_queueSave());
    }
  }

  Future<void> _saveAcousticEpoch(String sessionId, AcousticEpoch epoch) async {
    final task = SleepDatabase.instance.saveAcousticEpoch(sessionId, epoch.endedAt, epoch.features);
    _pendingSaves.add(task);
    try { await task; }
    catch (error) { debugPrint('Acoustic feature persistence failed: ${error.runtimeType}'); }
    finally { _pendingSaves.remove(task); }
  }

  Future<void> _queueSave() async {
    final task = _saveCurrentEvent();
    _pendingSaves.add(task);
    try { await task; } finally { _pendingSaves.remove(task); }
  }

  Future<void> _saveCurrentEvent() async {
    final builder = _eventBytes;
    final started = _eventStartedAt;
    final sessionAtCapture = _observationSessionId;
    if (builder == null || started == null) return;
    _eventBytes = null;
    _eventStartedAt = null;
    _lastLoudAt = null;
    final pcm = builder.takeBytes();
    if (pcm.length < (_sampleRate * 2)) return; // Ignore clips shorter than 1 second.

    String? path;
    var eventStored = false;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final audioDir = Directory(p.join(dir.path, 'audio_events'));
      await audioDir.create(recursive: true);
      final eventId = const Uuid().v4();
      path = p.join(audioDir.path, 'event_$eventId.wav');
      final wav = _wavFile(pcm, _sampleRate, 1, 16);
      await File(path).writeAsBytes(wav, flush: true);
      final sessionId = await SleepDatabase.instance.getSessionIdForTimestamp(started) ?? sessionAtCapture;
      await SleepDatabase.instance.saveAudioEvent(
        id: eventId, sessionId: sessionId, filePath: path,
        category: 'unknown', capturedAt: started,
        durationMs: (pcm.length / 2 / _sampleRate * 1000).round(),
      );
      eventStored = true;
      savedEventRevision.value++;

      // Classification and expiry notification are best-effort. If either
      // fails, preserve the already indexed clip for later review/backup.
      try {
        final classification = await SoundClassificationService.instance.classifyFile(path);
        if (classification.available) {
          await SleepDatabase.instance.updateAudioClassification(
            eventId, classification.category, classification.confidence);
        }
      } catch (error, stackTrace) {
        debugPrint('Audio classification failed for $eventId: $error\\n$stackTrace');
      }
      detectedEvents++;
      try {
        final allEvents = await SleepDatabase.instance.getAudioEvents();
        await NotificationService.instance.scheduleAudioExpiry(
          allEvents.map((row) => DateTime.parse(row['expires_at']! as String)));
      } catch (error, stackTrace) {
        debugPrint('Audio expiry notification scheduling failed: $error\\n$stackTrace');
      }
    } catch (error, stackTrace) {
      debugPrint('Saving audio event failed: $error\\n$stackTrace');
      // Avoid leaving an unindexed audio file if the database insert failed.
      if (!eventStored && path != null) {
        try {
          final file = File(path);
          if (await file.exists()) await file.delete();
        } catch (cleanupError) {
          debugPrint('Orphan audio cleanup failed: $cleanupError');
        }
      }
    }
  }

  Uint8List _wavFile(Uint8List pcm, int sampleRate, int channels, int bitsPerSample) {
    final header = ByteData(44);
    final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    final blockAlign = channels * bitsPerSample ~/ 8;
    void textAt(int offset, String value) { for (var i = 0; i < value.length; i++) { header.setUint8(offset + i, value.codeUnitAt(i)); } }
    textAt(0, 'RIFF'); header.setUint32(4, 36 + pcm.length, Endian.little); textAt(8, 'WAVE');
    textAt(12, 'fmt '); header.setUint32(16, 16, Endian.little); header.setUint16(20, 1, Endian.little);
    header.setUint16(22, channels, Endian.little); header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little); header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little); textAt(36, 'data'); header.setUint32(40, pcm.length, Endian.little);
    return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm]);
  }

  Future<void> pauseObservation() async {
    if (!_observing || _paused) return;
    _paused = true;
    _lastPcmAt = null;
    _acoustics.reset();
    _preRoll.clear();
    paused.value = true;
    await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'true');
    try {
      await _recorder.pause();
      if (_eventBytes != null) await _saveCurrentEvent();
    } catch (error) {
      // Keep UI, in-memory state and persisted privacy state aligned if the
      // native pause request fails and observation continues.
      _paused = false;
      paused.value = false;
      await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'false');
      rethrow;
    }
  }

  Future<void> resumeObservation() async {
    if (!_observing) {
      // The app process may have been terminated while the user had paused.
      // Resume only after an explicit tap in the UI.
      if (await SleepDatabase.instance.getAppMetadata('audio_observation_user_paused') == 'true') {
        await startObservation();
        return;
      }
      return;
    }
    if (!_paused) return;
    await _recorder.resume();
    _lastPcmAt = null;
    _acoustics.reset();
    _paused = false;
    paused.value = false;
    await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'false');
    _preRoll.clear();
  }

  Future<void> stopObservation() async {
    _lastPcmAt = null;
    if (!_observing) {
      _paused = false;
      paused.value = false;
      _observationSessionId = null;
      await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'false');
      await Future.wait(_pendingSaves.toList());
      return;
    }
    _observing = false;
    observing.value = false;
    _paused = false;
    paused.value = false;
    await SleepDatabase.instance.setAppMetadata('audio_observation_user_paused', 'false');
    await _subscription?.cancel();
    _subscription = null;
    try { await _recorder.stop(); } catch (_) {}
    if (_eventBytes != null) await _saveCurrentEvent();
    await Future.wait(_pendingSaves.toList());
    _observationSessionId = null;
    _acoustics.reset();
    _preRoll.clear();
  }

  Future<void> dispose() async {
    await stopObservation();
    await _recorder.dispose();
  }
}

