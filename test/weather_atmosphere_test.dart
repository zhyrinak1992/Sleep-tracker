import 'dart:ui' as ui;
import 'dart:typed_data';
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
  test('only water moves in a loop; mountains, rocks and branches stay stationary', () {
    expect(lakeMotionOffset(.65,.65,.25,windy:false),isNot(ui.Offset.zero));
    expect(lakeMotionOffset(.15,.14,.25,windy:false),ui.Offset.zero);
    for(final p in [const ui.Offset(.25,.87),const ui.Offset(.42,.88),const ui.Offset(.12,.70),const ui.Offset(.05,.46),const ui.Offset(.85,.40)]) {
      for(final t in [0.0,.25,.5,.75,1.0]) {
        expect(lakeMotionOffset(p.dx,p.dy,t,windy:true),ui.Offset.zero);
      }
    }
    expect(lakeMotionOffset(.60,.34,.25,windy:false),ui.Offset.zero);
    final a=lakeMotionOffset(.65,.65,0,windy:false);
    final b=lakeMotionOffset(.65,.65,1,windy:false);
    expect((a-b).distance,lessThan(1e-10));
  });

  test('winter treatment preserves sky and open water and changes terrain', () {
    expect(lakeSnowCoverage(.65,.65,20,100,180),0);
    expect(lakeSnowCoverage(.60,.10,120,190,240),0);
    expect(lakeSnowCoverage(.30,.88,140,130,100),greaterThan(0));
    expect(lakeSnowCoverage(.80,.37,70,100,45),greaterThan(0));
    final bytes=Uint8List.fromList(List.filled(4*20*20,120));
    final winter=winterLakePixels(bytes,20,20,HomeDayPhase.day);
    expect(winter,isNot(orderedEquals(bytes)));
    final waterIndex=(13*20+13)*4;
    expect(winter.sublist(waterIndex,waterIndex+4),bytes.sublist(waterIndex,waterIndex+4));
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

  test('snow intensity, wind direction and gusts follow real weather inputs', () {
    final light=SnowMotion.fromWeather(code:71,wind:0,direction:90);
    final heavy=SnowMotion.fromWeather(code:75,wind:18,direction:90,gusts:25);
    final west=SnowMotion.fromWeather(code:75,wind:18,direction:270,gusts:25);
    expect(heavy.particleCount,greaterThan(light.particleCount));
    expect(light.drift,0);
    expect(heavy.drift,lessThan(0));
    expect(west.drift,greaterThan(0));
    expect(heavy.gust,7);
    expect(heavy.haze,greaterThan(light.haze));
    final unknown=SnowMotion.fromWeather(code:73,wind:double.nan,direction:null,gusts:-1);
    expect(unknown.windMs,0);
    expect(unknown.drift,0);
    expect(unknown.gust,0);
    expect(HomeSky(weather:WeatherAtmosphere.snow,phase:HomeDayPhase.day,snowMotion:heavy),
      isNot(HomeSky(weather:WeatherAtmosphere.snow,phase:HomeDayPhase.day,snowMotion:west)));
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
