import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maizeguard/constants/diseases.dart';
import 'package:maizeguard/models/scan_record.dart';
import 'package:maizeguard/screens/analytics_screen.dart';

ScanRecord _scan(int classId, DateTime at, {double confidence = 0.9}) => ScanRecord(
      imagePath: '',
      classId: classId,
      className: kDiseases[classId].name,
      shortName: kDiseases[classId].shortName,
      confidence: confidence,
      allScores: const [0.25, 0.25, 0.25, 0.25],
      latencyMs: 30,
      scannedAt: at.toUtc(),
    );

void main() {
  test('checks fall into the right week', () {
    final now = DateTime(2026, 12, 25, 8);
    DateTime day(int ago) => DateTime(2026, 12, 25 - ago, 23, 30);
    final (:weeks, :before) = splitWeeks(
      [
        for (final d in [0, 6, 7, 27, 28, 55, 56]) _scan(1, day(d))
      ],
      now: now,
    );
    expect(weeks.map((w) => w.length), [1, 0, 1, 2]);
    expect(before, hasLength(2)); // day 56 is too old
  });

  Future<void> open(WidgetTester tester, List<ScanRecord> scans) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [recentScansProvider.overrideWith((_) async => scans)],
      child: const MaterialApp(home: AnalyticsScreen()),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('an unclear photo is not counted as a disease', (tester) async {
    final now = DateTime.now();
    await open(tester, [
      _scan(1, now),
      _scan(1, now, confidence: 0.4),
      _scan(kHealthyClassId, now),
      _scan(0, now.subtract(const Duration(days: 40))),
    ]);
    expect(find.text('1 of 3 leaves was sick'), findsOneWidget);
    expect(find.text('The 4 weeks before: 1 of 1 sick'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget); // this week's bar
    expect(
        find.bySemanticsLabel(RegExp('3 checked, 1 sick, 1 not sure, 1 healthy')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Common Rust\s+1$')), findsOneWidget);
  });

  testWidgets('no recent checks offers to take a photo', (tester) async {
    await open(tester, [_scan(1, DateTime.now().subtract(const Duration(days: 40)))]);
    expect(find.text('Nothing to count yet'), findsOneWidget);
    expect(find.text('Take photo'), findsOneWidget);
  });
}
