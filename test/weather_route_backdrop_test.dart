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

  testWidgets('night swap never paints two page foregrounds, entrance is independent', (tester) async {
    final nav=GlobalKey<NavigatorState>();
    final homeVisibility=AnimationController(vsync:tester,duration:const Duration(milliseconds:520),value:1);
    await tester.pumpWidget(MaterialApp(navigatorKey:nav,
      home:NightForegroundGate(visibility:homeVisibility,waveOrigin:const Offset(.5,.4),child:const Scaffold(
        body:Text('Home'),bottomNavigationBar:Text('Navigation')))));
    try {
    homeVisibility.reverse();
    await tester.pump();
    await tester.pump(const Duration(milliseconds:260));
    expect(find.byKey(const ValueKey('night-golden-wave')),findsOneWidget);
    await tester.pump(const Duration(milliseconds:260));
    expect(homeVisibility.value,0);
    expect(find.byKey(const ValueKey('night-golden-wave')),findsNothing);
    final outgoing=tester.widget<FadeTransition>(find.byKey(const ValueKey('night-outgoing-foreground')));
    expect(outgoing.opacity.value,0);
    final route=NightObservationRoute<void>(animate:true,builder:(_)=>const Scaffold(
      backgroundColor:Colors.transparent,
      body:NightEntrance(enabled:true,start:.2,end:.8,child:Text('Night'))));
    expect(route.transitionDuration,Duration.zero);
    nav.currentState!.push(route);
    await tester.pump();
    await tester.pump();
    expect(find.text('Home'),findsNothing);
    expect(find.text('Navigation'),findsNothing);
    final fade=find.descendant(of:find.byType(NightEntrance),matching:find.byType(FadeTransition));
    expect(tester.widget<FadeTransition>(fade).opacity.value,0);
    await tester.pump(const Duration(milliseconds:775));
    final midpoint=tester.widget<FadeTransition>(fade).opacity.value;
    expect(midpoint,greaterThan(0));
    expect(midpoint,lessThan(1));
    expect(find.text('Home'),findsNothing);
    await tester.pump(const Duration(milliseconds:775));
    await tester.pumpAndSettle();
    expect(tester.widget<FadeTransition>(fade).opacity.value,1);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Night'),findsNothing);
    homeVisibility.forward();
    await tester.pumpAndSettle();
    expect(homeVisibility.value,1);
    expect(find.text('Home'),findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      homeVisibility.dispose();
    }
  });

  testWidgets('reduced motion night entrance is immediately visible', (tester) async {
    await tester.pumpWidget(MaterialApp(builder:(context,child)=>MediaQuery(
      data:MediaQuery.of(context).copyWith(disableAnimations:true),child:child!),
      home:const NightEntranceSequence(animate:true,child:Scaffold(
        body:NightEntrance(enabled:true,start:.2,end:.8,child:Text('Night'))))));
    expect(find.text('Night'),findsOneWidget);
    expect(find.descendant(of:find.byType(NightEntrance),matching:find.byType(FadeTransition)),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('startup cover hides the provisional page until landscape is ready',(tester) async {
    final ready=ValueNotifier(false);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:WeatherStartupCover(
      ready:ready,child:const Text('Home')))));
    expect(find.byKey(const ValueKey('weather-startup-cover')),findsOneWidget);
    expect(find.byKey(const ValueKey('launch-gold-shine')),findsOneWidget);
    expect(find.text('Подготавливаем пейзаж…'),findsNothing);
    ready.value=true;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('weather-startup-cover')),findsNothing);
    expect(find.text('Home'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    ready.dispose();
  });

  testWidgets('launch fills screen including system insets', (tester) async {
    final ready=ValueNotifier(false);
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    for(final size in [const Size(393,852),const Size(375,667),const Size(852,393)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(MaterialApp(builder:(context,child)=>MediaQuery(
        data:MediaQuery.of(context).copyWith(
          padding:const EdgeInsets.only(top:54,bottom:34),disableAnimations:true),
        child:child!),
        home:WeatherStartupCover(ready:ready,child:const Scaffold(
          backgroundColor:Colors.green,body:SafeArea(child:Text('Home'))))));
      await tester.pump();
      final cover=find.byKey(const ValueKey('weather-startup-cover'));
      final artwork=find.byKey(const ValueKey('launch-full-bleed-artwork'));
      expect(tester.getRect(cover),Offset.zero & size);
      expect(tester.getRect(artwork),Offset.zero & size);
      final image=find.descendant(of:artwork,matching:find.byType(Image));
      expect(image,findsOneWidget);
      final rect=tester.getRect(image);
      expect(rect.left,lessThanOrEqualTo(.01));
      expect(rect.top,lessThanOrEqualTo(.01));
      expect(rect.right,greaterThanOrEqualTo(size.width-.01));
      expect(rect.bottom,greaterThanOrEqualTo(size.height-.01));
      await tester.pumpWidget(const SizedBox.shrink());
    }
    ready.dispose();
  });

  testWidgets('persistent backdrop is not recreated when opening night observation',(tester) async {
    final weather=ValueNotifier(const HomeSky(weather:WeatherAtmosphere.rain,phase:HomeDayPhase.day));
    final rootBlur=ValueNotifier(false);
    final observer=WeatherBackdropObserver();
    final nav=GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey:nav,navigatorObservers:[observer],
      builder:(context,child)=>MediaQuery(data:MediaQuery.of(context).copyWith(disableAnimations:true),
        child:WeatherRouteBackdrop(weather:weather,active:observer.active,
          nightActive:observer.nightActive,rootBlur:rootBlur,child:child!)),
      home:const Scaffold(backgroundColor:Colors.transparent,body:Text('Home'))));
    await tester.pumpAndSettle();
    final original=tester.state(find.byType(DaylightLake));
    nav.currentState!.push(NightObservationRoute<void>(animate:false,
      builder:(_)=>const Scaffold(backgroundColor:Colors.transparent,body:Text('Night'))));
    await tester.pumpAndSettle();
    expect(find.byType(DaylightLake),findsOneWidget);
    expect(tester.state(find.byType(DaylightLake)),same(original));
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(DaylightLake)),same(original));
    await tester.pumpWidget(const SizedBox.shrink());
    weather.dispose();rootBlur.dispose();observer.dispose();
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
