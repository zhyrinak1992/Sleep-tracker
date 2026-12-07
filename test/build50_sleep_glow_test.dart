import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/features/home/bedtime_orb.dart';
import 'package:sleep_tracker/widgets/sleep_glow.dart';

void main() {
  testWidgets('decorative night sphere has no start action or label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home:Scaffold(body:MediaQuery(
      data:MediaQueryData(disableAnimations:true),
      child:BedtimeOrb.decorative(),
    ))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bedtime-liquid-glass-sphere')),findsOneWidget);
    expect(find.byKey(const ValueKey('bedtime-orb-button')),findsNothing);
    expect(find.text('Ложусь спать'),findsNothing);
    expect(tester.takeException(),isNull);
  });
  testWidgets('gold and glass buttons retain enabled and disabled behavior',(tester) async {
    var count=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[
      SleepGlowButton(label:'Пауза аудио',icon:Icons.pause,onPressed:()=>count++),
      const SleepGlowButton(label:'Завершить',icon:Icons.flag_outlined,primary:false,onPressed:null),
    ]))));
    await tester.tap(find.text('Пауза аудио'));
    await tester.tap(find.text('Завершить'));
    expect(count,1);
    expect(tester.takeException(),isNull);
  });
  testWidgets('completion dialog supports both choices and small screens',(tester) async {
    bool? choice;
    await tester.binding.setSurfaceSize(const Size(320,568));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:() async {choice=await showDialog<bool>(context:context,builder:(_)=>const SleepGlowDialog(
        title:'Ночь завершена',message:'Ночная запись сохранена. Можно сразу открыть подробный отчёт по этой ночи и заполнить утреннюю оценку самочувствия.',
        icon:Icons.assignment_turned_in_outlined,primaryLabel:'Сформировать утренний отчёт',
        primaryIcon:Icons.summarize_outlined,secondaryLabel:'Позже',secondaryIcon:Icons.access_time,
      ));},child:const Text('Открыть'))))));
    await tester.tap(find.text('Открыть'));await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Позже'));
    await tester.tap(find.text('Позже'));await tester.pumpAndSettle();
    expect(choice,false);
    await tester.tap(find.text('Открыть'));await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Сформировать утренний отчёт'));
    await tester.tap(find.text('Сформировать утренний отчёт'));await tester.pumpAndSettle();
    expect(choice,true);
    expect(tester.takeException(),isNull);
  });
}
