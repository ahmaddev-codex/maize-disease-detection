import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:maizeguard/services/ai_advisor.dart';

/// The app asks the MaizeGuard server, which holds the key and writes the
/// prompt (ADR-003). Model fallbacks and prompts are tested in `server/`.
void main() {
  http.Response answer(Map<String, Object?> body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), 200);

  Future<AdviceResponse> adviceFrom(
    MockClient client, {
    String? baseUrl = 'https://server.test',
    double confidence = 0.92,
    Duration deadline = const Duration(seconds: 20),
  }) =>
      AiAdvisor.withClient(client, deadline: deadline).getAdvice(
        classId: 1,
        confidence: confidence,
        cropVariety: 'SAMMAZ 15',
        baseUrl: baseUrl,
        language: 'Yoruba',
      );

  test('sends only the result, variety and language, and no key', () async {
    late http.Request sent;
    final advice = await adviceFrom(MockClient((request) async {
      sent = request;
      return answer({'text': '• Ẹ lo triazole.', 'model': 'openai/gpt-oss-120b'});
    }));

    expect(sent.url.toString(), 'https://server.test/advice');
    expect(jsonDecode(sent.body),
        {'classId': 1, 'variety': 'SAMMAZ 15', 'language': 'Yoruba'});
    expect(sent.headers.keys.map((k) => k.toLowerCase()), isNot(contains('authorization')));
    expect(advice.source, 'groq');
    expect(advice.model, 'openai/gpt-oss-120b');
    expect(advice.text, '• Ẹ lo triazole.');
    expect(advice.offlineReason, isNull);
  });

  test('every failure falls back to the built-in advice and says why', () async {
    final failures = <String, MockClient>{
      'internet': MockClient((_) async => throw const SocketException('Failed host lookup')),
      'busy': MockClient((_) async => http.Response('{"error":"daily limit reached"}', 503)),
      'not available': MockClient((_) async => http.Response('<html>', 200)),
      'available now': MockClient((_) async => http.Response('{"error":"x"}', 502)),
    };
    for (final MapEntry(key: word, value: client) in failures.entries) {
      final advice = await adviceFrom(client);
      expect(advice.source, 'offline', reason: word);
      expect(advice.offlineReason, contains(word));
      expect(advice.text, isNotEmpty);
    }
  });

  test('a hanging server does not hold the farmer past the deadline', () async {
    final advice = await adviceFrom(
      MockClient((_) async {
        await Future<void>.delayed(const Duration(seconds: 5));
        return answer({'text': 'too late'});
      }),
      deadline: const Duration(milliseconds: 150),
    );
    expect(advice.source, 'offline');
    expect(advice.offlineReason, contains('time'));
  });

  test('no server, or an unclear photo, sends nothing', () async {
    final never = MockClient((_) async => fail('a request was sent'));
    expect((await adviceFrom(never, baseUrl: null)).offlineReason, contains('not set up'));

    final unclear = await adviceFrom(never, confidence: 0.4);
    expect(unclear.source, 'offline');
    expect(unclear.text, contains('Do not apply any chemical'));
  });
}
