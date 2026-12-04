import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:netsa_mobile/services/netsa_api.dart';

void main() {
  test(
    'chat client sends selected language and parses backend response',
    () async {
      late http.Request request;
      final api = NetsaApiClient(
        baseUrl: 'https://netsa.example',
        client: MockClient((incoming) async {
          request = incoming;
          return http.Response(
            jsonEncode({'response': 'ሰላም።'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final reply = await api.reply(
        message: 'Hello',
        language: 'am',
        history: const [
          {'role': 'user', 'content': 'Earlier question'},
        ],
      );

      expect(reply, 'ሰላም።');
      expect(request.url.path, '/api/ai/chat');
      expect(jsonDecode(request.body), {
        'message': 'Hello',
        'language': 'am',
        'history': [
          {'role': 'user', 'content': 'Earlier question'},
        ],
      });
      api.close();
    },
  );

  test('translation client sends source and target languages', () async {
    late http.Request request;
    final api = NetsaApiClient(
      baseUrl: 'https://netsa.example',
      client: MockClient((incoming) async {
        request = incoming;
        return http.Response(
          jsonEncode({'translation': 'ሰላም'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final translation = await api.translate(
      text: 'Hello',
      sourceLanguage: 'en',
      targetLanguage: 'am',
    );

    expect(translation, 'ሰላም');
    expect(request.url.path, '/api/ai/translate');
    expect(jsonDecode(request.body), {
      'text': 'Hello',
      'source_language': 'en',
      'target_language': 'am',
    });
    api.close();
  });

  test(
    'threat screening client parses the API classification and explanation',
    () async {
      final api = NetsaApiClient(
        baseUrl: 'https://netsa.example',
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'classification': 'POSSIBLE_THREAT',
              'explanation': 'The message includes coercive language.',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await api.analyzeMessage(
        text: 'Fictional threatening text',
        language: 'am',
      );

      expect(
        result,
        'POSSIBLE THREAT\nThe message includes coercive language.',
      );
      api.close();
    },
  );
}
