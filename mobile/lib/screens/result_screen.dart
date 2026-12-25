import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../config/app_env.dart';
import '../constants/diseases.dart';
import '../constants/farmer_copy.dart';
import '../design_system/design_system.dart';
import '../l10n/offline_advice.dart';
import '../l10n/voice_scripts.dart';
import '../models/scan_record.dart';
import '../providers/app_provider.dart';
import '../providers/service_providers.dart';
import '../services/ai_advisor.dart';
import '../services/path_resolver.dart';
import '../services/yarn_tts_service.dart';
import '../services/recommendation_engine.dart';
import '../services/voice_fallback.dart';
import 'language_sheet.dart';

class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key});
  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

enum AudioSection { steps, advice }

class _ResultScreenState extends ConsumerState<ResultScreen> {
  // Scan whose advice and audio state this screen currently holds
  int? _renderedScanId;
  String? _renderedLanguage;

  // AI Agronomic Advice (Groq Frontier Model)
  String? _aiAdvice;
  String? _aiSource;
  String? _aiModel;
  String? _aiOfflineReason;
  String? _aiLanguageNote;
  bool _loadingAi = false;
  String? _aiError;

  // Multi-section Voice Controller State
  AudioSection? _activePlayingSection;
  AudioSection? _activeLoadingSection;
  bool _hasAutoPlayed = false;

  final _tts = FlutterTts();
  bool _ttsAvailable = true;
  Object? _lastVoiceError;

  /// Why nothing was read aloud, shown on the page until the next attempt.
  String? _voiceProblem;

