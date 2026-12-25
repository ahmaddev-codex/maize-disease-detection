import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../constants/diseases.dart';
import '../design_system/field_ui.dart';
import '../models/scan_record.dart';
import '../providers/app_provider.dart';
import '../providers/service_providers.dart';
import '../utils/time_format.dart';
import 'scan_row.dart';

/// The checks of the last eight weeks: four to show, four to compare with.
final recentScansProvider = FutureProvider<List<ScanRecord>>((ref) {
  ref.watch(scanListProvider); // read again after a check or a delete
  final now = DateTime.now();
  return ref
      .watch(databaseServiceProvider)
      .getScansInRange(DateTime(now.year, now.month, now.day - 55), now);
});

/// Splits checks into the last four 7-day weeks, oldest first, and the four
/// weeks before those.
({List<List<ScanRecord>> weeks, List<ScanRecord> before}) splitWeeks(
  Iterable<ScanRecord> scans, {
  DateTime? now,
}) {
  final weeks = List.generate(4, (_) => <ScanRecord>[]);
  final before = <ScanRecord>[];
  for (final scan in scans) {
    final days = daysAgo(scan.scannedAt, now: now);
    if (days < 0 || days >= 56) continue;
    (days < 28 ? weeks[3 - days ~/ 7] : before).add(scan);
  }
  return (weeks: weeks, before: before);
}

int _count(Iterable<ScanRecord> scans, LeafStatus status) =>
    scans.where((s) => s.status == status).length;

/// Bar colours that stand out from the card and from each other in both themes.
Color _fill(LeafStatus status, UiColors c) =>
    c == UiColors.dark ? status.block : status.textColor(c);

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = UiColors.of(context);
    final recent = ref.watch(recentScansProvider);
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Text('Analytics', style: UiText.display.copyWith(color: c.text)),
            ),
            Expanded(
              child: recent.when(
                skipLoadingOnReload: true,
                loading: () => const SizedBox(),
                error: (_, __) => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Note(
                      icon: 'info-circle-linear',
                      color: UiColors.unsure,
                      text: 'Your checks could not be read. Close the app and open it again.',
                    ),
                  ),
                ),
                data: (scans) {
                  final (:weeks, :before) = splitWeeks(scans);
                  final shown = weeks.expand((w) => w).toList();
                  if (shown.isEmpty) {
                    return const NoChecks(
                      title: 'Nothing to count yet',
                      body: 'You have not checked a leaf in the last 4 weeks.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      _Summary(shown: shown, before: before),
                      const SizedBox(height: 12),
                      _Weeks(weeks: weeks),
                      const SizedBox(height: 12),
                      _Found(shown: shown),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.shown, required this.before});
  final List<ScanRecord> shown, before;

  @override
  Widget build(BuildContext context) {
    final n = shown.length;
    final (status, count) = worstOf(shown);
    final what = switch (status) {
      LeafStatus.sick => 'sick',
      LeafStatus.unsure => 'not clear',
      LeafStatus.healthy => 'healthy',
    };
    final sickBefore = _count(before, LeafStatus.sick);
    final label = UiText.label.copyWith(color: UiColors.ink);
    return Block(
      color: status.block,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Last 4 weeks', style: label),
                Text(
                  '$count of $n ${n == 1 ? 'leaf' : 'leaves'} ${count == 1 ? 'was' : 'were'} $what',
                  style: UiText.title.copyWith(color: UiColors.ink),
                ),
                if (before.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('The 4 weeks before: $sickBefore of ${before.length} sick', style: label),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Sticker(status.sticker, height: 84),
        ],
      ),
    );
  }
}

class _Weeks extends StatelessWidget {
  const _Weeks({required this.weeks});
  final List<List<ScanRecord>> weeks;

  static const _barHeight = 150.0;
  // Bottom to top: sick stands on the baseline, so its height is easy to compare.
  static const _stack = [LeafStatus.sick, LeafStatus.unsure, LeafStatus.healthy];

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final now = DateTime.now();
    final most = weeks.map((w) => w.length).reduce((a, b) => a > b ? a : b);
    final small = UiText.tab.copyWith(color: c.textSecondary);

    Widget week(int i) {
      final scans = weeks[i];
      final from = DateFormat('d MMM').format(DateTime(now.year, now.month, now.day - 27 + 7 * i));
      final counts = [for (final s in _stack) (s, _count(scans, s))];
      final parts = [
        for (final p in counts.reversed)
          if (p.$2 > 0) p
      ];
      return Expanded(
        child: Semantics(
          label: '7 days from $from: ${scans.length} checked, '
              '${counts.map((p) => '${p.$2} ${p.$1.word.toLowerCase()}').join(', ')}',
          excludeSemantics: true,
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  scans.isEmpty ? '0' : '${counts.first.$2} of ${scans.length}',
                  style: UiText.strong.copyWith(color: c.text),
                ),
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                child: Column(
                  children: [
                    for (final (j, (status, n)) in parts.indexed) ...[
                      if (j > 0) const SizedBox(height: 2),
                      Container(width: 44, height: _barHeight * n / most, color: _fill(status, c)),
                    ],
                  ],
                ),
              ),
              Container(height: 2, color: c.textSecondary),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: Text(from, style: small)),
            ],
          ),
        ),
      );
    }

    return Block(
      color: c.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sick leaves each week', style: UiText.heading.copyWith(color: c.text)),
          Text(
            'Out of all you checked. Each bar is 7 days, from the date under it.',
            style: UiText.label.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [for (var i = 0; i < weeks.length; i++) week(i)],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final s in _stack)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration:
                          BoxDecoration(color: _fill(s, c), borderRadius: BorderRadius.circular(8)),
                      child: Center(child: SolarIcon(s.icon, size: 18, color: c.canvas)),
                    ),
                    const SizedBox(width: 6),
                    Text(s.word, style: UiText.label.copyWith(color: c.text)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Found extends StatelessWidget {
  const _Found({required this.shown});
  final List<ScanRecord> shown;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    // A photo that was not clear counts only as not sure, never as a disease.
    final clear = shown.where((s) => s.status != LeafStatus.unsure);
    final rows = [
      for (final d in kDiseases) (d.name, clear.where((s) => s.classId == d.classId).length),
      (LeafStatus.unsure.word, shown.length - clear.length),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return Block(
      color: c.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What we found', style: UiText.heading.copyWith(color: c.text)),
          Text(
            'In the last 4 weeks.',
            style: UiText.label.copyWith(color: c.textSecondary),
          ),
          for (final (name, n) in rows) ...[
            const SizedBox(height: 14),
            MergeSemantics(
              child: Row(
                children: [
                  Expanded(child: Text(name, style: UiText.strong.copyWith(color: c.text))),
                  const SizedBox(width: 12),
                  Text('$n', style: UiText.strong.copyWith(color: c.text)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: n / shown.length,
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
                color: c.text,
                backgroundColor: c.border,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
