import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../design_system/field_ui.dart';
import '../models/scan_record.dart';
import '../navigation/open_scan.dart';
import '../services/path_resolver.dart';
import '../utils/time_format.dart';

extension ScanStatus on ScanRecord {
  LeafStatus get status => LeafStatus.of(classId: classId, confidence: confidence);
}

/// The one status that sums up some checks: any sick leaf wins, and an unclear
/// photo is never counted as a healthy leaf.
(LeafStatus, int) worstOf(Iterable<ScanRecord> scans) {
  int count(LeafStatus s) => scans.where((r) => r.status == s).length;
  for (final s in [LeafStatus.sick, LeafStatus.unsure]) {
    if (count(s) > 0) return (s, count(s));
  }
  return (LeafStatus.healthy, scans.length);
}

/// One check in a list: photo, name, what it means and when. Opens the result.
class ScanRow extends ConsumerWidget {
  const ScanRow({super.key, required this.scan, this.showFeedback = false});
  final ScanRecord scan;
  final bool showFeedback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = UiColors.of(context);
    final status = scan.status;
    final placeholder = ColoredBox(
      color: status.block,
      child: Center(child: Sticker(status.sticker, height: 40)),
    );
    final feedback = switch (scan.feedback) {
      1 => 'You said: right',
      0 => 'You said: wrong',
      -1 => 'You said: I don’t know',
      _ => null,
    };
    return InkWell(
      onTap: () => openScan(context, ref, scan.id!),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox.square(
                dimension: 60,
                child: scan.imagePath.isEmpty
                    ? placeholder
                    : Image.file(
                        File(PathResolver.resolve(scan.imagePath)),
                        fit: BoxFit.cover,
                        cacheWidth: 240,
                        excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) => placeholder,
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(scan.className, style: UiText.strong.copyWith(color: c.text)),
                  Row(
                    children: [
                      SolarIcon(status.icon, size: 18, color: status.textColor(c)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${status.word}, ${friendlyDay(scan.scannedAt)}',
                          style: UiText.label.copyWith(color: status.textColor(c)),
                        ),
                      ),
                    ],
                  ),
                  if (showFeedback && feedback != null)
                    Text(feedback, style: UiText.label.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            SolarIcon('alt-arrow-right-linear', size: 20, color: c.text),
          ],
        ),
      ),
    );
  }
}
