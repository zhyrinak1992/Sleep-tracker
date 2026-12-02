import 'dart:convert';

String normalizeMorningTag(String value) => value.trim().replaceAll(RegExp(r'\s+'), ' ');
String morningTagKey(String value) => normalizeMorningTag(value).toLowerCase();

List<String> distinctMorningTags(Iterable<String> values) {
  final tags = <String, String>{};
  for (final value in values) {
    final label = normalizeMorningTag(value);
    if (label.isNotEmpty) tags.putIfAbsent(morningTagKey(label), () => label);
  }
  return List.unmodifiable(tags.values);
}

Map<String, dynamic> decodeMorningAnswers(Map<String, Object?>? report) {
  try {
    final raw = report?['answers_json'];
    final decoded = raw is String ? jsonDecode(raw) : null;
    return decoded is Map<String, dynamic> ? Map.of(decoded) : {};
  } catch (_) { return {}; }
}

List<String> morningTagsFromAnswers(Map<String, dynamic> answers) {
  final raw = answers['morningTags'];
  return raw is List ? distinctMorningTags(raw.whereType<String>()) : const [];
}

List<String> morningTagsFromReport(Map<String, Object?>? report) =>
    morningTagsFromAnswers(decodeMorningAnswers(report));

String dreamFromAnswers(Map<String, dynamic> answers) =>
    answers['dream'] is String ? (answers['dream'] as String).trim() : '';

/// Counts distinct session IDs per normalized label. No missing report is
/// interpreted as absence of a symptom; zero is a count of saved marks only.
Map<String, (String, int)> morningTagCounts(Iterable<String> sessionIds,
    Map<String, Map<String, Object?>> reports) {
  final counts = <String, (String, int)>{};
  for (final id in sessionIds.toSet()) {
    for (final label in morningTagsFromReport(reports[id])) {
      final key = morningTagKey(label);
      final previous = counts[key];
      counts[key] = (previous?.$1 ?? label, (previous?.$2 ?? 0) + 1);
    }
  }
  return counts;
}
