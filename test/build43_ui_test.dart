import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/diary/morning_report_editor.dart';
import 'package:sleep_tracker/features/diary/night_overview_card.dart';
import 'package:sleep_tracker/features/home/weather_route_backdrop.dart';
import 'package:sleep_tracker/models/sleep_session.dart';

void main() {
  testWidgets('morning answers are optional, buttons replace sliders, save selected value', (tester) async {
    MorningReportResult? result;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (ctx) =>
      TextButton(onPressed: () async { result = await showMorningReportEditor(ctx); }, child: const Text('open'))))));
    await tester.tap(find.text('open')); await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Сохранить отчёт')).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('morning-sleepQuality-4')));
    await tester.pump();
    await tester.tap(find.text('Сохранить отчёт')); await tester.pumpAndSettle();
    expect(result?.quality, 4);
    expect(result?.wellbeing, isNull);
    expect(result?.answers.containsKey('mood'), isFalse);
  });
  test('phase chart skips unknown gaps and prioritizes actual awake intervals', () {
    final start = DateTime.utc(2026,12,1);
    final end = start.add(const Duration(hours: 1));
    final session = SleepSession(id: 'n', startedAt: start, endedAt: end);
    Map<String,Object?> stage(String s, int a, int b) => {'stage':s,
      'started_at':start.add(Duration(minutes:a)).toIso8601String(),
      'ended_at':start.add(Duration(minutes:b)).toIso8601String()};
    final segments = nightPhaseSegments(session, [stage('core',0,20),stage('awake',5,10),stage('unknown',20,60)]);
    expect(segments.map((x)=>x.phase), [2,0,2]);
    expect(segments.last.end, start.add(const Duration(minutes:20)));
    expect(nightPhaseSegments(session, []), isEmpty);
  });
  test('audio route uses no overlapping transition', () {
    final route = WeatherImmediateRoute<void>(builder: (_) => const SizedBox());
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    expect(route.opaque, isTrue);
  });
}
