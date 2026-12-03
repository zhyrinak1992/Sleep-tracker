import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/weather_atmosphere.dart';
import 'package:sleep_tracker/features/home/home_night_summary.dart';
import 'package:sleep_tracker/theme/weather_glass_palette.dart';
import 'package:sleep_tracker/widgets/section_card.dart';

void main() {
  test('four distinct palettes, weather-aware surfaces and daylight contrast', () {
    final palettes = HomeDayPhase.values.map((phase) =>
      WeatherGlassPalette.forSky(HomeSky(phase: phase, weather: WeatherAtmosphere.clear))).toList();
    expect(palettes.map((p) => p.top).toSet().length, 4);
    for (final phase in HomeDayPhase.values) {
      final clear = WeatherGlassPalette.forSky(HomeSky(phase: phase, weather: WeatherAtmosphere.clear));
      final cloud = WeatherGlassPalette.forSky(HomeSky(phase: phase, weather: WeatherAtmosphere.overcast));
      expect(cloud.top, isNot(clear.top));
      final theme = cloud.applyTo(ThemeData.dark());
      expect(theme.popupMenuTheme.color, cloud.solid);
      expect(theme.dividerTheme.color, cloud.border.withValues(alpha: .22));
      expect(theme.listTileTheme.iconColor, cloud.accent);
      expect(theme.iconButtonTheme.style!.foregroundColor!.resolve({}), cloud.accent);
      expect(theme.bottomSheetTheme.modalBackgroundColor, cloud.solid);
      if (phase != HomeDayPhase.night) {
        for (final c in cloud.gradient.colors) {
          final composite = Color.alphaBlend(c, Colors.white);
          expect(1.05 / (composite.computeLuminance() + .05), greaterThan(4.5));
          expect(c.a, lessThan(.82));
        }
      }
    }
  });

  testWidgets('summary and shared glass follow the same theme across phase changes', (tester) async {
    Future<void> show(HomeDayPhase phase) => tester.pumpWidget(MaterialApp(
      theme: WeatherGlassPalette.forSky(HomeSky(phase: phase, weather: WeatherAtmosphere.clear))
        .applyTo(ThemeData.dark()),
      home: Scaffold(body: ListView(children: const [
        LatestNightSummary(loading: false, date: null, isOpen: false, sleepDuration: '—',
          inBed: '—', onset: '—', wake: '—', events: '—', rating: '—'),
        SectionCard(key: ValueKey('adaptive-glass'), child: Text('Проверка')),
      ]))));
    for (final phase in HomeDayPhase.values) {
      await show(phase);
      await tester.pumpAndSettle();
      final ref = tester.widget<Container>(find.byKey(const ValueKey('latest-night-glass')));
      final card = tester.widgetList<Container>(find.descendant(
        of: find.byKey(const ValueKey('adaptive-glass')), matching: find.byType(Container)))
        .singleWhere((c) => c.decoration is BoxDecoration);
      expect((ref.decoration! as BoxDecoration).gradient, (card.decoration! as BoxDecoration).gradient);
      expect((ref.decoration! as BoxDecoration).gradient,
        WeatherGlassPalette.forSky(HomeSky(phase: phase, weather: WeatherAtmosphere.clear)).gradient);
      expect(tester.takeException(), isNull);
    }
  });
}
