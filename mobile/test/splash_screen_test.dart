import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maizeguard/providers/service_providers.dart';
import 'package:maizeguard/screens/language_sheet.dart';
import 'package:maizeguard/screens/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_services.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [classifierServiceProvider.overrideWithValue(FakeClassifierService())],
      child: MaterialApp.router(
        routerConfig: GoRouter(routes: [
          GoRoute(path: '/', builder: (_, __) => const Text('HOME')),
          GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
          GoRoute(path: '/language', builder: (_, __) => const LanguageScreen()),
        ], initialLocation: '/splash'),
      ),
    ));
    expect(find.text('MaizeGuard'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  testWidgets('the first start asks for a language and keeps the answer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await open(tester);

    expect(find.text('Choose your language'), findsOneWidget);
    await tester.tap(find.text('Igbo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getInt('display_language'), 2);
  });

  testWidgets('later starts go straight to Home', (tester) async {
    SharedPreferences.setMockInitialValues({'display_language': 0});
    await open(tester);
    expect(find.text('HOME'), findsOneWidget);
  });
}
