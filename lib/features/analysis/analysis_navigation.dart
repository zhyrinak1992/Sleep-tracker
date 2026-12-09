import 'package:flutter/material.dart';
import '../../theme/weather_glass_palette.dart';
import '../../widgets/section_card.dart';

class AnalysisMenuItem {
  const AnalysisMenuItem({required this.title,required this.subtitle,required this.icon,required this.builder});
  final String title,subtitle;
  final IconData icon;
  final WidgetBuilder builder;
}

class AnalysisSectionMenu extends StatelessWidget {
  const AnalysisSectionMenu({super.key,required this.items,this.onOpen});
  final List<AnalysisMenuItem> items;
  final ValueChanged<AnalysisMenuItem>? onOpen;

  @override
  Widget build(BuildContext context) {
    final palette=WeatherGlassPalette.of(context);
    return SectionCard(padding:const EdgeInsets.symmetric(horizontal:8,vertical:2),child:Column(children:[
      for(var i=0;i<items.length;i++) ...[
        if(i>0) Divider(height:1,color:palette.border.withValues(alpha:.25)),
        ListTile(
          key:ValueKey('analysis-section-${items[i].title}'),
          dense:true,minVerticalPadding:8,
          contentPadding:const EdgeInsets.symmetric(horizontal:4),
          horizontalTitleGap:10,
          leading:Container(width:34,height:34,
            decoration:BoxDecoration(color:palette.accent.withValues(alpha:.10),
              borderRadius:BorderRadius.circular(10)),
            child:Icon(items[i].icon,color:palette.accent,size:21)),
          title:Text(items[i].title,style:const TextStyle(fontSize:14,fontWeight:FontWeight.w600)),
          subtitle:Text(items[i].subtitle,style:TextStyle(fontSize:11,color:palette.muted)),
          trailing:Icon(Icons.chevron_right,color:palette.accent,size:20),
          onTap:() {
            if(onOpen!=null) {
              onOpen!(items[i]);
            } else {
              Navigator.of(context).push(MaterialPageRoute<void>(builder:items[i].builder));
            }
          },
        ),
      ],
    ]));
  }
}

class AnalysisDetailPage extends StatelessWidget {
  const AnalysisDetailPage({super.key,required this.title,required this.periodLabel,required this.children});
  final String title,periodLabel;
  final List<Widget> children;
  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:Colors.transparent,
    appBar:AppBar(title:Text(title,maxLines:2,overflow:TextOverflow.ellipsis),
      toolbarHeight:64,backgroundColor:Colors.transparent,surfaceTintColor:Colors.transparent),
    body:SafeArea(top:false,child:ListView(
      padding:const EdgeInsets.fromLTRB(16,8,16,24),
      children:[
        Text('Выбранный период: $periodLabel',style:TextStyle(fontSize:12,
          color:WeatherGlassPalette.of(context).muted)),
        const SizedBox(height:10),
        ...children,
      ])));
}

class AnalysisOverviewMetrics extends StatelessWidget {
  const AnalysisOverviewMetrics({super.key,required this.duration,required this.durationDetail,
    required this.rating,required this.ratingDetail,required this.onTap});
  final String duration,durationDetail,rating,ratingDetail;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    Widget tile(String title,String value,String detail,IconData icon)=>SectionCard(
      padding:const EdgeInsets.all(12),child:InkWell(borderRadius:BorderRadius.circular(12),
        onTap:onTap,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Icon(icon,size:22,color:WeatherGlassPalette.of(context).accent),
          const SizedBox(height:5),
          Text(title,style:TextStyle(fontSize:12,color:WeatherGlassPalette.of(context).muted)),
          const SizedBox(height:4),
          Text(value,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w600)),
          const SizedBox(height:3),
          Text(detail,style:TextStyle(fontSize:11,color:WeatherGlassPalette.of(context).muted)),
        ])));
    final first=tile('Средняя длительность',duration,durationDetail,Icons.bedtime_outlined);
    final second=tile('Самочувствие',rating,ratingDetail,Icons.favorite_border_rounded);
    return LayoutBuilder(builder:(context,constraints) {
      if(constraints.maxWidth<300||MediaQuery.textScalerOf(context).scale(14)>20) {
        return Column(children:[first,const SizedBox(height:8),second]);
      }
      return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Expanded(child:first),const SizedBox(width:8),Expanded(child:second)]);
    });
  }
}

class AnalysisInfo extends StatelessWidget {
  const AnalysisInfo({super.key,required this.title,required this.message,this.iconOnly=false});
  final String title,message;
  final bool iconOnly;
  @override
  Widget build(BuildContext context) {
    void open()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(title),content:SingleChildScrollView(child:Text(message)),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Закрыть'))]));
    return iconOnly
      ? IconButton(tooltip:title,onPressed:open,icon:const Icon(Icons.info_outline,size:19))
      : Align(alignment:Alignment.centerLeft,child:TextButton.icon(
        onPressed:open,icon:const Icon(Icons.info_outline,size:17),label:Text(title,style:const TextStyle(fontSize:12))));
  }
}
