import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../design_system/field_ui.dart';
import '../providers/app_provider.dart';
import '../providers/classifier_state.dart';

/// Shown while the disease model and the saved checks load.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    // Long enough not to flash past on a fast phone.
    final shown = Future<void>.delayed(const Duration(milliseconds: 1200));
    ref.read(readAloudProvider); // starts loading, so the first result obeys it
    // After this frame: a provider must not change while the page is building.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    await ref.read(classifierStateProvider.notifier).load();
    if (!mounted) return;
    try {
      await ref.read(scanListProvider.notifier).load();
    } catch (e) {
      debugPrint('[Splash] saved checks did not load: $e');
    }
    final firstOpen = !await hasChosenLanguage();
    await shown;
    if (!mounted) return;
    context.go(firstOpen ? '/language' : '/');
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UiColors.brand,
        body: Semantics(
          label: 'MaizeGuard is opening',
          excludeSemantics: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final h = constraints.maxHeight;
              return Stack(
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: h * 0.16,
                    child: Column(
                      children: [
                        Image.asset('assets/images/logo_ink.png', height: h * 0.14),
                        const SizedBox(height: 18),
                        Text(
                          'MaizeGuard',
                          textScaler: TextScaler.noScaling,
                          style: UiText.display
                              .copyWith(fontSize: 46, color: UiColors.ink, letterSpacing: -1.8),
                        ),
                      ],
                    ),
                  ),
                  // Runs off the bottom edge.
                  Positioned(
                    bottom: -h * 0.03,
                    child: Image.asset('assets/stickers/cob-large.png', height: h * 0.54),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
