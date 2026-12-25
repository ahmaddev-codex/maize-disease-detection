# Chapter 4: Results and Evaluation

## 4.1 Experimental Setup

The final model was trained on Google Colab with an NVIDIA GPU, using TensorFlow and Keras 3. The same pipeline can be run locally through the `run_all.sh` shell script, which supports both a quick three-epoch check and a full training run. Every accuracy figure in this chapter was measured on the held-out test split of 628 images, with each image classified once, as in the application, and is recorded with the hash of the model file in `models/exports/metrics.json`.

Flutter application testing was conducted on an iPhone 17 Pro simulator (iOS 26.2) and on Android hardware (API level 33), using Flutter with Dart SDK 3.3.0. The `latencyMs` field of the `ClassificationResult` object times the model call of each scan. No systematic latency benchmark across phones has been run, so this chapter reports no device latency.

## 4.2 Phase 1: CNN Classifier Performance

### 4.2.1 Quick Run Baseline (3+3 Epochs)

The quick-run configuration validates the training pipeline — confirming that data loading, augmentation, model construction, training, and TFLite conversion complete without error — before committing to a full run. Three epochs on a model of about 12 million parameters are insufficient for convergence:

- Test Accuracy: 27.8%
- Test Loss: 1.34 (sparse categorical crossentropy)

This result is consistent with random head initialisation and confirms the pipeline is functional without incurring full training cost.

### 4.2.2 Full Training Results

The full training run met the accuracy target. On the 628 test images:

- Test accuracy: 97.93% for the Keras model, 97.77% for FP16 and 96.34% for INT8, against a target of at least 90%
- Per-class F1 for FP16: Healthy 1.000, Rust 0.987, NCLB 0.965, GLS 0.938 (average precision 0.969, recall 0.976, F1 0.973). The target of 0.88 is met for every class under FP16; INT8 misses it for GLS (0.866)

Stage 1 stopped after 17 epochs, with a best validation accuracy of 94.27% at epoch 2. Stage 2 stopped after 38 epochs, with a best validation accuracy of 97.77% at epoch 23, and the weights of that epoch were kept. The FP16 model made 14 errors on the test set, and 9 of them were between NCLB and GLS, whose early lesions look alike (Ramcharan et al., 2017). These figures are measured on PlantVillage photographs taken under controlled conditions. They say nothing about accuracy on a Nigerian farm, which has not been tested.

![Training curves](figures/figure2_training_curves.png)

The confusion matrix below shows how the Keras model classified the 628 test images. Rows are the true class and columns are the predicted class. The model made 13 errors. Nine were between NCLB and GLS: six NCLB leaves were read as GLS and three GLS leaves as NCLB. The other four were Rust leaves, three read as NCLB and one as GLS. No healthy leaf was called diseased, and no diseased leaf was called healthy. The FP16 model used in the application gives the same matrix except that one more Rust leaf is read as GLS.

![Confusion matrix of the Keras model on the test set](figures/figure4_confusion_matrix.png)

Fig 4.2.2 Confusion Matrix of the Keras Model on the Test Set

### 4.2.3 Class Imbalance Handling

The GLS class (573 images against 1,306 for Rust) required explicit imbalance handling. Per-class weights derived from scikit-learn's balanced strategy ensured that misclassifying a GLS leaf incurred a proportionally higher loss contribution than misclassifying a Rust leaf. With this weighting, GLS reached a recall of 0.965 under FP16 and 0.826 under INT8. No unweighted model was trained, so the effect of the weighting alone was not measured.

## 4.3 Phase 3: Multimodal Fusion Results

The fusion model adds seed-label information to the CNN features. No accuracy gain is claimed for it. No public dataset pairs a leaf photograph with the variety of the same plant, so the metadata was generated. To see whether it carries any signal, three versions were trained for three epochs on the same split, with the CNN frozen:

