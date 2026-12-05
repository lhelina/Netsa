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

  test(
    'auth, support directory, contacts, alerts, and referrals parse backend responses',
    () async {
      final api = NetsaApiClient(
        baseUrl: 'https://enat-2q43.onrender.com/',
        client: MockClient((incoming) async {
          if (incoming.url.path == '/api/auth/login') {
            return http.Response(
              jsonEncode({
                'access_token': 'jwt-token',
                'token_type': 'bearer',
                'user': {
                  'id': 'u1',
                  'email': 'user@example.com',
                  'phone_number': '+251911123456',
                  'display_name': 'Aster',
                  'role': 'USER',
                },
              }),
              200,
            );
          }
          if (incoming.url.path == '/api/support/categories') {
            return http.Response(
              jsonEncode({
                'categories': ['LEGAL', 'HEALTH', 'SHELTER', 'COUNSELING'],
                'regions': ['Addis Ababa'],
              }),
              200,
            );
          }
          if (incoming.url.path == '/api/support/providers/search') {
            expect(incoming.url.queryParameters['q'], 'safe');
            return http.Response(
              jsonEncode([
                {
                  'id': 'p1',
                  'organization_name': 'Safe Haven Clinic',
                  'description': 'Verified medical support',
                  'organization_type': 'CLINIC',
                  'phone_number': '+251911000111',
                  'email': null,
                  'website': null,
                  'region': 'Addis Ababa',
                  'city': 'Addis Ababa',
                  'sub_city': 'Bole',
                  'woreda': null,
                  'address': null,
                  'latitude': null,
                  'longitude': null,
                  'available_languages': ['am', 'en'],
                  'opening_hours': null,
                  'verification_status': 'VERIFIED',
                  'availability_status': 'AVAILABLE',
                  'referral_enabled': true,
                  'services': [
                    {
                      'id': 's1',
                      'category': 'HEALTH',
                      'service_type': 'Medical care',
                    },
                  ],
                  'created_at': '2026-12-04T12:00:00',
                  'updated_at': '2026-12-04T12:00:00',
                },
              ]),
              200,
            );
          }
          if (incoming.url.path == '/api/trusted-contacts' &&
              incoming.method == 'POST') {
            expect(incoming.headers['Authorization'], 'Bearer jwt-token');
            return http.Response(
              jsonEncode({
                'id': 'c1',
                'contact_name': 'Selam',
                'relationship': 'Sister',
                'phone_number': '+251911223344',
                'is_primary': true,
                'is_verified': true,
                'verified_at': '2026-12-04T12:00:00',
                'created_at': '2026-12-04T12:00:00',
                'updated_at': '2026-12-04T12:00:00',
              }),
              201,
            );
          }
          if (incoming.url.path == '/api/emergency-alerts') {
            return http.Response(
              jsonEncode({
                'alert_id': 'a1',
                'status': 'CREATED_NOT_SENT',
                'delivery_status': 'NOT_SENT',
                'recipients': [
                  {
                    'contact_id': 'c1',
                    'acknowledgement_token': 'tok_' * 10,
                  },
                ],
                'expires_at': '2026-12-04T12:30:00Z',
              }),
              201,
            );
          }
          if (incoming.url.path == '/api/referrals' &&
              incoming.method == 'POST') {
            return http.Response(
              jsonEncode({
                'id': 'r1',
                'provider_id': 'p1',
                'service_type': 'HEALTH',
                'optional_message': 'Please call',
                'consent_given': true,
                'status': 'PENDING',
                'created_at': '2026-12-04T12:00:00',
                'updated_at': '2026-12-04T12:00:00',
              }),
              201,
            );
          }
          return http.Response(jsonEncode({'detail': 'Unexpected'}), 404);
        }),
      );

      final session = await api.login(
        emailOrPhone: 'user@example.com',
        password: 'long-password-123',
      );
      expect(session.accessToken, 'jwt-token');
      expect(session.user.displayName, 'Aster');

      final categories = await api.getSupportCategories();
      expect(categories.regions, ['Addis Ababa']);

      final providers = await api.listProviders(query: 'safe');
      expect(providers, hasLength(1));
      expect(providers.first.referralEnabled, isTrue);

      final contact = await api.addTrustedContact(
        token: session.accessToken,
        contactName: 'Selam',
        relationship: 'Sister',
        phoneNumber: '0911223344',
        isPrimary: true,
      );
      expect(contact.isVerified, isTrue);

      final alert = await api.createEmergencyAlert(
        token: session.accessToken,
        contactIds: [contact.id!],
        consentGiven: true,
      );
      expect(alert.deliveryStatus, 'NOT_SENT');
      expect(alert.recipients, hasLength(1));

      final referral = await api.createReferral(
        token: session.accessToken,
        providerId: providers.first.id,
        serviceType: 'HEALTH',
        optionalMessage: 'Please call',
        consentGiven: true,
      );
      expect(referral.status, 'PENDING');
      api.close();
    },
  );

  test(
    'phone auth normalizes +2510... and spaces before sending to backend',
    () async {
      late Map<String, dynamic> registerBody;
      late Map<String, dynamic> loginBody;
      final api = NetsaApiClient(
        baseUrl: 'https://enat-2q43.onrender.com',
        client: MockClient((incoming) async {
          final body = jsonDecode(incoming.body) as Map<String, dynamic>;
          if (incoming.url.path == '/api/auth/register') {
            registerBody = body;
            return http.Response(
              jsonEncode({
                'access_token': 'tok',
                'token_type': 'bearer',
                'user': {
                  'id': 'u1',
                  'email': null,
                  'phone_number': '+251911123456',
                  'display_name': null,
                  'role': 'USER',
                },
              }),
              201,
            );
          }
          loginBody = body;
          return http.Response(
            jsonEncode({
              'access_token': 'tok',
              'token_type': 'bearer',
              'user': {
                'id': 'u1',
                'email': null,
                'phone_number': '+251911123456',
                'display_name': null,
                'role': 'USER',
              },
            }),
            200,
          );
        }),
      );

      await api.register(
        phoneNumber: '+251 0911-123-456',
        password: 'long-password-123',
      );
      expect(registerBody['phone_number'], '+251911123456');

      await api.login(
        emailOrPhone: '0911 123 456',
        password: 'long-password-123',
      );
      expect(loginBody['email_or_phone'], '0911123456');
      api.close();
    },
  );
}
