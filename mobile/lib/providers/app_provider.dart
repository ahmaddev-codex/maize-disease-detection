import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_env.dart';
import '../models/scan_record.dart';
import '../services/database_service.dart';
import '../services/scan_storage.dart';
import 'service_providers.dart';

// ── Scan history ──────────────────────────────────────────────────────────────
final scanListProvider = StateNotifierProvider<ScanListNotifier, List<ScanRecord>>(
  (ref) => ScanListNotifier(
    ref.watch(databaseServiceProvider),
    storage: ref.watch(scanStorageProvider),
    ref: ref,
  ),
);

class ScanListNotifier extends StateNotifier<List<ScanRecord>> {
  ScanListNotifier(DatabaseService? db, {ScanStorage? storage, Ref? ref})
      : _db = db ?? DatabaseService.instance,
        _storage = storage ?? ScanStorage.instance,
        _ref = ref,
        super([]);

  final DatabaseService _db;
  final ScanStorage _storage;

  /// Present when built from [scanListProvider]; lets a delete or purge reset
  /// the scan the Result screen is pointing at (T21).
  final Ref? _ref;

  void _forgetActiveScan([int? onlyIfId]) {
    final ref = _ref;
    if (ref == null) return;
    if (onlyIfId != null && ref.read(activeScanIdProvider) != onlyIfId) return;
    ref.read(activeScanIdProvider.notifier).state = null;
  }

  Future<void> load({int? classFilter}) async {
    state = await _db.getScans(classIdFilter: classFilter);
  }

  Future<int> add(ScanRecord record) async {
    final id = await _db.insertScan(record);
    final saved = ScanRecord(
      id: id, imagePath: record.imagePath, classId: record.classId,
      className: record.className, shortName: record.shortName,
      confidence: record.confidence, allScores: record.allScores,
      latencyMs: record.latencyMs, latitude: record.latitude,
      longitude: record.longitude, cropVariety: record.cropVariety,
      batchNumber: record.batchNumber, plantingDate: record.plantingDate,
      scannedAt: record.scannedAt, notes: record.notes, feedback: record.feedback,
    );
    state = [saved, ...state];
    return id;
  }

  Future<void> setFeedback(int id, int feedback) async {
    await _db.updateFeedback(id, feedback);
    state = [
      for (final r in state)
        if (r.id == id) r.copyWith(feedback: feedback) else r,
    ];
  }

  Future<void> delete(int id) async {
    // Read the path before the row goes, or the image can never be found.
    final record = await _db.getScanById(id);
    await _db.deleteScan(id);
    if (record != null) await _storage.deleteImage(record.imagePath);
    state = state.where((r) => r.id != id).toList();
    _forgetActiveScan(id);
  }

  /// Purges every record plus the files behind them: captures and cached speech.
  Future<void> clear() async {
    await _db.clearAll();
    await _storage.clearAll();
    state = [];
    _forgetActiveScan();
  }
}

// ── Active scan ID and record (for viewing scan details in ResultScreen) ─────
final activeScanIdProvider = StateProvider<int?>((ref) => null);

final activeScanRecordProvider = FutureProvider<ScanRecord?>((ref) async {
  final id = ref.watch(activeScanIdProvider);
  if (id == null) return null;
  return ref.watch(databaseServiceProvider).getScanById(id);
});

// ── Pending OCR fields (from seed label scan, linked to next disease scan) ─────
final pendingOcrProvider = StateProvider<OcrFields?>((ref) => null);

// ── Crop to the on-screen box (experimental, T19) ─────────────────────────────
// Off until field photos show it helps: a tight crop can cut off the lesion
// that a reticle-shy farmer framed loosely.
final cropToReticleProvider = StateNotifierProvider<BoolSetting, bool>(
  (ref) => BoolSetting('crop_to_reticle'),
);

/// An on/off setting kept on the phone.
class BoolSetting extends StateNotifier<bool> {
  BoolSetting(this._key, {bool initial = false}) : super(initial) {
    _load();
  }

  final String _key;

