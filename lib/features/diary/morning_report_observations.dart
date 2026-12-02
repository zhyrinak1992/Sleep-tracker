import 'package:flutter/material.dart';
import '../../models/morning_report_tags.dart';
import '../../theme/app_theme.dart';

Color morningTagColor(String label) {
  const palette = [Color(0xFFD8A5F1), Color(0xFF91BFE9), Color(0xFF84CABF),
    Color(0xFFE7AFCC), Color(0xFFE6BC70), Color(0xFFB5A4EB)];
  var hash = 0;
  for (final code in morningTagKey(label).codeUnits) {
    hash = (hash * 31 + code) % palette.length;
  }
  return palette[hash];
}

class MorningTagLabels extends StatelessWidget {
  const MorningTagLabels({super.key, required this.tags});
  final List<String> tags;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 4, children: [
    for (final tag in tags)
      Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
          color: morningTagColor(tag).withValues(alpha: .13),
          border: Border.all(color: morningTagColor(tag).withValues(alpha: .55))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle, size: 7, color: morningTagColor(tag)),
          const SizedBox(width: 5),
          Flexible(child: Text(tag, style: const TextStyle(fontSize: 12))),
        ])),
  ]);
}

class MorningReportObservations extends StatelessWidget {
  const MorningReportObservations({super.key, required this.answers});
  final Map<String, dynamic> answers;
  @override
  Widget build(BuildContext context) {
    final tags = morningTagsFromAnswers(answers);
    final dream = dreamFromAnswers(answers);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (tags.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('Особенности ночи', style: TextStyle(color: AppTheme.muted)),
        const SizedBox(height: 5), MorningTagLabels(tags: tags),
      ],
      if (dream.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Что снилось?', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4), Text(dream),
      ],
    ]);
  }
}
