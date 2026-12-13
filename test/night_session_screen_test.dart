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

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  testWidgets('bottom lavender panel and fixed finish fit at narrow width and large text', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('com.llfbandit.record/messages');
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = AudioObservationService.instance;
    addTearDown(() {
      service.paused.value = false;
      service.observing.value = false;
    });

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(1.6),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: NightSessionScreen(
          database: _NightDatabase(),
          session: SleepSession(
            id: 'layout-test',
            startedAt: DateTime(2026, 12, 10),
          ),
          animateEntrance: false,
        ),
      ),
    );
    await tester.pump();

    final panel = find.byKey(
      const ValueKey('night-observation-panel'),
      skipOffstage: false,
    );
    final timer = find.byKey(const ValueKey('night-free-timer'));
    final finish = find.byKey(const ValueKey('night-finish-button'));
    final finishPosition = tester.getCenter(finish);
    expect(finish.hitTestable(), findsOneWidget);
    expect(find.byType(SleepGlowPanel, skipOffstage: false), findsNothing);
    expect(find.descendant(of: panel, matching: finish), findsOneWidget);
    final glass = tester.widget<DecoratedBox>(find.byKey(const ValueKey('night-lavender-glass')));
    final decoration = glass.decoration as BoxDecoration;
    expect((decoration.gradient! as LinearGradient).colors.every((c) => c.a < .55), isTrue);
    expect(tester.widget<Text>(find.byKey(const ValueKey('night-elapsed-value'))).style!.fontSize, 28);
    expect(tester.widget<Text>(find.byKey(const ValueKey('night-elapsed-value'))).style!.fontWeight, FontWeight.w300);
    expect(find.descendant(of: panel, matching: timer), findsNothing);
    // With large accessibility text the hero can scroll. Verify each
    // essential timer element can actually be brought inside its viewport.
    final hero = find.byKey(const ValueKey('night-hero-scroll'));
    final digits = find.byKey(const ValueKey('night-elapsed-value'));
    final status = find.text('Ночная сессия продолжается');
    for (final element in [digits, status]) {
      await tester.ensureVisible(element);
      await tester.pump();
      expect(element.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(element).dy,
        greaterThanOrEqualTo(tester.getTopLeft(hero).dy - 1));
      expect(tester.getBottomLeft(element).dy,
        lessThanOrEqualTo(tester.getBottomLeft(hero).dy + 1));
    }
    final duration = find.text('1 мин 12 с', skipOffstage: false);
    await tester.ensureVisible(duration);
    await tester.pump();
    expect(
      find.descendant(of: panel, matching: find.text('1 мин 12 с')),
      findsOneWidget,
    );
    final inactive = find.text('Аудио не активно', skipOffstage: false);
    await tester.ensureVisible(inactive);
    await tester.pump();
    expect(inactive.hitTestable(), findsOneWidget);
    expect(find.text('Пауза аудио'), findsNothing);

    service.observing.value = true;
    await tester.pump();
    expect(find.text('Аудионаблюдение активно'), findsOneWidget);
    final pause = find.text('Пауза аудио', skipOffstage: false);
    await tester.ensureVisible(pause);
    await tester.pump();
    expect(pause.hitTestable(), findsOneWidget);
    expect(tester.getCenter(finish), finishPosition);

    service.paused.value = true;
    await tester.pump();
    expect(find.text('Аудио на паузе', skipOffstage: false), findsOneWidget);
    final resume = find.text('Возобновить аудио', skipOffstage: false);
    await tester.ensureVisible(resume);
    await tester.pump();
    expect(resume.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(finish);
    await tester.pumpAndSettle();
    expect(find.text('Завершить эту ночь?'), findsOneWidget);
    final continueNight = find.text('Продолжить ночь', skipOffstage: false);
    await tester.ensureVisible(continueNight);
    await tester.pump();
    expect(continueNight.hitTestable(), findsOneWidget);
    await tester.tap(continueNight);
    await tester.pumpAndSettle();
    expect(finish.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('standard iPhone layout anchors the panel to the bottom', (tester) async {
    const channel = MethodChannel('com.llfbandit.record/messages');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = AudioObservationService.instance;
    service.observing.value = true;
    service.paused.value = false;
    addTearDown(() {
      service.observing.value = false;
      service.paused.value = false;
    });
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: NightSessionScreen(
        database: _NightDatabase(),
        session: SleepSession(id: 'standard-layout', startedAt: DateTime(2026, 12, 13)),
        animateEntrance: false,
      ),
    ));
    await tester.pump();
    final panel = find.byKey(const ValueKey('night-observation-panel'));
    final finish = find.byKey(const ValueKey('night-finish-button'));
    final timer = find.byKey(const ValueKey('night-elapsed-value'));
    expect(tester.getBottomLeft(panel).dy, closeTo(844, 1));
    expect(tester.getSize(panel).width, closeTo(390, 1));
    expect(tester.getTopLeft(panel).dy, greaterThan(420));
    expect(tester.getBottomLeft(timer).dy, lessThan(tester.getTopLeft(panel).dy));
    expect(tester.widget<Text>(timer).style!.color, const Color(0xFFE6D1FF));
    expect(find.descendant(of: panel, matching: finish), findsOneWidget);
    expect(finish.hitTestable(), findsOneWidget);
    expect(find.text('Пауза аудио').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
