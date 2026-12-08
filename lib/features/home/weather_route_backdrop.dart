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
      if (!_disposed && revision == _revision) active.value = visible;
    });
  }

  void dispose() {
    _disposed = true;
    active.dispose();
  }
}

class WeatherRouteBackdrop extends StatelessWidget {
  const WeatherRouteBackdrop({super.key, required this.weather, required this.active, required this.child});
  final ValueListenable<HomeSky> weather;
  final ValueListenable<bool> active;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: active,
    child: child,
    builder: (context, visible, navigator) => Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: AppTheme.background),
      if (visible)
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: ClipRect(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                  child: Transform.scale(
                    scale: 1.035,
                    child: ValueListenableBuilder<HomeSky>(
                      valueListenable: weather,
                      builder: (_, sky, _) => HomeWeatherLandscape(sky: sky),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      navigator!,
    ]),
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
/// The opaque route fades over the home page; ordinary transparent routes
/// continue to use their existing zero-duration navigation.
class NightObservationRoute<T> extends PageRouteBuilder<T> {
  NightObservationRoute({required WidgetBuilder builder, required bool animate})
    : super(
      settings: const RouteSettings(name: nightObservationRouteName),
      fullscreenDialog: true,
      transitionDuration: animate ? const Duration(milliseconds:1500) : Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        animate ? FadeTransition(opacity:animation.drive(CurveTween(curve:const Interval(0,.32,curve:Curves.easeOut))),child:child) : child,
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
      child:orb ? ScaleTransition(scale:progress.drive(Tween<double>(begin:.88,end:1)),child:child)
        : SlideTransition(position:progress.drive(Tween<Offset>(begin:const Offset(0,.055),end:Offset.zero)),child:child));
  }
}
