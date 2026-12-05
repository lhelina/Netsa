import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/ai_results.dart';
import '../models/auth_session.dart';
import '../models/demo_contact.dart';
import '../models/demo_referral.dart';
import '../models/emergency_alert.dart';
import '../models/support_provider.dart';

abstract interface class NetsaApi {
  Future<String> reply({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  });

  Future<ChatReplyResult> replyDetailed({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  });

  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  });

  Future<String> analyzeMessage({
    required String text,
    required String language,
  });

  Future<ThreatAnalysisResult> analyzeMessageDetailed({
    required String text,
    required String language,
  });

  Future<VoiceSynthesisResult> synthesizeVoice({
    required String text,
    required String language,
  });

  Future<String> transcribeVoice({
    required String filePath,
    required String language,
  });

  Future<AuthSession> register({
    String? email,
    String? phoneNumber,
    String? displayName,
    required String password,
  });

  Future<AuthSession> login({
    required String emailOrPhone,
    required String password,
  });

  Future<SupportCategoriesResponse> getSupportCategories();

  Future<List<SupportProvider>> listProviders({
    String? category,
    String? region,
    String? city,
    String? language,
    String? query,
    double? latitude,
    double? longitude,
    double radiusKm = 20,
  });

  Future<SupportProvider> getProvider(String providerId);

  Future<List<DemoContact>> listTrustedContacts({required String token});

  Future<DemoContact> addTrustedContact({
    required String token,
    required String contactName,
    String? relationship,
    required String phoneNumber,
    bool isPrimary = false,
  });

  Future<void> deleteTrustedContact({
    required String token,
    required String contactId,
  });

  Future<EmergencyAlertRecord> createEmergencyAlert({
    required String token,
    required List<String> contactIds,
    required bool consentGiven,
  });

  Future<EmergencyAlertRecord> getEmergencyAlert({
    required String token,
    required String alertId,
  });

  Future<bool> acknowledgeEmergencyAlert({required String acknowledgementToken});

  Future<DemoReferral> createReferral({
    required String token,
    required String providerId,
    required String serviceType,
    String? optionalMessage,
    required bool consentGiven,
    bool shareContactDetails = false,
  });

  Future<List<DemoReferral>> listMyReferrals({required String token});

  Future<DemoReferral> cancelReferral({
    required String token,
    required String referralId,
  });

  Future<OrganizationDashboardData> getOrganizationDashboard({
    required String token,
  });

  Future<DemoReferral> updateOrganizationReferralStatus({
    required String token,
    required String referralId,
    required String status,
  });

  void close();
}

