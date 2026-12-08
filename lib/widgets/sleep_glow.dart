import 'package:flutter/material.dart';
import '../theme/weather_glass_palette.dart';
import 'night_glass_style.dart';

/// Use the same glass as the approved Latest Night and shared SectionCard.
/// No independent brown tint or warm opaque shadow on the night screen.
class SleepGlowPanel extends StatelessWidget {
  const SleepGlowPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.dialog = false});
  final Widget child;
  final EdgeInsets padding;
  final bool dialog;

  @override
  Widget build(BuildContext context) {
    final palette=WeatherGlassPalette.of(context);
    final radius=BorderRadius.circular(26);
    final decoration=dialog
      ? BoxDecoration(borderRadius:radius,gradient:palette.opaqueGradient,
          border:Border.all(color:palette.border))
      : NightGlassStyle.decoration(radius,context:context);
    final surface=Container(key:const ValueKey('sleep-glow-surface'),
      padding:padding,decoration:decoration,child:child);
    // The modal keeps the common opaque dialog treatment for readability.
    if(dialog) return surface;
    return ClipRRect(borderRadius:radius,child:BackdropFilter(
      filter:NightGlassStyle.filter,child:surface));
  }
}

class SleepGlowButton extends StatelessWidget {
  const SleepGlowButton({super.key,required this.label,required this.onPressed,
    required this.icon,this.primary = true});
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final bool primary;
  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(28);
    final palette=WeatherGlassPalette.of(context);
    final foreground=enabled?palette.accent:palette.muted.withValues(alpha:.42);
    return DecoratedBox(key:const ValueKey('sleep-glow-button-surface'),
      decoration:BoxDecoration(borderRadius:radius,
      gradient:!enabled?palette.insetGradient:primary?palette.buttonGradient:palette.insetGradient,
      border:Border.all(color:enabled?palette.border:palette.border.withValues(alpha:.25)),
      boxShadow:enabled&&primary?[BoxShadow(color:palette.accent.withValues(alpha:.12),blurRadius:10)]:null),
      child: Material(type: MaterialType.transparency, child: InkWell(
        borderRadius: radius,onTap: onPressed,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48),child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14,vertical: 11),
          child: Row(mainAxisAlignment: MainAxisAlignment.center,children: [
            Icon(icon,size:22,color:foreground),
            const SizedBox(width: 9),
            Flexible(child: Text(label,textAlign:TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize:15,
                color:foreground,fontWeight:FontWeight.w600))),
          ]),
        )),
      )),
    );
  }
}

class SleepGlowDialog extends StatelessWidget {
  const SleepGlowDialog({super.key, required this.title,required this.message,required this.icon,
    required this.primaryLabel,required this.primaryIcon,required this.secondaryLabel,
    required this.secondaryIcon});
  final String title,message,primaryLabel,secondaryLabel;
  final IconData icon,primaryIcon,secondaryIcon;
  @override
  Widget build(BuildContext context) => Dialog(backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal:24,vertical:24),
    child: SingleChildScrollView(child: SleepGlowPanel(dialog:true,padding: const EdgeInsets.all(22),
      child: Column(mainAxisSize: MainAxisSize.min,children: [
        Container(width:64,height:64,decoration:BoxDecoration(shape:BoxShape.circle,
          gradient:const RadialGradient(colors:[Color(0x44FFD88C),Color(0x118B602B)]),
          border:Border.all(color:const Color(0xFFFFD99D)),boxShadow:const [
            BoxShadow(color:Color(0x66FFB54D),blurRadius:15),
          ]),child:Icon(icon,color:const Color(0xFFFFD99D),size:32)),
        const SizedBox(height:12),
        Text(title,textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge?.copyWith(
          color:const Color(0xFFFFF4E6),fontWeight:FontWeight.w700)),
        const SizedBox(height:10),
        Text(message,textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodyMedium?.copyWith(
          color:const Color(0xFFFFEBD6),height:1.4)),
        const SizedBox(height:22),
        SizedBox(width:double.infinity,child:SleepGlowButton(label:primaryLabel,icon:primaryIcon,
          onPressed:()=>Navigator.pop(context,true))),
        const SizedBox(height:12),
        SizedBox(width:double.infinity,child:SleepGlowButton(label:secondaryLabel,icon:secondaryIcon,
          primary:false,onPressed:()=>Navigator.pop(context,false))),
      ]),
    )),
  );
}
