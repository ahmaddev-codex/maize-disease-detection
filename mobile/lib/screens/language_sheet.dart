import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../design_system/field_ui.dart';
import '../providers/app_provider.dart';
import '../services/voice_fallback.dart';

/// Picks the language of the voice and the extra advice. The screens
/// themselves are in English.
Future<void> showLanguageSheet(BuildContext context) => showSheet<void>(
      context,
      (_) => Consumer(
        builder: (context, ref, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Which language?', style: UiText.title.copyWith(color: UiColors.of(context).text)),
            Text('For the voice and extra advice.',
                style: UiText.body.copyWith(color: UiColors.of(context).textSecondary)),
            const SizedBox(height: 16),
            _Choices(
              current: ref.watch(displayLanguageProvider),
              onPick: (l) {
                ref.read(displayLanguageProvider.notifier).set(l);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );

/// Shown once, the first time the app is opened.
class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});
  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  DisplayLanguage _picked = DisplayLanguage.english;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 36, 16, 16),
                children: [
                  Text('Choose your language', style: UiText.display.copyWith(color: c.text)),
                  const SizedBox(height: 10),
                  Text(
                    'For the voice and extra advice. You can change it later in Settings.',
                    style: UiText.body.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  _Choices(current: _picked, onPick: (l) => setState(() => _picked = l)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: PillButton(
                label: 'Continue',
                onPressed: () {
                  ref.read(displayLanguageProvider.notifier).set(_picked);
                  context.go('/');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Choices extends ConsumerWidget {
  const _Choices({required this.current, required this.onPick});
  final DisplayLanguage current;
  final ValueChanged<DisplayLanguage> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = UiColors.of(context);
    final hasYarnKey = ref.watch(yarnGptKeyProvider) != null;
    return Column(
      children: [
        for (final l in DisplayLanguage.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              selected: l == current,
              child: Block(
                color: l == current ? UiColors.brand : c.soft,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                onTap: () => onPick(l),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.nativeName,
                              style: UiText.heading
                                  .copyWith(color: l == current ? UiColors.ink : c.text)),
                          if (voiceGap(l, hasYarnKey: hasYarnKey) case final gap?)
                            Text(gap,
                                style: UiText.label.copyWith(
                                    color: l == current ? UiColors.ink : c.textSecondary)),
                        ],
                      ),
                    ),
                    if (l == current) const SolarIcon('check-circle-bold', color: UiColors.ink),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
