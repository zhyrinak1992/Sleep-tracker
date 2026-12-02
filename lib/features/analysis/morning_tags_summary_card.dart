import 'package:flutter/material.dart';
import '../../models/morning_report_tags.dart';
import '../../theme/app_theme.dart';
import '../../widgets/section_card.dart';
import '../diary/morning_report_observations.dart';

class MorningTagsSummaryCard extends StatelessWidget {
  const MorningTagsSummaryCard({super.key, required this.reportsFuture,
    required this.currentIds, required this.previousIds});
  final Future<Map<String, Map<String, Object?>>> reportsFuture;
  final List<String> currentIds, previousIds;

  @override
  Widget build(BuildContext context) => SectionCard(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Особенности сна', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      FutureBuilder<Map<String, Map<String, Object?>>>(future: reportsFuture, builder: (context, state) {
        if (state.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
        if (state.hasError) return const Text('Не удалось загрузить отметки.');
        final reports = state.data ?? const {};
        final counts = morningTagCounts(currentIds, reports);
        final previous = morningTagCounts(previousIds, reports);
        final keys = {...counts.keys, ...previous.keys}.toList()
          ..sort((a,b) => (counts[b]?.$2 ?? 0).compareTo(counts[a]?.$2 ?? 0));
        if (keys.isEmpty) return const Text('За эти периоды сохранённых утренних отметок нет.',
          style: TextStyle(color: AppTheme.muted));
        final maxCount = keys.fold<int>(1, (m,k) {
          final c = counts[k]?.$2 ?? 0;
          final p = previous[k]?.$2 ?? 0;
          return c > m ? (c > p ? c : p) : (p > m ? p : m);
        });
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Количество ночей с сохранённой отметкой · текущий / предыдущий период',
            style: TextStyle(color: AppTheme.muted, fontSize: 12)),
          for (final key in keys) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text((counts[key] ?? previous[key]!).$1)),
              Text('${counts[key]?.$2 ?? 0} / ${previous[key]?.$2 ?? 0}'),
            ]),
            const SizedBox(height: 5),
            LinearProgressIndicator(value: (counts[key]?.$2 ?? 0)/maxCount,
              color: morningTagColor((counts[key] ?? previous[key]!).$1),
              backgroundColor: const Color(0x334D527D), minHeight: 6),
          ],
          const SizedBox(height: 8),
          const Text('Ноль означает отсутствие сохранённой отметки, а не подтверждённое отсутствие симптома.',
            style: TextStyle(color: AppTheme.muted, fontSize: 11)),
        ]);
      }),
    ]));
}
