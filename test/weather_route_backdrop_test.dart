import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/daylight_lake.dart';
import 'package:sleep_tracker/features/home/weather_atmosphere.dart';
import 'package:sleep_tracker/features/home/weather_route_backdrop.dart';
import 'package:sleep_tracker/theme/app_theme.dart';

void main() {
  test('only page surfaces change, not typography, card or dialog styles', () {
    final base = AppTheme.dark;
    final theme = weatherPageTheme(base);
    expect(theme.scaffoldBackgroundColor, Colors.transparent);
    expect(theme.appBarTheme.backgroundColor, Colors.transparent);
    expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);
    expect(theme.textTheme, base.textTheme);
    expect(theme.cardTheme, base.cardTheme);
    expect(theme.dialogTheme, base.dialogTheme);
    expect(theme.navigationBarTheme, base.navigationBarTheme);
    expect(theme.colorScheme, base.colorScheme);
    for (final platform in TargetPlatform.values) {
      final transition = theme.pageTransitionsTheme.builders[platform]!;
      expect(transition.transitionDuration, Duration.zero);
      expect(transition.reverseTransitionDuration, Duration.zero);
    }
  });

  testWidgets('new night has an entrance, reduced motion remains immediate', (tester) async {
    final nav=GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey:nav,home:const Scaffold(body:Text('Home'))));
    final route=NightObservationRoute<void>(animate:true,builder:(_)=>const Scaffold(body:NightEntrance(
      enabled:true,start:.2,end:.8,child:Text('Night'))));
    expect(route.transitionDuration,const Duration(milliseconds:1500));
    nav.currentState!.push(route);
    await tester.pump();
    await tester.pump(const Duration(milliseconds:1500));
    await tester.pumpAndSettle();
    expect(find.text('Night'),findsOneWidget);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(NightObservationRoute<void>(animate:false,builder:(_)=>const SizedBox()).transitionDuration,Duration.zero);
  });

  testWidgets('nested pages share current weather; root and special night scene keep their own background', (tester) async {
    final weather = ValueNotifier(const HomeSky(weather: WeatherAtmosphere.rain, phase: HomeDayPhase.day));
    final observer = WeatherBackdropObserver();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      navigatorObservers: [observer],
      theme: weatherPageTheme(ThemeData.dark()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: WeatherRouteBackdrop(weather: weather, active: observer.active, child: child!),
      ),
      home: const Scaffold(backgroundColor: AppTheme.background, body: Text('Главная')),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(DaylightLake), findsNothing);

    navigator.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(appBar: null, body: Text('Звуки ночи')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Звуки ночи'), findsOneWidget);
    expect(find.byType(DaylightLake), findsOneWidget);
    expect(tester.widget<DaylightLake>(find.byType(DaylightLake)).sky, weather.value);

    weather.value = const HomeSky(weather: WeatherAtmosphere.snow, phase: HomeDayPhase.dusk);
    await tester.pumpAndSettle();
    expect(tester.widget<DaylightLake>(find.byType(DaylightLake)).sky, weather.value);
    expect(tester.widget<WeatherAtmosphereLayer>(find.byType(WeatherAtmosphereLayer)).atmosphere, WeatherAtmosphere.snow);

    navigator.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Подробный отчёт')),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(DaylightLake), findsOneWidget);
    expect(find.text('Подробный отчёт'), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.byType(DaylightLake), findsOneWidget);

    navigator.currentState!.push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: nightObservationRouteName),
      builder: (_) => const Scaffold(backgroundColor: AppTheme.background, body: Text('Ночное наблюдение')),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(DaylightLake), findsNothing);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.byType(DaylightLake), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.byType(DaylightLake), findsNothing);
    expect(find.text('Главная'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    observer.dispose();
    weather.dispose();
  });
}
