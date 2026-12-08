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
          // Give both the incoming and outgoing artwork full viewport bounds.
          layoutBuilder:(current,previous)=>Stack(fit:StackFit.expand,children:[
            ...previous,
            if(current!=null) current,
          ]),
          child:visible?const SizedBox.expand(key:ValueKey('weather-startup-done')):
            const SleepTrackerLaunchArtwork(key:ValueKey('weather-startup-cover')),
        )),
      ],
    ),
  );
}

/// The approved artwork has no embedded loading caption or frozen bar.
/// The golden highlight is drawn independently at the reference coordinates,
/// using the same cover scaling as the source image.
class SleepTrackerLaunchArtwork extends StatefulWidget {
  const SleepTrackerLaunchArtwork({super.key});
  static const asset='assets/launch_screen.webp';
  @override
  State<SleepTrackerLaunchArtwork> createState()=>_SleepTrackerLaunchArtworkState();
}

class _SleepTrackerLaunchArtworkState extends State<SleepTrackerLaunchArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine=AnimationController(vsync:this,duration:const Duration(milliseconds:1700));
  bool _still=false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still=MediaQuery.disableAnimationsOf(context)||!TickerMode.of(context);
    if(_still) {
      _shine.stop();
      _shine.value=.5;
    } else if(!_shine.isAnimating) {
      _shine.repeat();
    }
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context)=>ColoredBox(color:AppTheme.background,
    child:Semantics(label:'Sleep Tracker',child:ExcludeSemantics(
      child:ClipRect(child:FittedBox(key:const ValueKey('launch-full-bleed-artwork'),
        fit:BoxFit.cover,alignment:Alignment.center,
        child:SizedBox(width:720,height:1520,child:Stack(fit:StackFit.expand,children:[
          Image.asset(SleepTrackerLaunchArtwork.asset,fit:BoxFit.fill,
            errorBuilder:(_,_,_)=>const Center(child:Text('Sleep Tracker',
              style:TextStyle(color:Color(0xFFFFE6C5),fontSize:42)))),
          Positioned(left:174,right:174,top:920,height:16,
            child:RepaintBoundary(child:CustomPaint(key:const ValueKey('launch-gold-shine'),
              painter:_LaunchShinePainter(_shine)))),
        ])),
      )),
    )));
}

class _LaunchShinePainter extends CustomPainter {
  _LaunchShinePainter(this.motion):super(repaint:motion);
  final Animation<double> motion;
  @override
  void paint(Canvas canvas,Size size) {
    final track=RRect.fromRectAndRadius(Rect.fromLTWH(0,3,size.width,size.height-6),const Radius.circular(8));
    canvas.drawRRect(track,Paint()..color=const Color(0x554F3C75));
    canvas.drawRRect(track,Paint()..color=const Color(0xAA9E86BA)..style=PaintingStyle.stroke..strokeWidth=1.5);
    canvas.save();
    canvas.clipRRect(track);
    final x=motion.value*(size.width+200)-100;
    final beam=Rect.fromLTWH(x-112,0,224,size.height);
    canvas.drawRect(beam,Paint()..shader=const LinearGradient(colors:[
      Color(0x00F5AE42),Color(0x77EFA449),Color(0xFFFFCE7B),
      Color(0xFFFFF3C8),Color(0x88FFB95C),Color(0x00F5AE42)],
      stops:[0,.28,.48,.56,.67,1]).createShader(beam));
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _LaunchShinePainter oldDelegate)=>oldDelegate.motion!=motion;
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
