import 'package:flutter/material.dart';
import 'moonrise_backdrop.dart';
import 'weather_atmosphere.dart';

/// The approved lake and animated water remain the base; lighting is decorative,
/// not an astronomical depiction of the sun or moon's exact position.
class DaylightLake extends StatelessWidget {
  const DaylightLake({super.key, required this.sky});
  final HomeSky sky;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final tint = switch (sky.phase) {
      HomeDayPhase.night => const Color(0x00000000),
      HomeDayPhase.dawn => const Color(0x456D3F27),
      HomeDayPhase.day => const Color(0x85609BC0),
      HomeDayPhase.dusk => const Color(0x526B3929),
    };
    final showSun = sky.weather == WeatherAtmosphere.clear && sky.phase != HomeDayPhase.night;
    final showMoon = sky.weather == WeatherAtmosphere.clear && sky.phase == HomeDayPhase.night;
    return IgnorePointer(child: ExcludeSemantics(child: Stack(fit: StackFit.expand, children: [
      TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: tint),
        duration: reduced ? Duration.zero : const Duration(seconds: 3),
        child: const MoonriseBackdrop(),
        builder: (_, color, child) => ColorFiltered(
          colorFilter: ColorFilter.mode(color ?? Colors.transparent, BlendMode.screen), child: child!),
      ),
      AnimatedSwitcher(duration: reduced ? Duration.zero : const Duration(seconds: 2),
        child: !showSun && !showMoon ? const SizedBox.expand(key: ValueKey('no-celestial-body'))
          : LayoutBuilder(key: ValueKey(sky.phase), builder: (_, size) {
            final d = (size.maxWidth * .115).clamp(34.0, 64.0).toDouble();
            final y = sky.phase == HomeDayPhase.day ? .16 : sky.phase == HomeDayPhase.night ? .19 : .37;
            return Stack(children: [Positioned(
              top: size.maxHeight * y, left: size.maxWidth * .72 - d / 2,
              width: d, height: d,
              child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                BoxShadow(color: showMoon ? const Color(0x558FA9FF) : const Color(0x70FFE4B0),
                  blurRadius: 34, spreadRadius: 10),
              ]), child: showMoon
                ? ClipOval(child: Image.asset(MoonriseBackdrop.moonAsset, fit: BoxFit.cover))
                : const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Color(0xFFFFF8D8), Color(0xFFFFC67C)]))),
              ),
            )]);
          })),
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0x22080D21), Color(0x00080D21), Color(0x44080D21)],
      ))),
    ])));
  }
}
