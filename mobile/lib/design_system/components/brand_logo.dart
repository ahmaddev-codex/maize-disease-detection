import 'package:flutter/material.dart';

/// Renders the MaizeGuard checked-kernel emblem.
///
/// Automatically resolves between light and dark asset variants:
/// - [isDark] = true uses `assets/images/logo_dark.png` (pale-tipped kernel for dark surfaces).
/// - [isDark] = false uses `assets/images/logo_light.png` (amber-tipped kernel for light surfaces).
class MaizeGuardLogo extends StatelessWidget {
  final double size;
  final bool? isDark;
  final BoxFit fit;
  final String? semanticLabel;

  const MaizeGuardLogo({
    super.key,
    this.size = 32,
    this.isDark,
    this.fit = BoxFit.contain,
    this.semanticLabel = 'MaizeGuard Emblem',
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDark = isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final assetPath =
        effectiveDark ? 'assets/images/logo_dark.png' : 'assets/images/logo_light.png';

    return Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: fit,
      semanticLabel: semanticLabel,
    );
  }
}

/// Renders the full horizontal MaizeGuard brand mark (checked kernel + wordmark).
///
/// Automatically resolves between light and dark asset variants:
/// - [isDark] = true uses `assets/images/logo_wordmark_dark.png` (white wordmark).
/// - [isDark] = false uses `assets/images/logo_wordmark_light.png` (ink wordmark).
class MaizeGuardWordmark extends StatelessWidget {
  final double height;
  final double? width;
  final bool? isDark;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final String? semanticLabel;

  const MaizeGuardWordmark({
    super.key,
    this.height = 28,
    this.width,
    this.isDark,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.centerLeft,
    this.semanticLabel = 'MaizeGuard AI',
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDark = isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final assetPath = effectiveDark
        ? 'assets/images/logo_wordmark_dark.png'
        : 'assets/images/logo_wordmark_light.png';

    return Image.asset(
      assetPath,
      height: height,
      width: width,
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel,
    );
  }
}
