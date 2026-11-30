import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/home_environment_card.dart';
import 'package:sleep_tracker/data/appearance_settings.dart';

void main() {
  testWidgets('four readings stay on one row at a narrow width', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: 280,
        child: HomeEnvironmentStrip(
          phaseIndex: 5,
          metrics: [HomeMetric.moon, HomeMetric.temperature, HomeMetric.humidity, HomeMetric.sunrise],
          values: {HomeMetric.temperature: '-2.8°C', HomeMetric.humidity: '45%', HomeMetric.sunrise: '08:24'},
        ),
      ))),
    ));
    final readings = ['Убывающая', '-2.8°C', '45%', '08:24'];
    final positions = readings.map((text) => tester.getCenter(find.text(text))).toList();
    for (var i = 1; i < positions.length; i++) {
      expect(positions[i].dy, closeTo(positions.first.dy, 2));
      expect(positions[i].dx, greaterThan(positions[i - 1].dx));
    }
    expect(find.text('СЕЙЧАС ВОКРУГ ВАС'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing readings stay missing and refresh remains available', (tester) async {
    var refreshes = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: HomeEnvironmentStrip(phaseIndex: 0, onRefresh: () => refreshes++),
    )));
    expect(find.text('—'), findsNWidgets(3));
    await tester.tap(find.byKey(const ValueKey('environment-strip-row')));
    expect(refreshes, 1);
  });

  testWidgets('all eight phases select their own icon and label', (tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: HomeEnvironmentStrip(phaseIndex: i),
      )));
      expect(find.byKey(ValueKey('moon-phase-$i')), findsOneWidget);
      expect(find.text(HomeEnvironmentStrip.shortPhases[i]), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