class NetsaApiException implements Exception {
  const NetsaApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class NetsaApiClient implements NetsaApi {
  NetsaApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = _normalizeBaseUrl(
        baseUrl ??
            const String.fromEnvironment(
              'NETSA_API_BASE_URL',
              defaultValue: 'https://enat-2q43.onrender.com',
            ),
      );

  static String _normalizeBaseUrl(String raw) =>
      raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;

  static String _normalizeEthiopianPhoneInput(String raw) {
    var compact = raw.trim().replaceAll(RegExp(r'[\s().-]'), '');
    if (compact.startsWith('00')) {
      compact = '+${compact.substring(2)}';
    }
    if (compact.startsWith('+2510') && compact.length == 14) {
      return '+251${compact.substring(5)}';
    }
    if (compact.startsWith('2510') && compact.length == 13) {
      return '+251${compact.substring(4)}';
    }
    return compact;
  }

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<String> reply({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  }) async {
    final result = await replyDetailed(
      message: message,
      language: language,
      history: history,
    );
    return result.response;
  }

  @override
  Future<ChatReplyResult> replyDetailed({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/ai/chat',
      payload: {'message': message, 'language': language, 'history': history},
    );
    final answer = response['response'];
    if (answer is! String || answer.trim().isEmpty) {
      throw const NetsaApiException('The AI service returned an empty reply.');
    }
    return ChatReplyResult.fromJson(response);
  }

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/ai/translate',
      payload: {
        'text': text,
        'source_language': sourceLanguage,
        'target_language': targetLanguage,
      },
    );
    final translation = response['translation'];
    if (translation is! String || translation.trim().isEmpty) {
      throw const NetsaApiException(
        'The translation service returned an empty result.',
      );
    }
    return translation.trim();
  }

  @override
  Future<String> analyzeMessage({
    required String text,
    required String language,
  }) async {
    final result = await analyzeMessageDetailed(text: text, language: language);
    return result.summaryText;
  }

  @override
  Future<ThreatAnalysisResult> analyzeMessageDetailed({
    required String text,
    required String language,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/ai/analyze-message',
      payload: {'text': text, 'language': language},
    );
    final classification = response['classification'];
    final explanation = response['explanation'];
    if (classification is! String ||
        classification.isEmpty ||
        explanation is! String ||
        explanation.trim().isEmpty) {
      throw const NetsaApiException(
        'The screening service returned an invalid result.',
      );
    }
    return ThreatAnalysisResult.fromJson(response);
  }

  @override
  Future<VoiceSynthesisResult> synthesizeVoice({
    required String text,
    required String language,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/ai/voice/synthesize',
      payload: {'text': text, 'language': language},
    );
    final audioUrl = response['audio_url'];
    if (audioUrl is! String || audioUrl.isEmpty) {
      throw const NetsaApiException(
        'The voice service did not return an audio link.',
      );
    }
    return VoiceSynthesisResult.fromJson(response);
  }

  @override
  Future<String> transcribeVoice({
    required String filePath,
    required String language,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/ai/voice/transcribe');
    final request = http.MultipartRequest('POST', uri)
      ..fields['language'] = language
      ..files.add(await http.MultipartFile.fromPath('audio', filePath));

    late final http.Response response;
    try {
      final streamed = await _client.send(request).timeout(
        const Duration(seconds: 65),
      );
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const NetsaApiException(
        'Voice transcription timed out. Please try again.',
      );
    } on http.ClientException {
      throw const NetsaApiException(
        'Could not reach the voice transcription service.',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const NetsaApiException(
        'The voice service returned an invalid response.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NetsaApiException(
        _extractErrorMessage(decoded, response.statusCode),
        statusCode: response.statusCode,
      );
    }

    if (decoded is Map<String, dynamic>) {
      final text = (decoded['transcript'] ?? decoded['text'] ?? '').toString().trim();
      if (text.isNotEmpty) return text;
    }
    throw const NetsaApiException('Speech service returned an empty transcript.');
  }

  @override
  Future<AuthSession> register({
    String? email,
    String? phoneNumber,
    String? displayName,
    required String password,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/auth/register',
      payload: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
          'phone_number': _normalizeEthiopianPhoneInput(phoneNumber),
        if (displayName != null && displayName.trim().isNotEmpty)
          'display_name': displayName.trim(),
        'password': password,
      },
    );
    return AuthSession.fromJson(response);
  }

  @override
  Future<AuthSession> login({
    required String emailOrPhone,
    required String password,
  }) async {
    final trimmed = emailOrPhone.trim();
    final identifier = trimmed.contains('@')
        ? trimmed
        : _normalizeEthiopianPhoneInput(trimmed);
    final response = await _sendJson(
      'POST',
      '/api/auth/login',
      payload: {'email_or_phone': identifier, 'password': password},
    );
    return AuthSession.fromJson(response);
  }

  @override
  Future<SupportCategoriesResponse> getSupportCategories() async {
    final decoded = await _request('GET', '/api/support/categories');
    if (decoded is! Map<String, dynamic>) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid response.',
      );
    }
    return SupportCategoriesResponse.fromJson(decoded);
  }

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
  }) async {
    final params = <String, String>{};
    if (category != null && category.isNotEmpty) {
      params['category'] = category.toUpperCase();
    }
    if (region != null && region.isNotEmpty) params['region'] = region;
    if (city != null && city.isNotEmpty) params['city'] = city;
    if (language != null && language.isNotEmpty) params['language'] = language;

    late final String path;
    if (latitude != null && longitude != null) {
      path = '/api/support/providers/nearby';
      params['latitude'] = latitude.toString();
      params['longitude'] = longitude.toString();
      params['radius_km'] = radiusKm.toString();
    } else if (query != null && query.trim().isNotEmpty) {
      path = '/api/support/providers/search';
      params['q'] = query.trim();
    } else {
      path = '/api/support/providers';
    }

    final decoded = await _request('GET', path, queryParameters: params);
    if (decoded is! List) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid provider list.',
      );
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(SupportProvider.fromJson)
        .toList();
  }

  @override
  Future<SupportProvider> getProvider(String providerId) async {
    final decoded = await _request('GET', '/api/support/providers/$providerId');
    if (decoded is! Map<String, dynamic>) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid provider.',
      );
    }
    return SupportProvider.fromJson(decoded);
  }

  @override
  Future<List<DemoContact>> listTrustedContacts({required String token}) async {
    final decoded = await _request(
      'GET',
      '/api/trusted-contacts',
      token: token,
    );
    if (decoded is! List) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid contacts list.',
      );
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(DemoContact.fromJson)
        .toList();
  }

  @override
  Future<DemoContact> addTrustedContact({
    required String token,
    required String contactName,
    String? relationship,
    required String phoneNumber,
    bool isPrimary = false,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/trusted-contacts',
      token: token,
      payload: {
        'contact_name': contactName.trim(),
        if (relationship != null && relationship.trim().isNotEmpty)
          'relationship': relationship.trim(),
        'phone_number': _normalizeEthiopianPhoneInput(phoneNumber),
        'is_primary': isPrimary,
      },
    );
    return DemoContact.fromJson(response);
  }

  @override
  Future<void> deleteTrustedContact({
    required String token,
    required String contactId,
  }) async {
    await _request('DELETE', '/api/trusted-contacts/$contactId', token: token);
  }

  @override
  Future<EmergencyAlertRecord> createEmergencyAlert({
    required String token,
    required List<String> contactIds,
    required bool consentGiven,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/emergency-alerts',
      token: token,
      payload: {'contact_ids': contactIds, 'consent_given': consentGiven},
    );
    return EmergencyAlertRecord.fromCreateJson(response);
  }

  @override
  Future<EmergencyAlertRecord> getEmergencyAlert({
    required String token,
    required String alertId,
  }) async {
    final decoded = await _request(
      'GET',
      '/api/emergency-alerts/$alertId',
      token: token,
    );
    if (decoded is! Map<String, dynamic>) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid alert response.',
      );
    }
    return EmergencyAlertRecord.fromDetailJson(decoded);
  }

  @override
  Future<bool> acknowledgeEmergencyAlert({
    required String acknowledgementToken,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/emergency-alerts/acknowledge',
      payload: {'acknowledgement_token': acknowledgementToken.trim()},
    );
    return response['acknowledged'] == true;
  }

  @override
  Future<DemoReferral> createReferral({
    required String token,
    required String providerId,
    required String serviceType,
    String? optionalMessage,
    required bool consentGiven,
    bool shareContactDetails = false,
  }) async {
    final response = await _sendJson(
      'POST',
      '/api/referrals',
      token: token,
      payload: {
        'provider_id': providerId,
        'service_type': serviceType.toUpperCase(),
        if (optionalMessage != null && optionalMessage.trim().isNotEmpty)
          'optional_message': optionalMessage.trim(),
        'consent_given': consentGiven,
        'share_contact_details': shareContactDetails,
      },
    );
    return DemoReferral.fromJson(response);
  }

  @override
  Future<List<DemoReferral>> listMyReferrals({required String token}) async {
    final decoded = await _request('GET', '/api/referrals/my', token: token);
    if (decoded is! List) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid referrals list.',
      );
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(DemoReferral.fromJson)
        .toList();
  }

  @override
  Future<DemoReferral> cancelReferral({
    required String token,
    required String referralId,
  }) async {
    final response = await _sendJson(
      'PATCH',
      '/api/referrals/$referralId/cancel',
      token: token,
    );
    return DemoReferral.fromJson(response);
  }

  @override
  Future<OrganizationDashboardData> getOrganizationDashboard({
    required String token,
  }) async {
    final decoded = await _request(
      'GET',
      '/api/organization/dashboard',
      token: token,
    );
    if (decoded is! Map<String, dynamic>) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid dashboard response.',
      );
    }
    return OrganizationDashboardData.fromJson(decoded);
  }

  @override
  Future<DemoReferral> updateOrganizationReferralStatus({
    required String token,
    required String referralId,
    required String status,
  }) async {
    final response = await _sendJson(
      'PATCH',
      '/api/organization/referrals/$referralId',
      token: token,
      payload: {'status': status.toUpperCase()},
    );
    return DemoReferral.fromJson(response);
  }

  Future<Map<String, dynamic>> _sendJson(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? payload,
  }) async {
    final decoded = await _request(
      method,
      path,
      token: token,
      payload: payload,
    );
    if (decoded is! Map<String, dynamic>) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid response.',
      );
    }
    return decoded;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    String? token,
    Map<String, String>? queryParameters,
    Map<String, Object?>? payload,
  }) async {
    final uri = Uri.parse('$_baseUrl$path').replace(
      queryParameters: queryParameters == null || queryParameters.isEmpty
          ? null
          : queryParameters,
    );
    final headers = <String, String>{
      if (payload != null) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    final body = payload == null ? null : jsonEncode(payload);

    late final http.Response response;
    try {
      final future = switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'POST' => _client.post(uri, headers: headers, body: body),
        'PUT' => _client.put(uri, headers: headers, body: body),
        'PATCH' => _client.patch(uri, headers: headers, body: body),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => throw ArgumentError('Unsupported HTTP method: $method'),
      };
      response = await future.timeout(const Duration(seconds: 65));
    } on TimeoutException {
      throw const NetsaApiException(
        'The request timed out. Check your connection and try again.',
      );
    } on http.ClientException {
      throw const NetsaApiException(
        'Could not reach the Netsa server. Check your connection and server URL.',
      );
    }

    if (response.statusCode == 204 || response.body.trim().isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return null;
      }
      throw NetsaApiException(
        'The request failed (${response.statusCode}). Please try again.',
        statusCode: response.statusCode,
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const NetsaApiException(
        'The Netsa server returned an invalid response.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NetsaApiException(
        _extractErrorMessage(decoded, response.statusCode),
        statusCode: response.statusCode,
      );
    }
    return decoded;
  }

  String _extractErrorMessage(dynamic decoded, int statusCode) {
    if (decoded is Map<String, dynamic>) {
      final detail = decoded['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail;
      }
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map<String, dynamic> && first['msg'] is String) {
          return (first['msg'] as String).replaceFirst('Value error, ', '');
        }
      }
    }
    return 'The request failed ($statusCode). Please try again.';
  }

  @override
  void close() => _client.close();
}
