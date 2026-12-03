import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/daylight_lake.dart';
import 'package:sleep_tracker/features/home/weather_atmosphere.dart';

void main() {
  test('lighting is clearly differentiated for all weather types and preserves night', () {
    for (final weather in WeatherAtmosphere.values) {
      final morning = lakeLighting(HomeDayPhase.dawn, weather);
      final day = lakeLighting(HomeDayPhase.day, weather);
      final evening = lakeLighting(HomeDayPhase.dusk, weather);
      final night = lakeLighting(HomeDayPhase.night, weather);
      expect(day.brightness, greaterThan(morning.brightness));
      expect(day.brightness, lessThan(2.3));
      expect(day.saturation, greaterThan(1.0));
      expect(day.redLift + day.greenLift + day.blueLift, lessThan(20));
      expect(morning.brightness, greaterThan(evening.brightness));
      expect(evening.brightness, greaterThan(night.brightness));
      expect(day.blueLift, greaterThan(day.redLift));
      expect(evening.redLift, greaterThan(evening.blueLift));
      expect(morning.sky.colors, isNot(equals(evening.sky.colors)));
      expect(day.sky.colors, isNot(equals(morning.sky.colors)));
      expect(night.brightness, .88);
      expect(night.redLift + night.greenLift + night.blueLift, 0);
      expect(day.shade.colors.first.a, lessThan(night.shade.colors.first.a));
    }
  });

  test('all 28 preview combinations remain distinct; unknown is separate', () {
    final conditions = WeatherAtmosphere.values.where((v) => v != WeatherAtmosphere.unknown);
    final skies = {for (final phase in HomeDayPhase.values) for (final weather in conditions) HomeSky(weather: weather, phase: phase)};
    expect(skies.length, 28);
    expect(HomeSky.fallback(DateTime(2026, 11, 30)).weather, WeatherAtmosphere.unknown);
  });

  test('daylight uses actual solar events, not a hardcoded clock when available', () {
    final rise = DateTime.utc(2026, 11, 30, 7, 30), set = DateTime.utc(2026, 11, 30, 15, 30);
    HomeDayPhase at(int hour, [int minute = 0]) => homeDayPhase(DateTime.utc(2026, 11, 30, hour, minute), sunrise: rise, sunset: set);
    expect(at(5), HomeDayPhase.night);
    expect(at(7, 15), HomeDayPhase.dawn);
    expect(at(12), HomeDayPhase.day);
    expect(at(15, 45), HomeDayPhase.dusk);
    expect(at(20), HomeDayPhase.night);
    expect(epochWeatherTime(0), DateTime.utc(1970));
    expect(epochWeatherTime(null), isNull);
  });

  test('WMO codes map to weather without inventing unknown values', () {
    expect(weatherAtmosphereForCode(0), WeatherAtmosphere.clear);
    expect(weatherAtmosphereForCode(1), WeatherAtmosphere.cloudy);
    expect(weatherAtmosphereForCode(2), WeatherAtmosphere.cloudy);
    expect(weatherAtmosphereForCode(3), WeatherAtmosphere.overcast);
    expect(weatherLabel(WeatherAtmosphere.overcast), 'Пасмурно');
    expect(weatherAtmosphereForCode(45), WeatherAtmosphere.fog);
    expect(weatherAtmosphereForCode(61), WeatherAtmosphere.rain);
    expect(weatherAtmosphereForCode(85), WeatherAtmosphere.snow);
    expect(weatherAtmosphereForCode(99), WeatherAtmosphere.storm);
    for (final raw in [null, '0', 2.5, 999, double.nan]) {
      expect(weatherAtmosphereForCode(raw), WeatherAtmosphere.unknown);
    }
  });
}
