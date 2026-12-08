import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'daylight_lake.dart';
import 'weather_atmosphere.dart';

const nightObservationRouteName = '/night-observation';

/// Only page background and app-bar surfaces are transparent. Typography,
/// card styles, menus, modal dialogs and navigation remain as approved.
ThemeData weatherPageTheme(ThemeData base) => base.copyWith(
  scaffoldBackgroundColor: Colors.transparent,
  pageTransitionsTheme: PageTransitionsTheme(builders: {
    for (final platform in TargetPlatform.values) platform: const WeatherCutTransition(),
  }),
  appBarTheme: base.appBarTheme.copyWith(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
  ),
);

/// Full-page routes must not overlap through transparent scaffolds.
class WeatherCutTransition extends PageTransitionsBuilder {
  const WeatherCutTransition();
  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => Duration.zero;
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
    Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => child;
}

/// One navigator-level decorative layer for ordinary nested screens.
class WeatherBackdropObserver extends NavigatorObserver {
  final active = ValueNotifier<bool>(false);
  final nightActive = ValueNotifier<bool>(false);
  bool _disposed = false;
  int _revision = 0;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    super.didChangeTop(topRoute, previousTopRoute);
    // Modal dialogs and sheets retain the backdrop of the page below them.
    if (topRoute is! PageRoute<dynamic>) return;
    final visible = !topRoute.isFirst && topRoute.settings.name != nightObservationRouteName;
    final revision = ++_revision;
    // Navigator notifications can arrive during a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed && revision == _revision) {
        nightActive.value=topRoute.settings.name==nightObservationRouteName;
        active.value=visible;
      }
    });
  }

  void dispose() {
    _disposed = true;
    active.dispose();
    nightActive.dispose();
  }
}

class WeatherRouteBackdrop extends StatelessWidget {
  const WeatherRouteBackdrop({super.key, required this.weather, required this.active,
    required this.child,this.rootBlur,this.nightActive,this.showLandscape,this.onLandscapeReady});
  final ValueListenable<HomeSky> weather;
  final ValueListenable<bool> active;
  final ValueListenable<bool>? rootBlur,nightActive,showLandscape;
  final ValueChanged<HomeSky>? onLandscapeReady;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation:Listenable.merge([active,if(rootBlur!=null)rootBlur!,
      if(nightActive!=null)nightActive!,if(showLandscape!=null)showLandscape!]),
    child:child,
    builder:(context,navigator) {
      final persistent=rootBlur!=null;
      final visible=(showLandscape?.value??true)&&(persistent||active.value);
      final blur=!(nightActive?.value??false)&&(active.value||(rootBlur?.value??false));
      return Stack(fit:StackFit.expand,children:[
        const ColoredBox(color:AppTheme.background),
        if(visible) Positioned.fill(child:IgnorePointer(child:ExcludeSemantics(
          child:ClipRect(child:ImageFiltered(
            enabled:blur,imageFilter:ui.ImageFilter.blur(sigmaX:5,sigmaY:5),
            child:Transform.scale(scale:blur?1.035:1,
              child:ValueListenableBuilder<HomeSky>(valueListenable:weather,
                builder:(_,sky,_)=>HomeWeatherLandscape(sky:sky,onReady:onLandscapeReady)),
            ),
          )),
        ))),
        navigator!,
      ]);
    },
  );
}

/// Keep a neutral branded screen until the first weather result AND its
/// image are ready. The home stays mounted so location permissions and
/// weather requests can run; it is not shown with an invented weather scene.
class WeatherStartupCover extends StatelessWidget {
  const WeatherStartupCover({super.key,required this.ready,required this.child});
  final ValueListenable<bool> ready;
  final Widget child;
  @override
  Widget build(BuildContext context)=>ValueListenableBuilder<bool>(
    valueListenable:ready,child:child,builder:(context,visible,content)=>Stack(
      fit:StackFit.expand,children:[
        ExcludeSemantics(excluding:!visible,child:IgnorePointer(ignoring:!visible,child:content!)),
        IgnorePointer(ignoring:visible,child:AnimatedSwitcher(
          duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:260),
          child:visible?const SizedBox.expand(key:ValueKey('weather-startup-done')):
            const ColoredBox(key:ValueKey('weather-startup-cover'),color:AppTheme.background,
              child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
                Icon(Icons.nights_stay_rounded,color:Color(0xFFFFDDBF),size:58),
                SizedBox(height:18),
                Text('Sleep Tracker',style:TextStyle(color:Color(0xFFFFE6C5),fontSize:24,fontWeight:FontWeight.w300,letterSpacing:1)),
                SizedBox(height:12),
                Text('Подготавливаем пейзаж…',style:TextStyle(color:Color(0xFFE0CFC3),fontSize:13)),
              ]))),
        )),
      ],
    ),
  );
}

/// Transparent pages must not slide over a second live page. A zero-duration
/// route is still opaque to Navigator and retains normal back-button behavior.
class WeatherImmediateRoute<T> extends MaterialPageRoute<T> {
  WeatherImmediateRoute({required super.builder, super.settings});
  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => Duration.zero;
}

/// Only opening a brand-new observation gets a cinematic entrance.
/// The page is opaque to Navigator, but its transparent scaffold exposes
/// the persistent weather backdrop. Only its foreground content animates.
class NightObservationRoute<T> extends PageRouteBuilder<T> {
  NightObservationRoute({required WidgetBuilder builder, required bool animate})
    : super(
      settings: const RouteSettings(name: nightObservationRouteName),
      fullscreenDialog: true,
      transitionDuration: animate ? const Duration(milliseconds:1150) : Duration.zero,
      reverseTransitionDuration: Duration.zero,
      allowSnapshotting:false,
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) => child,
    );
}

class NightEntrance extends StatelessWidget {
  const NightEntrance({super.key, required this.child, required this.enabled,
    required this.start,required this.end,this.orb=false});
  final Widget child;
  final bool enabled,orb;
  final double start,end;
  @override
  Widget build(BuildContext context) {
    final route=ModalRoute.of(context)?.animation;
    if(!enabled || MediaQuery.disableAnimationsOf(context) || route==null) return child;
    final progress=route.drive(CurveTween(curve:Interval(start,end,curve:Curves.easeOutCubic)));
    return FadeTransition(opacity:progress,
      child:orb ? ScaleTransition(scale:progress.drive(Tween<double>(begin:.78,end:1)),child:child)
        : SlideTransition(position:progress.drive(Tween<Offset>(begin:const Offset(0,.10),end:Offset.zero)),child:child));
  }
}
