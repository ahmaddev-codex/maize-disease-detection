import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../constants/diseases.dart';
import '../constants/farmer_copy.dart';
import '../design_system/field_ui.dart';
import '../models/scan_record.dart';
import '../providers/app_provider.dart';

/// How well the photo of the open check matches each disease.
class CompareScreen extends ConsumerWidget {
  const CompareScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = UiColors.of(context);
    final record = ref.watch(activeScanRecordProvider).valueOrNull;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: RoundButton(
                icon: 'arrow-left-linear',
                label: 'Back',
                soft: true,
                onPressed: () => context.pop(),
              ),
            ),
            if (record != null) Expanded(child: _Ranking(record: record)),
          ],
        ),
      ),
    );
  }
}

class _Ranking extends StatelessWidget {
  const _Ranking({required this.record});
  final ScanRecord record;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final status = LeafStatus.of(classId: record.classId, confidence: record.confidence);
    final unsure = status == LeafStatus.unsure;
    double score(int id) => id < record.allScores.length ? record.allScores[id] : 0;
    final ranked = [...kDiseases]..sort((a, b) => score(b.classId).compareTo(score(a.classId)));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(unsure ? 'Too close to call' : 'How sure is the app?',
            style: UiText.title.copyWith(color: c.text)),
        const SizedBox(height: 4),
        Text(
          unsure
              ? 'No match is strong enough. Do not treat yet.'
              : 'How well this photo matches each one.',
          style: UiText.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 14),
        for (final (i, disease) in ranked.indexed) ...[
          _Match(
            disease: disease,
            score: score(disease.classId),
            block: i == 0 ? status.block : null,
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 16),
        Text(
          'The app can be wrong. Check the leaf against these signs.',
          textAlign: TextAlign.center,
          style: UiText.body.copyWith(color: c.textSecondary),
        ),
        if (unsure) ...[
          const SizedBox(height: 24),
          PillButton(
            label: 'Take photo again',
            icon: 'camera-bold',
            onPressed: () => context.pop(true), // the result opens the camera
          ),
        ],
      ],
    );
  }
}

class _Match extends StatelessWidget {
  const _Match({required this.disease, required this.score, this.block});
  final DiseaseInfo disease;
  final double score;

  /// Colour of the best match; null for the others.
  final Color? block;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final fg = block != null ? UiColors.ink : c.text;
    return MergeSemantics(
      child: Block(
        color: block ?? c.soft,
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 16),
        child: Column(
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset('assets/examples/${disease.classId}.jpg',
                      width: 52, height: 52, excludeFromSemantics: true),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(disease.name, style: UiText.strong.copyWith(color: fg)),
                      Text(kFarmerCopy[disease.classId].sign,
                          style: UiText.label
                              .copyWith(color: block != null ? UiColors.ink : c.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(percentLabel(score), style: UiText.heading.copyWith(color: fg)),
              ],
            ),
            const SizedBox(height: 12),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: score.clamp(0.02, 1), // a sliver stays visible at 0%
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
                color: fg,
                backgroundColor: block != null ? Colors.white : c.border,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
