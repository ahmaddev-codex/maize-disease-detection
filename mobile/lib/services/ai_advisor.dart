import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants/diseases.dart';
import 'advice_mode.dart';

/// Advice plus where it came from. The screen stores the provenance with the
/// scan, so "offline mode" text is never replayed as if Groq had answered (T24).
class AdviceResponse {
  const AdviceResponse({
    required this.text,
    required this.source,
    required this.language,
    this.model,
    this.offlineReason,
  });

  /// The language the text is actually in. The built-in rules are English only,
  /// so this is not always the language that was asked for (T27).
  final String language;

  /// 'groq' when a model answered, 'offline' for the built-in rules.
  final String source;
  final String text;
  final String? model;

  /// Why the built-in rules answered instead of a model — shown to the farmer
  /// so "offline guidance" is never mistaken for a model's reply (T26).
  final String? offlineReason;

  bool get isOffline => source == 'offline';
}

class AiAdvisor {
  AiAdvisor._({http.Client? client, Duration? deadline})
      : _client = client,
        _deadline = deadline ?? const Duration(seconds: 20);

  static final AiAdvisor instance = AiAdvisor._();

  /// Lets tests drive the client without a network.
  @visibleForTesting
  factory AiAdvisor.withClient(http.Client client, {Duration? deadline}) =>
      AiAdvisor._(client: client, deadline: deadline);

  final http.Client? _client;

  /// The server tries its models within this time, so a farmer never watches a
  /// spinner for longer.
  final Duration _deadline;

  http.Client get _http => _client ?? http.Client();

  /// Strips all markdown syntax (**, *, #, ##, ###, _, tables, backticks)
  /// so text displays cleanly in UI and reads naturally via voice.
  static String sanitizeAiText(String text) {
    var cleaned = text;
    // Remove markdown headers: #, ##, ###, ####
    cleaned = cleaned.replaceAll(RegExp(r'^#+\s*', multiLine: true), '');
    cleaned = cleaned.replaceAll(RegExp(r'#+'), '');

    // Convert markdown bullet asterisks or dashes at start of line into clean bullet points
    cleaned = cleaned.replaceAll(RegExp(r'^\s*[\*\-]\s+', multiLine: true), '• ');

    // Remove bold and italic markers: **, __, *, _
    cleaned = cleaned.replaceAll('**', '');
    cleaned = cleaned.replaceAll('__', '');
    cleaned = cleaned.replaceAll(RegExp(r'(?<!\w)\*([^*]+)\*(?!\w)'), r'$1');
    cleaned = cleaned.replaceAll(RegExp(r'(?<!\w)_([^_]+)_(?!\w)'), r'$1');
    // Strip any remaining orphan asterisks
    cleaned = cleaned.replaceAll('*', '');

    // Remove backticks
    cleaned = cleaned.replaceAll('`', '');
    // Clean markdown table separators like |---|---|
    cleaned = cleaned.replaceAll(RegExp(r'\|[-:\s|]+\|'), '');
    // Replace markdown table pipes with clean bullets or separators
    cleaned = cleaned.replaceAll(RegExp(r'^\s*\|\s*', multiLine: true), '• ');
    cleaned = cleaned.replaceAll(RegExp(r'\s*\|\s*'), ' — ');
    cleaned = cleaned.replaceAll('|', ' ');
    // Clean excessive empty lines
    cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return cleaned.trim();
  }

