import 'package:flutter/material.dart';
import '../../data/night_start_service.dart';
import '../../data/night_auto_settings.dart';
import '../../widgets/section_card.dart';

class NightAutoPanel extends StatefulWidget {
  const NightAutoPanel({super.key});
  @override
  State<NightAutoPanel> createState()=>_NightAutoPanelState();
}
class _NightAutoPanelState extends State<NightAutoPanel> {
  final service=NightStartService.instance;
  bool busy=false;
  String clock(int m)=>'${(m~/60).toString().padLeft(2,'0')}:${(m%60).toString().padLeft(2,'0')}';
  Future<void> run(Future<void> Function() action) async {
    if(busy) return;
    setState(()=>busy=true);
    try {await action();}
    catch(error) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось изменить настройку: $error')));
    } finally {if(mounted) setState(()=>busy=false);}
  }
  Future<void> chooseTime(NightAutoSettings config,{required bool first}) async {
    final m=first?config.firstMinute:config.endMinute;
    final result=await showTimePicker(context:context,initialTime:TimeOfDay(hour:m~/60,minute:m%60));
    if(result==null||!mounted) return;
    final minute=result.hour*60+result.minute;
    await run(()=>service.saveSettings(first?config.copyWith(firstMinute:minute):config.copyWith(endMinute:minute)));
  }
  @override
  Widget build(BuildContext context)=>SectionCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Автоматическое наблюдение',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
    ValueListenableBuilder<bool>(valueListenable:service.enabled,builder:(_,enabled,_)=>SwitchListTile(
      contentPadding:EdgeInsets.zero,title:const Text('Разрешить автозапуск (эксперимент)'),
      value:enabled,onChanged:busy?null:(value)=>run(()=>service.setEnabled(value)))),
    ValueListenableBuilder<NightAutoSettings>(valueListenable:service.settings,builder:(_,config,_)=>Column(children:[
      ListTile(contentPadding:EdgeInsets.zero,title:const Text('Первое уведомление'),trailing:Text(clock(config.firstMinute)),
        enabled:!busy,onTap:()=>chooseTime(config,first:true)),
      ListTile(contentPadding:EdgeInsets.zero,title:const Text('Окончание ночных проверок'),trailing:Text(clock(config.endMinute)),
        enabled:!busy,onTap:()=>chooseTime(config,first:false)),
      ListTile(contentPadding:EdgeInsets.zero,title:const Text('Интервал повторения'),
        trailing:DropdownButton<int>(value:config.intervalMinutes,items:[
          for(final m in NightAutoSettings.intervals) DropdownMenuItem(value:m,child:Text('$m мин'))],
          onChanged:busy?null:(m){if(m!=null) run(()=>service.saveSettings(config.copyWith(intervalMinutes:m)));})),
      ListTile(contentPadding:EdgeInsets.zero,title:const Text('Пропусков до автозапуска'),
        trailing:DropdownButton<int>(value:config.missedLimit,items:[
          for(final count in NightAutoSettings.limits) DropdownMenuItem(value:count,child:Text('$count'))],
          onChanged:busy?null:(count){if(count!=null) run(()=>service.saveSettings(config.copyWith(missedLimit:count)));})),
      const SizedBox(height:6),
      Text('При «Я ещё не сплю» счётчик сбрасывается, но проверки продолжаются. После ${config.missedLimit} подряд неотвеченных уведомлений и полного интервала для ответа приложение пробует начать наблюдение.'),
    ])),
    const SizedBox(height:8),
    const Text('Автозапуск возможен только при активном приложении, разрешении микрофона и выключенной блокировке приложения. Если iOS не подтверждает наличие уведомлений, автозапуск не выполняется. Действие «Начать ночное наблюдение» в Командах (iOS 17+) тоже проверяет эти условия. Закрытое приложение и заблокированный iPhone пока не подтверждены.'),
    if(busy) const LinearProgressIndicator(),
  ]));
}
