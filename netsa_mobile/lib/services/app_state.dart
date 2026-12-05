import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/localization/app_strings.dart';
import '../models/ai_results.dart';
import '../models/auth_session.dart';
import '../models/chat_message.dart';
import '../models/demo_contact.dart';
import '../models/demo_record.dart';
import '../models/demo_referral.dart';
import '../models/emergency_alert.dart';
import '../models/sos_models.dart';
import '../models/support_provider.dart';
import 'l_gesture_recognizer.dart';
import 'netsa_api.dart';
import 'sos_service.dart';
import 'voice_service.dart';

class AppState extends ChangeNotifier {
  AppState({NetsaApi? api, SosService? sosService, VoiceService? voiceService})
    : _api = api ?? NetsaApiClient(),
      _ownsApi = api == null,
      _sos = sosService ?? MethodChannelSosService(),
      _ownsSos = sosService == null,
      _voice = voiceService ?? MethodChannelVoiceService(),
      _ownsVoice = voiceService == null {
    _sosSubscription = _sos.dispatchEvents.listen((event) {
      lastSosDispatch = event;
      sosDispatchLoading = false;
      notifyListeners();
    });
    _voiceSubscription = _voice.events.listen(_handleVoiceEvent);
  }

  final NetsaApi _api;
  final bool _ownsApi;
  final SosService _sos;
  final bool _ownsSos;
  final VoiceService _voice;
  final bool _ownsVoice;
  StreamSubscription<SosDispatchResult>? _sosSubscription;
  StreamSubscription<VoiceBridgeEvent>? _voiceSubscription;
  final VolumePatternDetector _volumeDetector = VolumePatternDetector();

  SosConfig sosConfig = const SosConfig();
  SosPermissionStatus sosStatus = const SosPermissionStatus();
  SosDispatchResult? lastSosDispatch;
  bool sosDispatchLoading = false;
  bool _sosInitialized = false;

  String screen = 'welcome';
  final List<String> _history = [];
  String language = 'English';

  AuthSession? session;
  bool authLoading = false;
  String? authError;

  final List<DemoContact> contacts = [];
  bool contactsLoading = false;
  String? contactsError;

  EmergencyAlertRecord? latestAlert;
  bool alertLoading = false;
  String? alertError;
  bool alertAcknowledged = false;

  final List<DemoRecord> records = [];
  final List<DemoReferral> referrals = [];
  bool referralsLoading = false;
  String? referralsError;

  OrganizationDashboardData? organizationDashboard;
  bool orgLoading = false;
  String? orgError;

  final List<ChatMessage> messages = [];
  List<SupportProvider> chatProviders = [];

  final Map<String, bool> preferences = {
    'gesture': false,
    'voice': false,
    'location': false,
    'neutral': false,
  };
  String draft = '';
  String category = 'Physical violence';
  bool sessionActive = false;
  String calculatorDisplay = '0';
  String secretPhrase = '';
  String gesturePattern = 'Triple shake';
  String threatText = '';
  String threatAnalysis = '';
  List<String> threatPathways = [];
  List<SupportProvider> threatProviders = [];
  bool threatAnalysisLoading = false;
  String? threatAnalysisError;

  String directoryFilter = 'All';
  String? regionFilter;
  String providerSearchQuery = '';
  List<String> regions = const [
    'Addis Ababa',
    'Oromia',
    'Amhara',
    'Tigray',
    'Sidama',
    'Somali',
    'Afar',
    'Harari',
    'Dire Dawa',
    'Benishangul-Gumuz',
    'Gambela',
    'South Ethiopia',
    'Central Ethiopia',
    'Southwest Ethiopia Peoples\' Region',
  ];
  List<SupportProvider> providers = [];
  bool providersLoading = false;
  String? providersError;
  SupportProvider? selectedProvider;

  String service = 'Counseling';
  String referralMessage = '';
  bool referralConsent = false;
  bool shareContactDetails = false;
  bool referralSubmitting = false;

  String ussdChoice = '';
  bool chatLoading = false;
  String? chatError;
  bool translationLoading = false;
  String? translationError;
  String translationResult = '';
  bool voiceLoading = false;
  bool voiceListening = false;
  bool voiceSpeaking = false;
  double voiceLevel = 0.0;
  String voiceTranscript = '';
  String voiceReply = '';
  String voiceStatusMessage = '';
  String voiceRecordingMode = '';
  String? voiceError;
  VoiceSynthesisResult? voiceResult;
  bool _triedRecorderFallback = false;

  int _chatRequestVersion = 0;
  int _translationRequestVersion = 0;
  int _threatAnalysisRequestVersion = 0;
  int _providersRequestVersion = 0;

  bool get isAuthenticated => session != null;
  bool get isOrganization => session?.user.isOrganization ?? false;
  String? get authToken => session?.accessToken;

  String get languageCode => switch (language) {
    'አማርኛ · Amharic' => 'am',
    'Afaan Oromoo' => 'om',
    'ትግርኛ · Tigrinya' => 'ti',
    _ => 'en',
  };

