import 'package:flutter/foundation.dart';

import '../models/chat_message.dart';
import '../models/demo_contact.dart';
import '../models/demo_record.dart';
import '../models/demo_referral.dart';
import 'netsa_api.dart';

class AppState extends ChangeNotifier {
  AppState({NetsaApi? api})
    : _api = api ?? NetsaApiClient(),
      _ownsApi = api == null;

  final NetsaApi _api;
  final bool _ownsApi;

  String screen = 'welcome';
  final List<String> _history = [];
  String language = 'English';
  final List<DemoContact> contacts = [];
  final List<DemoRecord> records = [];
  final List<DemoReferral> referrals = [];
  final List<ChatMessage> messages = [];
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
  bool threatAnalysisLoading = false;
  String? threatAnalysisError;
  String directoryFilter = 'All';
  String service = 'Counseling';
  String referralMessage = '';
  bool referralConsent = false;
  String ussdChoice = '';
  bool chatLoading = false;
  String? chatError;
  bool translationLoading = false;
  String? translationError;
  String translationResult = '';
  int _chatRequestVersion = 0;
  int _translationRequestVersion = 0;
  int _threatAnalysisRequestVersion = 0;

  String get languageCode => switch (language) {
    'አማርኛ · Amharic' => 'am',
    'Afaan Oromoo' => 'om',
    'ትግርኛ · Tigrinya' => 'ti',
    _ => 'en',
  };

  bool get canGoBack =>
      _history.isNotEmpty || (screen != 'home' && screen != 'welcome');

  void navigate(String destination) {
    if (destination == screen) return;
    _history.add(screen);
    screen = destination;
    notifyListeners();
  }

  void navigateTab(String destination) {
    if (destination == screen) return;
    _history.clear();
    screen = destination;
    notifyListeners();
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

  void chooseLanguage(String value) {
    language = value;
    notifyListeners();
  }

  void setPreference(String key, bool value) {
    preferences[key] = value;
    notifyListeners();
  }

  void saveActivation(String phrase, String pattern) {
    secretPhrase = phrase.trim();
    gesturePattern = pattern;
    navigate('sos');
  }

  bool addContact(String name, String phone) {
    if (name.trim().isEmpty || phone.trim().isEmpty) return false;
    contacts.add(DemoContact(name: name.trim(), phone: phone.trim()));
    notifyListeners();
    return true;
  }

  void removeContact(int index) {
    if (index < 0 || index >= contacts.length) return;
    contacts.removeAt(index);
    notifyListeners();
  }

  void toggleSession() {
    sessionActive = !sessionActive;
    notifyListeners();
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
    threatAnalysisError = null;
    threatAnalysisLoading = false;
    _threatAnalysisRequestVersion++;
    notifyListeners();
  }

  void setThreatText(String value) {
    threatText = value;
    threatAnalysis = '';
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
    threatAnalysisError = null;
    threatAnalysisLoading = true;
    notifyListeners();
    try {
      final result = await _api.analyzeMessage(
        text: text,
        language: languageCode,
      );
      if (requestVersion != _threatAnalysisRequestVersion) return true;
      threatAnalysis = result;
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

  Future<void> sendMessage(String text) async {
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
    screen = 'chat';
    notifyListeners();
    try {
      final response = await _api.reply(
        message: prompt,
        language: languageCode,
        history: history,
      );
      if (requestVersion != _chatRequestVersion) return;
      messages.add(ChatMessage(text: response, isUser: false));
    } on NetsaApiException catch (error) {
      if (requestVersion != _chatRequestVersion) return;
      chatError = error.message;
    } catch (_) {
      if (requestVersion != _chatRequestVersion) return;
      chatError = 'The AI could not respond. Please try again.';
    } finally {
      if (requestVersion == _chatRequestVersion) {
        chatLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> translateEnglishToAmharic(String text) async {
    final source = text.trim();
    translationResult = '';
    translationError = null;
    if (source.isEmpty) {
      translationError = 'Enter some English text to translate.';
      notifyListeners();
      return;
    }
    if (source.length > 5000) {
      translationError = 'Please keep the text under 5,000 characters.';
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
        sourceLanguage: 'en',
        targetLanguage: 'am',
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

  void clearChat() {
    _chatRequestVersion++;
    messages.clear();
    chatError = null;
    chatLoading = false;
    notifyListeners();
  }

  void setDirectoryFilter(String value) {
    directoryFilter = value;
    notifyListeners();
  }

  void openService(String value) {
    service = value;
    navigate('service');
  }

  void updateReferral(String selectedService, String message, bool consent) {
    service = selectedService;
    referralMessage = message;
    referralConsent = consent;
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
    navigate('referrals');
    return true;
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
    contacts.clear();
    records.clear();
    referrals.clear();
    messages.clear();
    chatError = null;
    chatLoading = false;
    translationError = null;
    translationResult = '';
    translationLoading = false;
    draft = '';
    category = 'Physical violence';
    threatText = '';
    threatAnalysis = '';
    threatAnalysisError = null;
    threatAnalysisLoading = false;
    secretPhrase = '';
    sessionActive = false;
    referralConsent = false;
    referralMessage = '';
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
    if (_ownsApi) _api.close();
    super.dispose();
  }
}
