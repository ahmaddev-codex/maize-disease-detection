import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../design_system/field_ui.dart';
import '../providers/app_provider.dart';
import '../providers/classifier_state.dart';
import '../services/voice_fallback.dart';

const _version = '1.0.0';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _clearing = false;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final checks = ref.watch(scanListProvider).length;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text('Settings', style: UiText.display.copyWith(color: c.text)),
            const SizedBox(height: 14),
            const _LanguageCard(),
            const SizedBox(height: 12),
            _Group([
              _SwitchRow(
                icon: 'volume-loud-linear',
                title: 'Read results aloud',
                subtitle: 'Starts when a result opens',
                value: ref.watch(readAloudProvider),
                onToggle: ref.read(readAloudProvider.notifier).toggle,
              ),
              _SwitchRow(
                icon: 'moon-linear',
                title: 'Dark screen',
                subtitle: 'For use at night',
                value: ref.watch(isDarkModeProvider),
                onToggle: ref.read(isDarkModeProvider.notifier).toggle,
              ),
              _SwitchRow(
                icon: 'target-linear',
                title: 'Check only the box',
                subtitle: 'Leaves out the rest of the photo. Still being tested.',
                value: ref.watch(cropToReticleProvider),
                onToggle: ref.read(cropToReticleProvider.notifier).toggle,
              ),
            ]),
            const SizedBox(height: 12),
            _Group([
              MoreRow(
                icon: 'trash-bin-minimalistic-linear',
                title: 'Delete all checks',
                subtitle: checks == 0 ? 'There are none yet' : 'They are only on this phone',
                trailing: _clearing
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: c.text),
                      )
                    : null,
                onTap: _clearing || checks == 0 ? null : () => _confirmClear(checks),
              ),
              MoreRow(
                icon: 'info-circle-linear',
                title: 'About MaizeGuard',
                subtitle: 'Version $_version',
                onTap: () => _showAbout(context),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClear(int checks) async {
    final ok = await confirmDelete(
      context,
      title: checks == 1 ? 'Delete your 1 check?' : 'Delete all $checks checks?',
      body: 'The photos and results will be gone from this phone. You cannot get them back.',
      keep: checks == 1 ? 'Keep it' : 'Keep them',
      delete: 'Delete all',
    );
    if (!ok || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _clearing = true);
    try {
      // Records, captured images and cached speech all go (T21).
      await ref.read(scanListProvider.notifier).clear();
      messenger.showSnackBar(const SnackBar(content: Text('All checks are deleted.')));
    } catch (e) {
      debugPrint('[Settings] clear failed: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('Some checks could not be deleted. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }
}

class _LanguageCard extends ConsumerWidget {
  const _LanguageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(displayLanguageProvider);
    final gap = voiceGap(current, hasYarnKey: ref.watch(yarnGptKeyProvider) != null);
    Widget choice(DisplayLanguage l) => Expanded(
          child: PillButton(
            label: l.nativeName,
            icon: l == current ? 'check-circle-bold' : null,
            kind: l == current ? PillKind.primary : PillKind.white,
            onBlock: true,
            selected: l == current,
            onPressed: () => ref.read(displayLanguageProvider.notifier).set(l),
          ),
        );
    const all = DisplayLanguage.values;
    return Block(
      color: UiColors.brand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Language', style: UiText.heading.copyWith(color: UiColors.ink)),
          Text(
            'For the voice and extra advice.',
            style: UiText.label.copyWith(color: UiColors.ink),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < all.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(children: [choice(all[i]), const SizedBox(width: 8), choice(all[i + 1])]),
          ],
          if (gap != null) ...[
            const SizedBox(height: 10),
            Text(gap, style: UiText.label.copyWith(color: UiColors.ink)),
          ],
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.rows);
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Block(
        color: UiColors.of(context).soft,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(children: rows),
      );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onToggle,
  });
  final String icon, title, subtitle;
  final bool value;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: MoreRow(
          icon: icon,
          title: title,
          subtitle: subtitle,
          onTap: onToggle,
          trailing: Switch(value: value, onChanged: (_) => onToggle()),
        ),
      );
}

Future<void> _showAbout(BuildContext context) => showSheet<void>(
      context,
      (_) => const _About(),
    );

class _About extends ConsumerWidget {
  const _About();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = UiColors.of(context);
    String online(String? key) => key == null ? 'Not set up' : 'Set up. Needs internet.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('About MaizeGuard', style: UiText.title.copyWith(color: c.text)),
        const SizedBox(height: 4),
        Text(
          'Checks a photo of one maize leaf for three diseases, on this phone. '
          'It can be wrong. Not sure? Ask an extension officer.',
          style: UiText.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 16),
        _Group([
          MoreRow(
            icon: 'leaf-linear',
            title: 'Disease model',
            subtitle: ref.watch(classifierStateProvider).status ?? 'Not loaded',
          ),
          MoreRow(
            icon: 'document-text-linear',
            title: 'More advice',
            subtitle: online(ref.watch(groqKeyProvider)),
          ),
          MoreRow(
            icon: 'user-speak-linear',
            title: 'Voice in your language',
            subtitle: online(ref.watch(yarnGptKeyProvider)),
          ),
        ]),
        const SizedBox(height: 12),
        PillButton(
          label: 'Licences',
          kind: PillKind.soft,
          onPressed: () => showLicensePage(
            context: context,
            applicationName: 'MaizeGuard',
            applicationVersion: _version,
          ),
        ),
      ],
    );
  }
}
