import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maizeguard/config/app_env.dart';
import 'package:maizeguard/providers/app_provider.dart';
import 'package:maizeguard/screens/settings_screen.dart';

/// Keys are configured exclusively via the environment (.env.json / --dart-define).
/// The client UI does not accept, store, or manage farmer/developer secrets.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('groqKeyProvider defaults to AppEnv.groqApiKey or null', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final expected = AppEnv.groqApiKey.trim().isNotEmpty
        ? AppEnv.groqApiKey.trim()
        : null;
    expect(container.read(groqKeyProvider), expected);
  });

  test('yarnGptKeyProvider defaults to AppEnv.yarnGptApiKey or null', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final expected = AppEnv.yarnGptApiKey.trim().isNotEmpty
        ? AppEnv.yarnGptApiKey.trim()
        : null;
    expect(container.read(yarnGptKeyProvider), expected);
  });

  test('groq and yarn providers can be cleanly overridden in test scopes', () {
    final container = ProviderContainer(
      overrides: [
        groqKeyProvider.overrideWithValue('gsk_test_override'),
        yarnGptKeyProvider.overrideWithValue('yarn_test_override'),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(groqKeyProvider), 'gsk_test_override');
    expect(container.read(yarnGptKeyProvider), 'yarn_test_override');
  });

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

  test('no key material is printed at startup', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('groqApiKey.length'), isFalse);
    expect(main.contains('yarnGptApiKey.length'), isFalse);
  });
}