  String tr(String english) => AppStrings.tr(languageCode, english);

  bool get canGoBack =>
      _history.isNotEmpty || (screen != 'home' && screen != 'welcome');

  String? get previousScreen => _history.isEmpty ? null : _history.last;

  void clearAuthError() {
    if (authError == null) return;
    authError = null;
    notifyListeners();
  }

  void navigate(String destination) {
    if (destination == screen) return;
    _history.add(screen);
    screen = destination;
    notifyListeners();
    _onEnterScreen(destination);
  }

  void navigateTab(String destination) {
    if (destination == screen) return;
    _history.clear();
    screen = destination;
    notifyListeners();
    _onEnterScreen(destination);
  }

  bool goBack() {
    if (_history.isEmpty) {
      if (screen != 'home' && screen != 'welcome') {
        screen = 'home';
        notifyListeners();
        return true;
      }
      return false;
    }
    screen = _history.removeLast();
    notifyListeners();
    return true;
  }

  void _onEnterScreen(String destination) {
    if (destination == 'support') {
      loadSupportDirectory();
    } else if (destination == 'contacts' && isAuthenticated) {
      loadContacts();
    } else if (destination == 'referrals' && isAuthenticated) {
      loadMyReferrals();
    } else if (destination == 'dashboard' && isOrganization) {
      loadOrganizationDashboard();
    } else if (destination == 'sos' ||
        destination == 'activation' ||
        destination == 'offline') {
      refreshSosStatus();
    }
  }

