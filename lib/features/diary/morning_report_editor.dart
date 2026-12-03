import 'dart:convert';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../theme/weather_glass_palette.dart';
import '../../models/morning_report_tags.dart';

const morningQuestions = <(String, String, String, String)>[
  ('sleepQuality', 'Как ты спала?', 'Плохо', 'Отлично'),
  ('wellbeing', 'Насколько ты отдохнула?', 'Совсем нет', 'Полностью'),
  ('sleepiness', 'Насколько хочется спать?', 'Не хочется', 'Очень сильно'),
  ('wakeEase', 'Легко ли было проснуться?', 'Очень трудно', 'Легко'),
  ('mood', 'Какое у тебя настроение?', 'Плохое', 'Прекрасное'),
  ('overallFeeling', 'Как ты оцениваешь самочувствие?', 'Плохое', 'Отличное'),
];

int? morningScore(Object? value) => value is int && value >= 1 && value <= 5 ? value : null;

Map<String, dynamic> morningAnswers(Map<String, Object?>? report) =>
    decodeMorningAnswers(report);

class MorningReportResult {
  const MorningReportResult(this.answers);
  final Map<String, dynamic> answers;
  int? get quality => morningScore(answers['sleepQuality']);
  int? get wellbeing => morningScore(answers['wellbeing']);
  String get json => jsonEncode(answers);
}

Future<MorningReportResult?> showMorningReportEditor(BuildContext context,
    {Map<String, Object?>? existing, int? previousRating, List<String> savedTags = const []}) =>
  showDialog<MorningReportResult>(context: context,
    builder: (_) => _MorningReportEditor(existing: existing, previousRating: previousRating, savedTags: savedTags));

class _MorningReportEditor extends StatefulWidget {
  const _MorningReportEditor({this.existing, this.previousRating, required this.savedTags});
  final List<String> savedTags;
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
  late final _dream = TextEditingController(text: dreamFromAnswers(_old));
  final _tagInput = TextEditingController();
  late final _availableTags = <String, String>{
    for (final tag in distinctMorningTags([...widget.savedTags, ...morningTagsFromAnswers(_old)]))
      morningTagKey(tag): tag,
  };
  late final _selectedTags = morningTagsFromAnswers(_old).map(morningTagKey).toSet();
  bool get _hasContent => _scores.values.any((v) => v != null) ||
    _comment.text.trim().isNotEmpty || _dream.text.trim().isNotEmpty ||
    _selectedTags.isNotEmpty || _tagInput.text.trim().isNotEmpty ||
    morningTagsFromAnswers(_old).isNotEmpty || dreamFromAnswers(_old).isNotEmpty;

  void _addTag() {
    final label = normalizeMorningTag(_tagInput.text);
    if (label.isEmpty) return;
    final key = morningTagKey(label);
    setState(() {
      _availableTags.putIfAbsent(key, () => label);
      _selectedTags.add(key);
      _tagInput.clear();
    });
  }

  @override
  void dispose() {
    _comment.dispose(); _dream.dispose(); _tagInput.dispose(); super.dispose();
  }

  void _save() {
    _addTag();
    final answers = Map<String, dynamic>.of(_old);
    for (final q in morningQuestions) {
      final score = _scores[q.$1];
      if (score == null) { answers.remove(q.$1); } else { answers[q.$1] = score; }
    }
    answers['comment'] = _comment.text.trim();
    answers['dream'] = _dream.text.trim();
    answers['morningTags'] = [for (final key in _selectedTags) _availableTags[key]!];
    answers['skipped'] = false;
    Navigator.pop(context, MorningReportResult(answers));
  }

  @override
  Widget build(BuildContext context) {
    final palette = WeatherGlassPalette.of(context);
    return Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: palette.opaqueGradient,
        border: Border.all(color: palette.border),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: Text('Утренний отчёт', style: Theme.of(context).textTheme.titleLarge)),
            IconButton(tooltip: 'Отмена', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ]),
          const Text('Как прошло твоё утро?', style: TextStyle(color: AppTheme.chromeMuted)),
          const SizedBox(height: 8),
          Flexible(child: ListView(shrinkWrap: true, children: [
            for (final q in morningQuestions) ...[
              DecoratedBox(decoration: BoxDecoration(gradient: palette.insetGradient,
                borderRadius: BorderRadius.circular(16), border: Border.all(color: palette.border.withValues(alpha: .28))),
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
                              color: _scores[q.$1] == n ? palette.accent : palette.top.withValues(alpha: .25),
                              border: Border.all(color: palette.border)),
                            child: Text('$n', style: TextStyle(fontWeight: FontWeight.w600,
                              color: _scores[q.$1] == n ? palette.solid : Colors.white))),
                        ),
                      )),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: Text(q.$3, style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11))),
                      Expanded(child: Text(q.$4, textAlign: TextAlign.end, style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11))),
                    ]),
                  ],
                ))),
              const SizedBox(height: 10),
            ],
            const Text('Особенности этой ночи', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: TextField(key: const ValueKey('morning-tag-input'),
                controller: _tagInput, maxLength: 80, textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addTag(), decoration: const InputDecoration(
                  labelText: 'Своя отметка', counterText: ''))),
              IconButton(tooltip: 'Добавить отметку', onPressed: _tagInput.text.trim().isEmpty ? null : _addTag,
                icon: const Icon(Icons.add_circle_outline)),
            ]),
            const SizedBox(height: 5),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final entry in _availableTags.entries)
                FilterChip(label: Text(entry.value), selected: _selectedTags.contains(entry.key),
                  onSelected: (selected) => setState(() {
                    if (selected) { _selectedTags.add(entry.key); } else { _selectedTags.remove(entry.key); }
                  })),
            ]),
            const Text('Сохранённые отметки можно выбирать снова. Они не проставляются автоматически.',
              style: TextStyle(color: AppTheme.chromeMuted, fontSize: 11)),
            const SizedBox(height: 14),
            TextField(key: const ValueKey('morning-dream'), controller: _dream, minLines: 2, maxLines: 5,
              decoration: const InputDecoration(labelText: 'Что снилось? (необязательно)')),
            const SizedBox(height: 12),
            TextField(controller: _comment, minLines: 1, maxLines: 3,
              decoration: const InputDecoration(labelText: 'Комментарий (необязательно)')),
            const SizedBox(height: 8),
            const Text('Можно оставить любой вопрос без ответа. Оценки субъективны.', style: TextStyle(color: AppTheme.chromeMuted, fontSize: 11)),
          ])),
          const SizedBox(height: 12),
          FilledButton(onPressed: _hasContent ? _save : null,
            child: const Text('Сохранить отчёт')),
          TextButton(onPressed: () => Navigator.pop(context,
            MorningReportResult({
              'skipped': true,
              if (_old.containsKey('morningTags')) 'morningTags': morningTagsFromAnswers(_old),
              if (_old.containsKey('dream')) 'dream': dreamFromAnswers(_old),
              if (_old.containsKey('comment')) 'comment': _old['comment'],
            })), child: const Text('Пропустить')),
        ],
      )),
    ),
  );
  }

  @override
  void initState() {
    super.initState();
    _comment.addListener(_commentChanged);
    _dream.addListener(_commentChanged);
    _tagInput.addListener(_commentChanged);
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
    if (value == null) const Text('—', style: TextStyle(color: AppTheme.chromeMuted))
    else ...[
      for (var n = 1; n <= 5; n++) Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Container(
        width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle,
          color: n <= value! ? AppTheme.chromeAccent : const Color(0x55CDB49F)))),
      const SizedBox(width: 6), Text('$value/5'),
    ],
  ]));
}
