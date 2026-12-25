import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../design_system/field_ui.dart';
import '../models/scan_record.dart';
import '../providers/app_provider.dart';
import 'field_map.dart';
import 'scan_row.dart';

/// "My field": every check, as a list or on a map.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  bool _map = false;
  LeafStatus? _filter;

  @override
  void initState() {
    super.initState();
    ref.read(scanListProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final scans = ref.watch(scanListProvider);
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Text('My field', style: UiText.display.copyWith(color: c.text)),
            ),
            if (scans.isEmpty)
              const Expanded(child: _Empty())
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _ListOrMap(map: _map, onChanged: (map) => setState(() => _map = map)),
              ),
              const SizedBox(height: 12),
              Expanded(child: _map ? FieldMap(scans: scans) : _buildList(scans)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildList(List<ScanRecord> scans) {
    final c = UiColors.of(context);
    final counts = {
      for (final s in LeafStatus.values) s: scans.where((r) => r.status == s).length,
    }..removeWhere((_, n) => n == 0);
    // Deleting the last check of a kind also ends its filter.
    final filter = counts.containsKey(_filter) ? _filter : null;

    // Month titles and checks, in one lazy list.
    final month = DateFormat('MMMM yyyy');
    final items = <Object>[];
    String? current;
    for (final scan in scans.where((r) => filter == null || r.status == filter)) {
      final title = month.format(scan.scannedAt.toLocal());
      if (title != current) items.add(current = title);
      items.add(scan);
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: items.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LastLeavesCard(scans: scans.take(6).toList()),
              if (counts.length > 1) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FilterChip(
                      label: 'All ${scans.length}',
                      selected: filter == null,
                      onTap: () => setState(() => _filter = null),
                    ),
                    for (final MapEntry(key: status, value: n) in counts.entries)
                      _FilterChip(
                        label: '${status.word} $n',
                        icon: status.icon,
                        selected: filter == status,
                        onTap: () => setState(() => _filter = status),
                      ),
                  ],
                ),
              ],
            ],
          );
        }
        final item = items[i - 1];
        if (item is ScanRecord) return ScanRow(scan: item, showFeedback: true);
        return Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 2),
          child: Text(item as String, style: UiText.label.copyWith(color: c.textSecondary)),
        );
      },
    );
  }
}

class _LastLeavesCard extends StatelessWidget {
  const _LastLeavesCard({required this.scans});
  final List<ScanRecord> scans;

  @override
  Widget build(BuildContext context) {
    final n = scans.length;
    final (status, count) = worstOf(scans);
    final what = switch (status) {
      LeafStatus.sick => 'sick',
      LeafStatus.unsure => 'not clear',
      LeafStatus.healthy => 'healthy',
    };
    return Block(
      color: status.block,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            n == 1
                ? 'Your last leaf was $what'
                : '$count of your last $n ${count == 1 ? 'was' : 'were'} $what',
            style: UiText.heading.copyWith(color: UiColors.ink),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final scan in scans)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Sticker(scan.status.sticker, height: 50),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });
  final String label;
  final String? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final fg = selected ? c.onAction : c.text;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.action : c.soft,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  SolarIcon(icon!, size: 20, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(label, style: UiText.label.copyWith(color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListOrMap extends StatelessWidget {
  const _ListOrMap({required this.map, required this.onChanged});
  final bool map;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(30)),
      child: Row(
        children: [
          for (final (value, icon, label) in const [
            (false, 'list-linear', 'List'),
            (true, 'map-linear', 'Map'),
          ])
            Expanded(
              child: Semantics(
                button: true,
                selected: map == value,
                child: Material(
                  color: map == value ? c.action : Colors.transparent,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onChanged(value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SolarIcon(icon, size: 22, color: map == value ? c.onAction : c.text),
                          const SizedBox(width: 10),
                          Text(
                            label,
                            style:
                                UiText.strong.copyWith(color: map == value ? c.onAction : c.text),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Sticker('leaf-healthy', height: 130),
            const SizedBox(height: 16),
            Text('No checks yet', style: UiText.title.copyWith(color: c.text)),
            const SizedBox(height: 4),
            Text(
              'Every leaf you check is kept here.',
              textAlign: TextAlign.center,
              style: UiText.body.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 24),
            PillButton(
              label: 'Take photo',
              icon: 'camera-bold',
              onPressed: () => context.push('/camera'),
            ),
          ],
        ),
      ),
    );
  }
}
