import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maizeguard/screens/settings_screen.dart';

/// The Groq and YarnGPT keys live on the server only (ADR-003).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SettingsScreen contains no input textfields for API keys', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify no text input fields exist in Settings
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Save Groq Key'), findsNothing);
    expect(find.text('Save YarnGPT Key'), findsNothing);

    // About says whether the online services are set up.
    await tester.scrollUntilVisible(find.text('About MaizeGuard'), 200);
    await tester.ensureVisible(find.text('About MaizeGuard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About MaizeGuard'));
    await tester.pumpAndSettle();
    expect(find.text('More advice'), findsOneWidget);
    expect(find.text('Voice in your language'), findsOneWidget);
  });

  test('no shipped code reads a path on a developer machine', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      if (source.contains('/Users/') || source.contains('C:\\\\Users')) {
        offenders.add(entity.path);
      }
    }
    expect(offenders, isEmpty, reason: 'these files reference a developer path');
  });

  test('the app holds no key and never calls Groq or YarnGPT itself', () {
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final banned in ['_API_KEY', 'api.groq.com', 'yarngpt.ai', 'Bearer ']) {
        expect(source, isNot(contains(banned)), reason: '${entity.path} contains $banned');
      }
    }
    expect(File('.env.json.example').readAsStringSync(), isNot(contains('_KEY')));
  });
}
