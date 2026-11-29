import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/home_environment_card.dart';

void main() {
  testWidgets('four readings stay on one row at a narrow width', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: 280,
        child: HomeEnvironmentStrip(
          phaseIndex: 5,
          outsideTemperature: -2.8,
          roomHumidity: 45,
          roomTemperature: 21.3,
        ),
      ))),
    ));
    final readings = ['Убывающая', '-2.8°C', '45%', '21.3°C'];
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
