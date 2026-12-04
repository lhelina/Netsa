import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netsa_mobile/screens/app_shell.dart';
import 'package:netsa_mobile/services/app_state.dart';
import 'package:netsa_mobile/services/netsa_api.dart';

Widget _appWithState(AppState state) =>
    MaterialApp(home: AppShell(state: state));

class _FakeNetsaApi implements NetsaApi {
  String? requestedLanguage;
  String analysisResult =
      'POSSIBLE_THREAT\nPossible image-based blackmail or sextortion.';

  @override
  Future<String> reply({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  }) async {
    requestedLanguage = language;
    return 'Live demo response in $language';
  }

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async => 'Amharic translation of: $text';

  @override
  Future<String> analyzeMessage({
    required String text,
    required String language,
  }) async => analysisResult;

  @override
  void close() {}
}

class _PendingNetsaApi extends _FakeNetsaApi {
  final replyCompleter = Completer<String>();

  @override
  Future<String> reply({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  }) => replyCompleter.future;
}

void main() {
  test(
    'clearing a pending chat prevents a late response from reappearing',
    () async {
      final api = _PendingNetsaApi();
      final state = AppState(api: api);

      final pendingReply = state.sendMessage('fictional message');
      expect(state.chatLoading, isTrue);
      state.clearChat();
      api.replyCompleter.complete('stale response');
      await pendingReply;

      expect(state.messages, isEmpty);
      expect(state.chatLoading, isFalse);
    },
  );

  testWidgets('onboarding leads into the themed home screen', (tester) async {
    final state = AppState();
    await tester.pumpWidget(_appWithState(state));

    expect(find.text('netsa'), findsOneWidget);
    expect(find.text('Safety.\nOn your terms.'), findsOneWidget);
    await tester.ensureVisible(find.text('Get started'));
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Your story. Your control.'), findsOneWidget);

    await tester.ensureVisible(find.text('Enter Netsa'));
    await tester.tap(find.text('Enter Netsa'));
    await tester.pumpAndSettle();
    expect(find.text('Support, on your terms.'), findsOneWidget);
    expect(find.text('Safety'), findsOneWidget);
    expect(find.text('Support'), findsOneWidget);
  });

  testWidgets('all prototype screens have a native screen implementation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState();
    await tester.pumpWidget(_appWithState(state));
    const prototypeScreens = [
      'welcome',
      'language',
      'privacy',
      'home',
      'physical',
      'emotional',
      'chat',
      'voice',
      'sos',
      'activation',
      'contacts',
      'offline',
      'report',
      'review',
      'pathways',
      'digital',
      'analysis',
      'imageHelp',
      'accountSafety',
      'sexual',
      'medical',
      'support',
      'service',
      'rights',
      'referral',
      'referrals',
      'vault',
      'settings',
      'disguise',
      'ussd',
      'recipient',
      'dashboard',
      'confirm',
      'ack',
    ];

    for (final screen in prototypeScreens) {
      state.navigate(screen);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Screen: $screen');
    }
    expect(prototypeScreens.length, greaterThanOrEqualTo(32));
  });

  testWidgets('trusted contact and report interactions update demo state', (
    tester,
  ) async {
    final state = AppState();
    state.navigate('contacts');
    await tester.pumpWidget(_appWithState(state));

    await tester.enterText(
      find.widgetWithText(TextField, 'Name'),
      'Demo contact',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Phone'), '555-0101');
    await tester.tap(find.text('Add contact'));
    await tester.pumpAndSettle();
    expect(state.contacts, hasLength(1));
    expect(find.text('Demo contact'), findsWidgets);

    state.navigate('report');
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'What happened?'),
      'Fictional report text',
    );
    await tester.tap(find.text('Review incident draft'));
    await tester.pumpAndSettle();
    expect(state.screen, 'review');
    expect(find.text('Fictional report text'), findsOneWidget);
    await tester.tap(find.text('Save private demo record'));
    await tester.pumpAndSettle();
    expect(state.records, hasLength(1));
  });

  testWidgets('AI chat, threat analysis, referrals, and calculator work', (
    tester,
  ) async {
    final api = _FakeNetsaApi();
    final state = AppState(api: api);
    state.navigate('chat');
    await tester.pumpWidget(_appWithState(state));
    await tester.enterText(
      find.widgetWithText(TextField, 'Message'),
      'Urgent help',
    );
    await tester.ensureVisible(find.text('Send message'));
    await tester.tap(find.text('Send message'));
    await tester.pumpAndSettle();
    expect(state.messages, hasLength(2));
    expect(state.messages.last.text, contains('Live demo response'));
    expect(api.requestedLanguage, 'en');

    state.navigate('analysis');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use sample message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyze message'));
    await tester.pumpAndSettle();
    expect(state.threatAnalysis, contains('POSSIBLE_THREAT'));
    expect(state.threatAnalysis, contains('blackmail'));

    state.navigate('referral');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create demo referral'));
    await tester.pumpAndSettle();
    expect(state.referrals, isEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I agree to create a simulated referral.'));
    await tester.ensureVisible(find.text('Create demo referral'));
    await tester.tap(find.text('Create demo referral'));
    await tester.pumpAndSettle();
    expect(state.referrals, hasLength(1));

    state.navigate('disguise');
    await tester.pumpAndSettle();
    await tester.tap(find.text('7'));
    await tester.tap(find.text('+'));
    await tester.tap(find.text('3'));
    await tester.tap(find.text('='));
    await tester.pumpAndSettle();
    expect(state.calculatorDisplay, '10');
  });

  testWidgets(
    'Amharic selection drives AI and English-to-Amharic translation',
    (tester) async {
      final api = _FakeNetsaApi();
      final state = AppState(api: api);
      state.chooseLanguage('አማርኛ · Amharic');
      state.navigate('chat');
      await tester.pumpWidget(_appWithState(state));
      await tester.enterText(
        find.widgetWithText(TextField, 'Message'),
        'I need help.',
      );
      await tester.ensureVisible(find.text('Send message'));
      await tester.tap(find.text('Send message'));
      await tester.pumpAndSettle();
      expect(api.requestedLanguage, 'am');

      state.navigate('language');
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'English text to translate'),
        'Hello, I need help.',
      );
      await tester.ensureVisible(find.text('Translate English to Amharic'));
      await tester.tap(find.text('Translate English to Amharic'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Amharic translation of: Hello, I need help.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'bottom navigation and back navigation select their destinations',
    (tester) async {
      final state = AppState();
      await tester.pumpWidget(_appWithState(state));
      state.navigate('digital');
      await tester.pumpAndSettle();
      expect(state.screen, 'digital');

      await tester.tap(find.text('Safety').last);
      await tester.pumpAndSettle();
      expect(state.screen, 'sos');

      state.navigate('contacts');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(state.screen, 'sos');
    },
  );
}
