import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/home_night_summary.dart';
import 'package:sleep_tracker/widgets/night_glass_style.dart';
import 'package:sleep_tracker/widgets/section_card.dart';

void main() {
  testWidgets('shared card matches the approved Latest Night glass surface', (tester) async {
    const cardKey = ValueKey('section-card');
    const padding = EdgeInsets.fromLTRB(12, 14, 16, 18);
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [
      const LatestNightSummary(loading: false, date: null, isOpen: false,
        sleepDuration: '—', inBed: '—', onset: '—', wake: '—',
        events: '—', rating: '—'),
      SectionCard(key: cardKey, padding: padding,
        child: TextButton(onPressed: () => taps++, child: const Text('Проверка'))),
    ]))));
    final reference = tester.widget<Container>(find.byKey(const ValueKey('latest-night-glass')));
    final containers = tester.widgetList<Container>(find.descendant(
      of: find.byKey(cardKey), matching: find.byType(Container)));
    final surface = containers.singleWhere((c) => c.decoration is BoxDecoration);
    final decoration = surface.decoration! as BoxDecoration;
    final referenceDecoration = reference.decoration! as BoxDecoration;
    expect(decoration.gradient, referenceDecoration.gradient);
    expect(decoration.border, referenceDecoration.border);
    expect(decoration.borderRadius, BorderRadius.circular(24));
    expect(surface.padding, padding);
    expect((decoration.gradient! as LinearGradient).colors,
      const [Color(0x90404B83), Color(0xA01C234B), Color(0x904C3D7E)]);
    expect(NightGlassStyle.blurSigma, 8);
    final blur = find.descendant(of: find.byKey(cardKey), matching: find.byType(BackdropFilter));
    expect(blur, findsOneWidget);
    expect(tester.widget<BackdropFilter>(blur).filter.toString(), NightGlassStyle.filter.toString());
    await tester.tap(find.text('Проверка'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('explicit opaque card retains old background and no blur', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SectionCard(
      translucent: false, child: Text('Непрозрачная карточка')))));
    expect(find.byType(BackdropFilter), findsNothing);
    final surface = tester.widgetList<Container>(find.descendant(
      of: find.byType(SectionCard), matching: find.byType(Container)))
      .singleWhere((c) => c.decoration is BoxDecoration);
    expect(((surface.decoration! as BoxDecoration).gradient! as LinearGradient).colors.last,
      const Color(0xFF111630));
  });
}
