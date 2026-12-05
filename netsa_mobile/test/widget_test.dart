import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netsa_mobile/core/constants/app_colors.dart';
import 'package:netsa_mobile/models/ai_results.dart';
import 'package:netsa_mobile/models/auth_session.dart';
import 'package:netsa_mobile/models/demo_contact.dart';
import 'package:netsa_mobile/models/demo_referral.dart';
import 'package:netsa_mobile/models/emergency_alert.dart';
import 'package:netsa_mobile/models/support_provider.dart';
import 'package:netsa_mobile/screens/app_shell.dart';
import 'package:netsa_mobile/services/app_state.dart';
import 'package:netsa_mobile/services/netsa_api.dart';
import 'package:netsa_mobile/services/voice_service.dart';
import 'package:netsa_mobile/widgets/app_card.dart';

Widget _appWithState(AppState state) =>
    MaterialApp(home: AppShell(state: state));

class _FakeNetsaApi implements NetsaApi {
  String? requestedLanguage;
  String analysisResult =
      'POSSIBLE_THREAT\nPossible image-based blackmail or sextortion.';
  List<SupportProvider> seededProviders = const [
    SupportProvider(
      id: 'prov-1',
      organizationName: 'Verified Care Center',
      description: 'Confidential counseling and medical support',
      organizationType: 'CLINIC',
      phoneNumber: '+251911000111',
      region: 'Addis Ababa',
      city: 'Addis Ababa',
      availableLanguages: ['en', 'am'],
      verificationStatus: 'VERIFIED',
      availabilityStatus: 'AVAILABLE',
      referralEnabled: true,
      services: [
        ProviderServiceItem(
          id: 'srv-1',
          category: 'COUNSELING',
          serviceType: 'Counseling',
        ),
      ],
    ),
  ];
  final List<DemoContact> _contacts = [];
  final List<DemoReferral> _referrals = [];
  String role = 'USER';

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
  Future<ChatReplyResult> replyDetailed({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  }) async {
    final text = await reply(
      message: message,
      language: language,
      history: history,
    );
    return ChatReplyResult(
      response: text,
      language: language,
      providers: seededProviders,
    );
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
  Future<ThreatAnalysisResult> analyzeMessageDetailed({
    required String text,
    required String language,
  }) async {
    final parts = analysisResult.split('\n');
    return ThreatAnalysisResult(
      classification: parts.first,
      explanation: parts.skip(1).join('\n'),
      supportPathways: const ['digital_safety', 'LEGAL'],
      providers: seededProviders,
    );
  }

  @override
  Future<VoiceSynthesisResult> synthesizeVoice({
    required String text,
    required String language,
  }) async => const VoiceSynthesisResult(
    audioUrl: 'https://example.com/audio.mp3',
    format: 'mp3_44100',
    voiceId: 'voice-1',
  );

  @override
  Future<String> transcribeVoice({
    required String filePath,
    required String language,
  }) async => 'Transcribed help question';

  @override
  Future<AuthSession> register({
    String? email,
    String? phoneNumber,
    String? displayName,
    required String password,
  }) async => AuthSession(
    accessToken: 'fake-token',
    user: AuthUser(
      id: 'user-1',
      email: email,
      phoneNumber: phoneNumber,
      displayName: displayName ?? 'Tester',
      role: role,
    ),
  );

  @override
  Future<AuthSession> login({
    required String emailOrPhone,
    required String password,
  }) async => AuthSession(
    accessToken: 'fake-token',
    user: AuthUser(
      id: 'user-1',
      email: emailOrPhone.contains('@') ? emailOrPhone : null,
      phoneNumber: emailOrPhone.contains('@') ? null : emailOrPhone,
      displayName: role == 'ORGANIZATION' ? 'Verified Care Center' : 'Aster',
      role: role,
    ),
  );

  @override
  Future<SupportCategoriesResponse> getSupportCategories() async =>
      const SupportCategoriesResponse(
        categories: ['LEGAL', 'HEALTH', 'SHELTER', 'COUNSELING'],
        regions: ['Addis Ababa', 'Oromia'],
      );

  @override
  Future<List<SupportProvider>> listProviders({
    String? category,
    String? region,
    String? city,
    String? language,
    String? query,
    double? latitude,
    double? longitude,
    double radiusKm = 20,
  }) async => seededProviders;

  @override
  Future<SupportProvider> getProvider(String providerId) async =>
      seededProviders.first;

  @override
  Future<List<DemoContact>> listTrustedContacts({
    required String token,
  }) async => List.of(_contacts);

  @override
  Future<DemoContact> addTrustedContact({
    required String token,
    required String contactName,
    String? relationship,
    required String phoneNumber,
    bool isPrimary = false,
  }) async {
    final created = DemoContact(
      id: 'c-${_contacts.length + 1}',
      name: contactName,
      phone: phoneNumber,
      relationship: relationship,
      isPrimary: isPrimary,
      isVerified: true,
    );
    _contacts.add(created);
    return created;
  }

  @override
  Future<void> deleteTrustedContact({
    required String token,
    required String contactId,
  }) async {
    _contacts.removeWhere((c) => c.id == contactId);
  }

  @override
  Future<EmergencyAlertRecord> createEmergencyAlert({
    required String token,
    required List<String> contactIds,
    required bool consentGiven,
  }) async => EmergencyAlertRecord(
    id: 'alert-1',
    status: 'CREATED_NOT_SENT',
    deliveryStatus: 'NOT_SENT',
    recipients: [
      for (final id in contactIds)
        EmergencyAlertRecipient(
          contactId: id,
          acknowledgementToken: 'tok-$id',
        ),
    ],
  );

  @override
  Future<EmergencyAlertRecord> getEmergencyAlert({
    required String token,
    required String alertId,
  }) async => const EmergencyAlertRecord(
    id: 'alert-1',
    status: 'CREATED_NOT_SENT',
    deliveryStatus: 'NOT_SENT',
    recipients: [],
  );

  @override
  Future<bool> acknowledgeEmergencyAlert({
    required String acknowledgementToken,
  }) async => true;

  @override
  Future<DemoReferral> createReferral({
    required String token,
    required String providerId,
    required String serviceType,
    String? optionalMessage,
    required bool consentGiven,
    bool shareContactDetails = false,
  }) async {
    final created = DemoReferral(
      id: 'ref-${_referrals.length + 1}',
      providerId: providerId,
      type: serviceType,
      message: optionalMessage ?? '',
      status: 'PENDING',
    );
    _referrals.add(created);
    return created;
  }

  @override
  Future<List<DemoReferral>> listMyReferrals({required String token}) async =>
      List.of(_referrals);

  @override
  Future<DemoReferral> cancelReferral({
    required String token,
    required String referralId,
  }) async {
    final item = _referrals.firstWhere((r) => r.id == referralId);
    item.status = 'CANCELLED';
    return item;
  }

  @override
  Future<OrganizationDashboardData> getOrganizationDashboard({
    required String token,
  }) async => OrganizationDashboardData(
    totalReferrals: _referrals.length,
    pendingReferrals: _referrals.where((r) => r.status == 'PENDING').length,
    acknowledgedReferrals: _referrals
        .where((r) => r.status == 'ACKNOWLEDGED')
        .length,
    referrals: List.of(_referrals),
  );

  @override
  Future<DemoReferral> updateOrganizationReferralStatus({
    required String token,
    required String referralId,
    required String status,
  }) async {
    final item = _referrals.firstWhere((r) => r.id == referralId);
    item.status = status;
    return item;
  }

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

class _FakeVoiceService implements VoiceService {
  final _controller = StreamController<VoiceBridgeEvent>.broadcast();
  final List<String> spokenTexts = [];
  bool micGranted = true;
  bool listening = false;

  @override
  Stream<VoiceBridgeEvent> get events => _controller.stream;

  @override
  Future<bool> hasMicPermission() async => micGranted;

  @override
  Future<bool> requestMicPermission() async => micGranted;

  @override
  Future<Map<String, dynamic>> startListening({
    required String language,
    bool preferRecorder = false,
  }) async {
    listening = true;
    _controller.add(const VoiceBridgeEvent(type: 'listening', mode: 'speech_recognizer'));
    return {'started': true, 'mode': 'speech_recognizer'};
  }

  @override
  Future<Map<String, dynamic>> stopListening() async {
    listening = false;
    _controller.add(
      const VoiceBridgeEvent(type: 'final', text: 'Where can I get safe shelter?'),
    );
    return {'stopped': true, 'mode': 'speech_recognizer'};
  }

  @override
  Future<void> cancelListening() async {
    listening = false;
    _controller.add(const VoiceBridgeEvent(type: 'canceled'));
  }

  @override
  Future<void> speakText({required String text, required String language}) async {
    spokenTexts.add(text);
    _controller.add(const VoiceBridgeEvent(type: 'tts_start'));
    _controller.add(const VoiceBridgeEvent(type: 'tts_done'));
  }

  @override
  Future<void> playAudioUrl(String url) async {}

  @override
  Future<void> stopSpeaking() async {
    _controller.add(const VoiceBridgeEvent(type: 'tts_done'));
  }

  @override
  void dispose() {
    _controller.close();
  }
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

    final state = AppState(api: _FakeNetsaApi());
    await tester.pumpWidget(_appWithState(state));
    const prototypeScreens = [
      'welcome',
      'auth',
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
    'Amharic, Afaan Oromoo, and Tigrinya selection localize UI and drive AI',
    (tester) async {
      final api = _FakeNetsaApi();
      final state = AppState(api: api);
      state.chooseLanguage('አማርኛ · Amharic');
      state.navigate('chat');
      await tester.pumpWidget(_appWithState(state));
      expect(find.text('እንዴት ልንረዳዎት እንችላለን?'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'መልእክት'),
        'I need help.',
      );
      await tester.ensureVisible(find.text('መልእክት ላክ'));
      await tester.tap(find.text('መልእክት ላክ'));
      await tester.pumpAndSettle();
      expect(api.requestedLanguage, 'am');

      state.navigate('language');
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'የሚተረጎም የእንግሊዝኛ ጽሑፍ'),
        'Hello, I need help.',
      );
      await tester.ensureVisible(find.text('Translate English to Amharic'));
      await tester.tap(find.text('Translate English to Amharic'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Amharic translation of: Hello, I need help.'),
        findsOneWidget,
      );

      state.chooseLanguage('Afaan Oromoo');
      await tester.pumpAndSettle();
      expect(find.text('Afaan kee filadhu'), findsOneWidget);

      state.chooseLanguage('ትግርኛ · Tigrinya');
      await tester.pumpAndSettle();
      expect(find.text('ቋንቋኻ ምረጽ'), findsOneWidget);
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

  testWidgets('UI matches final design structure across updated screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState();
    await tester.pumpWidget(_appWithState(state));

    expect(
      tester.getTopLeft(find.text('netsa')).dy,
      lessThan(tester.getTopLeft(find.text('Safety.\nOn your terms.')).dy),
    );

    state.navigate('home');
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('netsa')).dy,
      lessThan(tester.getTopLeft(find.text('Support, on your terms.')).dy),
    );
    expect(find.byType(AppTileGrid), findsOneWidget);

    state.navigate('pathways');
    await tester.pumpAndSettle();
    expect(find.byType(AppTileGrid), findsOneWidget);

    state.navigate('referrals');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Organization dashboard'));
    await tester.pumpAndSettle();
    expect(state.screen, 'dashboard');
    expect(find.text('Referral workspace'), findsOneWidget);

    state.navigate('disguise');
    await tester.pumpAndSettle();
    final disguiseMaterials = tester.widgetList<Material>(find.byType(Material));
    expect(
      disguiseMaterials.any((m) => m.color == AppColors.calculatorBackground),
      isTrue,
    );
  });

