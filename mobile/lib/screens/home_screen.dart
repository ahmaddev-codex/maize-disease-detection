import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../design_system/design_system.dart';
import '../models/scan_record.dart';
import '../navigation/open_scan.dart';
import '../providers/app_provider.dart';
import '../providers/classifier_state.dart';
import 'language_sheet.dart';
import 'scan_row.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // The model is loaded once by the splash screen (classifierStateProvider).
  @override
  void initState() {
    super.initState();
    ref.read(scanListProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final scans = ref.watch(scanListProvider);
    final modelFailed = ref.watch(classifierStateProvider).isFailed;

    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _Header(),
            const SizedBox(height: 12),
            if (modelFailed) ...[
              _ModelFailed(onRetry: () => ref.read(classifierStateProvider.notifier).load()),
              const SizedBox(height: 12),
            ],
            _Hero(enabled: !modelFailed),
            const SizedBox(height: 12),
            if (scans.isEmpty)
              const _HowItWorks()
            else ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _LastLeaves(scans: scans.take(6).toList())),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StickerCard(
                        color: UiColors.seed,
                        sticker: 'seed-bag',
                        title: 'Seed bag',
                        subtitle: 'Scan the label',
                        onTap: () => context.push('/ocr'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text('Latest checks', style: UiText.heading.copyWith(color: c.text)),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                    onPressed: () => context.go('/history'),
                    child: Text('See all', style: UiText.label.copyWith(color: c.text)),
                  ),
                ],
              ),
              for (final scan in scans.take(5)) ScanRow(scan: scan),
            ],
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = UiColors.of(context);
    return Row(
      children: [
        const Expanded(
          child: MaizeGuardWordmark(height: 36, semanticLabel: 'MaizeGuard'),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Change language',
          child: Semantics(
            button: true,
            child: Material(
              color: c.soft,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => showLanguageSheet(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      SolarIcon('global-linear', color: c.text),
                      const SizedBox(width: 8),
                      Text(ref.watch(displayLanguageProvider).nativeName,
                          style: UiText.label.copyWith(color: c.text)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ModelFailed extends StatelessWidget {
  const _ModelFailed({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Block(
        color: UiColors.sick,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Disease model failed to load',
                style: UiText.strong.copyWith(color: UiColors.ink)),
            Text('The app cannot check leaves until it loads.',
                style: UiText.body.copyWith(color: UiColors.ink)),
            const SizedBox(height: 12),
            PillButton(
              key: const Key('model-retry-button'),
              label: 'Try again',
              icon: 'restart-linear',
              onBlock: true,
              onPressed: onRetry,
            ),
          ],
        ),
      );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) => Block(
        color: UiColors.brand,
        padding: const EdgeInsets.all(22),
        child: Stack(
          children: [
            const Positioned(right: 0, bottom: 62, child: Sticker('cob', height: 146)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Is your maize sick?', style: UiText.display.copyWith(color: UiColors.ink)),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 124),
                  child: Text('Take a photo of one leaf to find out.',
                      style: UiText.body.copyWith(color: UiColors.ink)),
                ),
                const SizedBox(height: 44),
                Row(
                  children: [
                    Flexible(
                      child: PillButton(
                        label: 'Take photo',
                        icon: 'camera-bold',
                        onBlock: true,
                        onPressed: enabled ? () => context.push('/camera') : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    RoundButton(
                      icon: 'gallery-linear',
                      label: 'Choose a photo from this phone',
                      size: 60,
                      onPressed:
                          enabled ? () => context.push('/camera', extra: kOpenGallery) : null,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
}

class _StickerCard extends StatelessWidget {
  const _StickerCard({
    required this.color,
    required this.sticker,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color color;
  final String sticker, title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Block(
        color: color,
        padding: const EdgeInsets.fromLTRB(18, 8, 14, 14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Align(alignment: Alignment.topRight, child: Sticker(sticker, height: 60)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: UiText.heading.copyWith(color: UiColors.ink)),
                Text(subtitle, style: UiText.label.copyWith(color: UiColors.ink)),
              ],
            ),
          ],
        ),
      );
}

class _LastLeaves extends StatelessWidget {
  const _LastLeaves({required this.scans});
  final List<ScanRecord> scans;

  @override
  Widget build(BuildContext context) {
    final n = scans.length;
    final (status, count) = worstOf(scans);
    final title = '$count of $n ${status.word.toLowerCase()}';
    return _StickerCard(
      color: status.block,
      sticker: status.sticker,
      title: title,
      subtitle: n == 1 ? 'Your last leaf' : 'Your last $n leaves',
      onTap: () => context.go('/history'),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text('How it works', style: UiText.heading.copyWith(color: c.text)),
        for (final (icon, title, line) in const [
          ('camera-linear', 'Take a photo', 'Fill the box with one leaf'),
          ('leaf-linear', 'See what is wrong', 'Works without internet'),
          ('volume-loud-linear', 'Hear what to do', 'In your language, with internet'),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
                  child: SolarIcon(icon, color: c.text),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: UiText.strong.copyWith(color: c.text)),
                      Text(line, style: UiText.label.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: PillButton(
            label: 'Scan a seed bag',
            kind: PillKind.soft,
            onPressed: () => context.push('/ocr'),
          ),
        ),
      ],
    );
  }
}
