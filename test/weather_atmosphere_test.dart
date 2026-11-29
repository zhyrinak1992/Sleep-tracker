import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/weather_atmosphere.dart';

void main() {
  test('WMO codes map to weather without inventing unknown values', () {
    expect(weatherAtmosphereForCode(0), WeatherAtmosphere.clear);
    expect(weatherAtmosphereForCode(3), WeatherAtmosphere.cloudy);
    expect(weatherAtmosphereForCode(45), WeatherAtmosphere.fog);
    expect(weatherAtmosphereForCode(61), WeatherAtmosphere.rain);
    expect(weatherAtmosphereForCode(85), WeatherAtmosphere.snow);
    expect(weatherAtmosphereForCode(99), WeatherAtmosphere.storm);
    for (final raw in [null, '0', 2.5, 999, double.nan]) {
      expect(weatherAtmosphereForCode(raw), WeatherAtmosphere.unknown);
    }
  });
}
