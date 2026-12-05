import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netsa_mobile/screens/app_shell.dart';
import 'package:netsa_mobile/services/app_state.dart';
import 'package:netsa_mobile/services/l_gesture_recognizer.dart';
import 'package:netsa_mobile/services/sos_service.dart';
import 'package:netsa_mobile/widgets/l_gesture_pad.dart';

List<Offset> _buildLStroke({
  Offset start = const Offset(80, 30),
  double down = 100,
  double right = 90,
  double slantX = 0,
}) {
  final points = <Offset>[];
  for (var i = 0; i <= 10; i++) {
    final t = i / 10;
    points.add(Offset(start.dx + slantX * t, start.dy + down * t));
  }
  final corner = points.last;
  for (var i = 1; i <= 10; i++) {
    final t = i / 10;
    points.add(Offset(corner.dx + right * t, corner.dy));
  }
  return points;
}

void main() {
  test('LGestureRecognizer detects L strokes and rejects non-L shapes', () {
    expect(LGestureRecognizer.isLetterL(_buildLStroke()), isTrue);
    expect(
      LGestureRecognizer.isLetterL(_buildLStroke(slantX: 12, down: 90, right: 75)),
      isTrue,
    );

    // Vertical line only
    expect(
      LGestureRecognizer.isLetterL([
        for (var i = 0; i <= 10; i++) Offset(80, 20 + i * 10.0),
      ]),
      isFalse,
    );

    // V shape (ends back at top)
    expect(
      LGestureRecognizer.isLetterL([
        for (var i = 0; i <= 8; i++) Offset(50 + i * 5.0, 20 + i * 12.0),
        for (var i = 1; i <= 8; i++) Offset(90 + i * 5.0, 116 - i * 12.0),
      ]),
      isFalse,
    );

    // Tiny tap
    expect(
      LGestureRecognizer.isLetterL([
        const Offset(50, 50),
        const Offset(55, 60),
        const Offset(60, 62),
      ]),
      isFalse,
    );
  });

  test('VolumePatternDetector matches configured sequences within window', () {
    final detector = VolumePatternDetector();
    final t0 = DateTime(2026, 12, 5, 8, 0, 0);

    expect(detector.record('DOWN', pattern: 'Down ×3', now: t0), isFalse);
    expect(
      detector.record(
        'DOWN',
        pattern: 'Down ×3',
        now: t0.add(const Duration(milliseconds: 400)),
      ),
      isFalse,
    );
    expect(
      detector.record(
        'DOWN',
        pattern: 'Down ×3',
        now: t0.add(const Duration(milliseconds: 900)),
      ),
      isTrue,
    );

    // Up-Down-Up pattern
    expect(
      detector.record(
        'UP',
        pattern: 'Up-Down-Up',
        now: t0.add(const Duration(seconds: 2)),
      ),
      isFalse,
    );
    expect(
      detector.record(
        'DOWN',
        pattern: 'Up-Down-Up',
        now: t0.add(const Duration(seconds: 2, milliseconds: 300)),
      ),
      isFalse,
    );
    expect(
      detector.record(
        'UP',
        pattern: 'Up-Down-Up',
        now: t0.add(const Duration(seconds: 2, milliseconds: 600)),
      ),
      isTrue,
    );

    // Expired sequence should not trigger
    detector.reset();
    expect(detector.record('DOWN', pattern: 'Down ×3', now: t0), isFalse);
    expect(
      detector.record(
        'DOWN',
        pattern: 'Down ×3',
        now: t0.add(const Duration(seconds: 1)),
      ),
      isFalse,
    );
    expect(
      detector.record(
        'DOWN',
        pattern: 'Down ×3',
        now: t0.add(const Duration(seconds: 6)),
      ),
      isFalse,
    );
  });

  test('AppState persists contacts locally and triggers SOS SMS with location', () async {
    final sos = InMemorySosService();
    final state = AppState(sosService: sos);

    expect(state.sosConfig.lGestureEnabled, isTrue);
    expect(state.sosConfig.lockScreenPadEnabled, isFalse);
    expect(state.sosConfig.includeLocation, isTrue);

    expect(state.addContact('Selam', '+251911223344'), isTrue);
    expect(state.addContact('Hanna', '0911000222'), isTrue);
    expect(state.addContact('Marta', '0911555666'), isTrue);
    expect(sos.contacts, hasLength(3));

    final matched = await state.handleInAppVolumeKey('DOWN');
    expect(matched, isFalse);
    await state.handleInAppVolumeKey('DOWN');
    final triggered = await state.handleInAppVolumeKey('DOWN');
    expect(triggered, isTrue);
    expect(sos.triggered, hasLength(1));
    expect(sos.triggered.single.recipientCount, 3);
    expect(sos.triggered.single.sentCount, 3);
    expect(sos.triggered.single.mapsUrl, contains('https://maps.google.com/?q='));
    expect(state.lastSosDispatch?.triggerSource, 'Volume button (Down ×3)');
  });

  testWidgets('SosScreen prompts for lock-screen overlay permission when missing', (
    tester,
  ) async {
    final sos = InMemorySosService();
    final state = AppState(sosService: sos);
    state.navigate('sos');

    await tester.pumpWidget(MaterialApp(home: AppShell(state: state)));
    await tester.pumpAndSettle();

    final grantButton = find.text('Grant lock-screen & SMS permissions');
    expect(grantButton, findsOneWidget);
    await tester.ensureVisible(grantButton);
    await tester.tap(grantButton);
    await tester.pumpAndSettle();

    expect(find.text('Allow L-gesture outside app'), findsOneWidget);
    expect(find.text('Open setting'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'SosScreen omits inline Draw L pad and ActivationScreen practice pad recognizes L',
    (tester) async {
      final sos = InMemorySosService();
      final state = AppState(sosService: sos);
      state.addContact('Hanna', '0911000222');
      state.navigate('sos');

      await tester.pumpWidget(MaterialApp(home: AppShell(state: state)));
      await tester.pumpAndSettle();

      expect(find.byType(LGesturePad), findsNothing);
      expect(find.text('Draw "L" for instant SMS SOS'), findsNothing);

      state.navigate('activation');
      await tester.pumpAndSettle();

      final padFinder = find.byType(LGesturePad);
      expect(padFinder, findsOneWidget);
      await tester.ensureVisible(padFinder);
      final topLeft = tester.getTopLeft(padFinder);
      final start = topLeft + const Offset(80, 45);
      final corner = start + const Offset(0, 95);

      final gesture = await tester.startGesture(start);
      for (var i = 1; i <= 4; i++) {
        await gesture.moveTo(start + Offset(0, 95 * (i / 4)));
      }
      for (var i = 1; i <= 4; i++) {
        await gesture.moveTo(corner + Offset(95 * (i / 4), 0));
      }
      await gesture.up();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('"L" recognized cleanly.'), findsOneWidget);
      expect(sos.triggered, isEmpty);
    },
  );

  testWidgets('ActivationScreen saves local SOS trigger config', (tester) async {
    final sos = InMemorySosService();
    final state = AppState(sosService: sos);
    state.navigate('activation');

    await tester.pumpWidget(MaterialApp(home: AppShell(state: state)));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Emergency SMS text'),
      'Urgent help needed!',
    );
    await tester.ensureVisible(find.text('Save & enable protection'));
    await tester.tap(find.text('Save & enable protection'));
    await tester.pumpAndSettle();

    expect(sos.config.customMessage, 'Urgent help needed!');
    expect(sos.config.powerPressCount, 5);
    expect(sos.status.protectionServiceRunning, isTrue);
    expect(state.screen, 'sos');
  });

  testWidgets('Calculator disguise keeps working and detects drawn L', (
    tester,
  ) async {
    final sos = InMemorySosService();
    final state = AppState(sosService: sos);
    state.addContact('Marta', '0911555666');
    state.navigate('disguise');

    await tester.pumpWidget(MaterialApp(home: AppShell(state: state)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('8'));
    await tester.tap(find.text('+'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('='));
    await tester.pumpAndSettle();
    expect(state.calculatorDisplay, '10');

    final center = tester.getCenter(find.byType(PassiveLGestureLayer));
    final start = center + const Offset(-60, -90);
    final corner = start + const Offset(0, 140);
    final end = corner + const Offset(110, 0);

    final gesture = await tester.startGesture(start);
    await gesture.moveTo(start + const Offset(0, 70));
    await gesture.moveTo(corner);
    await gesture.moveTo(corner + const Offset(55, 0));
    await gesture.moveTo(end);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(sos.triggered, hasLength(1));
    expect(sos.triggered.single.triggerSource, 'Calculator disguise L-gesture');
    expect(state.screen, 'disguise');
  });
}
