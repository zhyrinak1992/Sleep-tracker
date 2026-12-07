import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Warm glass shared by the night route and its completion/confirmation dialogs.
class SleepGlowPanel extends StatelessWidget {
  const SleepGlowPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.dialog = false});
  final Widget child;
  final EdgeInsets padding;
  final bool dialog;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(26),boxShadow: [
      BoxShadow(color: const Color(0xFFFFB54D).withValues(alpha: dialog ? .24 : .09), blurRadius: 18),
    ]),
    child: ClipRRect(borderRadius: BorderRadius.circular(26),child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 9,sigmaY: 9),
      child: Container(padding: padding,decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(begin: Alignment.topLeft,end: Alignment.bottomRight,
          colors: dialog ? const [Color(0xF06A5044),Color(0xF03C302E),Color(0xF05B4233)]
            : const [Color(0xB960493F),Color(0xBC3D3034),Color(0xB9503A32)]),
        border: Border.all(color: const Color(0xC8FFE0A6))),
        child: child),
    )),
  );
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
    final foreground = primary ? const Color(0xFF392313) : const Color(0xFFFFE6C5);
    return DecoratedBox(decoration: BoxDecoration(borderRadius: radius,
      gradient: LinearGradient(begin: Alignment.topCenter,end: Alignment.bottomCenter,
        colors: !enabled ? const [Color(0x665F534D),Color(0x665F534D)]
          : primary ? const [Color(0xFFFFF3D0),Color(0xFFFFD998),Color(0xFFF4AE52),Color(0xFFFFE4A5)]
          : const [Color(0x665D483B),Color(0x66403530),Color(0x886E4D36)]),
      border: Border.all(color: enabled ? const Color(0xFFFFDEA1) : const Color(0x669B8878)),
      boxShadow: enabled && primary ? const [BoxShadow(color:Color(0x88FFB54D),blurRadius:12,spreadRadius:1)] : null),
      child: Material(type: MaterialType.transparency, child: InkWell(
        borderRadius: radius,onTap: onPressed,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48),child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14,vertical: 11),
          child: Row(mainAxisAlignment: MainAxisAlignment.center,children: [
            Icon(icon,size:22,color:enabled ? foreground : const Color(0xFFB5A597)),
            const SizedBox(width: 9),
            Flexible(child: Text(label,textAlign:TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize:15,
                color:enabled ? foreground : const Color(0xFFB5A597),fontWeight:FontWeight.w600))),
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
