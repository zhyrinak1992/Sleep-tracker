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

  testWidgets('one night panel fits at narrow width and large text', (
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
    expect(find.byType(SleepGlowPanel, skipOffstage: false), findsOneWidget);
    expect(find.descendant(of: panel, matching: timer), findsNothing);
    expect(
      tester.getBottomLeft(timer).dy,
      lessThan(tester.getTopLeft(panel).dy),
    );
    await tester.ensureVisible(panel);
    await tester.pump();
    expect(
      find.descendant(of: panel, matching: find.text('1 мин 12 с')),
      findsOneWidget,
    );
    expect(find.text('Аудио не активно'), findsOneWidget);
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
    expect(find.text('Аудио на паузе'), findsOneWidget);
    expect(find.text('Возобновить аудио'), findsOneWidget);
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
}
