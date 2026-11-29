import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sleep_tracker/features/home/home_night_summary.dart';

void main() {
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
    expect(find.text('29 ноября, 12:46'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('31'), findsOneWidget);
    expect(find.text('Нет достоверных данных'), findsNothing);
    await tester.tap(find.text('Заполнить утренний отчёт'));
    await tester.tap(find.text('Подробный отчёт'));
    expect(morning, 1);
    expect(details, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bedtime illustration respects reduced motion and disposes', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: BedtimeIllustration(),
    ))));
    await tester.pumpAndSettle();
    expect(find.byType(BedtimeIllustration), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
