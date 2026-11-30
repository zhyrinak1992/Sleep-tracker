import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'sleep_database.dart';

/// iOS can change an app container's absolute path on an update. Recover
/// only the same file name under our own audio_events directory.
Future<String?> resolveAudioEventPath(String? stored, {Directory? documents}) async {
  if (stored == null || stored.isEmpty) return null;
  try {
    if (await File(stored).exists()) return stored;
    if (p.basename(p.dirname(stored)) != 'audio_events') return null;
    final docs = documents ?? await getApplicationDocumentsDirectory();
    final candidate = p.join(docs.path, 'audio_events', p.basename(stored));
    return await File(candidate).exists() ? candidate : null;
  } catch (_) { return null; }
}

Future<void> repairAudioEventPaths(SleepDatabase database) async {
  final events = await database.getAudioEvents();
  for (final event in events) {
    final old = event['file_path'] as String?;
    if (old == null) continue;
    final path = await resolveAudioEventPath(old);
    if (path != null && path != old) await database.updateAudioFilePath(event['id'] as String, path);
  }
}
