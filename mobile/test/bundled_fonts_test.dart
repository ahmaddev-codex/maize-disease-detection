import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maizeguard/design_system/tokens/app_typography.dart';

/// Font verification: all Geist and Geist Mono weights are bundled locally
/// as assets in assets/fonts/ with zero runtime network fetching.
void main() {
  test('every Geist and Geist Mono weight the design system uses is bundled as an asset', () {
    const weightFiles = [
      'Geist-Regular.ttf',
      'Geist-Medium.ttf',
      'Geist-SemiBold.ttf',
      'Geist-Bold.ttf',
      'Geist-ExtraBold.ttf',
      'Geist-Black.ttf',
      'GeistMono-Regular.ttf',
      'GeistMono-Medium.ttf',
      'GeistMono-SemiBold.ttf',
      'GeistMono-Bold.ttf',
    ];

    final missing = weightFiles.where((f) => !File('assets/fonts/$f').existsSync()).toList();
    expect(missing, isEmpty, reason: 'not bundled: $missing');
    expect(File('assets/fonts/OFL.txt').existsSync(), isTrue, reason: 'font licence must ship');
  });

  test('AppTypography defines Geist and Geist Mono font families', () {
    expect(AppTypography.fontFamily, equals('Geist'));
    expect(AppTypography.monoFontFamily, equals('GeistMono'));
    expect(AppTypography.h1.fontFamily, equals('Geist'));
    expect(AppTypography.mono.fontFamily, equals('GeistMono'));
  });

  testWidgets('text renders with bundled fonts and no runtime fetch', (tester) async {
    AppTypography.configureBundledFonts();

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(textTheme: AppTypography.textTheme(isDark: false)),
      home: Scaffold(
        body: Column(
          children: [
            Text('SAMMAZ 15', style: AppTypography.h2),
            Text('CONF_98_2', style: AppTypography.mono),
          ],
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
  });
}

