import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/models/morning_report_tags.dart';
import 'package:sleep_tracker/features/diary/morning_report_editor.dart';

void main() {
  test('normalizes duplicates and counts each selected night once', () {
    Map<String,Object?> report(List<String> labels) => {'answers_json':jsonEncode({'morningTags':labels})};
    final reports = {'a':report(['Тест',' тест ']), 'b':report(['ТЕСТ','Другое']), 'c':report(['Другое'])};
    final result = morningTagCounts(['a','a','b','missing'],reports);
    expect(result['тест']?.$2,2);
    expect(result['другое']?.$2,1);
    expect(morningTagsFromReport(null),isEmpty);
    expect(dreamFromAnswers({'dream':'  Сюжет  '}),'Сюжет');
  });
  testWidgets('saved tags not selected automatically; dream and tag can save without ratings', (tester) async {
    MorningReportResult? result;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(ctx) =>
      TextButton(onPressed:() async {result=await showMorningReportEditor(ctx,savedTags:['Тест']);},child:const Text('open'))))));
    await tester.tap(find.text('open')); await tester.pumpAndSettle();
    final list=find.byType(ListView);
    final chip=find.widgetWithText(FilterChip,'Тест');
    await tester.scrollUntilVisible(chip,220,scrollable:find.descendant(of:list,matching:find.byType(Scrollable)).first);
    expect(tester.widget<FilterChip>(chip).selected,isFalse);
    await tester.tap(chip); await tester.pump();
    final dream=find.byKey(const ValueKey('morning-dream'));
    await tester.scrollUntilVisible(dream,150,scrollable:find.descendant(of:list,matching:find.byType(Scrollable)).first);
    await tester.enterText(dream,'Сюжет'); await tester.pump();
    await tester.tap(find.text('Сохранить отчёт')); await tester.pumpAndSettle();
    expect(result?.answers['dream'],'Сюжет');
    expect(result?.answers['morningTags'],['Тест']);
    expect(result?.quality,isNull);
  });
}
