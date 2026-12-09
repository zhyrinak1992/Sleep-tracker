import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/analysis/analysis_navigation.dart';

void main() {
  testWidgets('analysis opens a group and then its detail without exposing all data on overview',(tester) async {
    final groups=['Режим сна','Динамика и сравнения','Что влияет на мой сон','Звуки ночи','Моя потребность во сне','Отчёты'];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ListView(children:[
      AnalysisOverviewMetrics(duration:'2 мин',durationDetail:'2 завершённые ночи',
        rating:'—',ratingDetail:'Нет оценок',onTap:(){}),
      AnalysisSectionMenu(items:[for(final group in groups) AnalysisMenuItem(title:group,subtitle:'Подробнее',
        icon:Icons.insights,builder:(_)=>AnalysisDetailPage(title:group,periodLabel:'7–13 дек.',children:[
          AnalysisSectionMenu(items:[AnalysisMenuItem(title:'Детальный показатель',subtitle:'Подробности',
            icon:Icons.info_outline,builder:(_)=>const AnalysisDetailPage(title:'Детальный показатель',
              periodLabel:'7–13 дек.',children:[Text('Сохранённые данные')]))]),
        ]))]),
    ]))));
    expect(find.text('Детальный показатель'),findsNothing);
    expect(find.text('Сохранённые данные'),findsNothing);
    await tester.ensureVisible(find.text('Режим сна'));
    await tester.tap(find.text('Режим сна'));
    await tester.pumpAndSettle();
    expect(find.text('Выбранный период: 7–13 дек.'),findsOneWidget);
    await tester.tap(find.text('Детальный показатель'));
    await tester.pumpAndSettle();
    expect(find.text('Сохранённые данные'),findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Детальный показатель'),findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2 мин'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
  testWidgets('technical explanation is available on tap; large text and small screen stay scrollable',(tester) async {
    await tester.binding.setSurfaceSize(const Size(320,568));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(builder:(ctx,child)=>MediaQuery(
      data:MediaQuery.of(ctx).copyWith(textScaler:TextScaler.linear(1.6)),child:child!),
      home:Scaffold(body:ListView(children:[
        AnalysisOverviewMetrics(duration:'—',durationDetail:'Нет завершённых ночей',
          rating:'—',ratingDetail:'Нет оценок',onTap:(){}),
        const AnalysisInfo(title:'Как рассчитано',message:'Полное техническое пояснение'),
      ]))));
    expect(find.text('Полное техническое пояснение'),findsNothing);
    await tester.ensureVisible(find.text('Как рассчитано'));
    await tester.tap(find.text('Как рассчитано'));
    await tester.pumpAndSettle();
    expect(find.text('Полное техническое пояснение'),findsOneWidget);
    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);
  });
}
