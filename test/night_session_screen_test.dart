import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sleep_tracker/data/audio_observation_service.dart';
import 'package:sleep_tracker/data/sleep_database.dart';
import 'package:sleep_tracker/features/home/home_screen.dart';
import 'package:sleep_tracker/models/sleep_session.dart';
import 'package:sleep_tracker/widgets/sleep_glow.dart';

class _NightDatabase implements SleepDatabase {
  @override
  Future<List<Map<String, Object?>>> getAudioEvents({
    String? sessionId,
  }) async => [
    {'duration_ms': 70000},
    {'duration_ms': 2500},
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> mountNight(WidgetTester tester, Size size, {
  double scale = 1, bool observing = true,
}) async {
  const channel = MethodChannel('com.llfbandit.record/messages');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (_) async => null);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final service = AudioObservationService.instance;
  service.observing.value = observing;
  service.paused.value = false;
  addTearDown(() {
    service.observing.value = false;
    service.paused.value = false;
  });
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: true,
        padding: const EdgeInsets.only(top: 44, bottom: 24),
      ),
      child: child!,
    ),
    home: NightSessionScreen(
      database: _NightDatabase(),
      session: SleepSession(id: 'dial-layout', startedAt: DateTime(2026, 12, 15)),
      animateEntrance: false,
    ),
  ));
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  for (final size in [const Size(390, 844), const Size(402, 874)]) {
    testWidgets('lunar dial and all actions fit at ${size.width}', (tester) async {
      await mountNight(tester, size);
      final dial = find.byKey(const ValueKey('night-lunar-dial'));
      final digits = find.byKey(const ValueKey('night-elapsed-value'));
      final pause = find.byKey(const ValueKey('night-pause-button'));
      final finish = find.byKey(const ValueKey('night-finish-button'));
      expect(dial, findsOneWidget);
      expect(find.descendant(of: dial, matching: digits), findsOneWidget);
      expect(find.descendant(of: dial,
        matching: find.byKey(const ValueKey('bedtime-liquid-glass-sphere'))), findsOneWidget);
      final dialRect = tester.getRect(dial);
      final digitsRect = tester.getRect(digits);
      for (final corner in [digitsRect.topLeft, digitsRect.topRight,
        digitsRect.bottomLeft, digitsRect.bottomRight]) {
        expect((corner - dialRect.center).distance, lessThan(dialRect.width / 2));
      }
      expect(tester.widget<Text>(digits).style!.fontSize, 19);
      expect(tester.widget<Text>(digits).style!.fontWeight, FontWeight.w300);
      expect(tester.widget<Text>(digits).style!.fontFamily, 'NotoSerifUi');
      expect(tester.widget<Text>(find.text('Ночное наблюдение')).style!.fontFamily, 'NotoSerifUi');
      expect(tester.widget<Text>(find.text('Начало')).style!.fontWeight, FontWeight.w300);
      expect(dialRect.width, greaterThan(260));
      expect(dialRect.width, lessThanOrEqualTo(size.width - 40));
      expect(find.descendant(of: pause, matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.foregroundPainter != null)), findsOneWidget);
      expect(find.byType(SleepGlowPanel), findsNothing);
      expect(find.byKey(const ValueKey('night-lavender-glass')), findsNothing);
      expect(find.text('Ночная сессия продолжается').hitTestable(), findsOneWidget);
      for (final label in ['Начало', 'События', 'Длительность фрагментов',
        'Дата', '1 мин 12 с', 'Аудионаблюдение активно']) {
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      expect(pause.hitTestable(), findsOneWidget);
      expect(finish.hitTestable(), findsOneWidget);
      expect(tester.getCenter(pause).dy, closeTo(tester.getCenter(finish).dy, 1));
      expect(tester.getRect(pause).overlaps(tester.getRect(finish)), isFalse);
      expect(tester.getSize(finish).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('compact large text can reach each control and cancel finish', (tester) async {
    await mountNight(tester, const Size(320, 568), scale: 1.6, observing: false);
    final digits = find.byKey(const ValueKey('night-elapsed-value'));
    final finish = find.byKey(const ValueKey('night-finish-button'));
    for (final element in [digits, find.text('Ночная сессия продолжается'),
      find.text('1 мин 12 с'), find.text('Аудио не активно'), finish]) {
      await tester.ensureVisible(element);
      await tester.pump();
      expect(element.hitTestable(), findsOneWidget);
    }
    expect(find.text('Пауза аудио'), findsNothing);
    final service = AudioObservationService.instance;
    service.observing.value = true;
    await tester.pump();
    final pause = find.text('Пауза аудио');
    await tester.ensureVisible(pause);
    await tester.pump();
    expect(pause.hitTestable(), findsOneWidget);
    service.paused.value = true;
    await tester.pump();
    expect(find.text('Аудио на паузе'), findsOneWidget);
    final resume = find.text('Возобновить аудио');
    await tester.ensureVisible(resume);
    await tester.pump();
    expect(resume.hitTestable(), findsOneWidget);
    await tester.ensureVisible(finish);
    await tester.pump();
    expect(finish.hitTestable(), findsOneWidget);
    await tester.tap(finish);
    await tester.pumpAndSettle();
    expect(find.text('Завершить эту ночь?'), findsOneWidget);
    final cancel = find.text('Продолжить ночь');
    await tester.ensureVisible(cancel);
    await tester.pump();
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    await tester.ensureVisible(finish);
    await tester.pump();
    expect(finish.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
