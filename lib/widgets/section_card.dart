import 'package:flutter/material.dart';
import 'night_glass_style.dart';
import '../theme/weather_glass_palette.dart';

/// Shared premium card used across diary, analytics, notes and settings.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.translucent = true,
  });

  final Widget child;
  final EdgeInsets padding;
  /// Explicitly opaque surfaces remain available where needed.
  final bool translucent;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    if (translucent) {
      final surface = Container(width: double.infinity, padding: padding,
        decoration: NightGlassStyle.decoration(radius, context: context), child: child);
      // Nested pages already have one blurred landscape behind Navigator.
      // Avoid repeatedly filtering that animated layer for every card.
      if (ModalRoute.of(context)?.isFirst == false) return surface;
      return ClipRRect(borderRadius: radius, child: BackdropFilter(
        filter: NightGlassStyle.filter, child: surface,
      ));
    }
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Theme.of(context).colorScheme.surface.withValues(alpha: 0.98),
            Theme.of(context).extension<WeatherGlassPalette>()?.bottom.withValues(alpha: 1) ?? const Color(0xFF111630)],
        ),
        borderRadius: radius,
        border: Border.all(
          color: (Theme.of(context).extension<WeatherGlassPalette>()?.accent ?? const Color(0xFFC5A5F2)).withValues(alpha: 0.10),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF050817).withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }
}
