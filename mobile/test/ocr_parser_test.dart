import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maizeguard/services/ocr_parser.dart';

/// Cases shared with the Python extractor (tests/fixtures/ocr_cases.json, ADR-006).
Map<String, dynamic> _loadCases() {
  final file = File('../tests/fixtures/ocr_cases.json');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

String _label(String text) => text.replaceAll('\n', r'\n');

void main() {
  final cases = _loadCases();

  group('parsePlantingDate', () {
    for (final c in (cases['dates'] as List).cast<Map<String, dynamic>>()) {
      test('"${_label(c['text'] as String)}" -> ${c['expected']}', () {
        expect(parsePlantingDate(c['text'] as String), c['expected']);
      });
    }
  });

  group('parseVariety', () {
    for (final c in (cases['varieties'] as List).cast<Map<String, dynamic>>()) {
      test('"${_label(c['text'] as String)}" -> ${c['expected']}', () {
        expect(parseVariety(c['text'] as String), c['expected']);
      });
    }
  });

  group('parseBatch', () {
    for (final c in (cases['batches'] as List).cast<Map<String, dynamic>>()) {
      test('"${_label(c['text'] as String)}" -> ${c['expected']}', () {
        expect(parseBatch(c['text'] as String), c['expected']);
      });
    }
  });
}