  /// Asks the MaizeGuard server at [baseUrl] for advice. The server writes the
  /// prompt and holds the key; only the result, variety and language are sent.
  /// Falls back to the built-in rules whenever that does not work.
  Future<AdviceResponse> getAdvice({
    required int classId,
    required double confidence,
    required String? cropVariety,
    required String? baseUrl,
    String language = 'English',
  }) async {
    var reason = 'Online advice is not set up, so the built-in guidance was used.';
    if (adviceModeFor(classId: classId, confidence: confidence) == AdviceMode.uncertain) {
      reason = 'The photo was not clear enough, so the built-in guidance was used.';
    } else if (baseUrl != null) {
      try {
        final response = await _http
            .post(
              Uri.parse('$baseUrl/advice'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'classId': classId,
                'variety': cropVariety,
                'language': language,
              }),
            )
            .timeout(_deadline);
        if (response.statusCode == 200) {
          // The body is UTF-8 JSON, whatever charset the header does or does not name.
          final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
          final text = sanitizeAiText(data['text'] as String);
          if (text.isNotEmpty) {
            return AdviceResponse(
              text: text,
              source: 'groq',
              language: language,
              model: data['model'] as String?,
            );
          }
        }
        debugPrint('[AiAdvisor] server answered ${response.statusCode}');
        reason = response.statusCode == 429 || response.statusCode == 503
            ? 'Online advice is busy, so the built-in guidance was used.'
            : 'Online advice is not available now, so the built-in guidance was used.';
      } on SocketException {
        reason = 'No internet connection, so the built-in guidance was used.';
      } on TimeoutException {
        reason = 'Online advice did not answer in time, so the built-in guidance was used.';
      } catch (e) {
        debugPrint('[AiAdvisor] failed: $e');
        reason = 'Online advice is not available now, so the built-in guidance was used.';
      }
    }

    return AdviceResponse(
      text: sanitizeAiText(_buildOfflineAdvice(classId, confidence, cropVariety)),
      source: 'offline',
      language: 'English', // the built-in rules are written in English only (Q7)
      offlineReason: reason,
    );
  }

  /// Built-in fallback, generated from the agronomic table in diseases.dart
  /// (see kActivesReview for where that table comes from and its review status).
  String _buildOfflineAdvice(int classId, double confidence, String? cropVariety) {
    final disease = diseaseForClass(classId);
    final mode = adviceModeFor(classId: classId, confidence: confidence);
    final buf = StringBuffer();

    if (mode == AdviceMode.uncertain) {
      // Too unsure to name a disease, so name nothing to spray.
      buf.writeln('OFFLINE ADVICE');
      buf.writeln('This photo was not clear enough to diagnose '
          '(confidence ${(confidence * 100).toStringAsFixed(1)}%).');
      buf.writeln();
      buf.writeln('1. BETTER PHOTO:');
      buf.writeln('• Fill the frame with one leaf, in even daylight');
      buf.writeln('• Avoid shadow, glare and a moving hand');
      buf.writeln();
      buf.writeln('2. MEANWHILE:');
      buf.writeln('• Do not apply any chemical until the disease is confirmed');
      buf.writeln('• Ask an extension officer if the symptoms spread');
      return buf.toString();
    }

    buf.writeln('CLINICAL AGRONOMIC ADVICE (OFFLINE MODE)');
    buf.writeln('Disease: ${disease.name} (${disease.shortName})');
    buf.writeln('Confidence: ${(confidence * 100).toStringAsFixed(1)}%');
    if (cropVariety != null) buf.writeln('Crop Variety: $cropVariety');
    buf.writeln();

    buf.writeln('1. DISEASE SUMMARY:');
    buf.writeln(disease.description);
    buf.writeln();

    if (mode == AdviceMode.healthy) {
      buf.writeln('2. TREATMENT:');
      buf.writeln('• No fungicide is needed for a healthy plant');
    } else {
      buf.writeln('2. IMMEDIATE TREATMENT:');
      for (final t in disease.treatments) {
        buf.writeln('• $t');
      }
      buf.writeln('• Dose, pre-harvest interval and protective equipment are on '
          'the product label; an extension officer can confirm the choice locally');
    }
    buf.writeln();

    buf.writeln('3. PREVENTION:');
    for (final p in disease.prevention) {
      buf.writeln('• $p');
    }
    buf.writeln();

    buf.writeln('4. RE-INSPECTION:');
    buf.writeln(
        'Inspect the field again in 5–7 days to assess disease progression after treatment.');

    return buf.toString();
  }
}