  testWidgets('burgundy color palette and aligned icons are applied', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(_appWithState(state));

    final logoText = tester.widget<Text>(find.text('netsa'));
    expect(logoText.style?.color, const Color(0xFF972B56));

    final dotText = tester.widget<Text>(find.text('.'));
    expect(dotText.style?.color, const Color(0xFFCA5689));

    final primaryButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Get started'),
    );
    expect(
      primaryButton.style?.backgroundColor?.resolve({}),
      const Color(0xFF9D295C),
    );

    state.navigate('home');
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.exit_to_app_rounded), findsOneWidget);
    expect(find.byIcon(Icons.shield_outlined), findsWidgets);
    expect(find.byIcon(Icons.phonelink_lock_outlined), findsOneWidget);
    expect(find.byIcon(Icons.healing_outlined), findsOneWidget);
    expect(find.byIcon(Icons.psychology_outlined), findsOneWidget);

    final heroContainer = tester.widget<Container>(
      find.byWidgetPredicate((widget) {
        if (widget is! Container) return false;
        final decoration = widget.decoration;
        return decoration is BoxDecoration && decoration.gradient != null;
      }),
    );
    final gradient =
        (heroContainer.decoration! as BoxDecoration).gradient!
            as LinearGradient;
    expect(gradient.colors, const [Color(0xFFA93666), Color(0xFFCA5689)]);
  });

  testWidgets(
    'authenticated survivor can browse verified providers, submit referral, and manage contacts',
    (tester) async {
      final api = _FakeNetsaApi();
      final state = AppState(api: api);
      await tester.pumpWidget(_appWithState(state));

      state.navigate('auth');
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Email or phone number'),
        'aster@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'very-long-password',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(state.isAuthenticated, isTrue);

      state.navigate('support');
      await tester.pumpAndSettle();
      expect(find.text('Verified Care Center'), findsOneWidget);

      await tester.ensureVisible(find.text('Verified Care Center'));
      await tester.tap(find.text('Verified Care Center'));
      await tester.pumpAndSettle();
      expect(find.text('Prepare referral'), findsOneWidget);

      await tester.ensureVisible(find.text('Prepare referral'));
      await tester.tap(find.text('Prepare referral'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text('Share my contact details with this organization.'),
      );
      await tester.tap(
        find.text('Share my contact details with this organization.'),
      );
      await tester.ensureVisible(
        find.text('I consent to send this referral.'),
      );
      await tester.tap(find.text('I consent to send this referral.'));
      await tester.ensureVisible(find.text('Submit referral'));
      await tester.tap(find.text('Submit referral'));
      await tester.pumpAndSettle();
      expect(state.screen, 'referrals');
      expect(find.text('PENDING'), findsOneWidget);
    },
  );

  testWidgets(
    'signing in from welcome navigates into home instead of back to welcome',
    (tester) async {
      final api = _FakeNetsaApi();
      final state = AppState(api: api);
      await tester.pumpWidget(_appWithState(state));

      await tester.ensureVisible(find.text('Sign in or create account'));
      await tester.tap(find.text('Sign in or create account'));
      await tester.pumpAndSettle();
      expect(state.screen, 'auth');

      await tester.enterText(
        find.widgetWithText(TextField, 'Email or phone number'),
        '0911123456',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'very-long-password',
      );
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Sign in'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(state.isAuthenticated, isTrue);
      expect(state.screen, 'home');
    },
  );

  testWidgets(
    'voice assistant supports live voice input without simulated voice button',
    (tester) async {
      final api = _FakeNetsaApi();
      final voice = _FakeVoiceService();
      final state = AppState(api: api, voiceService: voice);
      state.navigate('voice');

      await tester.pumpWidget(_appWithState(state));
      await tester.pumpAndSettle();

      expect(find.text('Simulate voice input'), findsNothing);
      expect(find.text('Tap to speak'), findsOneWidget);

      await tester.ensureVisible(find.text('Tap to speak'));
      await tester.tap(find.text('Tap to speak'));
      await tester.pumpAndSettle();
      expect(find.text('Stop & send'), findsOneWidget);

      await tester.ensureVisible(find.text('Stop & send'));
      await tester.tap(find.text('Stop & send'));
      await tester.pumpAndSettle();

      expect(find.text('Where can I get safe shelter?'), findsOneWidget);
      expect(find.textContaining('Live demo response in en'), findsOneWidget);
      expect(voice.spokenTexts, isNotEmpty);
      expect(state.screen, 'voice');
    },
  );
}
