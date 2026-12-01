import 'dart:convert';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

const morningQuestions = <(String, String, String, String)>[
  ('sleepQuality', 'Как ты спала?', 'Плохо', 'Отлично'),
  ('wellbeing', 'Насколько ты отдохнула?', 'Совсем нет', 'Полностью'),
  ('sleepiness', 'Насколько хочется спать?', 'Не хочется', 'Очень сильно'),
  ('wakeEase', 'Легко ли было проснуться?', 'Очень трудно', 'Легко'),
  ('mood', 'Какое у тебя настроение?', 'Плохое', 'Прекрасное'),
  ('overallFeeling', 'Как ты оцениваешь самочувствие?', 'Плохое', 'Отличное'),
];

int? morningScore(Object? value) => value is int && value >= 1 && value <= 5 ? value : null;

Map<String, dynamic> morningAnswers(Map<String, Object?>? report) {
  try {
    final raw = report?['answers_json'];
    final decoded = raw is String ? jsonDecode(raw) : null;
    return decoded is Map<String, dynamic> ? Map.of(decoded) : {};
  } catch (_) { return {}; }
}

class MorningReportResult {
  const MorningReportResult(this.answers);
  final Map<String, dynamic> answers;
  int? get quality => morningScore(answers['sleepQuality']);
  int? get wellbeing => morningScore(answers['wellbeing']);
  String get json => jsonEncode(answers);
}

Future<MorningReportResult?> showMorningReportEditor(BuildContext context,
    {Map<String, Object?>? existing, int? previousRating}) =>
  showDialog<MorningReportResult>(context: context,
    builder: (_) => _MorningReportEditor(existing: existing, previousRating: previousRating));

class _MorningReportEditor extends StatefulWidget {
  const _MorningReportEditor({this.existing, this.previousRating});
  final Map<String, Object?>? existing;
  final int? previousRating;
  @override
  State<_MorningReportEditor> createState() => _MorningReportEditorState();
}

class _MorningReportEditorState extends State<_MorningReportEditor> {
  late final Map<String, dynamic> _old = morningAnswers(widget.existing);
  late final Map<String, int?> _scores = {
    for (final q in morningQuestions) q.$1: morningScore(_old[q.$1]),
    'sleepQuality': morningScore(widget.existing?['sleep_quality']) ?? morningScore(_old['sleepQuality']),
    'wellbeing': morningScore(widget.existing?['wellbeing']) ?? morningScore(_old['wellbeing']) ?? morningScore(widget.previousRating),
  };
  late final _comment = TextEditingController(text: _old['comment'] is String ? _old['comment'] as String : '');
  @override
  void dispose() { _comment.dispose(); super.dispose(); }

  void _save() {
    final answers = Map<String, dynamic>.of(_old);
    for (final q in morningQuestions) {
      final score = _scores[q.$1];
      if (score == null) { answers.remove(q.$1); } else { answers[q.$1] = score; }
    }
    answers['comment'] = _comment.text.trim();
    answers['skipped'] = false;
    Navigator.pop(context, MorningReportResult(answers));
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF344367), Color(0xFF202B4A), Color(0xFF403456)]),
        border: Border.all(color: const Color(0x88D8C4FF)),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: Text('Утренний отчёт', style: Theme.of(context).textTheme.titleLarge)),
            IconButton(tooltip: 'Отмена', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ]),
          const Text('Как прошло твоё утро?', style: TextStyle(color: AppTheme.muted)),
          const SizedBox(height: 8),
          Flexible(child: ListView(shrinkWrap: true, children: [
            for (final q in morningQuestions) ...[
              DecoratedBox(decoration: BoxDecoration(color: const Color(0x253F4B77),
                borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x33D8C4FF))),
                child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(q.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      for (var n = 1; n <= 5; n++) Flexible(child: Semantics(
                        selected: _scores[q.$1] == n, label: '${q.$2}: $n из 5',
                        child: InkWell(key: ValueKey('morning-${q.$1}-$n'),
                          customBorder: const CircleBorder(), onTap: () => setState(() {
                            _scores[q.$1] = _scores[q.$1] == n ? null : n;
                          }),
                          child: Container(width: 44, height: 44, alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle,
                              color: _scores[q.$1] == n ? AppTheme.teal : const Color(0x334D527D),
                              border: Border.all(color: const Color(0x88D8C4FF))),
                            child: Text('$n', style: TextStyle(fontWeight: FontWeight.w600,
                              color: _scores[q.$1] == n ? const Color(0xFF211731) : Colors.white))),
                        ),
                      )),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: Text(q.$3, style: const TextStyle(color: AppTheme.muted, fontSize: 11))),
                      Expanded(child: Text(q.$4, textAlign: TextAlign.end, style: const TextStyle(color: AppTheme.muted, fontSize: 11))),
                    ]),
                  ],
                ))),
              const SizedBox(height: 10),
            ],
            TextField(controller: _comment, minLines: 1, maxLines: 3,
              decoration: const InputDecoration(labelText: 'Комментарий (необязательно)')),
            const SizedBox(height: 8),
            const Text('Можно оставить любой вопрос без ответа. Оценки субъективны.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
          ])),
          const SizedBox(height: 12),
          FilledButton(onPressed: _scores.values.any((v) => v != null) || _comment.text.trim().isNotEmpty ? _save : null,
            child: const Text('Сохранить отчёт')),
          TextButton(onPressed: () => Navigator.pop(context, const MorningReportResult({'skipped': true})), child: const Text('Пропустить')),
        ],
      )),
    ),
  );

  @override
  void initState() {
    super.initState();
    _comment.addListener(_commentChanged);
  }
  void _commentChanged() { if (mounted) setState(() {}); }
}

class MorningRatingRow extends StatelessWidget {
  const MorningRatingRow({super.key, required this.label, required this.value});
  final String label;
  final int? value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
    Expanded(child: Text(label)),
    if (value == null) const Text('—', style: TextStyle(color: AppTheme.muted))
    else ...[
      for (var n = 1; n <= 5; n++) Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Container(
        width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle,
          color: n <= value! ? AppTheme.teal : const Color(0x556B7297)))),
      const SizedBox(width: 6), Text('$value/5'),
    ],
  ]));
}
