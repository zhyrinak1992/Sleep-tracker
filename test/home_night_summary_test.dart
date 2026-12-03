import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sleep_tracker/features/home/home_night_summary.dart';
import 'package:sleep_tracker/features/home/bedtime_orb.dart';

void main() {
  test('phase percentages exclude unknown sleep and round to 100', () {
    final minutes = {'Бодрствование': 1, 'REM': 1, 'Глубокий': 1, 'Основной': 0, 'Сон без уточнения': 99};
    expect(classifiedPhaseMinutes(minutes).length, 4);
    final shares = phasePercentages(minutes);
    expect(shares.values.fold<int>(0, (a, b) => a + b), 100);
    expect(shares['Основной'], 0);
    expect(phasePercentages({'Сон без уточнения': 30}), isEmpty);
  });

  testWidgets('phase info opens a centered dialog and preserves missing values', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LatestNightSummary(
      loading: false, date: DateTime(2026, 11, 30), isOpen: false, sleepDuration: '7 ч',
      inBed: '8 ч', onset: '23:00', wake: '07:00', events: '2', rating: '—',
      phaseMinutes: const {'REM': 60, 'Основной': 120, 'Сон без уточнения': 30},
    ))));
    expect(find.byKey(const ValueKey('sleep-phase-semicircle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sleep-phase-info')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('Бодрствование'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('audio row opens the selected night', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LatestNightSummary(
      loading: false, date: DateTime(2026, 11, 30), isOpen: false, sleepDuration: '7 ч',
      inBed: '8 ч', onset: '23:00', wake: '07:00', events: '2', rating: '—', onAudioEvents: () => taps++,
    ))));
    await tester.tap(find.byKey(const ValueKey('latest-night-audio')));
    expect(taps, 1);
  });

  setUpAll(() async => initializeDateFormatting('ru'));

  testWidgets('summary uses real values, missing data and report actions', (tester) async {
    var morning = 0;
    var details = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LatestNightSummary(
      loading: false, date: DateTime(2026, 11, 29, 12, 46), isOpen: false,
      sleepDuration: '—', inBed: '0 ч 21 мин', onset: '—', wake: '—',
      events: '31', rating: '—', onMorningReport: () => morning++,
      onDetails: () => details++,
    ))));
    expect(find.byKey(const ValueKey('latest-night-glass')), findsOneWidget);
    expect(find.text('29 ноября, 12:46'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('31'), findsOneWidget);
    expect(find.text('Нет данных о фазах сна'), findsOneWidget);
    expect(find.byKey(const ValueKey('sleep-phase-semicircle')), findsNothing);
    expect(find.byKey(const ValueKey('sleep-phase-info')), findsOneWidget);
    await tester.tap(find.text('Заполнить утренний отчёт'));
    await tester.tap(find.text('Подробный отчёт'));
    expect(morning, 1);
    expect(details, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('orb is a circular start button and respects reduced motion', (tester) async {
    var starts = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: BedtimeOrb(onPressed: () => starts++),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Готовы ко сну?'), findsNothing);
    expect(find.text('Ложусь спать'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    final sphere = find.byKey(const ValueKey('bedtime-liquid-glass-sphere'));
    expect(sphere, findsOneWidget);
    final button = find.byKey(const ValueKey('bedtime-orb-button'));
    final size = tester.getSize(sphere);
    expect(size.width, size.height);
    await tester.tap(button);
    expect(starts, 1);
    await tester.tap(find.text('Ложусь спать'));
    expect(starts, 2);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('orb cannot start while its callback is disabled', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: BedtimeOrb(onPressed: null),
    ))));
    final ink = tester.widget<InkWell>(find.byKey(const ValueKey('bedtime-orb-button')));
    expect(ink.onTap, isNull);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
