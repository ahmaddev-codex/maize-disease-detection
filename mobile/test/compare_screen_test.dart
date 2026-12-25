import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maizeguard/constants/diseases.dart';
import 'package:maizeguard/constants/farmer_copy.dart';
import 'package:maizeguard/design_system/field_ui.dart';
import 'package:maizeguard/models/scan_record.dart';
import 'package:maizeguard/providers/app_provider.dart';
import 'package:maizeguard/providers/service_providers.dart';
import 'package:maizeguard/screens/compare_screen.dart';
import 'package:maizeguard/screens/result_screen.dart';
import 'package:maizeguard/services/recommendation_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_services.dart';

ScanRecord _scan(int classId, double confidence, List<double> scores) => ScanRecord(
      id: 1,
      imagePath: '',
      classId: classId,
      className: kDiseases[classId].name,
      shortName: kDiseases[classId].shortName,
      confidence: confidence,
      allScores: scores,
      latencyMs: 30,
      scannedAt: DateTime.utc(2026, 9, 23, 9),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  Future<void> pump(WidgetTester tester, ScanRecord scan, {Size size = const Size(390, 844)}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [
      databaseServiceProvider.overrideWithValue(FakeDatabaseService({1: scan})),
      aiAdvisorProvider.overrideWithValue(FakeAiAdvisor()),
    ]);
    addTearDown(container.dispose);
    container.read(activeScanIdProvider.notifier).state = 1;
    final router = GoRouter(initialLocation: '/camera', routes: [
      GoRoute(path: '/camera', builder: (_, __) => const Text('CAMERA')),
      GoRoute(path: '/result', builder: (_, __) => const ResultScreen()),
      GoRoute(path: '/compare', builder: (_, __) => const CompareScreen()),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    router.push('/result');
    await _settle(tester);
    final compare = find.textContaining('Compare', findRichText: true).first;
    await tester.ensureVisible(compare);
    await tester.pump();
    await tester.tap(compare);
    await _settle(tester);
  }

  testWidgets('compare ranks every disease by how well the photo matches', (tester) async {
    await pump(tester, _scan(1, 0.91, const [0.06, 0.91, 0.0, 0.03]));

    expect(find.text('How sure is the app?'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('91%'), lessThan(top('6%')));
    expect(top('6%'), lessThan(top('3%')));
    expect(top('3%'), lessThan(top('<1%')));
    expect(top('Common Rust'), lessThan(top('Northern Corn Leaf Blight')));
  });

  testWidgets('an unclear photo says so, fits a small phone, and leads back to the camera',
      (tester) async {
    await pump(tester, _scan(0, 0.48, const [0.48, 0.07, 0.41, 0.04]), size: const Size(320, 568));

    expect(find.text('Too close to call'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final again = find.text('Take photo again');
    await tester.scrollUntilVisible(again, 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(again);
    await _settle(tester);
    expect(find.text('CAMERA'), findsOneWidget);
    expect(find.byType(ResultScreen), findsNothing);
  });

  test('an unsure healthy result asks for a new photo instead of saying all is well', () {
    final scan = _scan(kHealthyClassId, 0.45, const [0.3, 0.2, 0.05, 0.45]);
    expect(RecommendationEngine.generate(scan.toResult()).needsRetake, isTrue);
    expect(LeafStatus.of(classId: kHealthyClassId, confidence: 0.45), LeafStatus.unsure);
  });

  test('the app never claims to be 100% or 0% sure', () {
    expect(percentLabel(0.999), '>99%');
    expect(percentLabel(0.94), '94%');
    expect(percentLabel(0.001), '<1%');
  });

  test('each disease has its plain words, and the first step names a listed active', () {
    expect(kFarmerCopy, hasLength(kDiseases.length));
    for (final d in kDiseases.where((d) => d.actives.isNotEmpty)) {
      final products = kFarmerCopy[d.classId].steps.first.replaceFirst('Spray ', '').split(' or ');
      for (final product in products) {
        expect(d.actives.join(' '), contains(product));
      }
    }
  });
}
