import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

abstract interface class NetsaApi {
  Future<String> reply({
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

  void close();
}

class NetsaApiException implements Exception {
  const NetsaApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class NetsaApiClient implements NetsaApi {
  NetsaApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'NETSA_API_BASE_URL',
            defaultValue: 'http://10.0.2.2:8000',
          );

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<String> reply({
    required String message,
    required String language,
    required List<Map<String, String>> history,
  }) async {
    final response = await _post('/api/ai/chat', {
      'message': message,
      'language': language,
      'history': history,
    });
    final answer = response['response'];
    if (answer is! String || answer.trim().isEmpty) {
      throw const NetsaApiException('The AI service returned an empty reply.');
    }
    return answer.trim();
  }

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await _post('/api/ai/translate', {
      'text': text,
      'source_language': sourceLanguage,
      'target_language': targetLanguage,
    });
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
    final response = await _post('/api/ai/analyze-message', {
      'text': text,
      'language': language,
    });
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
    return '${classification.replaceAll('_', ' ')}\n${explanation.trim()}';
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> payload,
  ) async {
    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl$path'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 65));
    } on TimeoutException {
      throw const NetsaApiException(
        'The request timed out. Check your connection and try again.',
      );
    } on http.ClientException {
      throw const NetsaApiException(
        'Could not reach the Netsa server. Check your connection and server URL.',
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
    if (decoded is! Map<String, dynamic>) {
      throw const NetsaApiException(
        'The Netsa server returned an invalid response.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = decoded['detail'];
      throw NetsaApiException(
        detail is String
            ? detail
            : 'The request failed (${response.statusCode}). Please try again.',
      );
    }
    return decoded;
  }

  @override
  void close() => _client.close();
}
