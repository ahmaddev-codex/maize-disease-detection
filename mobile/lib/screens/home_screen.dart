import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../design_system/design_system.dart';
import '../navigation/open_scan.dart';
import '../providers/app_provider.dart';
import '../providers/classifier_state.dart';
import '../services/path_resolver.dart';
import '../utils/time_format.dart';

class _ModelStatusPill extends StatelessWidget {
  const _ModelStatusPill({
    required this.state,
    required this.isDark,
    required this.onRetry,
  });

  final ClassifierState state;
  final bool isDark;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (dotColor, label) = switch (state.phase) {
      ClassifierPhase.loading => (AppColors.folderYellow, 'Loading disease model…'),
      ClassifierPhase.ready   => (AppColors.folderGreen, state.status ?? 'Disease model ready'),
      ClassifierPhase.failed  => (AppColors.danger, 'Disease model failed to load'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
        borderRadius: AppRadii.full,
        border: Border.all(
          color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
          width: 1.0,
        ),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: AppTypography.caption.copyWith(
                color: state.isFailed
                    ? AppColors.danger
                    : (isDark ? AppColors.inkSecondaryDark : AppColors.inkSecondary),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (state.isFailed)
            TextButton(
              key: const Key('model-retry-button'),
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    _init();
  }

  // The model is loaded once by the splash screen (classifierStateProvider).
  Future<void> _init() async {
    await ref.read(scanListProvider.notifier).load();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final scans   = ref.watch(scanListProvider);
    final modelState = ref.watch(classifierStateProvider);
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final recent  = scans.take(5).toList();

    // Same source and window as the dashboard, so the two always agree (T16).
    final stats      = ref.watch(farmStatsProvider(30)).valueOrNull;
    final total      = stats?.total ?? 0;
    final diseased   = stats?.diseased ?? 0;
    final healthRate = stats?.healthRate;

    return Scaffold(
      backgroundColor: isDark ? AppColors.canvasDark : AppColors.canvas,
      body: CustomScrollView(
        slivers: [
          // ── Tactile Editorial Header ─────────────────────────────────────
          SliverAppBar(
            pinned: true,
            expandedHeight: 110,
            backgroundColor: isDark ? AppColors.canvasDark : AppColors.canvas,
            foregroundColor: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
            elevation: 0,
            scrolledUnderElevation: 0,
            actions: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
                    width: 1.0,
                  ),
                  boxShadow: AppColors.cardShadow,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.map_rounded,
                    color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                    size: 20,
                  ),
                  tooltip: 'Geospatial Farm Map',
                  onPressed: () => context.push('/map'),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
                    width: 1.0,
                  ),
                  boxShadow: AppColors.cardShadow,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.document_scanner_rounded,
                    color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                    size: 20,
                  ),
                  tooltip: 'Seed Label OCR',
                  onPressed: () => context.push('/ocr'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: AppSpacing.md, bottom: 12),
              title: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _greeting().toUpperCase(),
                    style: AppTypography.overline.copyWith(
                      color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      fontSize: 9.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'MaizeGuard',
                        style: AppTypography.h2.copyWith(
                          color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.folderGreenLight,
                          borderRadius: AppRadii.full,
                        ),
                        child: const Text(
                          'FIELD',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Main Body ────────────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.md),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // 1. Model status (real variant, or a retry when loading failed)
                _ModelStatusPill(
                  state: modelState,
                  isDark: isDark,
                  onRetry: () => ref.read(classifierStateProvider.notifier).load(),
                ),

                const SizedBox(height: AppSpacing.md),

                // 2. Primary Scan Hero Card
                AppCard(
                  surfaceColor: isDark ? AppColors.obsidianSurface : const Color(0xFF064E3B),
                  borderColor: isDark ? AppColors.obsidianBorder : const Color(0xFF047857),
                  borderRadius: BorderRadius.circular(28),
                  padding: const EdgeInsets.all(22),
                  onTap: modelState.isFailed ? null : () => context.push('/camera'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.folderYellowLight,
                                borderRadius: AppRadii.full,
                              ),
                              child: const Text(
                                'REAL-TIME DIAGNOSIS',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  color: Color(0xFF78350F),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 9.5,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Diagnose Maize Foliage',
                              style: AppTypography.h2.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'On-device diagnosis for NCLB, Rust and GLS. The diagnosis works offline; AI advice and local-language voice need a connection.',
                              style: AppTypography.bodySmall.copyWith(
                                color: const Color(0xFFD1FAE5),
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                              decoration: BoxDecoration(
                                color: AppColors.folderGreen,
                                borderRadius: AppRadii.full,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.folderGreen.withValues(alpha: 0.4),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Open Camera',
                                    style: AppTypography.bodySmall.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                        ),
                        child: const Center(
                          child: MaizeGuardLogo(
                            size: 40,
                            isDark: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // 3. Quick Utility Actions Grid (Seed OCR & Farm Map)
                Row(
                  children: [
                    Expanded(
                      child: AppCard(
                        borderRadius: BorderRadius.circular(24),
                        padding: const EdgeInsets.all(16),
                        onTap: () => context.push('/ocr'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.folderBlueLight,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.document_scanner_rounded,
                                color: AppColors.folderBlue,
                                size: 24,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Seed Label OCR',
                              style: AppTypography.h3.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Extract lot number & crop variety',
                              style: AppTypography.caption.copyWith(
                                color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppCard(
                        borderRadius: BorderRadius.circular(24),
                        padding: const EdgeInsets.all(16),
                        onTap: () => context.push('/map'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.folderYellowLight,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.map_rounded,
                                color: AppColors.folderYellow,
                                size: 24,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Field Disease Map',
                              style: AppTypography.h3.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Geospatial farm tracking',
                              style: AppTypography.caption.copyWith(
                                color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.lg),

                // 4. Farm Health Overview Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'FARM HEALTH STATUS',
                      style: AppTypography.overline.copyWith(
                        color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => context.go('/dashboard'),
                      child: Text(
                        'Detailed Analytics →',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.folderGreen,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: AppCard(
                        borderRadius: BorderRadius.circular(22),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$total',
                              style: AppTypography.h2.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Scans (30 days)',
                              style: AppTypography.caption.copyWith(
                                color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: AppCard(
                        borderRadius: BorderRadius.circular(22),
                        surfaceColor: isDark
                            ? const Color(0xFF064E3B).withValues(alpha: 0.3)
                            : AppColors.folderGreenLight,
                        borderColor: isDark ? AppColors.obsidianBorder : const Color(0xFFA7F3D0),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              healthRate == null ? '—' : '${(healthRate * 100).round()}%',
                              style: AppTypography.h2.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.folderGreen,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Healthy Rate',
                              style: AppTypography.caption.copyWith(
                                color: isDark ? AppColors.folderGreen : const Color(0xFF065F46),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: AppCard(
                        borderRadius: BorderRadius.circular(22),
                        surfaceColor: isDark
                            ? const Color(0xFF881337).withValues(alpha: 0.3)
                            : AppColors.folderCoralLight,
                        borderColor: isDark ? AppColors.obsidianBorder : const Color(0xFFFECDD3),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$diseased',
                              style: AppTypography.h2.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.folderCoral,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Infections',
                              style: AppTypography.caption.copyWith(
                                color: isDark ? AppColors.folderCoral : const Color(0xFF881337),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.lg),

                // 5. Recent Diagnoses Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'RECENT FIELD DIAGNOSES',
                      style: AppTypography.overline.copyWith(
                        color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    if (recent.isNotEmpty)
                      GestureDetector(
                        onTap: () => context.go('/history'),
                        child: Text(
                          'View All (${scans.length})',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.folderGreen,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),

                if (recent.isEmpty)
                  AppCard(
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(Icons.grass_rounded, size: 40, color: AppColors.folderGreen),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'No Diagnoses Recorded Yet',
                              style: AppTypography.h3.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tap "Diagnose Maize Foliage" above to scan your first leaf.',
                              style: AppTypography.caption.copyWith(
                                color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  AppCard(
                    borderRadius: BorderRadius.circular(24),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: recent.asMap().entries.map((e) {
                        final scan = e.value;
                        final isLast = e.key == recent.length - 1;
                        final absPath = PathResolver.resolve(scan.imagePath);
                        final hasImage = scan.imagePath.isNotEmpty && File(absPath).existsSync();

                        final (badgeBg, badgeFg) = switch (scan.classId) {
                          0 => (AppColors.folderCoralLight, AppColors.folderCoral),
                          1 => (AppColors.folderOrangeLight, AppColors.folderOrange),
                          2 => (AppColors.folderYellowLight, const Color(0xFFB45309)),
                          3 => (AppColors.folderGreenLight, const Color(0xFF047857)),
                          _ => (isDark ? AppColors.obsidianSurfaceMuted : AppColors.paperSurfaceMuted, isDark ? AppColors.inkMutedDark : AppColors.inkMuted),
                        };

                        return Column(
                          children: [
                            ListTile(
                              onTap: () => openScan(context, ref, scan.id!),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: hasImage
                                    ? Image.file(File(absPath), width: 44, height: 44, fit: BoxFit.cover)
                                    : Container(
                                        width: 44,
                                        height: 44,
                                        color: badgeBg,
                                        child: Icon(Icons.eco_rounded, color: badgeFg, size: 20),
                                      ),
                              ),
                              title: Text(
                                scan.className,
                                style: AppTypography.bodySmall.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                formatScanTime(scan.scannedAt),
                                style: AppTypography.caption.copyWith(
                                  color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                                ),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: AppRadii.full,
                                ),
                                child: Text(
                                  '${(scan.confidence * 100).toStringAsFixed(0)}%',
                                  style: AppTypography.caption.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: badgeFg,
                                  ),
                                ),
                              ),
                            ),
                            if (!isLast) const Divider(height: 1, indent: 76),
                          ],
                        );
                      }).toList(),
                    ),
                  ),

                const SizedBox(height: AppSpacing.xxl),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