  Future<void> initLocalSos() async {
    if (_sosInitialized) return;
    _sosInitialized = true;
    final snapshot = await _sos.loadLocalState();
    var changed = false;
    if (snapshot.language.isNotEmpty && snapshot.language != language) {
      language = snapshot.language;
      changed = true;
    }
    if (contacts.isEmpty && snapshot.contacts.isNotEmpty) {
      contacts.addAll(snapshot.contacts);
      changed = true;
    }
    if (snapshot.status.supported) {
      sosConfig = snapshot.config;
      sosStatus = snapshot.status;
      preferences['gesture'] = sosConfig.lGestureEnabled;
      preferences['location'] = sosConfig.includeLocation;
      gesturePattern = sosConfig.volumePattern;
      sessionActive = sosConfig.protectionActive || snapshot.status.protectionServiceRunning;
      if (snapshot.lastDispatch != null) {
        lastSosDispatch = snapshot.lastDispatch;
      }
      if (sosConfig.protectionActive && !snapshot.status.protectionServiceRunning) {
        final started = await _sos.startProtectionService();
        if (started) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          sosStatus = await _sos.getStatus();
          sessionActive = sosStatus.protectionServiceRunning || sosConfig.protectionActive;
        }
      }
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> refreshSosStatus() async {
    final status = await _sos.getStatus();
    if (!status.supported) return;
    sosStatus = status;
    sessionActive = status.protectionServiceRunning || sosConfig.protectionActive;
    notifyListeners();
  }

  Future<SosPermissionStatus> requestSosPermissions() async {
    sosStatus = await _sos.requestPermissions();
    notifyListeners();
    return sosStatus;
  }

  Future<SosPermissionStatus> requestBackgroundLocationPermission() async {
    sosStatus = await _sos.requestBackgroundLocationPermission();
    notifyListeners();
    return sosStatus;
  }

  Future<void> updateSosConfig(SosConfig nextConfig) async {
    final prevActive = sosConfig.protectionActive;
    sosConfig = nextConfig;
    preferences['gesture'] = nextConfig.lGestureEnabled;
    preferences['location'] = nextConfig.includeLocation;
    gesturePattern = nextConfig.volumePattern;
    sessionActive = nextConfig.protectionActive;
    notifyListeners();
    await _sos.saveConfig(nextConfig);
    if (nextConfig.protectionActive != prevActive) {
      if (nextConfig.protectionActive) {
        await _sos.startProtectionService();
      } else {
        await _sos.stopProtectionService();
      }
      await refreshSosStatus();
    }
  }

  Future<bool> toggleSosProtection() async {
    final enabling = !(sosStatus.protectionServiceRunning || sosConfig.protectionActive);
    if (enabling) {
      await requestSosPermissions();
      final started = await _sos.startProtectionService();
      sosConfig = sosConfig.copyWith(protectionActive: started);
      sessionActive = sosConfig.protectionActive;
      await _sos.saveConfig(sosConfig);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await refreshSosStatus();
      notifyListeners();
      return started;
    } else {
      await _sos.stopProtectionService();
      sosConfig = sosConfig.copyWith(protectionActive: false);
      sessionActive = false;
      await _sos.saveConfig(sosConfig);
      await refreshSosStatus();
      notifyListeners();
      return true;
    }
  }

  Future<bool> openOverlaySettings() => _sos.openOverlaySettings();
  Future<bool> openAccessibilitySettings() => _sos.openAccessibilitySettings();
  Future<bool> openSystemEmergencySosSettings() =>
      _sos.openSystemEmergencySosSettings();
  Future<bool> launchLockScreenPad() => _sos.launchLockScreenPad();

  Future<SosDispatchResult> triggerLocalSos(String triggerSource) async {
    sosDispatchLoading = true;
    notifyListeners();
    try {
      await _sos.saveContacts(contacts);
      await _sos.saveConfig(sosConfig);
      final result = await _sos.triggerSos(
        triggerSource: triggerSource,
        contacts: contacts,
        config: sosConfig,
      );
      lastSosDispatch = result;
      return result;
    } finally {
      sosDispatchLoading = false;
      notifyListeners();
    }
  }

  Future<bool> handleInAppVolumeKey(String direction) async {
    if (!sosConfig.volumePatternEnabled) return false;
    final matched = _volumeDetector.record(
      direction,
      pattern: sosConfig.volumePattern,
    );
    if (matched) {
      await triggerLocalSos('Volume button (${sosConfig.volumePattern})');
      return true;
    }
    return false;
  }

  void chooseLanguage(String value) {
    language = value;
    notifyListeners();
    _sos.saveLanguage(value);
  }

  void setPreference(String key, bool value) {
    preferences[key] = value;
    if (key == 'gesture') {
      sosConfig = sosConfig.copyWith(lGestureEnabled: value);
      _sos.saveConfig(sosConfig);
    } else if (key == 'location') {
      sosConfig = sosConfig.copyWith(includeLocation: value);
      _sos.saveConfig(sosConfig);
    }
    notifyListeners();
  }

  void saveActivation(String phrase, String pattern) {
    secretPhrase = phrase.trim();
    gesturePattern = pattern;
    if (SosConfig.supportedVolumePatterns.contains(pattern)) {
      sosConfig = sosConfig.copyWith(volumePattern: pattern);
      _sos.saveConfig(sosConfig);
    }
    navigate('sos');
  }

  Future<bool> login(String emailOrPhone, String password) async {
    authError = null;
    if (emailOrPhone.trim().isEmpty || password.isEmpty) {
      authError = 'Enter your email or phone number and password.';
      notifyListeners();
      return false;
    }
    authLoading = true;
    notifyListeners();
    try {
      session = await _api.login(
        emailOrPhone: emailOrPhone,
        password: password,
      );
      await _syncAfterAuth();
      return true;
    } on NetsaApiException catch (error) {
      authError = error.message;
      return false;
    } catch (_) {
      authError = 'Sign in failed. Please try again.';
      return false;
    } finally {
      authLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    String? email,
    String? phoneNumber,
    String? displayName,
    required String password,
  }) async {
    authError = null;
    final hasEmail = email != null && email.trim().isNotEmpty;
    final hasPhone = phoneNumber != null && phoneNumber.trim().isNotEmpty;
    if (!hasEmail && !hasPhone) {
      authError = 'Provide an email address or Ethiopian phone number.';
      notifyListeners();
      return false;
    }
    if (password.length < 12) {
      authError = 'Password must be at least 12 characters.';
      notifyListeners();
      return false;
    }
    authLoading = true;
    notifyListeners();
    try {
      session = await _api.register(
        email: email,
        phoneNumber: phoneNumber,
        displayName: displayName,
        password: password,
      );
      await _syncAfterAuth();
      return true;
    } on NetsaApiException catch (error) {
      authError = error.message;
      return false;
    } catch (_) {
      authError = 'Account creation failed. Please try again.';
      return false;
    } finally {
      authLoading = false;
      notifyListeners();
    }
  }

  Future<void> _syncAfterAuth() async {
    if (!isAuthenticated) return;
    if (isOrganization) {
      await loadOrganizationDashboard();
    } else {
      await Future.wait([loadContacts(), loadMyReferrals()]);
    }
  }

  void logout() {
    session = null;
    authError = null;
    contacts.clear();
    _sos.saveContacts(contacts);
    sosConfig = const SosConfig();
    _sos.saveConfig(sosConfig);
    lastSosDispatch = null;
    sosDispatchLoading = false;
    referrals.clear();
    latestAlert = null;
    alertError = null;
    alertAcknowledged = false;
    organizationDashboard = null;
    orgError = null;
    notifyListeners();
  }

  void _handleAuthFailure(NetsaApiException error) {
    if (error.statusCode == 401 && isAuthenticated) {
      session = null;
      authError = 'Your session expired. Please sign in again.';
    }
  }

  Future<void> loadContacts() async {
    final token = authToken;
    if (token == null) return;
    contactsLoading = true;
    contactsError = null;
    notifyListeners();
    try {
      final loaded = await _api.listTrustedContacts(token: token);
      contacts
        ..clear()
        ..addAll(loaded);
      await _sos.saveContacts(contacts);
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      contactsError = error.message;
    } catch (_) {
      contactsError = 'Could not load trusted contacts.';
    } finally {
      contactsLoading = false;
      notifyListeners();
    }
  }

  bool addContact(
    String name,
    String phone, {
    String? relationship,
    bool isPrimary = false,
  }) {
    if (name.trim().isEmpty || phone.trim().isEmpty) return false;
    contacts.add(
      DemoContact(
        name: name.trim(),
        phone: phone.trim(),
        relationship: relationship?.trim().isEmpty == true
            ? null
            : relationship?.trim(),
        isPrimary: isPrimary,
      ),
    );
    _sos.saveContacts(contacts);
    notifyListeners();
    return true;
  }

  Future<bool> addContactRemote({
    required String name,
    required String phone,
    String? relationship,
    bool isPrimary = false,
  }) async {
    final token = authToken;
    if (token == null) {
      return addContact(name, phone);
    }
    if (name.trim().isEmpty || phone.trim().isEmpty) {
      contactsError = 'Enter a name and Ethiopian phone number.';
      notifyListeners();
      return false;
    }
    contactsLoading = true;
    contactsError = null;
    notifyListeners();
    try {
      await _api.addTrustedContact(
        token: token,
        contactName: name,
        relationship: relationship,
        phoneNumber: phone,
        isPrimary: isPrimary,
      );
      await loadContacts();
      return true;
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      contactsError = error.message;
      contactsLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      contactsError = 'Could not save trusted contact.';
      contactsLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> removeContact(int index) async {
    if (index < 0 || index >= contacts.length) return;
    final contact = contacts[index];
    final token = authToken;
    if (token != null && contact.id != null) {
      contactsLoading = true;
      contactsError = null;
      notifyListeners();
      try {
        await _api.deleteTrustedContact(token: token, contactId: contact.id!);
        contacts.removeAt(index);
        await _sos.saveContacts(contacts);
      } on NetsaApiException catch (error) {
        _handleAuthFailure(error);
        contactsError = error.message;
      } catch (_) {
        contactsError = 'Could not remove trusted contact.';
      } finally {
        contactsLoading = false;
        notifyListeners();
      }
      return;
    }
    contacts.removeAt(index);
    await _sos.saveContacts(contacts);
    notifyListeners();
  }

  List<DemoContact> get verifiedContacts =>
      contacts.where((c) => c.id != null && c.isVerified).toList();

  Future<bool> createBackendEmergencyAlert(List<String> contactIds) async {
    final token = authToken;
    if (token == null) return false;
    alertLoading = true;
    alertError = null;
    alertAcknowledged = false;
    notifyListeners();
    try {
      latestAlert = await _api.createEmergencyAlert(
        token: token,
        contactIds: contactIds,
        consentGiven: true,
      );
      return true;
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      alertError = error.message;
      return false;
    } catch (_) {
      alertError = 'Could not create emergency alert record.';
      return false;
    } finally {
      alertLoading = false;
      notifyListeners();
    }
  }

  Future<bool> acknowledgeAlertWithToken(String token) async {
    alertLoading = true;
    alertError = null;
    notifyListeners();
    try {
      final ok = await _api.acknowledgeEmergencyAlert(
        acknowledgementToken: token,
      );
      alertAcknowledged = ok;
      return ok;
    } on NetsaApiException catch (error) {
      alertError = error.message;
      return false;
    } catch (_) {
      alertError = 'Could not acknowledge alert token.';
      return false;
    } finally {
      alertLoading = false;
      notifyListeners();
    }
  }

  void toggleSession() {
    toggleSosProtection();
  }

  void setReportDraft(String text, String selectedCategory) {
    draft = text;
    category = selectedCategory;
  }

  bool reviewReport(String text, String selectedCategory) {
    if (text.trim().isEmpty) return false;
    draft = text.trim();
    category = selectedCategory;
    navigate('review');
    return true;
  }

  void saveReport() {
    if (draft.trim().isNotEmpty) {
      records.add(DemoRecord(title: category, text: draft));
    }
    draft = '';
    navigate('vault');
  }

  void loadSampleThreat() {
    threatText = 'If you do not send money, I will post your private pictures.';
    threatAnalysis = '';
    threatPathways = [];
    threatProviders = [];
    threatAnalysisError = null;
    threatAnalysisLoading = false;
    _threatAnalysisRequestVersion++;
    notifyListeners();
  }

  void setThreatText(String value) {
    threatText = value;
    threatAnalysis = '';
    threatPathways = [];
    threatProviders = [];
    threatAnalysisError = null;
    _threatAnalysisRequestVersion++;
    threatAnalysisLoading = false;
    notifyListeners();
  }

  Future<bool> analyzeThreat(String value) async {
    final text = value.trim();
    if (text.isEmpty || threatAnalysisLoading) return false;
    final requestVersion = ++_threatAnalysisRequestVersion;
    threatText = text;
    threatAnalysis = '';
    threatPathways = [];
    threatProviders = [];
    threatAnalysisError = null;
    threatAnalysisLoading = true;
    notifyListeners();
    try {
      final result = await _api.analyzeMessageDetailed(
        text: text,
        language: languageCode,
      );
      if (requestVersion != _threatAnalysisRequestVersion) return true;
      threatAnalysis = result.summaryText;
      threatPathways = result.supportPathways;
      threatProviders = result.providers;
    } on NetsaApiException catch (error) {
      if (requestVersion != _threatAnalysisRequestVersion) return true;
      threatAnalysisError = error.message;
    } catch (_) {
      if (requestVersion != _threatAnalysisRequestVersion) return true;
      threatAnalysisError = 'Screening failed. Please try again.';
    } finally {
      if (requestVersion == _threatAnalysisRequestVersion) {
        threatAnalysisLoading = false;
        notifyListeners();
      }
    }
    return true;
  }

  void createThreatReport() {
    draft = threatText;
    category = 'Digital abuse';
    navigate('report');
  }

  void saveThreatEvidence() {
    if (threatText.isNotEmpty) {
      records.add(
        DemoRecord(title: 'Digital abuse · Demo message', text: threatText),
      );
    }
    navigate('vault');
  }

  Future<void> ask(String text) => sendMessage(text);

  Future<void> sendMessage(
    String text, {
    bool stayOnCurrentScreen = false,
  }) async {
    final prompt = text.trim();
    if (prompt.isEmpty || chatLoading) return;
    final requestVersion = ++_chatRequestVersion;
    final historyStart = messages.length > 10 ? messages.length - 10 : 0;
    final history = messages
        .skip(historyStart)
        .map(
          (message) => {
            'role': message.isUser ? 'user' : 'assistant',
            'content': message.text,
          },
        )
        .toList();
    chatError = null;
    chatLoading = true;
    messages.add(ChatMessage(text: prompt, isUser: true));
    if (!stayOnCurrentScreen) {
      screen = 'chat';
    }
    notifyListeners();
    try {
      final result = await _api.replyDetailed(
        message: prompt,
        language: languageCode,
        history: history,
      );
      if (requestVersion != _chatRequestVersion) return;
      messages.add(ChatMessage(text: result.response, isUser: false));
      chatProviders = result.providers;
      if (stayOnCurrentScreen) {
        voiceReply = result.response;
        await speakAiResponse(result.response);
      }
    } on NetsaApiException catch (error) {
      if (requestVersion != _chatRequestVersion) return;
      chatError = error.message;
      if (stayOnCurrentScreen) voiceError = error.message;
    } catch (_) {
      if (requestVersion != _chatRequestVersion) return;
      chatError = 'The AI could not respond. Please try again.';
      if (stayOnCurrentScreen) voiceError = chatError;
    } finally {
      if (requestVersion == _chatRequestVersion) {
        chatLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> translateText(
    String text, {
    String sourceLanguage = 'en',
    String? targetLanguage,
  }) async {
    final target = targetLanguage ?? (languageCode == 'en' ? 'am' : languageCode);
    final source = text.trim();
    translationResult = '';
    translationError = null;
    if (source.isEmpty) {
      translationError = 'Enter some text to translate.';
      notifyListeners();
      return;
    }
    if (source.length > 5000) {
      translationError = 'Please keep the text under 5,000 characters.';
      notifyListeners();
      return;
    }
    if (sourceLanguage == target) {
      translationError = 'Source and target languages must differ.';
      notifyListeners();
      return;
    }
    if (translationLoading) return;
    final requestVersion = ++_translationRequestVersion;
    translationLoading = true;
    notifyListeners();
    try {
      final result = await _api.translate(
        text: source,
        sourceLanguage: sourceLanguage,
        targetLanguage: target,
      );
      if (requestVersion != _translationRequestVersion) return;
      translationResult = result;
    } on NetsaApiException catch (error) {
      if (requestVersion != _translationRequestVersion) return;
      translationError = error.message;
    } catch (_) {
      if (requestVersion != _translationRequestVersion) return;
      translationError = 'Translation failed. Please try again.';
    } finally {
      if (requestVersion == _translationRequestVersion) {
        translationLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> translateEnglishToAmharic(String text) => translateText(
    text,
    sourceLanguage: 'en',
    targetLanguage: 'am',
  );

  Future<void> toggleVoiceListening() async {
    if (voiceListening) {
      await _voice.stopListening();
      return;
    }
    voiceError = null;
    voiceStatusMessage = '';
    _triedRecorderFallback = false;
    await _voice.stopSpeaking();

    var granted = await _voice.hasMicPermission();
    if (!granted) {
      granted = await _voice.requestMicPermission();
    }
    if (!granted) {
      voiceError = 'Microphone permission is required for voice input.';
      notifyListeners();
      return;
    }

    final res = await _voice.startListening(language: languageCode);
    if (res['started'] != true) {
      voiceError = (res['error'] as String?) ?? 'Could not start voice input.';
      notifyListeners();
      return;
    }
    voiceListening = true;
    voiceRecordingMode = (res['mode'] as String?) ?? '';
    voiceTranscript = '';
    voiceStatusMessage = voiceRecordingMode == 'recorder'
        ? 'Recording voice… tap Stop when done'
        : 'Listening… speak now';
    notifyListeners();
  }

  Future<void> cancelVoiceListening() async {
    await _voice.cancelListening();
    voiceListening = false;
    voiceLoading = false;
    voiceLevel = 0.0;
    voiceStatusMessage = '';
    notifyListeners();
  }

  Future<void> stopVoiceSpeaking() async {
    await _voice.stopSpeaking();
    voiceSpeaking = false;
    notifyListeners();
  }

  void _handleVoiceEvent(VoiceBridgeEvent event) {
    switch (event.type) {
      case 'listening':
        voiceListening = true;
        voiceRecordingMode = event.mode;
        voiceError = null;
        voiceStatusMessage = event.mode == 'recorder'
            ? 'Recording voice… tap Stop when done'
            : 'Listening… speak now';
        notifyListeners();
      case 'rms':
        voiceLevel = (event.db / 10.0).clamp(0.0, 1.0);
        notifyListeners();
      case 'partial':
        voiceTranscript = event.text;
        notifyListeners();
      case 'processing':
        voiceListening = false;
        voiceLevel = 0.0;
        voiceStatusMessage = 'Processing speech…';
        notifyListeners();
      case 'final':
        voiceListening = false;
        voiceLevel = 0.0;
        voiceTranscript = event.text;
        voiceStatusMessage = '';
        notifyListeners();
        _sendVoiceQuestion(event.text);
      case 'recorded_file':
        voiceListening = false;
        voiceLevel = 0.0;
        if (event.path.isNotEmpty) {
          _transcribeAndAsk(event.path);
        }
      case 'error':
        if (event.canFallbackToRecorder && !_triedRecorderFallback) {
          _triedRecorderFallback = true;
          _startRecorderFallback();
          return;
        }
        voiceListening = false;
        voiceLoading = false;
        voiceLevel = 0.0;
        voiceStatusMessage = '';
        voiceError = event.message.isEmpty ? 'Voice input failed.' : event.message;
        notifyListeners();
      case 'canceled':
        voiceListening = false;
        voiceLoading = false;
        voiceLevel = 0.0;
        voiceStatusMessage = '';
        notifyListeners();
      case 'tts_start':
        voiceSpeaking = true;
        notifyListeners();
      case 'tts_done':
        voiceSpeaking = false;
        notifyListeners();
      case 'tts_error':
        voiceSpeaking = false;
        voiceError = event.message.isEmpty ? 'Could not play voice.' : event.message;
        notifyListeners();
    }
  }

  Future<void> _startRecorderFallback() async {
    final res = await _voice.startListening(
      language: languageCode,
      preferRecorder: true,
    );
    if (res['started'] == true) {
      voiceListening = true;
      voiceRecordingMode = 'recorder';
      voiceError = null;
      voiceStatusMessage = 'Recording voice… tap Stop when done';
    } else {
      voiceListening = false;
      voiceError = (res['error'] as String?) ?? 'Could not record voice.';
    }
    notifyListeners();
  }

  Future<void> _transcribeAndAsk(String filePath) async {
    voiceLoading = true;
    voiceError = null;
    voiceStatusMessage = 'Transcribing voice…';
    notifyListeners();
    try {
      final transcript = await _api.transcribeVoice(
        filePath: filePath,
        language: languageCode,
      );
      voiceTranscript = transcript;
      voiceStatusMessage = '';
      voiceLoading = false;
      notifyListeners();
      await _sendVoiceQuestion(transcript);
    } on NetsaApiException catch (error) {
      voiceError = error.message;
      voiceStatusMessage = '';
      voiceLoading = false;
      notifyListeners();
    } catch (_) {
      voiceError = 'Could not transcribe voice. Please try again.';
      voiceStatusMessage = '';
      voiceLoading = false;
      notifyListeners();
    }
  }

  Future<void> _sendVoiceQuestion(String transcript) async {
    final clean = transcript.trim();
    if (clean.isEmpty) return;
    voiceError = null;
    voiceStatusMessage = 'Asking AI…';
    notifyListeners();
    await sendMessage(clean, stayOnCurrentScreen: true);
    voiceStatusMessage = '';
    notifyListeners();
  }

  Future<void> speakAiResponse(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    await synthesizeVoicePrompt(clean, lang: languageCode);
  }

  Future<void> synthesizeVoicePrompt(String text, {String? lang}) async {
    final trimmed = text.trim();
    final effectiveLang = lang ?? languageCode;
    voiceError = null;
    voiceResult = null;
    if (trimmed.isEmpty) {
      voiceError = 'Enter text to speak.';
      notifyListeners();
      return;
    }
    voiceLoading = true;
    notifyListeners();
    try {
      if (const {'am', 'om', 'ti'}.contains(effectiveLang)) {
        try {
          final result = await _api.synthesizeVoice(
            text: trimmed,
            language: effectiveLang,
          );
          voiceResult = result;
          await _voice.playAudioUrl(result.audioUrl);
          return;
        } catch (_) {
          // Fall back to on-device speech engine when backend voice service fails.
        }
      }
      await _voice.speakText(text: trimmed, language: effectiveLang);
    } catch (_) {
      voiceError = 'Voice playback failed. Please try again.';
    } finally {
      voiceLoading = false;
      notifyListeners();
    }
  }

  void clearChat() {
    _chatRequestVersion++;
    messages.clear();
    chatProviders = [];
    chatError = null;
    chatLoading = false;
    notifyListeners();
  }

  Future<void> loadSupportDirectory({
    double? latitude,
    double? longitude,
  }) async {
    final requestVersion = ++_providersRequestVersion;
    providersLoading = true;
    providersError = null;
    notifyListeners();
    try {
      final categoryParam = directoryFilter == 'All' ? null : directoryFilter;
      final results = await Future.wait([
        _api.getSupportCategories(),
        _api.listProviders(
          category: categoryParam,
          region: regionFilter,
          query: providerSearchQuery,
          latitude: latitude,
          longitude: longitude,
        ),
      ]);
      if (requestVersion != _providersRequestVersion) return;
      final cats = results[0] as SupportCategoriesResponse;
      if (cats.regions.isNotEmpty) {
        regions = cats.regions;
      }
      providers = results[1] as List<SupportProvider>;
    } on NetsaApiException catch (error) {
      if (requestVersion != _providersRequestVersion) return;
      providersError = error.message;
    } catch (_) {
      if (requestVersion != _providersRequestVersion) return;
      providersError = 'Could not load support directory.';
    } finally {
      if (requestVersion == _providersRequestVersion) {
        providersLoading = false;
        notifyListeners();
      }
    }
  }

  void setDirectoryFilter(String value) {
    directoryFilter = value;
    notifyListeners();
    loadSupportDirectory();
  }

  void setRegionFilter(String? value) {
    regionFilter = (value == null || value.isEmpty) ? null : value;
    notifyListeners();
    loadSupportDirectory();
  }

  void setProviderSearchQuery(String value) {
    providerSearchQuery = value;
    notifyListeners();
  }

  void openService(String value) {
    service = value;
    selectedProvider = null;
    directoryFilter = value;
    navigate('service');
    loadSupportDirectory();
  }

  void openProvider(SupportProvider provider) {
    selectedProvider = provider;
    if (provider.services.isNotEmpty) {
      final raw = provider.services.first.category;
      service = raw[0].toUpperCase() + raw.substring(1).toLowerCase();
    }
    navigate('service');
  }

  void updateReferral(
    String selectedService,
    String message,
    bool consent, {
    bool? shareContact,
  }) {
    service = selectedService;
    referralMessage = message;
    referralConsent = consent;
    if (shareContact != null) {
      shareContactDetails = shareContact;
    }
  }

  bool submitReferral(String selectedService, String message, bool consent) {
    if (!consent) return false;
    service = selectedService;
    referralMessage = message;
    referrals.add(
      DemoReferral(
        type: selectedService,
        message: message,
        status: 'Demo pending',
      ),
    );
    referralConsent = false;
    referralMessage = '';
    shareContactDetails = false;
    navigate('referrals');
    return true;
  }

  Future<bool> submitReferralRemote({
    required String providerId,
    required String serviceType,
    required String message,
    required bool consent,
    required bool shareContact,
  }) async {
    final token = authToken;
    if (token == null) {
      return submitReferral(serviceType, message, consent);
    }
    if (!consent) return false;
    referralSubmitting = true;
    referralsError = null;
    notifyListeners();
    try {
      await _api.createReferral(
        token: token,
        providerId: providerId,
        serviceType: serviceType,
        optionalMessage: message,
        consentGiven: consent,
        shareContactDetails: shareContact,
      );
      referralConsent = false;
      referralMessage = '';
      shareContactDetails = false;
      await loadMyReferrals();
      navigate('referrals');
      return true;
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      referralsError = error.message;
      return false;
    } catch (_) {
      referralsError = 'Could not submit referral.';
      return false;
    } finally {
      referralSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> loadMyReferrals() async {
    final token = authToken;
    if (token == null) return;
    referralsLoading = true;
    referralsError = null;
    notifyListeners();
    try {
      final loaded = await _api.listMyReferrals(token: token);
      referrals
        ..clear()
        ..addAll(loaded);
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      referralsError = error.message;
    } catch (_) {
      referralsError = 'Could not load referrals.';
    } finally {
      referralsLoading = false;
      notifyListeners();
    }
  }

  Future<void> cancelReferralRemote(String referralId) async {
    final token = authToken;
    if (token == null) return;
    referralsLoading = true;
    referralsError = null;
    notifyListeners();
    try {
      await _api.cancelReferral(token: token, referralId: referralId);
      await loadMyReferrals();
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      referralsError = error.message;
      referralsLoading = false;
      notifyListeners();
    } catch (_) {
      referralsError = 'Could not cancel referral.';
      referralsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadOrganizationDashboard() async {
    final token = authToken;
    if (token == null || !isOrganization) return;
    orgLoading = true;
    orgError = null;
    notifyListeners();
    try {
      organizationDashboard = await _api.getOrganizationDashboard(token: token);
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      orgError = error.message;
    } catch (_) {
      orgError = 'Could not load organization workspace.';
    } finally {
      orgLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateOrgReferralStatus(String referralId, String status) async {
    final token = authToken;
    if (token == null || !isOrganization) return;
    orgLoading = true;
    orgError = null;
    notifyListeners();
    try {
      await _api.updateOrganizationReferralStatus(
        token: token,
        referralId: referralId,
        status: status,
      );
      await loadOrganizationDashboard();
    } on NetsaApiException catch (error) {
      _handleAuthFailure(error);
      orgError = error.message;
      orgLoading = false;
      notifyListeners();
    } catch (_) {
      orgError = 'Could not update referral status.';
      orgLoading = false;
      notifyListeners();
    }
  }

  void acknowledgeReferral(int index) {
    if (index < 0 || index >= referrals.length) return;
    referrals[index].status = 'Acknowledged';
    notifyListeners();
  }

  void addEvidence(String title) {
    if (title.trim().isEmpty) return;
    records.add(DemoRecord(title: title.trim(), text: 'Demo evidence label'));
    notifyListeners();
  }

  void removeRecord(int index) {
    if (index < 0 || index >= records.length) return;
    records.removeAt(index);
    notifyListeners();
  }

  String submitUssd(String value) {
    ussdChoice = value.trim();
    final destination = switch (ussdChoice) {
      '1' => 'support',
      '2' => 'rights',
      '3' => 'referral',
      '0' => 'home',
      _ => 'ussd',
    };
    navigate(destination);
    return destination;
  }

  void calculatorInput(String value) {
    if (value == 'AC') {
      calculatorDisplay = '0';
    } else if (value == '⌫') {
      calculatorDisplay = calculatorDisplay.length <= 1
          ? '0'
          : calculatorDisplay.substring(0, calculatorDisplay.length - 1);
    } else if (value == '±') {
      final parsed = double.tryParse(calculatorDisplay);
      if (parsed != null) calculatorDisplay = _formatNumber(-parsed);
    } else if (value == '%') {
      final parsed = double.tryParse(calculatorDisplay);
      if (parsed != null) calculatorDisplay = _formatNumber(parsed / 100);
    } else if (value == '=') {
      _calculate();
    } else {
      if (calculatorDisplay == '0' && RegExp(r'\d').hasMatch(value)) {
        calculatorDisplay = '';
      }
      calculatorDisplay += value;
    }
    notifyListeners();
  }

  void _calculate() {
    final match = RegExp(
      r'^(-?\d*\.?\d+)([+−×÷])(-?\d*\.?\d+)$',
    ).firstMatch(calculatorDisplay);
    if (match == null) return;
    final left = double.parse(match.group(1)!);
    final right = double.parse(match.group(3)!);
    final result = switch (match.group(2)) {
      '+' => left + right,
      '−' => left - right,
      '×' => left * right,
      '÷' => right == 0 ? null : left / right,
      _ => null,
    };
    calculatorDisplay = result == null ? 'Error' : _formatNumber(result);
  }

  String _formatNumber(double value) {
    if (!value.isFinite) return 'Error';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  void clearDemoData() {
    _chatRequestVersion++;
    _translationRequestVersion++;
    _threatAnalysisRequestVersion++;
    _providersRequestVersion++;
    session = null;
    authError = null;
    authLoading = false;
    contacts.clear();
    _sos.saveContacts(contacts);
    sosConfig = const SosConfig();
    _sos.saveConfig(sosConfig);
    lastSosDispatch = null;
    sosDispatchLoading = false;
    contactsError = null;
    latestAlert = null;
    alertError = null;
    alertAcknowledged = false;
    records.clear();
    referrals.clear();
    referralsError = null;
    organizationDashboard = null;
    orgError = null;
    messages.clear();
    chatProviders = [];
    chatError = null;
    chatLoading = false;
    translationError = null;
    translationResult = '';
    translationLoading = false;
    voiceError = null;
    voiceResult = null;
    voiceLoading = false;
    voiceListening = false;
    voiceSpeaking = false;
    voiceLevel = 0.0;
    voiceTranscript = '';
    voiceReply = '';
    voiceStatusMessage = '';
    voiceRecordingMode = '';
    draft = '';
    category = 'Physical violence';
    threatText = '';
    threatAnalysis = '';
    threatPathways = [];
    threatProviders = [];
    threatAnalysisError = null;
    threatAnalysisLoading = false;
    secretPhrase = '';
    sessionActive = false;
    referralConsent = false;
    referralMessage = '';
    shareContactDetails = false;
    selectedProvider = null;
    providers = [];
    providersError = null;
    regionFilter = null;
    providerSearchQuery = '';
    preferences.updateAll((key, _) => false);
    directoryFilter = 'All';
    calculatorDisplay = '0';
    ussdChoice = '';
    _history.clear();
    screen = 'welcome';
    notifyListeners();
  }

  @override
  void dispose() {
    _sosSubscription?.cancel();
    _voiceSubscription?.cancel();
    if (_ownsSos) _sos.dispose();
    if (_ownsVoice) _voice.dispose();
    if (_ownsApi) _api.close();
    super.dispose();
  }
}