  bool _adviceExpanded = false;
  final _stepsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    try {
      _tts.setCompletionHandler(() {
        if (mounted) {
          setState(() {
            _activePlayingSection = null;
            _activeLoadingSection = null;
          });
        }
      });
      _tts.setErrorHandler((_) {
        if (mounted) {
          setState(() {
            _activePlayingSection = null;
            _activeLoadingSection = null;
          });
        }
      });
    } catch (_) {
      _ttsAvailable = false;
    }
  }

  @override
  void dispose() {
    try {
      _tts.stop();
    } catch (_) {}
    YarnTtsService.instance.stop();
    _hasAutoPlayed = false;
    _activePlayingSection = null;
    _activeLoadingSection = null;
    super.dispose();
  }

  /// Returns to wherever this scan was opened from, stopping audio first;
  /// falls back to Home when there is nothing to pop (T22).
  void _goBack() {
    // Stop audio without awaiting: the TTS engine must never hold up going back.
    unawaited(_stopAudio());
    // Navigator's own stack, not GoRouter.canPop(): with the result as the only
    // page the latter still reports true and popping does nothing.
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/');
    }
  }

  void _retake() {
    unawaited(_stopAudio());
    // Go back to the camera this check came from: a second one on top would
    // fight it for the lens.
    final pages = GoRouter.of(context).routerDelegate.currentConfiguration.matches;
    if (pages.length > 1 && pages[pages.length - 2].matchedLocation == '/camera') {
      Navigator.of(context).pop();
    } else {
      context.pushReplacement('/camera');
    }
  }

  Future<void> _compare() async {
    final retake = await context.push<bool>('/compare');
    if (retake == true && mounted) _retake();
  }

  Future<void> _stopAudio() async {
    try {
      await _tts.stop();
    } catch (_) {}
    await YarnTtsService.instance.stop();
    if (mounted) {
      setState(() {
        _activeLoadingSection = null;
        _activePlayingSection = null;
      });
    }
  }

  Future<void> _playSectionAudio(
    AudioSection section,
    String text,
    DisplayLanguage lang,
  ) async {
    if (_activePlayingSection == section || _activeLoadingSection == section) {
      await _stopAudio();
      return;
    }

    await _stopAudio();

    final cleanText = _cleanMarkdownForSpeech(text);
    if (cleanText.trim().isEmpty) return;

    if (mounted) {
      setState(() {
        _activeLoadingSection = section;
        _voiceProblem = null;
      });
    }

    final key = ref.read(yarnGptKeyProvider) ?? AppEnv.yarnGptApiKey;

    _lastVoiceError = null;
    // 1. Prioritize YarnGPT high-fidelity voice when API key is available
    if (key.isNotEmpty) {
      try {
        await YarnTtsService.instance.speak(
          text: cleanText,
          apiKey: key,
          voice: lang.yarnVoice,
          onComplete: () {
            if (mounted && _activePlayingSection == section) {
              setState(() => _activePlayingSection = null);
            }
          },
        );
        if (mounted) {
          setState(() {
            _activeLoadingSection = null;
            _activePlayingSection = section;
          });
        }
        return;
      } catch (e) {
        debugPrint('[Audio] YarnGPT playback error: $e');
        _lastVoiceError = e;
      }
    }

    // 2. The device's own voice, in the closest locale it has installed (T27).
    if (!_ttsAvailable) {
      if (mounted) setState(() => _activeLoadingSection = null);
      _showVoiceProblem('This phone has no voice installed. The steps are all written here.');
      return;
    }

    try {
      final installed = await _installedTtsLocales();
      final locale = pickTtsLocale(lang, installed);
      if (locale == null) {
        if (mounted) setState(() => _activeLoadingSection = null);
        _showVoiceProblem(
          _lastVoiceError != null
              ? friendlyVoiceError(_lastVoiceError!)
              : 'This phone has no ${lang.label} voice. Change the language to English to listen.',
        );
        return;
      }

      await _tts.setLanguage(locale);
      await _tts.setSpeechRate(0.46);
      if (mounted) {
        setState(() {
          _activeLoadingSection = null;
          _activePlayingSection = section;
        });
      }
      await _tts.speak(cleanText);
    } catch (e) {
      if (mounted) {
        setState(() {
          _activePlayingSection = null;
          _activeLoadingSection = null;
          _ttsAvailable = false;
        });
      }
      _showVoiceProblem(friendlyVoiceError(_lastVoiceError ?? e));
    }
  }

  /// Locales the device's own engine can speak, lowercase, empty when it cannot
  /// be asked.
  Future<List<String>> _installedTtsLocales() async {
    try {
      final languages = await _tts.getLanguages;
      if (languages is List) return languages.map((l) => '$l').toList();
    } catch (e) {
      debugPrint('[Audio] could not list device voices: $e');
    }
    return const ['en-US'];
  }

  String _getResultSpokenSummary(
    DiseaseInfo disease,
    ClassificationResult result,
    Recommendation recs,
    DisplayLanguage lang,
  ) {
    final confPercent = (result.confidence * 100).toStringAsFixed(0);
    final isHealthy = result.classId == kHealthyClassId;

    // Too unsure to act on: ask for a better photo instead of urging treatment.
    // TODO(T27): have these three translations reviewed by native speakers.
    if (recs.needsRetake) {
      return switch (lang) {
        DisplayLanguage.yoruba =>
          'Aworan naa ko ye wa daradara. E tun ya aworan ewe naa ninu imole to peye ki a to pinnu arun ti o ni.',
        DisplayLanguage.hausa =>
          'Hoton bai fito sosai ba. A sake daukar hoton ganyen cikin haske mai kyau kafin a tabbatar da cutar.',
        DisplayLanguage.igbo =>
          "Foto a edoghi anya nke oma. Biko sere foto akwukwo ahu ozo n'ihe nchacha tupu anyi ekwuo oria ya.",
        DisplayLanguage.english =>
          'This scan is not clear enough to be certain. Please retake the photo in good daylight, with the leaf flat inside the frame, before treating.',
      };
    }

    switch (lang) {
      case DisplayLanguage.yoruba:
        if (isHealthy) {
          return 'Ayewo ti pari. Agbado yin wa ni ilera to peye pelu idaniloju ogorun $confPercent. E tesiwaju lati ma se ayewo oko yin lorekore. Awon alaye to ku wa ni isale.';
        }
        return 'Akiyesi pataki fun agbado yin. Ayewo ti pari, a si ri arun ${disease.name} pelu idaniloju ogorun $confPercent. Igbese itoju kiakia ni a nilo. Awon igbese itoju ati ogun ti o ye ti wa ni imurasile ni isale fun oko yin.';

      case DisplayLanguage.hausa:
        if (isHealthy) {
          return 'Bincike ya kammala. Masarar ku tana da cikakkiyar lafiya da tabbacin kashi $confPercent. Ku ci gaba da kula da gonar akai-akai. Cikakkun bayanai suna nan a kasa.';
        }
        return 'Sanarwa ga manomi. An kammala bincike, an gano cutar ${disease.name} da tabbacin kashi $confPercent. Ana bukatan daukar matakin gaggawa. An shirya cikakken bayanin magani a kasa.';

      case DisplayLanguage.igbo:
        if (isHealthy) {
          return 'Nchoputa zuru ezu. Oka gi di ezigbo mma na ahuike na pasent $confPercent. Gaa n\'ihu na-elekota ubi gi. Ozi ndi ozo di n\'okpuru.';
        }
        return 'Nti nye onye oru ugbo. Nchoputa na-egosi oria ${disease.name} na pasent $confPercent. O di mkpa ime ihe ngwa ngwa iji chebe ubi gi. Atumatu ogwugwo di njikere n\'okpuru.';

      case DisplayLanguage.english:
        if (isHealthy) {
          return 'Diagnostic scan complete. Your maize crop is diagnosed as healthy with $confPercent percent confidence. Continue routine field scouting every 7 to 10 days. Agronomic guidance is outlined below.';
        }
        return 'Attention farmer. Diagnostic scan has identified ${disease.name} with $confPercent percent confidence. ${recs.urgencyLabel}. Recommended treatment actions and agronomic assistant advice are loaded below for your field.';
    }
  }

  String _cleanMarkdownForSpeech(String markdown) {
    var text = markdown;
    // Strip markdown hashtags
    text = text.replaceAll(RegExp(r'#+\s*'), '');
    // Strip bold and italics markers
    text = text.replaceAll(RegExp(r'\*\*|__'), '');
    text = text.replaceAll(RegExp(r'[\*_]'), '');
    text = text.replaceAll(RegExp(r'`+[^`]*`+'), '');
    text = text.replaceAll(RegExp(r'\[([^\]]+)\]\([^\)]+\)'), r'$1');
    // Strip markdown table borders and pipe delimiters
    text = text.replaceAll(RegExp(r'\|[-:\s|]+\|'), '');
    text = text.replaceAll(RegExp(r'\|'), ' ');
    // Strip leading bullet icons
    text = text.replaceAll(RegExp(r'^[•\-\*]\s*', multiLine: true), '');
    text = text.replaceAll('•', '');
    // Ensure section titles pause naturally
    text = text.replaceAll(RegExp(r'([0-9]+\.\s+[A-Z\s]+):'), r'$1. ');
    // Replace newlines with natural pauses
    text = text.replaceAll(RegExp(r'\n+'), '. ');
    text = text.replaceAll(RegExp(r'\s+'), ' ');
    text = text.replaceAll(RegExp(r'\.{2,}'), '.');
    return text.trim();
  }

  void _showVoiceProblem(String message) {
    if (mounted) setState(() => _voiceProblem = message);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _fetchGroqAdvice(
    ClassificationResult result,
    String? variety,
    String? groqKey,
    String language, {
    int? scanId,
  }) async {
    setState(() {
      _loadingAi = true;
      _aiError = null;
    });

    try {
      final advice = await ref.read(aiAdvisorProvider).getAdvice(
            classId: result.classId,
            confidence: result.confidence,
            cropVariety: variety,
            apiKey: groqKey,
            language: language,
          );
      final text = AiAdvisor.sanitizeAiText(advice.text);
      // Kept with the scan: reopening it should cost neither a request nor a
      // fresh speech file (T24).
      if (scanId != null) {
        // Stored under the language the text is actually in, so an English
        // offline answer is not replayed as if it were Hausa (T27).
        await ref.read(databaseServiceProvider).saveAdvice(
              scanId,
              advice: text,
              language: advice.language,
              source: advice.source,
              model: advice.model,
            );
      }
      if (mounted) {
        setState(() {
          _aiAdvice = text;
          _aiSource = advice.source;
          _aiModel = advice.model;
          _aiOfflineReason = advice.offlineReason;
          _aiLanguageNote = adviceLanguageNote(
            requested: language,
            actual: advice.language,
            isOffline: advice.isOffline,
          );
          _loadingAi = false;
        });
      }
    } catch (e) {
      debugPrint('[Result] advice failed: $e');
      if (mounted) {
        setState(() {
          _aiError = 'Could not get more advice. Try again.';
          _loadingAi = false;
        });
      }
    }
  }

  Future<void> _recordFeedback(int scanId, int value) async {
    await ref.read(scanListProvider.notifier).setFeedback(scanId, value);
    // Re-read the record so the selected option reflects what was saved.
    ref.invalidate(activeScanRecordProvider);
    _showSnack('Thank you. Your answer is saved.');
  }

  Future<void> _editNote(ScanRecord record) async {
    final note = await editText(
      context,
      title: 'Your note',
      initial: record.notes ?? '',
      maxLines: 4,
    );
    if (note == null || !mounted) return;
    await ref.read(databaseServiceProvider).updateNotes(record.id!, note);
    ref.invalidate(activeScanRecordProvider);
  }

  Future<void> _delete(int scanId) async {
    final ok = await confirmDelete(
      context,
      title: 'Delete this check?',
      body: 'The photo and the steps go too. You cannot get them back.',
      keep: 'Keep it',
      delete: 'Delete',
    );
    if (!ok || !mounted) return;
    // Leave first: this page has nothing to show once the check is gone.
    final scans = ref.read(scanListProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    _goBack();
    try {
      await scans.delete(scanId);
    } catch (e) {
      debugPrint('[Result] delete failed: $e');
      messenger.showSnackBar(
          const SnackBar(content: Text('This check could not be deleted. Try again.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Speech in the old language must not run on under the new one.
    ref.listen(displayLanguageProvider, (_, __) => _stopAudio());
    final lang = ref.watch(displayLanguageProvider);
    final groqKey = ref.watch(groqKeyProvider);
    final activeScanAsync = ref.watch(activeScanRecordProvider);

    // Render nothing scan-specific (and start no audio or advice) until the
    // record for the active scan has loaded.
    if (activeScanAsync.isLoading && !activeScanAsync.hasValue) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            key: Key('result-loading'),
            color: UiColors.brand,
          ),
        ),
      );
    }

    final ScanRecord? record = activeScanAsync.valueOrNull;

    if (record == null) {
      return Scaffold(
        backgroundColor: UiColors.of(context).canvas,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Sticker('cob', height: 140),
                const SizedBox(height: 16),
                Text('No check is open',
                    textAlign: TextAlign.center,
                    style: UiText.title.copyWith(color: UiColors.of(context).text)),
                const SizedBox(height: 24),
                PillButton(label: 'Go home', onPressed: () => context.go('/')),
              ],
            ),
          ),
        ),
      );
    }

    // Advice and audio state belong to one scan in one language; start fresh
    // when either changes, and reuse advice already saved for that pair (T24).
    if (record.id != _renderedScanId || lang.label != _renderedLanguage) {
      final scanChanged = record.id != _renderedScanId;
      _renderedScanId = record.id;
      _renderedLanguage = lang.label;
      _aiAdvice = record.adviceFor(lang.label);
      _aiSource = _aiAdvice == null ? null : record.aiSource;
      _aiModel = _aiAdvice == null ? null : record.aiModel;
      _aiOfflineReason = null;
      _aiLanguageNote = _aiAdvice == null
          ? null
          : adviceLanguageNote(
              requested: lang.label,
              actual: record.aiLanguage ?? lang.label,
              isOffline: record.aiSource == 'offline',
            );
      _aiError = null;
      _loadingAi = false;
      _adviceExpanded = false;
      _voiceProblem = null;
      if (scanChanged) _hasAutoPlayed = false;
    }

    final ClassificationResult result = record.toResult();
    final String? cropVariety = record.cropVariety;
    final int scanId = record.id!;
    final disease = diseaseForClass(result.classId);
    final copy = kFarmerCopy[disease.classId];
    // Urgency now reflects the real farm trend, so 'critical' is reachable (T15).
    final trendDelta = ref.watch(healthTrendProvider).valueOrNull ?? 0.0;
    final recs = RecommendationEngine.generate(result, trend: trendFromDelta(trendDelta));
    final status = LeafStatus.of(classId: result.classId, confidence: result.confidence);

    final String summaryAudio = _getResultSpokenSummary(disease, result, recs, lang);
    // One actives table drives every language, so Rust names a triazole in
    // Hausa exactly as it does in English (T25).
    final String stepsAudio =
        '$summaryAudio ${treatmentScript(lang, disease, isLowConfidence: recs.needsRetake)}';

    // The result is read aloud on arrival; Listen adds the steps.
    if (!_hasAutoPlayed) {
      _hasAutoPlayed = true;
      final readAloud = ref.read(readAloudProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            readAloud &&
            _activePlayingSection == null &&
            _activeLoadingSection == null) {
          _playSectionAudio(AudioSection.steps, summaryAudio, lang);
        }
      });
    }

    // Fetched without asking, but never for a photo too unclear to act on.
    final wantsAdvice = status != LeafStatus.unsure;
    void fetchAdvice() =>
        _fetchGroqAdvice(result, cropVariety, groqKey, lang.label, scanId: scanId);
    if (wantsAdvice && _aiAdvice == null && !_loadingAi && _aiError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _aiAdvice == null && !_loadingAi && _aiError == null) fetchAdvice();
      });
    }

    final c = UiColors.of(context);
    final heading = UiText.heading.copyWith(color: c.text);
    final listen = PillButton(
      label: _activePlayingSection == AudioSection.steps ? 'Stop' : 'Listen',
      icon: _activePlayingSection == AudioSection.steps ? 'stop-bold' : 'volume-loud-bold',
      loading: _activeLoadingSection == AudioSection.steps,
      kind: status == LeafStatus.sick ? PillKind.primary : PillKind.soft,
      onPressed: () => _playSectionAudio(AudioSection.steps, stepsAudio, lang),
    );
    final note = record.notes ?? '';
    final hasSeed =
        cropVariety != null || record.batchNumber != null || record.plantingDate != null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        bottomNavigationBar: BottomButtons(
          main: switch (status) {
            LeafStatus.sick => listen,
            LeafStatus.healthy =>
              PillButton(label: 'Next leaf', icon: 'camera-bold', onPressed: _retake),
            LeafStatus.unsure => PillButton(
                key: const Key('result-retake'),
                label: 'Take photo again',
                icon: 'camera-bold',
                onPressed: _retake,
              ),
          },
          side: status == LeafStatus.sick
              ? PillButton(
                  label: 'All ${copy.steps.length} steps',
                  kind: PillKind.soft,
                  onPressed: () => Scrollable.ensureVisible(
                    _stepsKey.currentContext!,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  ),
                )
              : listen,
        ),
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              toolbarHeight: 64,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: status.block,
              systemOverlayStyle: SystemUiOverlayStyle.dark,
              titleSpacing: 16,
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RoundButton(
                    key: const Key('result-back'),
                    icon: 'arrow-left-linear',
                    label: 'Back',
                    onPressed: _goBack,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: StatusChip(
                      icon: status.icon,
                      label: status == LeafStatus.sick
                          ? (recs.actToday ? 'Sick, act today' : 'Sick, act soon')
                          : status.word,
                    ),
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: _ResultBlock(
                status: status,
                imagePath: record.imagePath,
                title: switch (status) {
                  LeafStatus.sick => disease.name,
                  LeafStatus.healthy => 'Your maize looks healthy',
                  LeafStatus.unsure => 'We need a clearer photo',
                },
                summary:
                    status == LeafStatus.unsure ? 'Do not treat your maize yet.' : copy.summary,
                confidence: result.confidence,
                onCompare: _compare,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              // One child, so "All steps" can find the steps from anywhere.
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_voiceProblem != null) ...[
                      Note(
                          icon: 'info-circle-linear', color: UiColors.unsure, text: _voiceProblem!),
                      const SizedBox(height: 20),
                    ],
                    ...switch (status) {
                      LeafStatus.sick => [
                          Text('Do this first', key: _stepsKey, style: heading),
                          const SizedBox(height: 10),
                          for (final (i, step) in copy.steps.indexed)
                            _Step(
                                number: i + 1, text: step, detail: i == 0 ? kReadLabelFirst : null),
                          const SizedBox(height: 12),
                          const Note(
                            icon: 'shield-warning-bold',
                            color: UiColors.brand,
                            title: 'Before you spray',
                            text:
                                'Read the label for how much to use, what to wear and how long to '
                                'wait before harvest. Not sure? Ask an extension officer.',
                          ),
                          const SizedBox(height: 28),
                          Text('Next season', style: heading),
                          const SizedBox(height: 4),
                          for (final tip in copy.nextSeason) _Tick(tip),
                        ],
                      LeafStatus.healthy => [
                          Text('Keep it healthy', style: heading),
                          const _IconLine('calendar-linear', 'Check again in 7 to 10 days'),
                          const _IconLine('leaf-linear', 'Look more often in wet weather'),
                        ],
                      LeafStatus.unsure => [
                          Text('For a better photo', style: heading),
                          const _IconLine('sun-2-linear', 'Stand in good light'),
                          const _IconLine('target-linear', 'Fill the box with one leaf'),
                          const _IconLine('smartphone-linear', 'Hold the phone still'),
                        ],
                    },
                    const SizedBox(height: 28),
                    if (wantsAdvice) ...[
                      _buildAdvice(lang, fetchAdvice),
                      const SizedBox(height: 12),
                    ],
                    Material(
                      color: c.soft,
                      borderRadius: BorderRadius.circular(28),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            MoreRow(
                              icon: 'chart-square-linear',
                              title: 'Compare with other diseases',
                              subtitle: '${percentLabel(result.confidence)} sure',
                              onTap: _compare,
                            ),
                            // Seed label captured before this scan (T23)
                            if (hasSeed)
                              MoreRow(
                                key: const Key('result-seed-label'),
                                icon: 'leaf-linear',
                                title: 'Seed: ${cropVariety ?? 'name not read'}',
                                subtitle: [
                                  if (record.batchNumber != null) 'Batch ${record.batchNumber}',
                                  if (record.plantingDate != null) 'Planted ${record.plantingDate}',
                                ].join('\n').nullIfEmpty,
                              ),
                            MoreRow(
                              icon: 'global-linear',
                              title: 'Voice and advice in ${lang.nativeName}',
                              subtitle: 'Change language',
                              onTap: () => showLanguageSheet(context),
                            ),
                            MoreRow(
                              icon: 'pen-linear',
                              title: note.isEmpty ? 'Add a note' : 'Your note',
                              subtitle: note.isEmpty ? 'Weather, spray used, where it was' : note,
                              onTap: () => _editNote(record),
                            ),
                            MoreRow(
                              icon: 'trash-bin-minimalistic-linear',
                              title: 'Delete this check',
                              subtitle: 'Removes the photo too',
                              onTap: () => _delete(scanId),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text('Did we get it right?', style: heading),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _feedbackButton('correct', 'Yes', 'like-linear', 1, record),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _feedbackButton('incorrect', 'No', 'dislike-linear', 0, record),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _feedbackButton('uncertain', 'I don’t know', null, -1, record),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feedbackButton(String key, String label, String? icon, int value, ScanRecord record) {
    final selected = record.feedback == value;
    return PillButton(
      key: Key('feedback-$key'),
      label: label,
      icon: selected ? 'check-circle-bold' : icon,
      selected: selected,
      kind: selected ? PillKind.primary : PillKind.soft,
      onPressed: () => _recordFeedback(record.id!, value),
    );
  }

  Widget _buildAdvice(DisplayLanguage lang, VoidCallback fetch) {
    final c = UiColors.of(context);
    final body = UiText.body.copyWith(color: c.text);
    final advice = _aiAdvice;
    final playing = _activePlayingSection == AudioSection.advice;
    return Block(
      color: c.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('More advice', style: UiText.heading.copyWith(color: c.text)),
          const SizedBox(height: 2),
          // Says where this text came from: built-in rules must never read as
          // a model's reply (T26).
          Text(
            switch (_aiSource) {
              'offline' => _aiLanguageNote == null
                  ? 'Offline guidance, saved in the app'
                  : 'Offline guidance, $_aiLanguageNote',
              'groq' => 'Written online by AI (${_aiModel ?? 'Groq'}). It can be wrong.',
              _ => 'Needs internet',
            },
            key: const Key('result-advice-source'),
            style: UiText.label.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 10),
          if (_aiSource == 'offline' && _aiOfflineReason != null) ...[
            Text(_aiOfflineReason!, style: UiText.label.copyWith(color: c.textSecondary)),
            const SizedBox(height: 10),
          ],
          if (_loadingAi)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(color: UiColors.brand),
              ),
            )
          else if (advice != null) ...[
            Text(
              advice,
              style: body,
              maxLines: _adviceExpanded ? null : 5,
              overflow: _adviceExpanded ? null : TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              children: [
                _TextAction(
                  label: _adviceExpanded ? 'Show less' : 'Read all',
                  onPressed: () => setState(() => _adviceExpanded = !_adviceExpanded),
                ),
                _TextAction(
                  label: _activeLoadingSection == AudioSection.advice
                      ? 'Loading voice'
                      : (playing ? 'Stop' : 'Listen'),
                  icon: playing ? 'stop-bold' : 'volume-loud-linear',
                  onPressed: () => _playSectionAudio(AudioSection.advice, advice, lang),
                ),
                _TextAction(label: 'Ask again', icon: 'restart-linear', onPressed: fetch),
              ],
            ),
          ] else if (_aiError != null) ...[
            Text(_aiError!, style: body),
            const SizedBox(height: 4),
            _TextAction(label: 'Ask again', icon: 'restart-linear', onPressed: fetch),
          ],
        ],
      ),
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

/// The colour block at the top: photo, sticker, name and how sure the app is.
class _ResultBlock extends StatelessWidget {
  const _ResultBlock({
    required this.status,
    required this.imagePath,
    required this.title,
    required this.summary,
    required this.confidence,
    required this.onCompare,
  });

  final LeafStatus status;
  final String imagePath;
  final String title;
  final String summary;
  final double confidence;
  final VoidCallback onCompare;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      decoration: BoxDecoration(
        color: status.block,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 140,
            child: Row(
              children: [
                if (imagePath.isNotEmpty) ...[
                  Flexible(child: _photo()),
                  const SizedBox(width: 28),
                ],
                Sticker(status.sticker, height: 128),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(title, style: UiText.display.copyWith(color: UiColors.ink)),
          const SizedBox(height: 6),
          Text(summary, style: UiText.body.copyWith(color: UiColors.ink)),
          const SizedBox(height: 12),
          Semantics(
            button: true,
            child: Material(
              color: Colors.white,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onCompare,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SolarIcon('chart-square-linear', color: UiColors.ink),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: '${percentLabel(confidence)} sure', style: UiText.strong),
                            const TextSpan(text: '  Compare', style: UiText.body),
                          ]),
                          style: const TextStyle(color: UiColors.ink),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const SolarIcon('alt-arrow-right-linear', size: 20, color: UiColors.ink),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _photo() => Transform.rotate(
        angle: -0.035,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 152, maxHeight: 124),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(color: Color(0x26000000), blurRadius: 10, offset: Offset(0, 4)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox.expand(
              child: Image.file(
                File(PathResolver.resolve(imagePath)),
                fit: BoxFit.cover,
                semanticLabel: 'Your leaf photo',
                errorBuilder: (_, __, ___) => Center(
                  child: Text('Photo is missing',
                      textAlign: TextAlign.center, style: UiText.tab.copyWith(color: UiColors.ink)),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, this.detail});
  final int number;
  final String text;

  /// Set on the first step only, which stands out on its own card.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final first = detail != null;
    return Container(
      padding: EdgeInsets.all(first ? 16 : 0)
          .add(EdgeInsets.symmetric(horizontal: first ? 0 : 16, vertical: first ? 0 : 10)),
      decoration:
          first ? BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(28)) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            alignment: Alignment.center,
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: first ? c.action : c.soft, shape: BoxShape.circle),
            child: Text('$number',
                textScaler: TextScaler.noScaling,
                style: UiText.strong.copyWith(color: first ? c.onAction : c.text)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: (first ? UiText.strong : UiText.body).copyWith(color: c.text)),
                  if (first) Text(detail!, style: UiText.label.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SolarIcon('check-circle-bold', color: c.healthyText),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: UiText.body.copyWith(color: c.text))),
        ],
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine(this.icon, this.text);
  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
            child: SolarIcon(icon, color: c.text),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(text, style: UiText.body.copyWith(color: c.text))),
        ],
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onPressed, this.icon});
  final String label;
  final String? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = UiColors.of(context).text;
    return TextButton.icon(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        foregroundColor: color,
      ),
      onPressed: onPressed,
      icon: icon == null ? null : SolarIcon(icon!, size: 20, color: color),
      label: Text(label, style: UiText.label.copyWith(color: color)),
    );
  }
}
