import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/daylight_lake.dart';
import 'package:sleep_tracker/features/home/weather_atmosphere.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('four separate full-color scenes are real bundled images', () async {
    final names=HomeDayPhase.values.map(lakeAssetForPhase).toSet();
    expect(names.length,4);
    for(final asset in names) {
      final bytes=await rootBundle.load(asset);
      final codec=await ui.instantiateImageCodec(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes));
      final frame=await codec.getNextFrame();
      expect(frame.image.width,512);
      expect(frame.image.height,768);
      frame.image.dispose(); codec.dispose();
    }
  });
  test('sun and moon are hidden in overcast and unknown weather', () {
    for(final weather in WeatherAtmosphere.values) {
      expect(lakeCelestialOpacity(weather)>0,
        weather==WeatherAtmosphere.clear || weather==WeatherAtmosphere.cloudy);
      for(final phase in HomeDayPhase.values) {
        expect(lakeWeatherShade(weather,phase).colors.last.a,0);
      }
    }
    expect(lakeWeatherShade(WeatherAtmosphere.overcast,HomeDayPhase.day).colors.first.a,
      greaterThan(lakeWeatherShade(WeatherAtmosphere.clear,HomeDayPhase.day).colors.first.a));
  });
  test('water and branches move in a loop; mountains remain stationary', () {
    expect(lakeMotionOffset(.65,.65,.25,windy:false),isNot(ui.Offset.zero));
    expect(lakeMotionOffset(.15,.14,.25,windy:false),isNot(ui.Offset.zero));
    expect(lakeMotionOffset(.60,.34,.25,windy:false),ui.Offset.zero);
    final a=lakeMotionOffset(.65,.65,0,windy:false);
    final b=lakeMotionOffset(.65,.65,1,windy:false);
    expect((a-b).distance,lessThan(1e-10));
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
