import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../design_system/design_system.dart';
import '../constants/diseases.dart';
import '../models/farm_stats.dart';
import '../providers/app_provider.dart';
import '../providers/service_providers.dart';
import '../utils/time_format.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  FarmStats _stats = const FarmStats(days: 30, countsByClass: {});
  Map<String, int> _dailyCounts = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final db = ref.read(databaseServiceProvider);
    final stats = await db.farmStats(days: 30);
    final daily = await db.getDailyScans(days: 7);
    if (mounted) {
      setState(() {
        _stats = stats;
        _dailyCounts = daily;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trendAsync = ref.watch(healthTrendProvider);
    final labels = _dayLabels();

    return Scaffold(
      backgroundColor: isDark ? AppColors.canvasDark : AppColors.canvas,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.canvasDark : AppColors.canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Row(
          children: [
            MaizeGuardLogo(size: 22, isDark: isDark),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Epidemiological Analytics',
              style: AppTypography.h3.copyWith(
                fontWeight: FontWeight.w800,
                color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: AppSpacing.md, top: 8, bottom: 8),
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
                Icons.refresh_rounded,
                color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                size: 20,
              ),
              tooltip: 'Refresh Metrics',
              onPressed: _load,
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.folderGreen))
          : RefreshIndicator(
              onRefresh: _load,
              color: AppColors.folderGreen,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 100),
                children: [
                  // Row: Farm Health Index + 7-Day Trend
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: _HealthScoreCard(rate: _stats.healthRate, total: _stats.total),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        flex: 2,
                        child: trendAsync.when(
                          data: (delta) => _TrendCard(delta: delta),
                          loading: () => AppCard(
                            borderRadius: BorderRadius.circular(24),
                            child: const SizedBox(
                              height: 120,
                              child: Center(
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          ),
                          error: (_, __) => AppCard(
                            borderRadius: BorderRadius.circular(24),
                            child: const SizedBox(
                              height: 120,
                              child: Center(
                                child: Icon(Icons.error_outline_rounded, color: AppColors.danger),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // Quick Metrics Row
                  Row(
                    children: [
                      Expanded(
                        child: AppCard(
                          borderRadius: BorderRadius.circular(22),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_stats.total}',
                                style: AppTypography.h1.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Scans (Last 30 Days)',
                                style: AppTypography.caption.copyWith(
                                  color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppCard(
                          borderRadius: BorderRadius.circular(22),
                          surfaceColor: isDark
                              ? const Color(0xFF881337).withValues(alpha: 0.25)
                              : AppColors.folderCoralLight,
                          borderColor: isDark ? AppColors.obsidianBorder : const Color(0xFFFECDD3),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_stats.diseased}',
                                style: AppTypography.h1.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.folderCoral,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Pathologies Detected',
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

                  // Disease Prevalence Breakdown
                  AppCard(
                    borderRadius: BorderRadius.circular(24),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PATHOLOGY INCIDENCE BREAKDOWN (30 DAYS)',
                          style: AppTypography.overline.copyWith(
                            color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ...[
                          ('Northern Leaf Blight (NCLB)', 0, AppColors.folderCoral),
                          ('Common Rust', 1, AppColors.folderOrange),
                          ('Gray Leaf Spot (GLS)', 2, AppColors.folderYellow),
                          ('Healthy Foliage', kHealthyClassId, AppColors.folderGreen),
                        ].map((item) {
                          final count = _stats.countFor(item.$2);
                          final pct = _stats.shareOf(item.$2);
                          final color = item.$3;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      item.$1,
                                      style: AppTypography.bodySmall.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? AppColors.inkPrimaryDark : AppColors.inkPrimary,
                                      ),
                                    ),
                                    Text(
                                      '$count (${(pct * 100).toStringAsFixed(0)}%)',
                                      style: AppTypography.caption.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: color,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: AppRadii.full,
                                  child: LinearProgressIndicator(
                                    value: pct,
                                    minHeight: 7,
                                    backgroundColor: color.withValues(alpha: 0.15),
                                    valueColor: AlwaysStoppedAnimation(color),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // 7-Day Field Activity Histogram (Strictly no grid lines)
                  AppCard(
                    borderRadius: BorderRadius.circular(24),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '7-DAY FIELD SCANNING VELOCITY',
                          style: AppTypography.overline.copyWith(
                            color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          height: 160,
                          child: BarChart(
                            BarChartData(
                              barGroups: labels.asMap().entries.map((e) {
                                return BarChartGroupData(
                                  x: e.key,
                                  barRods: [
                                    BarChartRodData(
                                      toY: (_dailyCounts[e.value] ?? 0).toDouble(),
                                      color: isDark ? AppColors.folderGreen : const Color(0xFF065F46),
                                      width: 18,
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                    ),
                                  ],
                                );
                              }).toList(),
                              titlesData: FlTitlesData(
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (v, _) {
                                      final idx = v.toInt();
                                      if (idx < 0 || idx >= labels.length) {
                                        return const SizedBox.shrink();
                                      }
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          labels[idx].substring(5), // MM-DD
                                          style: AppTypography.caption.copyWith(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 24,
                                    getTitlesWidget: (v, _) => Text(
                                      '${v.toInt()}',
                                      style: AppTypography.caption.copyWith(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                                      ),
                                    ),
                                  ),
                                ),
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              gridData: const FlGridData(show: false), // NO GRID LINES
                              borderData: FlBorderData(show: false),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MaizeGuardWordmark(
                          height: 20,
                          isDark: isDark,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Regional Epidemiological Surveillance Engine',
                          style: AppTypography.caption.copyWith(
                            color: isDark ? AppColors.inkMutedDark : AppColors.inkMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
    );
  }

  // Local days, matching how getDailyScans buckets scans (T16/T17).
  List<String> _dayLabels() {
    final today = DateTime.now();
    return List.generate(7, (i) => localDayKey(today.subtract(Duration(days: 6 - i))));
  }
}

class _HealthScoreCard extends StatelessWidget {
  /// Null when nothing has been scanned yet — showing 100% would be a lie.
  final double? rate;
  final int total;
  const _HealthScoreCard({required this.rate, required this.total});

  @override
  Widget build(BuildContext context) {
    if (rate == null) {
      return AppCard(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 120,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.grass_rounded, size: 28, color: AppColors.folderGreen),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'No scans yet',
                style: AppTypography.h3.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                'Scan a leaf to see farm health',
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
      );
    }

    final score = rate! * 100;
    final color = score >= 70
        ? AppColors.folderGreen
        : (score >= 40 ? AppColors.folderYellow : AppColors.folderCoral);

    return AppCard(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 120,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      value: score / 100,
                      strokeWidth: 4,
                      backgroundColor: color.withValues(alpha: 0.15),
                      valueColor: AlwaysStoppedAnimation(color),
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Text(
                    score.toStringAsFixed(0),
                    style: AppTypography.h2.copyWith(color: color, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Crop Health Index',
              style: AppTypography.h3.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            Text(
              score >= 70 ? 'Crop Vigorous' : (score >= 40 ? 'Moderate Pathogen Load' : 'High Infestation'),
              style: AppTypography.caption.copyWith(fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  final double delta;
  const _TrendCard({required this.delta});

  @override
  Widget build(BuildContext context) {
    final isImproving = delta > 0.05;
    final isWorsening = delta < -0.05;
    final color = isImproving
        ? AppColors.folderGreen
        : (isWorsening ? AppColors.folderCoral : AppColors.folderYellow);
    final icon = isImproving
        ? Icons.trending_up_rounded
        : (isWorsening ? Icons.trending_down_rounded : Icons.trending_flat_rounded);
    final label = isImproving ? 'Improving' : (isWorsening ? 'Deteriorating' : 'Stable');

    return AppCard(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 120,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 36),
            const SizedBox(height: AppSpacing.xs),
            Text(label, style: AppTypography.h3.copyWith(fontSize: 14, color: color, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(
              'vs Previous Week',
              style: AppTypography.caption.copyWith(color: AppColors.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