| Configuration | Test accuracy |
|---|---|
| CNN only (metadata set to zero) | 93.63% |
| Fusion (each image's own metadata) | 93.79% |
| Fusion (metadata shuffled between images) | 93.63% |

Fusion beat both other versions by 0.16 points, which is one image out of 628 and well inside normal variation between runs. The metadata therefore contributed nothing measurable, as expected when it is generated. These runs used an earlier checkpoint, so they should be compared only with each other. The idea remains reasonable, since resistance does depend on variety, but it cannot be tested until a dataset pairs real leaves with real seed labels.

## 4.4 Phase 4: Edge Deployment Benchmarks

### 4.4.1 Model Size and Compression

| Format | Size | Compression Ratio |
|---|---|---|
| Original Keras model (`.keras`) | 46.8 MB of weights (140.6 MB file with training state) |  |
| FP16 TFLite | 23.4 MB | 2.0× |
| INT8 TFLite | 13.5 MB | 3.5× |

Both artefacts are bundled within the Flutter application binary. Inference is available offline immediately on first launch, with no download step required.

### 4.4.2 Inference Latency

No benchmark on phones or on a Raspberry Pi has been run, so no latency figure is given. The application records the time of the model call for each scan in its database, and preprocessing and inference both run away from the screen's main thread.

| Platform | Quantisation | Latency |
|---|---|---|
| Android mid-range (ARM) | INT8 | Not measured |
| iOS simulator (Apple Silicon host) | INT8 | Not measured |
| Raspberry Pi 4 (ARM Cortex-A72) | INT8 | Not measured |
| Raspberry Pi 4 | FP16 | Not measured |

The literature suggests that INT8 runs faster than FP16 on ARM processors. Whether that holds for this model, and whether either version meets the two-second target, is unknown until it is measured.

### 4.4.3 Accuracy Degradation from Quantisation

FP16 lost 0.16 points against the Keras model, which is one image. INT8, calibrated on 300 images from the training split, lost 1.59 points:

| Model | Test accuracy |
|---|---|
| Float32 (Keras) | 97.93% |
| INT8 TFLite | 96.34% (FP16 TFLite: 97.77%) |

The INT8 loss is above the one-point limit set in the research questions, and it falls mostly on GLS, where INT8 missed about one leaf in six. For this reason the application loads FP16 first and uses INT8 only if FP16 cannot be loaded.

## 4.5 Application Functional Evaluation

### 4.5.1 End-to-End Scan Flow

The complete scan workflow, from the photograph to the saved result, is covered by automated tests that run the application's screens in order. Its duration has not been measured on phones, so no time is reported.

| Stage | Time |
|---|---|
| Camera capture to ResultScreen (verdict card visible) | Not measured |
| AI advice section load (on-device engine fallback) | Not measured |
| AI advice section load (Groq cloud, network-dependent) | Not measured on phones (limit 20 s) |
| Online voice load (YarnGPT, network-dependent) | Not measured |

The diagnosis, the steps and the built-in advice appear as soon as the model finishes. The scan is saved first, and its GPS position is added afterwards, so a slow position fix does not delay the result. Generated advice loads in place below the steps and never waits longer than 20 seconds. Image preprocessing and inference run in the background, so the screen stays responsive.

### 4.5.2 OCR Accuracy Evaluation

Label reading was measured on 200 computer-generated seed tags with the Python pipeline (Tesseract):

| Field | Extraction Accuracy |
|---|---|
| Variety (match against known list) | 99.5% |
| Batch number (regex-dependent) | 100% |
| Planting date (format-dependent) | 100% |

These tags are clean drawings, not photographs of real seed bags, and the application uses ML Kit rather than Tesseract. The result therefore shows that the rules which find the variety, batch number and date work, not how well labels are read on a farm. That has not been measured. For this reason the farmer can correct every field before it is saved.

### 4.5.3 Geospatial Accuracy

GPS coordinates are acquired via `geolocator ^11.0.0` in high accuracy mode with a ten-second limit. If no position is found, or the farmer refuses permission, the scan is saved without one. The accuracy of the positions has not been measured in the field.

### 4.5.4 Recommendation Quality — On-Device Engine

The built-in advice has not yet been reviewed by an agronomist, and the application records its status as pending review. It was written to these rules:

- It names active ingredients, not brands, because brands differ by market: mancozeb, azoxystrobin or propiconazole for NCLB; propiconazole, tebuconazole or azoxystrobin for Rust; azoxystrobin, pyraclostrobin or propiconazole for GLS.
- It never states a dose. The rate, the waiting time before harvest and the protective equipment are left to the product label and an extension officer.
- It takes the main season as April to July, the off-season as August to November, and the dry season as December to March.
- It recommends no chemical for a healthy leaf or an unclear photograph.

### 4.5.5 Recommendation Quality — Generated Advice

Generated advice comes from one provider, Groq, through the MaizeGuard server. The reply is shown as plain text and is not split into sections, so a reply in a different layout loses nothing. Automated tests check that the request names the right active ingredients, asks for no dose, and never passes on text that the server does not recognise. The quality of the replies has not been scored by an agronomist, so no figure is given.

## 4.6 Mobile Application — MaizeGuard

### 4.6.1 Technology Stack

| Component | Package | Version |
|---|---|---|
| UI framework | Flutter / Dart SDK | >=3.3.0 <4.0.0 |
| TFLite inference | tflite_flutter | ^0.11.0 |
| On-device OCR | google_mlkit_text_recognition | ^0.13.1 |
| State management | flutter_riverpod | ^2.5.1 |
| Navigation | go_router | ^14.1.4 |
| Database | sqflite | ^2.3.3 |
| Maps | flutter_map | ^7.0.2 |
| Photo picker | `image_picker` | ^1.1.2 |
| GPS | geolocator | ^11.0.0 |
| Speech cache file names | `crypto` | ^3.0.3 |
| Camera | camera | ^0.10.5+9 |
| Image processing | image | ^4.1.7 |
| HTTP client | http | ^1.2.1 |
| Preferences | shared_preferences | ^2.3.1 |
| Path resolution | path_provider | ^2.1.4 |
| Device TTS | flutter_tts | ^4.0.2 |
| MP3 audio playback | audioplayers | ^6.0.0 |

The application targets Android (API 24 and later) and iOS. The iOS build was validated on an iPhone 17 Pro simulator running iOS 26.2. Platform-specific features unavailable on macOS — live camera feed and ML Kit OCR — degrade gracefully to a gallery image picker and a manual form entry dialog respectively.

### 4.6.2 Application Shell and Navigation

The application uses `go_router ^14.1.4` with a `ShellRoute` wrapping four tab destinations. A pill-shaped navigation bar at the bottom shows the four tabs, each with an icon and a label.

**Shell tabs:**

| Tab | Route | Screen |
|---|---|---|
| 0 — Home | `/` | Take photo button, seed bag shortcut, last leaves, latest checks |
| 1 — My field | `/history` | Every check, as a list with filters or on a map |
| 2 — Analytics | `/analytics` | The last four weeks: summary, sick leaves each week, what was found |
| 3 — Settings | `/settings` | Language, reading aloud, theme, deleting checks, about |

**Push routes:**

| Route | Screen |
|---|---|
| `/camera` | Full-screen live camera capture |
| `/result` | Result screen — diagnosis, steps, more advice, feedback |
| `/ocr` | Seed label OCR scan flow |
| `/compare` | How the photo scores against each disease |
| `/language` | Choice of language on the first start |

### 4.6.3 ClassifierService — TFLite Inference

`ClassifierService` is a singleton that manages the TFLite interpreter lifecycle and exposes `classify(String imagePath)`. On `loadModel()`, it loads the FP16 model from application assets first and falls back to INT8 if that fails. An `_isInt8` boolean flag drives type-correct output buffer allocation: INT8 inference requires `List<int>` output buffers; FP16 requires `List<double>`. Mixing these types causes a runtime cast exception.

Preprocessing within `classify()`:

1. Read image bytes from the persistent file path (resolved via `PathResolver`)
2. Decode using the `image ^4.1.7` package
3. Resize to 300 × 300 pixels
4. Construct a `[1, 300, 300, 3]` tensor with raw uint8 pixel values as float32
5. Run `interpreter.run()` with a type-matched output buffer
6. Dequantise INT8 outputs: `score = (rawValue − zeroPoint) × scale`
7. Normalise if the score sum deviates from 1.0 by more than 0.01

### 4.6.4 HomeScreen — Scan Entry Point

`HomeScreen` asks "Is your maize sick?" and offers two ways to answer: take a photo of one leaf, or choose a photo from the phone. Below are the last leaves, a shortcut for scanning a seed bag, and the five latest checks. If the disease model cannot be loaded, the screen says so and offers to try again. A new farmer sees a short guide to how the application works instead of the lists.

Tapping a check stores its id in `activeScanIdProvider` and opens `/result`. The result screen loads that record from the database, so the photograph, variety and advice always belong to the scan being viewed.

*Fig 4.6.4 Home - Screen(Scan Entry Point) (see the submitted document)*

### 4.6.5 CameraScreen — Live Capture

`CameraScreen` implements full-screen live preview using the `camera ^0.10.5+9` package. Key features:

- **Real-time brightness feedback.** Mean luma is estimated from the camera image stream's Y plane. A hint appears when luma falls below 55 (too dark) or exceeds 215 (too bright). Brightness conditions are evaluated as `if/else if` to prevent simultaneous contradictory hints.
- **Persistent image storage.** `_persistImage()` copies the captured JPEG from the OS temporary directory to `<Documents>/scans/<microseconds>.jpg` before classification. The `ScanRecord` stores only the relative path `scans/<filename>.jpg`; the full path is reconstructed via `PathResolver` at display time. This design prevents images from becoming inaccessible after an iOS container UUID rotation (which occurs on each app reinstall).
- **Stream lifecycle management.** `dispose()` checks `_controller?.value.isStreamingImages` before calling `stopImageStream()`, preventing a framework assertion error from attempting to stop an already-stopped stream.

### 4.6.6 ResultScreen — Unified Detection and Advisory Output

`ResultScreen` presents the complete consultation on a single scrollable view. The scan is saved to SQLite before the screen opens, and the screen reads it back by its id, so a new scan and an old one are shown in the same way.

The scroll layout is:

- A colour block with the leaf photograph, the name of the disease (or healthy, or not clear), a one-line summary and how sure the application is.
- For a sick leaf, the numbered steps; for a healthy leaf, when to check again; below 60% confidence, how to take a better photograph and no disease name.
- A safety note: read the label for dose, protective equipment and waiting time before harvest.
- What to do next season to prevent the disease.
- **More advice:** the generated or built-in text, with its source and reason.
- A link to compare the photograph with the other diseases, on a screen that shows all four scores.
- The seed label details, if a label was scanned.
- Rows to change the language, add a note, or delete the check.
- The question "Did we get it right?"; the Yes, No and I don't know buttons write to `DatabaseService.updateFeedback()`.
- Buttons fixed at the bottom of the screen: Listen and the steps, Next leaf, or Take photo again.

*Fig 4.6.6 Result - Screen (Unified Detection and Advisory Output) (see the submitted document)*

### 4.6.7 RecommendationEngine — Built-in Advice

The built-in advice comes from fixed tables in the application, so it is available without a connection. The steps the farmer reads are plain versions of the treatment and prevention lines in the same tables.

The `RecommendationEngine` decides how urgent a result is and which notes to add:

- **Trend:** the share of healthy leaves in the last 7 days is compared with the 7 days before.
- *Growing season*: The current calendar month sets the seasonal context for timing advice.
- **Urgency:** a disease found with at least 85% confidence, or during a worsening trend, is high; both together are critical; other diseases are medium. Below 60% the farmer is asked for a new photograph instead.
- **Treatment:** only the active ingredients that control the disease are named, with no brand and no dose.
- **Seed label:** the variety, batch number and planting date are shown with the result. The planting date does not yet change the advice.

Generated advice follows Section 3.8.6: one request to the server within one time limit, the built-in rules otherwise, and the source named on screen. The text is saved with the scan, and only the Ask again button makes a new request.

*Fig 4.6.7 Built-in Advice on the Result Screen (see the submitted document)*

### 4.6.8 AnalyticsScreen — The Last Four Weeks

`AnalyticsScreen` turns the scan history into three simple views:

- **Summary:** how many leaves were sick, healthy or not clear in the last four weeks, next to the number of sick leaves in the four weeks before.
- **Sick leaves each week:** one bar for each 7-day week, out of all the leaves checked that week.
- **What we found:** the number of leaves with each result in the last four weeks.
- If nothing was checked in the last four weeks, the screen says so and offers to take a photograph.

*Fig 4.6.8 Analytics - Screen (The Last Four Weeks) (see the submitted document)*

### 4.6.9 Field Map — Geospatial Disease Visualisation

The My field tab can show the checks on an OpenStreetMap map (`flutter_map ^7.0.2`) instead of a list. Each check with a GPS position has a marker: square for a sick leaf and round for the rest, so colour is not the only sign. Tapping a marker shows that check. The map needs no API key. Without a connection the map picture is missing, but the markers are still shown.

The map opens zoomed to fit all the markers, so the first view always covers the farmer's own scanning area, and one button returns to that view.

*Fig 4.6.9 Map - Screen(Geospatial Disease Visualisation) (see the submitted document)*

### 4.6.10 HistoryScreen — My Field

`HistoryScreen`, shown to the farmer as My field, lists every check, newest first, grouped by month. A card at the top sums up the last six leaves, and filter buttons show only the sick, healthy or unclear ones. Tapping a check opens its result, where the farmer can add a note or delete it.

*Fig 4.6.10 History - Screen(Scan Records) (see the submitted document)*

### 4.6.11 SettingsScreen

`SettingsScreen` provides:

- **Language** — English, Yoruba, Igbo or Hausa, used for speech and generated advice. The choice is saved in `SharedPreferences`.
- **Read results aloud, Dark screen, and Check only the box** — three switches saved in `SharedPreferences`. The last one crops the photograph to the camera box and is still being tested.
- **About MaizeGuard** — shows which model is loaded and whether online advice and voice are set up.
- **No key is asked for** — the farmer never enters an API key, because the server holds the keys.
- **Delete all checks** — removes every scan record and its photograph from the phone, after asking the farmer to confirm.

*Fig 4.6.11 Settings - Screen (see the submitted document)*

### 4.6.12 SQLite Database Schema

All scan records are persisted via the `sqflite ^2.3.3` package. The `DatabaseService` singleton manages a single `maizeguard.db` file at the application-private documents path. The `scan_records` table schema:

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-incremented row ID |
| image_path | TEXT | Relative path (scans/<filename>.jpg) |
| class_id | INTEGER | 0=NCLB, 1=Rust, 2=GLS, 3=Healthy |
| class_name | TEXT | Full disease name |
| short_name | TEXT | Abbreviated display name |
| confidence | REAL | Winning class confidence [0, 1] |
| all_scores | TEXT | JSON-encoded four-class confidence array |
| latency_ms | REAL | Inference wall-clock time (ms) |
| latitude | REAL | GPS latitude (nullable) |
| longitude | REAL | GPS longitude (nullable) |
| crop_variety | TEXT | OCR-extracted variety name (nullable) |
| batch_number | TEXT | OCR-extracted batch/lot number (nullable) |
| planting_date | TEXT | ISO 8601 planting date (nullable) |
| scanned_at | TEXT | ISO 8601 UTC scan timestamp |
| notes | TEXT | User-entered field notes (nullable) |
| feedback | INTEGER | Nullable; 1 = correct, 0 = incorrect, −1 = unsure |

The feedback column was added in schema version 2. Version 3 added five text columns for the saved advice: `ai_advice`, `ai_language`, `ai_source`, `ai_model` and `ai_created_at`. Existing installations receive the new columns through an `onUpgrade` migration that only adds columns, so no data is lost.

Indexes on `scanned_at DESC` and `class_id` support the date-ordered history view and class-filtered queries without full table scans. The database is stored at the application-private documents path and is inaccessible to other applications, satisfying Android and iOS application sandboxing requirements.

### 4.6.13 Theme System

MaizeGuard has a light and a dark theme. Light is the default, and the choice is saved in `SharedPreferences`. Text uses the Geist font and icons come from the Solar icon set; both are stored in the application, so they appear without a connection. Colour is never the only sign: every result also has a word and an icon.

## 4.7 Comparison with Existing Studies

| Study | Year | Model / Approach | Crop | Accuracy | Maize-Specific | Edge Deploy | Field Validated | OCR / Metadata | Offline | Local Language / TTS |
|---|---|---|---|---|---|---|---|---|---|---|
| Ibrahim et al. | 2025 | ResNet50 + IoT | General | 99.8% | No | Yes | Partial | No | No | No |
| Junaidi et al. | 2025 | YOLOv7 + edge | Rice | 99.0% | No | Yes | Partial | No | No | No |
| Omer et al. | 2024 | Five-stage ML | Rice | 99.0%+ | No | No | Lab only | No | No | No |
| Akbar et al. | 2024 | DL + CV (greenhouse) | Multiple | ~95% | No | No | Lab only | No | No | No |
| Lebrini & Gotor | 2024 | AI + remote sensing | Multiple | ~91% | No | No | Partial | No | No | No |
| Mamat et al. | 2022 | CNN + annotation review | Multiple | ~93% | Partial | No | Lab only | No | No | No |
| Upadhyay et al. | 2025 | DL + CV review | Multiple | ~95% | Partial | Partial | Lab only | No | No | No |
| Maize Guard | **2026** | **EfficientNetB3 (TFLite FP16)** | **Maize** | 97.77% (lab images) | **Yes** | **Yes** | No (lab only) | **Yes** | Yes (diagnosis) | **Yes — Yoruba, Igbo, Hausa (YarnGPT)** |

Studies reporting the highest accuracy figures evaluate systems on different crops under controlled conditions and none incorporates seed label metadata or offline operation. Direct cross-study accuracy comparisons are unreliable because the underlying classification tasks differ in crop, disease set, image source, and number of classes. MaizeGuard reaches 97.77% on the PlantVillage maize test split with its FP16 model (96.34% with INT8), and adds advice and speech in four languages, which the compared systems do not offer. This is a laboratory figure: the system has not been validated in the field, so field validation is not claimed.

## 4.8 Summary of Results

The EfficientNetB3 CNN reaches 97.77% on the 628-image PlantVillage test split in its FP16 form (23.4 MB) and 96.34% in INT8 form (13.5 MB). Under FP16 the F1 score is 1.000 for Healthy, 0.987 for Rust, 0.965 for NCLB and 0.938 for GLS. The multimodal fusion model gave no measurable gain on generated metadata. Speed on phones, label reading on real seed bags, and accuracy on farm photographs have not been measured. The application runs diagnosis, built-in advice and scan history without a connection, and adds a disease map, generated advice and online voices when there is one.

Beyond the diagnosis, the application offers generated advice and speech in English, Yoruba, Igbo and Hausa. One result screen shows the diagnosis, the steps, the source of any further advice and a feedback question. Below 60% confidence it asks for a new photograph instead of naming a disease. The answers to the feedback question are saved to support future improvement of the model, and the farmer can correct the seed label fields before they are saved.

## 4.9 Claim-to-Artifact Table

Every numeric or capability claim in the abstract and in this chapter is listed here with the artefact that produces it. A claim with no artefact is marked as not measured, and is written as such wherever it appears.

| Claim | Value | Artefact | How to reproduce |
|---|---|---|---|
| FP16 test accuracy | 97.77% | `models/exports/metrics.json` → `models["efficientnetb3_maize_fp16.tflite"]["python"]` | `python -m src.phase4_edge.evaluate_tflite --model models/exports/efficientnetb3_maize_fp16.tflite --mode python app` |
| INT8 test accuracy | 96.34% | same file, INT8 entry | as above with the INT8 model |
| Per-class F1 (both models) | see 4.2.2 | `per_class` in each entry | as above |
| Test split size | 628 images | `dataset.split_sizes` in `metrics.json` | `split_dataframe(load_labels_csv(...))` |
| Dataset size after exclusions | 4,186 images | `data/annotations/labels.csv`, `exclusions.csv` | `python -m src.phase1_cnn.build_labels --check-duplicates` |
| Conflicting duplicate pairs | 2 (resolved) | `dataset.duplicates` in `metrics.json` | as above |
| FP16 / INT8 file sizes | 23.4 MB / 13.5 MB | the files in `models/exports/` | `ls -l models/exports/*.tflite` |
| Source checkpoint size | 140.6 MB | `models/checkpoints/phase1_stage2_best.keras` | `ls -l` |
| Export provenance (tflite ↔ keras sha256) | recorded | `export.source_keras` in `metrics.json` | `python -m src.phase4_edge.convert_tflite --model models/checkpoints/phase1_stage2_best.keras` |
| INT8 calibration set | 300 images, training split only | `export.calibration` in `metrics.json` | as above |
| Release APK size | 148.4 MB (target 80 MB, not met) | `aapt2 dump badging` on the release APK | `flutter build apk --release` then `aapt2 dump badging` |
| Minimum Android API | 24 | the built APK's manifest | `aapt2 dump badging …` |
| Fusion accuracy gain | **not claimed** — ablation only | `fusion_ablation` in `metrics.json` | `python -m src.phase3_fusion.ablation --epochs 3` |
| Fusion metadata provenance | synthetic | `synthetic` column in `labels_with_metadata.csv` | `python -m src.phase1_cnn.build_labels` |
| On-device inference latency | **not measured** | — | outstanding (Chapter 5) |
| End-to-end scan time | **not measured** | — | outstanding (Chapter 5) |
| Field-condition accuracy | **not measured** | — | requires a field test set (Chapter 5) |
| OCR field-extraction accuracy | **not measured on real labels** | `tests/fixtures/ocr_cases.json` covers parsing only | outstanding (Chapter 5) |
| Advice source shown to the farmer | always | `mobile/test/advice_cache_test.dart` | `flutter test` |
| Advice reused on reopening (no second request) | yes | same test file | `flutter test` |
