import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../design_system/design_system.dart';
import '../providers/app_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _groqCtrl = TextEditingController();
  final _yarnCtrl = TextEditingController();
  bool _groqObscure = true;
  bool _yarnObscure = true;
  bool _groqKeySaved = false;
  bool _yarnKeySaved = false;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    final groq = ref.read(groqKeyProvider);
    if (groq != null && groq.isNotEmpty) {
      _groqCtrl.text = groq;
      _groqKeySaved = true;
    }
    final yarn = ref.read(yarnGptKeyProvider);
    if (yarn != null && yarn.isNotEmpty) {
      _yarnCtrl.text = yarn;
      _yarnKeySaved = true;
    }
  }

  @override
  void dispose() {
    _groqCtrl.dispose();
    _yarnCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(isDarkModeProvider);

    return Scaffold(
      backgroundColor: isDark ? AppColors.canvasDark : AppColors.canvas,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.canvasDark : AppColors.canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Row(
          children: [
            MaizeGuardLogo(size: 24, isDark: isDark),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'System & Settings',
              style: AppTypography.h3.copyWith(
                fontWeight: FontWeight.w800,
                color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 100),
        children: [
          // ── Executive Brand Overview ──────────────────────────────────────
          const MaizeGuardBrandCard(),
          const SizedBox(height: AppSpacing.lg),

          // ── Groq AI Assistant Key Configuration ───────────────────────────
          const _SectionTitle('AGRONOMIC AI ASSISTANT (GROQ)'),
          AppCard(
            surfaceColor: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
            borderColor: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
            borderRadius: BorderRadius.circular(24),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.folderGreen.withValues(alpha: 0.25) : AppColors.folderGreenLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.psychology_outlined, size: 20, color: AppColors.folderGreen),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Groq API Key',
                            style: AppTypography.h3.copyWith(
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                            ),
                          ),
                          Text(
                            'GPT OSS 120B Frontier Reasoning Model',
                            style: AppTypography.caption.copyWith(
                              color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_groqKeySaved)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.folderGreen.withValues(alpha: 0.25) : AppColors.folderGreenLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.folderGreen.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'Active',
                          style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isDark ? AppColors.folderGreen : const Color(0xFF065F46),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Powering instant agronomic consultations, chemical treatment regimens, and localized farming recommendations using Groq\'s fastest 120B reasoning engine.',
                  style: AppTypography.bodySmall.copyWith(
                    color: isDark ? AppColors.charcoal300 : AppColors.charcoal700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Groq API Key',
                  controller: _groqCtrl,
                  hintText: 'gsk_...',
                  obscureText: _groqObscure,
                  prefixWidget: const Icon(Icons.lock_outline_rounded, size: 18),
                  suffixIcon: IconButton(
                    icon: Icon(_groqObscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _groqObscure = !_groqObscure),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Save Groq Key',
                        icon: Icons.check_circle_outline_rounded,
                        backgroundColor: AppColors.primary,
                        onPressed: () async {
                          final key = _groqCtrl.text.trim();
                          if (key.isEmpty) return;
                          await ref.read(groqKeyProvider.notifier).save(key);
                          if (!context.mounted) return;
                          setState(() => _groqKeySaved = true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Groq API key encrypted & saved')),
                          );
                        },
                      ),
                    ),
                    if (_groqKeySaved) ...[
                      const SizedBox(width: AppSpacing.sm),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                        tooltip: 'Remove Key',
                        onPressed: () async {
                          await ref.read(groqKeyProvider.notifier).clear();
                          _groqCtrl.clear();
                          if (mounted) setState(() => _groqKeySaved = false);
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // ── YarnGPT Voice Synthesis Key Configuration ─────────────────────
          const _SectionTitle('LOCAL VOICE SYNTHESIS (YARNGPT)'),
          AppCard(
            surfaceColor: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
            borderColor: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
            borderRadius: BorderRadius.circular(24),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.folderYellow.withValues(alpha: 0.25) : AppColors.folderYellowLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.record_voice_over_outlined, size: 20, color: AppColors.folderYellow),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'YarnGPT API Key',
                            style: AppTypography.h3.copyWith(
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                            ),
                          ),
                          Text(
                            'Yoruba, Hausa, & Igbo Authentic Speech Engine',
                            style: AppTypography.caption.copyWith(
                              color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_yarnKeySaved)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.folderGreen.withValues(alpha: 0.25) : AppColors.folderGreenLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.folderGreen.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'Active',
                          style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isDark ? AppColors.folderGreen : const Color(0xFF065F46),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Synthesizes natural Nigerian language diagnostic audio directly into Yoruba, Hausa, and Igbo voices for non-literate smallholder farmers.',
                  style: AppTypography.bodySmall.copyWith(
                    color: isDark ? AppColors.inkSecondaryDark : AppColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'YarnGPT API Key',
                  controller: _yarnCtrl,
                  hintText: 'sk_live_...',
                  obscureText: _yarnObscure,
                  prefixWidget: const Icon(Icons.key_outlined, size: 18),
                  suffixIcon: IconButton(
                    icon: Icon(_yarnObscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _yarnObscure = !_yarnObscure),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Save YarnGPT Key',
                        icon: Icons.check_circle_outline_rounded,
                        backgroundColor: AppColors.primary,
                        onPressed: () async {
                          final key = _yarnCtrl.text.trim();
                          if (key.isEmpty) return;
                          await ref.read(yarnGptKeyProvider.notifier).save(key);
                          if (!context.mounted) return;
                          setState(() => _yarnKeySaved = true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('YarnGPT API key encrypted & saved')),
                          );
                        },
                      ),
                    ),
                    if (_yarnKeySaved) ...[
                      const SizedBox(width: AppSpacing.sm),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                        tooltip: 'Remove Key',
                        onPressed: () async {
                          await ref.read(yarnGptKeyProvider.notifier).clear();
                          _yarnCtrl.clear();
                          if (mounted) setState(() => _yarnKeySaved = false);
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // ── Language Preferences ──────────────────────────────────────────
          const _SectionTitle('ADVISORY & AUDIO LANGUAGE'),
          AppCard(
            surfaceColor: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
            borderColor: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
            borderRadius: BorderRadius.circular(24),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Diagnostic Voice & Treatment Translation',
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Advisory and audio playback language for local farming communities',
                  style: AppTypography.caption.copyWith(
                    color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: DisplayLanguage.values.map((lang) {
                    final currentLang = ref.watch(displayLanguageProvider);
                    final isSelected = currentLang == lang;
                    return ChoiceChip(
                      label: Text(lang.label),
                      selected: isSelected,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      selectedColor: isDark ? AppColors.obsidianSurfaceMuted : AppColors.folderGreenLight,
                      backgroundColor: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
                      labelStyle: AppTypography.bodySmall.copyWith(
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected
                            ? (isDark ? Colors.white : const Color(0xFF065F46))
                            : (isDark ? AppColors.inkMutedDark : AppColors.inkMuted),
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? (isDark ? Colors.white30 : AppColors.folderGreen)
                            : (isDark ? AppColors.obsidianBorder : AppColors.paperBorder),
                        width: 1.0,
                      ),
                      onSelected: (_) {
                        ref.read(displayLanguageProvider.notifier).set(lang);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // ── Theme / Display Mode ──────────────────────────────────────────
          const _SectionTitle('INTERFACE PREFERENCES'),
          AppCard(
            surfaceColor: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
            borderColor: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
            borderRadius: BorderRadius.circular(24),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'High Contrast Dark Field Mode',
                    style: AppTypography.h3.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Lighter background with stronger contrast',
                    style: AppTypography.caption.copyWith(
                      color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                    ),
                  ),
                  value: isDark,
                  activeThumbColor: AppColors.folderGreen,
                  onChanged: (_) => ref.read(isDarkModeProvider.notifier).toggle(),
                ),
                Divider(
                  height: 1,
                  color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Diagnose Only the Aligned Box',
                    style: AppTypography.h3.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Experimental: crops each photo to the on-screen box before diagnosis',
                    style: AppTypography.caption.copyWith(
                      color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                    ),
                  ),
                  value: ref.watch(cropToReticleProvider),
                  activeThumbColor: AppColors.folderGreen,
                  onChanged: (_) => ref.read(cropToReticleProvider.notifier).toggle(),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // ── Storage and Diagnostics ───────────────────────────────────────
          const _SectionTitle('LOCAL DATA ENGINE'),
          AppCard(
            surfaceColor: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
            borderColor: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
            borderRadius: BorderRadius.circular(24),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.folderCoral.withValues(alpha: 0.25) : AppColors.folderCoralLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.delete_outline_rounded, color: AppColors.folderCoral),
              ),
              title: Text(
                'Clear Local Diagnostic Records',
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                ),
              ),
              subtitle: Text(
                'Permanently purge all scan logs, GPS coordinates, and cached leaf images',
                style: AppTypography.caption.copyWith(
                  color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                ),
              ),
              trailing: _clearing
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.chevron_right_rounded, color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted),
              onTap: _clearing ? null : () => _confirmClear(context),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // ── System Metadata & Edge Runtime Specs ──────────────────────────
          const _SectionTitle('EDGE RUNTIME SPECIFICATIONS'),
          AppCard(
            surfaceColor: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
            borderColor: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
            borderRadius: BorderRadius.circular(24),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                const _SpecRow('Neural Architecture', 'EfficientNetB3 Quantized (INT8 / FP16)'),
                Divider(height: AppSpacing.md, color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder),
                const _SpecRow('Training Corpus', 'PlantVillage, 4,188 samples'),
                Divider(height: AppSpacing.md, color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder),
                const _SpecRow('Active Diagnostic Classes', 'NCLB, Rust, GLS, Healthy Foliage'),
                Divider(height: AppSpacing.md, color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder),
                const _SpecRow('Edge Framework', 'TensorFlow Lite C++ Runtime via FFI'),
                Divider(height: AppSpacing.md, color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder),
                const _SpecRow('Target Agro-Ecological Region', 'Sub-Saharan Africa · Nigeria Focus'),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          // ── Brand Identity Signature ──────────────────────────────────────
          Center(
            child: Column(
              children: [
                MaizeGuardWordmark(
                  height: 26,
                  isDark: isDark,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Autonomous On-Device Foliage Phenotyping',
                  style: AppTypography.overline.copyWith(
                    color: AppColors.charcoal500,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear(BuildContext ctx) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Purge All Diagnostic Data?'),
        content: const Text(
          'All diagnostic records, geolocation coordinates, captured leaf pictures and saved voice advice will be permanently removed from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Purge All', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _clearing = true);
    try {
      // Records, captured images and cached speech all go (T21).
      await ref.read(scanListProvider.notifier).clear();
      messenger.showSnackBar(
        const SnackBar(content: Text('Records, photos and saved audio purged')),
      );
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs + 2, left: AppSpacing.xs),
      child: Text(
        title,
        style: AppTypography.overline.copyWith(
          color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  final String label;
  final String value;
  const _SpecRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w800,
                color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