  Future<void> _load() async {
    final saved = (await SharedPreferences.getInstance()).getBool(_key);
    if (saved != null && mounted) state = saved;
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, state);
  }
}

// ── Read results aloud as soon as they open ───────────────────────────────────
final readAloudProvider = StateNotifierProvider<BoolSetting, bool>(
  (ref) => BoolSetting('read_aloud', initial: true),
);

// ── Theme ──────────────────────────────────────────────────────────────────────
final isDarkModeProvider = StateNotifierProvider<BoolSetting, bool>(
  (ref) => BoolSetting('dark_mode'),
);

// ── Groq API key (Primary & exclusive AI provider) ──────────────────────────────
// Injected strictly from the build/runtime environment (.env.json via AppEnv).
final groqKeyProvider = Provider<String?>((ref) {
  final key = AppEnv.groqApiKey.trim();
  return key.isNotEmpty ? key : null;
});

// ── YarnGPT API key (Nigerian local voice TTS) ──────────────────────────────────
// Injected strictly from the build/runtime environment (.env.json via AppEnv).
final yarnGptKeyProvider = Provider<String?>((ref) {
  final key = AppEnv.yarnGptApiKey.trim();
  return key.isNotEmpty ? key : null;
});


// ── Display language ───────────────────────────────────────────────────────────
enum DisplayLanguage { english, yoruba, igbo, hausa }

extension DisplayLanguageX on DisplayLanguage {
  String get label => switch (this) {
    DisplayLanguage.english => 'English',
    DisplayLanguage.yoruba  => 'Yoruba',
    DisplayLanguage.igbo    => 'Igbo',
    DisplayLanguage.hausa   => 'Hausa',
  };

  /// As its speakers write it; [label] is what the online services expect.
  String get nativeName => this == DisplayLanguage.yoruba ? 'Yorùbá' : label;

  bool get isEnglish => this == DisplayLanguage.english;

  // YarnGPT voice per language (Yoruba/Igbo/Hausa names chosen to match
  // the language of the content being spoken).
  String get yarnVoice => switch (this) {
    DisplayLanguage.english => 'Jude',
    DisplayLanguage.yoruba  => 'Idera',
    DisplayLanguage.igbo    => 'Chinenye',
    DisplayLanguage.hausa   => 'Zainab',
  };

  // BCP-47 locale tried first; if device TTS doesn't have it we fall back
  // to the base tag, then to en-US.  Android Google TTS ships yo & ha;
  // Igbo (ig) support is device-dependent.
  List<String> get ttsLocaleFallbacks => switch (this) {
    DisplayLanguage.english => ['en-US'],
    DisplayLanguage.yoruba  => ['yo-NG', 'yo', 'en-NG', 'en-US'],
    DisplayLanguage.igbo    => ['ig-NG', 'ig', 'en-NG', 'en-US'],
    DisplayLanguage.hausa   => ['ha-NG', 'ha', 'en-NG', 'en-US'],
  };
}

final displayLanguageProvider =
    StateNotifierProvider<DisplayLanguageNotifier, DisplayLanguage>(
  (ref) => DisplayLanguageNotifier(),
);

/// False until a language was picked, so the first start can ask for one.
Future<bool> hasChosenLanguage() async =>
    (await SharedPreferences.getInstance()).containsKey(DisplayLanguageNotifier._key);

class DisplayLanguageNotifier extends StateNotifier<DisplayLanguage> {
  DisplayLanguageNotifier() : super(DisplayLanguage.english) {
    _load();
  }

  static const _key = 'display_language';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt(_key) ?? 0;
    state = DisplayLanguage.values[index.clamp(0, DisplayLanguage.values.length - 1)];
  }

  Future<void> set(DisplayLanguage lang) async {
    state = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, lang.index);
  }
}

// ── Health trend (delta health rate: >0.1 improving, <-0.1 worsening) ─────────
final healthTrendProvider = FutureProvider<double>((ref) async {
  ref.watch(scanListProvider);
  return DatabaseService.instance.getHealthTrend();
});
