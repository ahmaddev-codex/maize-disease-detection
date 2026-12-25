import '../constants/diseases.dart';
import '../constants/thresholds.dart';

/// What kind of advice a result deserves.
enum AdviceMode {
  /// Nothing to treat: monitoring only.
  healthy,

  /// The model is not sure enough to name a disease, let alone a chemical.
  uncertain,

  /// A confident diagnosis: name the chemistry, never invent a dose.
  disease,
}

AdviceMode adviceModeFor({required int classId, required double confidence}) {
  if (ConfidenceThresholds.isLow(confidence)) return AdviceMode.uncertain;
  if (classId == kHealthyClassId) return AdviceMode.healthy;
  return AdviceMode.disease;
}
