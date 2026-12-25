import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maizeguard/constants/diseases.dart';
import 'package:maizeguard/models/scan_record.dart';
import 'package:maizeguard/providers/app_provider.dart';
import 'package:maizeguard/providers/service_providers.dart';
import 'package:maizeguard/screens/history_screen.dart';
import 'package:maizeguard/screens/ocr_screen.dart';
import 'package:maizeguard/screens/result_screen.dart';
import 'package:maizeguard/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_services.dart';

class _FixedScanList extends ScanListNotifier {
  _FixedScanList(List<ScanRecord> scans) : super(null) {
    state = scans;
  }
  int clears = 0;

  @override
  Future<void> load({int? classFilter}) async {}

  @override
  Future<void> clear() async {
    clears++;
    state = [];
  }
}

ScanRecord _scan(int id, int classId, {double confidence = 0.9, bool placed = true}) => ScanRecord(
      id: id,
      imagePath: '',
      classId: classId,
      className: kDiseases[classId].name,
      shortName: kDiseases[classId].shortName,
      confidence: confidence,
      allScores: const [0.25, 0.25, 0.25, 0.25],
      latencyMs: 30,
      latitude: placed ? 9.0 + id / 1000 : null,
      longitude: placed ? 8.6 + id / 1000 : null,
      scannedAt: DateTime.utc(2026, 9, 20 - id, 9),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // A small phone: every screen here must also fit it.
  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pump(WidgetTester tester, Widget home, _FixedScanList scans) async {
    smallPhone(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [scanListProvider.overrideWith((ref) => scans)],
      child: MaterialApp(home: home),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('My field sums up the last leaves and can show only one kind', (tester) async {
    await pump(
      tester,
      const HistoryScreen(),
      _FixedScanList([_scan(1, 1), _scan(2, 3), _scan(3, 3, confidence: 0.4)]),
    );

    expect(find.text('1 of your last 3 was sick'), findsOneWidget);
    expect(find.text('September 2026'), findsOneWidget);

    await tester.tap(find.text('Not sure 1'));
    await tester.pumpAndSettle();
    expect(find.text('Common Rust'), findsNothing);
    expect(find.textContaining('Not sure, '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the map pins only checks that have a place', (tester) async {
    // Tests have no internet, so every map picture fails to load.
    final report = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (details.library != 'image resource service') report(details);
    };
    await pump(
      tester,
      const HistoryScreen(),
      _FixedScanList([_scan(1, 1), _scan(2, 3), _scan(3, 0, placed: false)]),
    );
    await tester.tap(find.text('Map'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final layer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(layer.markers, hasLength(2));
    expect(find.text('Common Rust'), findsOneWidget); // the newest is picked
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    FlutterError.onError = report;
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting everything asks first', (tester) async {
    final scans = _FixedScanList([_scan(1, 1), _scan(2, 3)]);
    await pump(tester, const SettingsScreen(), scans);

    Future<void> ask() async {
      await tester.scrollUntilVisible(find.text('Delete all checks'), 200);
      await tester.ensureVisible(find.text('Delete all checks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete all checks'));
      await tester.pumpAndSettle();
      expect(find.text('Delete all 2 checks?'), findsOneWidget);
    }

    await ask();
    await tester.tap(find.text('Keep them'));
    await tester.pumpAndSettle();
    expect(scans.clears, 0);

    await ask();
    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();
    expect(scans.clears, 1);
  });

  testWidgets('a corrected seed label goes with the next check', (tester) async {
    smallPhone(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const read = OcrFields(
      cropVariety: 'SAMMAZ l5',
      batchNumber: null,
      plantingDate: '2026-05-12',
      rawText: 'x',
    );
    final router = GoRouter(initialLocation: '/ocr', routes: [
      GoRoute(
        path: '/ocr',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SeedCheckScreen(fields: read)),
            ),
            child: const Text('SCAN'),
          ),
        ),
      ),
      GoRoute(path: '/camera', builder: (_, __) => const Text('CAMERA')),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.tap(find.text('SCAN'));
    await tester.pumpAndSettle();

    expect(find.text('12 May 2026'), findsOneWidget);
    await tester.tap(find.text('SAMMAZ l5'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SAMMAZ 15');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and check a leaf'));
    await tester.pumpAndSettle();

    expect(find.text('CAMERA'), findsOneWidget);
    final saved = container.read(pendingOcrProvider)!;
    expect(saved.cropVariety, 'SAMMAZ 15');
    expect(saved.batchNumber, isNull);
    expect(saved.plantingDate, '2026-05-12');
  });

  testWidgets('a result is read aloud only when that is on', (tester) async {
    final spoken = <String>[];
    const channel = MethodChannel('flutter_tts');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'speak') spoken.add('${call.arguments}');
      return call.method == 'getLanguages' ? ['en-US'] : 1;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );

    for (final on in [false, true]) {
      SharedPreferences.setMockInitialValues({'read_aloud': on});
      final container = ProviderContainer(overrides: [
        databaseServiceProvider.overrideWithValue(FakeDatabaseService({1: _scan(1, 1)})),
        aiAdvisorProvider.overrideWithValue(FakeAiAdvisor()),
        // Never the paid voice, even when a key is built in.
        yarnGptKeyProvider.overrideWithValue(''),
      ]);
      addTearDown(container.dispose);
      container.read(readAloudProvider);
      container.read(activeScanIdProvider.notifier).state = 1;
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(UncontrolledProviderScope(
        key: UniqueKey(),
        container: container,
        child: const MaterialApp(home: ResultScreen()),
      ));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(spoken, hasLength(on ? 1 : 0));
    }
  });
}
