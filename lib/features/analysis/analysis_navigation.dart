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
  const AnalysisSectionMenu({super.key,required this.items,this.onOpen,this.tiles=false});
  final List<AnalysisMenuItem> items;
  final ValueChanged<AnalysisMenuItem>? onOpen;
  final bool tiles;

  void _open(BuildContext context,AnalysisMenuItem item) {
    if(onOpen!=null) {onOpen!(item);} else {
      Navigator.of(context).push(MaterialPageRoute<void>(builder:item.builder));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette=WeatherGlassPalette.of(context);
    if(tiles) {
      return LayoutBuilder(builder:(context,constraints) {
        final twoColumns=constraints.maxWidth>=340&&MediaQuery.textScalerOf(context).scale(14)<=18;
        final columns=twoColumns?2:1;
        Widget tile(AnalysisMenuItem item)=>SectionCard(
          key:ValueKey('analysis-tile-${item.title}'),
          padding:EdgeInsets.zero,
          child:Material(color:Colors.transparent,child:InkWell(
            borderRadius:BorderRadius.circular(24),onTap:()=>_open(context,item),
            child:Padding(padding:const EdgeInsets.all(14),child:Column(
              mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[
                  Container(width:40,height:40,decoration:BoxDecoration(
                    gradient:palette.insetGradient,borderRadius:BorderRadius.circular(13),
                    border:Border.all(color:palette.accent.withValues(alpha:.20))),
                    child:Icon(item.icon,color:palette.accent,size:23)),
                  const Spacer(),
                  Icon(Icons.chevron_right_rounded,size:19,color:palette.accent),
                ]),
                const SizedBox(height:10),
                Text(item.title,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w600,height:1.2)),
                const SizedBox(height:5),
                Text(item.subtitle,style:TextStyle(fontSize:12,color:palette.muted,height:1.35)),
              ])),
          )));
        return Column(children:[
          for(var i=0;i<items.length;i+=columns) ...[
            if(i>0) const SizedBox(height:10),
            IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Expanded(child:tile(items[i])),
              if(twoColumns) ...[
                const SizedBox(width:10),
                Expanded(child:i+1<items.length?tile(items[i+1]):const SizedBox.shrink()),
              ],
            ])),
          ],
        ]);
      });
    }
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
          onTap:()=>_open(context,items[i]),
        ),
      ],
    ]));
  }
}

class AnalysisDetailPage extends StatelessWidget {
  const AnalysisDetailPage({super.key,required this.title,required this.periodLabel,required this.children,this.intro,this.scopeLabel,this.icon});
  final String title,periodLabel;
  final String? intro,scopeLabel;
  final IconData? icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:Colors.transparent,
    appBar:AppBar(title:Text(title,maxLines:2,overflow:TextOverflow.ellipsis),
      toolbarHeight:64,backgroundColor:Colors.transparent,surfaceTintColor:Colors.transparent),
    body:SafeArea(top:false,child:ListView(
      padding:const EdgeInsets.fromLTRB(16,8,16,24),
      children:[
        if(intro!=null) ...[
          SectionCard(padding:const EdgeInsets.all(14),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(icon!=null) ...[
              Icon(icon,color:WeatherGlassPalette.of(context).accent,size:28),
              const SizedBox(width:12),
            ],
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(title,style:Theme.of(context).textTheme.titleLarge),
              const SizedBox(height:5),
              Text(intro!,style:TextStyle(color:WeatherGlassPalette.of(context).muted,fontSize:13,height:1.4)),
            ])),
          ])),
          const SizedBox(height:10),
        ],
        Row(children:[
          Icon(Icons.calendar_today_outlined,size:15,color:WeatherGlassPalette.of(context).accent),
          const SizedBox(width:7),
          Expanded(child:Text(scopeLabel??'Выбранный период: $periodLabel',style:TextStyle(fontSize:12,
            color:WeatherGlassPalette.of(context).muted))),
        ]),
        const SizedBox(height:12),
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

/// Small, readable detail panel; only presentation, never calculates a value.
class AnalysisDetailMetric extends StatelessWidget {
  const AnalysisDetailMetric({super.key,required this.title,required this.value,
    required this.detail,required this.icon});
  final String title,value,detail;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final palette=WeatherGlassPalette.of(context);
    return Container(width:double.infinity,padding:const EdgeInsets.all(12),
      decoration:BoxDecoration(gradient:palette.insetGradient,
        borderRadius:BorderRadius.circular(16),border:Border.all(color:palette.border.withValues(alpha:.35))),
      child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Icon(icon,color:palette.accent,size:25),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(title,style:TextStyle(fontSize:13,color:palette.muted)),
          const SizedBox(height:3),
          Text(value,style:const TextStyle(fontSize:24,fontWeight:FontWeight.w600,height:1.2)),
          const SizedBox(height:4),
          Text(detail,style:TextStyle(fontSize:12,color:palette.muted,height:1.3)),
        ])),
      ]));
  }
}
