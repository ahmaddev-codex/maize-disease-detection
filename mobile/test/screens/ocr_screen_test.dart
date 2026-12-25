import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maizeguard/screens/ocr_screen.dart';

void main() {
  testWidgets('OcrScreen builds without crashing', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: OcrScreen(),
        ),
      ),
    );
    expect(find.text('Scan your seed bag'), findsOneWidget);
  });
}
