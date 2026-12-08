import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/daylight_lake.dart';
import 'package:sleep_tracker/features/home/weather_atmosphere.dart';

void main() {
  testWidgets('home and observation share live phase, weather and wind', (tester) async {
    const initial = HomeSky(phase: HomeDayPhase.day, weather: WeatherAtmosphere.overcast);
    const changed = HomeSky(phase: HomeDayPhase.night, weather: WeatherAtmosphere.snow, windy: true);
    final weather = ValueNotifier<HomeSky>(initial);
    await tester.pumpWidget(MaterialApp(home: HomeSkyScope(weather: weather,
      child: const Scaffold(body: MediaQuery(data: MediaQueryData(disableAnimations: true),
        child: Row(children: [
          Expanded(child: HomeWeatherLandscape()),
          Expanded(child: HomeWeatherLandscape()),
        ]),
      )),
    )));
    void check(HomeSky sky) {
      final lakes = tester.widgetList<DaylightLake>(find.byType(DaylightLake)).toList();
      final layers = tester.widgetList<WeatherAtmosphereLayer>(find.byType(WeatherAtmosphereLayer)).toList();
      expect(lakes, hasLength(2));
      expect(layers, hasLength(2));
      for (final lake in lakes) { expect(lake.sky, sky); }
      for (final layer in layers) {
        expect(layer.atmosphere, sky.weather);
        expect(layer.night, sky.phase == HomeDayPhase.night);
        expect(layer.windy, sky.windy);
      }
    }
    check(initial);
    weather.value = changed;
    await tester.pump();
    check(changed);
    await tester.pumpWidget(const SizedBox());
    weather.dispose();
    expect(tester.takeException(), isNull);
  });
}
