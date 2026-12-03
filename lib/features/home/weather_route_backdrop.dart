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
                      builder: (_, sky, _) => Stack(fit: StackFit.expand, children: [
                        DaylightLake(sky: sky),
                        WeatherAtmosphereLayer(atmosphere: sky.weather,
                          night: sky.phase == HomeDayPhase.night, windy: sky.windy),
                      ]),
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
