# Chapter 3: System Design and Implementation

## 3.1 Overview of System Architecture

MaizeGuard is a multi-phase, end-to-end platform for the detection and management of maize leaf diseases. The architecture spans a Python-based machine learning pipeline for model training and a cross-platform Flutter mobile application for field deployment.

The two components are connected by a TFLite model artifact:

the Python pipeline produces it; the Flutter application consumes it.

The system was designed around five sequential development phases:

- **Phase 1:** EfficientNetB3 CNN image classifier
- **Phase 2:** OCR-based seed label metadata extraction
- **Phase 3:** Multimodal late-fusion of CNN and OCR features
- **Phase 4:** FP16 and INT8 TFLite quantisation for edge deployment
- **Phase 5:** Cross-platform Flutter mobile application

Each phase builds on the outputs of the previous. The CNN classifier (Phase 1) was trained and evaluated before the OCR subsystem (Phase 2) was built, ensuring that any baseline accuracy problems were identified and resolved before the fusion architecture (Phase 3) was designed. The fusion model was trained with knowledge of where the CNN alone underperformed. Only after the TFLite artefact was validated (Phase 4) was the mobile application layer (Phase 5) assembled.

The Flutter application integrates the TFLite inference engine, the on-device OCR pipeline, GPS location services, a SQLite scan database, an OpenStreetMap display, a built-in recommendation engine, an optional online advisory reached through the MaizeGuard server, a four-language advice and speech system, and a single result screen into one tool for Android and iOS whose diagnosis runs without a connection. The server is a small Cloudflare Worker that holds the keys for the advice and speech services.

*Fig 3.1 System Architecture Overview (see the submitted document)*

## 3.2 Dataset and Preprocessing

### 3.2.1 Dataset

The primary training dataset is the PlantVillage maize subset, a widely used benchmark repository of plant disease images captured under controlled conditions. Two pairs of identical images were filed under both NCLB and GLS, so one image of each pair was removed. The remaining 4,186 images are distributed across four classes:

| Class | Label | Image Count |
|---|---|---|
| 0 | Northern Corn Leaf Blight (NCLB) | 1,145 |
| 1 | Common Rust | 1,306 |
| 2 | Gray Leaf Spot (GLS) | 573 |
| 3 | Healthy | 1,162 |

The under-representation of GLS (573 images against 1,306 for Rust) posed a class imbalance risk. Per-class training weights were computed using scikit-learn's `compute_class_weight` function with the "balanced" strategy, which assigns each class a weight inversely proportional to its frequency. This penalises the model proportionally more for misclassifying GLS examples, counteracting the model's natural tendency to favour majority-class predictions.

The dataset was split into training, validation, and test sets using stratified sampling at a 70:15:15 ratio, yielding 2,930 training images, 628 validation images, and 628 test images. Stratification ensures proportional class representation across all three splits.

### 3.2.2 Data Augmentation Pipeline

Augmentation was implemented as a Keras sequential preprocessing model applied on-the-fly during training using `tf.data`, so each training epoch sees stochastically varied versions of each image without generating new files on disk. The pipeline comprised:

- `RandomFlip`: horizontal and vertical
- `RandomRotation`: factor 0.2 of a full turn (up to ±72 degrees)
- `RandomZoom`: height and width factors ±15%
- `RandomTranslation`: height and width factors ±10%
- `RandomBrightness`: factor ±20%
- `RandomContrast`: factor ±20%

These transformations simulate field-capture variability: a farmer does not hold a phone level with a leaf, sunlight changes throughout the day, and the distance from leaf to camera varies with each capture. The `tf.data` pipeline was configured with prefetching and parallel map calls to keep GPU utilisation high during training.

## 3.3 Machine Learning Pipeline

### 3.3.1 Phase 1: CNN Classifier Architecture

The image classification backbone is EfficientNetB3, introduced by Tan and Le (2019). EfficientNets apply compound scaling, simultaneously increasing network depth, width, and input resolution using a fixed set of scaling coefficients, to achieve state-of-the-art accuracy with fewer parameters than prior architectures such as ResNet and VGG. EfficientNetB3 accepts 300 × 300-pixel inputs and was pre-trained on ImageNet-1K, providing rich low-level and mid-level feature representations appropriate for transfer learning.

The classification head appended for the four-class task is:

```
Input:  300 × 300 × 3 RGB image, float32, pixel range [0, 255]
EfficientNetB3 base (frozen in Stage 1)
GlobalAveragePooling2D
BatchNormalization
Dense(512, activation='relu')
Dropout(rate=0.4)
Dense(256, activation='relu')
Dropout(rate=0.3)
Dense(4, activation='softmax')  →  [NCLB, Rust, GLS, Healthy]
```

EfficientNetB3 includes an internal rescaling layer that normalises input values from [0, 255] to the expected float range. Input images are therefore passed as raw uint8-valued float32 tensors without prior division by 255; manual normalisation before the model would double-scale the inputs and degrade accuracy.

### 3.3.2 Two-Stage Transfer Learning

Training proceeded in two stages, following the standard transfer learning protocol of head-only training followed by selective fine-tuning:

**Stage 1: Head Training (Frozen Base)**

All EfficientNetB3 layers were frozen; only the custom head was trained.

- Optimiser: AdamW (learning rate: 1×10⁻³, weight decay: 1×10⁻⁴)
- Epochs: up to 20 (stopped after 17)
- **Both stages:** batch size 32; label smoothing 0.05; MixUp or CutMix on about a quarter of the batches; `EarlyStopping` on validation accuracy (patience=15, best weights restored); `ReduceLROnPlateau` on validation loss (factor=0.3, patience=7)

**Stage 2: Fine-Tuning (Partial Unfreeze)**

The EfficientNetB3 layers from index 20 onward were unfrozen, except batch normalisation, to allow domain-specific adaptation of the feature representations. A Keras 3 compatibility issue required saving Stage 1 weights, rebuilding a fresh model, loading the weights, then recompiling — this worked around an Adam optimiser slot variable shape mismatch that arose when freezing and unfreezing an already-compiled model.

- Optimiser: AdamW (learning rate: 2.5×10⁻⁵, weight decay: 1×10⁻⁵)
- Epochs: up to 45 (stopped after 38; best at 23)

The lower learning rate in Stage 2 prevents catastrophic forgetting of pretrained ImageNet representations by keeping weight updates small during domain adaptation.

### 3.3.3 Phase 2: OCR-Based Seed Label Extraction

Seed packages in Nigerian agro-dealer markets carry printed labels with the crop variety name, planting date, and batch or lot number. This information influences disease risk, certain varieties (e.g., SAMMAZ 15) have documented susceptibility ratings from the International Institute of Tropical Agriculture (IITA), and enables more targeted treatment recommendations.

On Android and iOS, OCR is performed on-device using Google's ML Kit Text Recognition SDK (package: `google_mlkit_text_recognition ^0.13.1`), which requires no server round-trip and operates fully offline. The application passes the photograph to ML Kit as it is. The preprocessing steps below belong to the Python version of the pipeline, which was used for evaluation:

1. Grayscale conversion
2. Adaptive thresholding (binarisation)
3. Deskew by the minimum-area rectangle of the text pixels
4. Morphological denoising

After OCR, a rule-based extraction layer parses the raw text output to recover three fields:

- **Crop Variety**: Fuzzy word-by-word matching against a list of 233 maize variety names: the 225 maize entries in the NACGRAB catalogue of released varieties (April 2026) and eight names from the project's original list that are not in the catalogue under those names. Numbers and variety codes must match exactly.
- **Batch Number**: Regular expressions for patterns including `BN-YYYY-NNN`, `BATCH NO: ...`, and `LOT #...`.
- **Planting Date**: Multi-format date parsing for DD/MM/YYYY, YYYY-MM-DD, and textual formats such as "15 March 2024".

The extracted fields are encoded into a 17-dimensional metadata vector for fusion with CNN features in Phase 3:

- Indices 0–12: One-hot encoding of the 13 varieties in the project's original list (all zeros for any other variety)
- **Index 13:** Binary flag; batch number present
- Index 14: Batch year normalised (year / 2030)
- Indices 15–16: Planting month encoded as sin/cos (cyclical encoding to preserve month continuity)

Where ML Kit is not available, the application presents a manual form entry dialog allowing direct input of seed label data.

### 3.3.4 Phase 3: Multimodal Fusion

The fusion model combines the 256-dimensional feature vector from the CNN's penultimate Dense layer with the 17-dimensional OCR metadata vector using late fusion:

```
CNN Branch (frozen):
  EfficientNetB3 → Dense(256) → 256-d feature vector
OCR Branch:
  17-d input → Dense(32, ReLU) → BatchNormalization → 32-d vector
Fusion Head:
  Concatenate(288-d) → Dense(128, ReLU) → Dropout(0.3) → Dense(4, Softmax)
```

The CNN branch is frozen during fusion training to preserve learned visual features and prevent overfitting on the relatively small fused dataset. Only the OCR branch and fusion head weights are updated.

- Optimiser: Adam (learning rate: 5×10⁻⁴)
- Epochs: 25

No public dataset pairs a leaf photograph with the variety, batch and planting date of the same plant, so the metadata used in this phase was generated. The fusion model is therefore treated as experimental: it is tested in an ablation (Section 4.3) and is not used in the application.

### 3.3.5 Phase 4: Edge Deployment with TFLite Quantisation

The trained Keras model was converted to TFLite format in two quantisation levels:

**INT8 Post-Training Quantisation (Fallback, 13.5 MB).** A calibration set of 300 images drawn only from the training split was used to compute per-layer activation ranges. INT8 gives the smaller file, but it lost more accuracy than FP16, so it is kept as the fallback.

**FP16 Quantisation (Primary, 23.4 MB).** Half-precision quantisation halves the size of the weights with almost no accuracy loss. The application loads this model first.

Both artefacts were evaluated on the full 628-image test split before deployment (Section 4.4). Both `.tflite` files are bundled as Flutter assets within the application binary, ensuring the model is available offline immediately on first launch.

## 3.4 Software Development Model

MaizeGuard was developed using the Iterative and Incremental Development (IID) model. Agricultural AI operates at the intersection of machine learning uncertainty, mobile development complexity, and domain-specific knowledge gaps that are difficult to fully specify in advance. IID was chosen because it allows each phase to be delivered, tested, and validated independently before the next phase begins.

Concretely, this meant that the CNN classifier (Phase 1) was trained and evaluated before the OCR subsystem (Phase 2) was built, any baseline accuracy problems were identified early when they were cheapest to fix. The fusion architecture (Phase 3) was then designed with empirical knowledge of the cases where the CNN alone underperformed. Each phase also underwent independent unit and integration testing.

### 3.4.1 Development Phases and Iteration Cycles

| Iteration | Phase | Primary Input | Deliverable |
|---|---|---|---|
| 1 | CNN Classifier | PlantVillage dataset (4,186 images) | Trained EfficientNetB3 `.keras` model |
| 2 | OCR Subsystem | Seed label photographs | 17-d metadata vector extractor |
| 3 | Multimodal Fusion | CNN features + OCR vector | Fused classification model |
| 4 | Edge Deployment | Trained Keras model | FP16 (23.4 MB) and INT8 (13.5 MB) TFLite artefacts |
| 5 | Mobile Application | TFLite model, OCR engine, GPS APIs | Flutter Android/iOS application |

## 3.5 Architectural Diagram

*Fig 3.5 System Architecture (see the submitted document)*

## 3.6 Data Flow Diagram

The Data Flow Diagram captures how data moves through MaizeGuard from user interaction through to the final recommendation output.

### 3.6.1 Level 0 (Context Diagram)

*Fig 3.6.1 Dataflow Diagram - Level 0 (see the submitted document)*

### 3.6.2 Level 1

*Fig 3.6.2 Dataflow Diagram - Level 1 (see the submitted document)*

## 3.7 Entity Relationship Diagram

MaizeGuard uses a single SQLite database managed via the `sqflite ^2.3.3` package. Because MaizeGuard is a single-user mobile application, the data model is intentionally denormalised: all scan metadata such as seed label fields, per-class confidence scores, GPS coordinates, inference latency, user notes, and the saved advice with its source are stored in a single `scan_records` table. This eliminates join overhead and simplifies the query path for the common operation of loading all scans ordered by date.

The `DatabaseService` singleton exposes the following async methods:

- `insertScan(ScanRecord)`: persists a new scan record and returns the assigned row ID
- `getScans({int? classIdFilter})`: retrieves all records, optionally filtered by class, ordered by `scanned_at DESC`
- `deleteScan(int id)` — removes a record by primary key
- `updateNotes(int id, String notes)` — updates the user notes field for a record
- `updateFeedback(int id, int feedback)` — records the farmer's diagnostic feedback for a scan (1 = correct, 0 = incorrect, −1 = unsure)
- `clearAll()` — deletes all scan records
- `saveAdvice(int id, ...)` — stores the advice shown for a scan with its language, source and model, so reopening the scan makes no new request
- `getHealthTrend()` — computes the change in healthy scan rate between the most recent 7-day window and the preceding 7-day window

Schema version 2 added a nullable feedback column, and version 3 added five columns for the saved advice (`ai_advice`, `ai_language`, `ai_source`, `ai_model`, `ai_created_at`). The `onUpgrade` handler only adds columns, so existing installations keep all prior scan data. The schema includes indexes on `scanned_at` (descending) and `class_id` to support the date-ordered history view and class-filtered queries without full table scans.

*Fig 3.7 Entity Relation Diagram (see the submitted document)*

## 3.8 Application Architecture

### 3.8.1 Technology Stack

| Component | Package | Version |
|---|---|---|
| UI framework | Flutter / Dart SDK | `>=3.3.0 <4.0.0` |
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
| Map coordinates | latlong2 | ^0.9.1 |
| Device TTS | flutter_tts | ^4.0.2 |
| MP3 audio playback | audioplayers | ^6.0.0 |

### 3.8.2 State Management

Application state is managed entirely through Riverpod. The principal providers are:

- `scanListProvider` (`StateNotifierProvider`) — holds the in-memory list of scan records, synchronised with the SQLite database
- `activeScanIdProvider` (`StateProvider`) holds the id of the scan being viewed
- `activeScanRecordProvider` (`FutureProvider`) loads the saved record of that scan, so the result screen always shows the photo, variety and advice of the right scan
- `readAloudProvider` (`StateNotifierProvider`) remembers whether results are read aloud when they open
- `apiBaseUrlProvider` (Provider) gives the address of the MaizeGuard server; the application itself holds no key
- `isDarkModeProvider` (`StateNotifierProvider`) — persists the theme preference via `SharedPreferences`
- `classifierStateProvider` (`StateNotifierProvider`) reports whether the model is loading, ready or failed to load
- `healthTrendProvider` (`FutureProvider`) — computes the health trend delta via `DatabaseService.getHealthTrend()`
- `pendingOcrProvider` (`StateProvider`) — holds OCR-extracted seed label fields between the OCR screen and the next disease scan
- `displayLanguageProvider` (`StateNotifierProvider<DisplayLanguageNotifier, DisplayLanguage>`) manages the user's chosen display language (English, Yoruba, Igbo, or Hausa), persisted to `SharedPreferences` and read by the advice and speech subsystems

### 3.8.3 Navigation

Navigation uses `go_router ^14.1.4` with a `ShellRoute` wrapping the four tab destinations. A pill-shaped navigation bar at the bottom gives access to the tabs, each with an icon and a label. The camera is opened from the main button on the Home screen.

**Tab routes (within ShellRoute):**

| Tab | Route | Screen |
|---|---|---|
| 0 | `/` | `HomeScreen` |
| 1 | `/history` | `HistoryScreen` |
| 2 | `/analytics` | `AnalyticsScreen` |
| 3 | `/settings` | `SettingsScreen` |

**Push routes (outside ShellRoute):**

| Route | Screen |
|---|---|
| `/camera` | `CameraScreen` |
| `/result` | `ResultScreen` |
| `/ocr` | `OcrScreen` |
| `/compare` | `CompareScreen` |
| `/language` | `LanguageScreen` (first start only) |

Push routes render over the shell, temporarily hiding the bottom navigation bar. This suits full-screen flows such as camera capture, results and the comparison of diseases, which are not tab destinations. The map is a view inside the My field tab.

### 3.8.4 Environment Configuration

Build-time configuration is injected via `--dart-define-from-file=.env.json`. Values passed this way are compiled into the application, where anyone with the installed package can read them, so no secret is stored there.

The `AppEnv` class reads one value, the address of the MaizeGuard server:

```dart
abstract final class AppEnv {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
}
```

The Groq and YarnGPT keys are held only by the server, a small Cloudflare Worker, as encrypted secrets. The application sends it the disease, the seed variety and the language, never a free-form prompt, so the server cannot be used as a general chat service. The server limits how often one address may ask, sets a daily limit on paid requests, and saves each answer and speech file so that the next farmer with the same question gets it at once. The farmer needs no account or key.

### 3.8.5 Image Path Persistence

iOS assigns a new application container UUID on every reinstall, which changes the absolute path to the application's Documents directory. If scan image paths are stored as absolute paths in the SQLite database, they become invalid after each rebuild or reinstall — a silent failure that causes history images to disappear.

MaizeGuard addresses this through two mechanisms:

1. **Relative path storage.** The `CameraScreen` copies captured images from the OS temporary directory to `<Documents>/scans/<microseconds>.jpg`, then stores only the relative path `scans/<filename>.jpg` in the `ScanRecord`. The absolute path is reconstructed at display time.

2. **PathResolver service.** The `PathResolver` singleton, initialised at application startup, caches the current Documents directory path. Its `resolve(String imagePath)` method handles all three storage cases: relative paths (new records), current absolute paths (same session), and stale absolute paths with an outdated container UUID (records created before a reinstall). For stale paths, the resolver extracts the filename and rebuilds the path under the current Documents directory.

```dart
class PathResolver {
  static String _docsDir = '';
  static Future<void> init() async {
    _docsDir = (await getApplicationDocumentsDirectory()).path;
  }
  static String resolve(String imagePath) {
    if (imagePath.isEmpty) return imagePath;
    if (!imagePath.startsWith('/')) return p.join(_docsDir, imagePath);
    if (imagePath.startsWith(_docsDir)) return imagePath;
    return p.join(_docsDir, 'scans', p.basename(imagePath)); // stale UUID
  }
}
```

`PathResolver.init()` is called in `main()` before `runApp()`, ensuring the cached path is available before any image is loaded.

### 3.8.6 Where Advice Comes From and What Happens When It Cannot Be Fetched

Every scan gets built-in advice from the application itself. When a connection is available, `AiAdvisor` also asks the MaizeGuard server for a longer advisory written by a language model at Groq. The result screen always names the source of the text it shows.

**One time limit for the whole request.** The application waits at most 20 seconds. Within that time the server tries up to three Groq models in order (`openai/gpt-oss-120b`, `openai/gpt-oss-20b`, `llama-3.3-70b-versatile`). A model that is busy or gives an empty answer is skipped for the next one, and a refused key stops the request at once.

**What the model may say.** The server writes the request from fixed parts. For a sick leaf the model may name only the active ingredients listed for that disease and may not state a dose; for a healthy leaf it is told that no fungicide is needed. For an unclear photo no request is sent. The answer is saved with the scan, so reopening the scan makes no new request and the wording does not change.

The possible outcomes are therefore:

| Condition | What answers | Language | What the screen says |
|---|---|---|---|
| Server answers | Groq model, name recorded | Chosen language | Written online by AI, with the model name |
| No internet, no answer in time, or daily limit reached | Built-in rules | English | Offline guidance, with the reason |

The built-in rules exist only in English. When they answer a farmer who chose another language, the screen says the text is in English, and the application still asks for online advice in the chosen language the next time.

### 3.8.7 Language System

MaizeGuard supports four display languages through the `DisplayLanguage` enum:

```dart
enum DisplayLanguage { english, yoruba, igbo, hausa }
```

Language selection is managed by `DisplayLanguageNotifier`, a `StateNotifier` subclass whose state is persisted to `SharedPreferences` under the key `display_language`. The `displayLanguageProvider`(`StateNotifierProvider<DisplayLanguageNotifier, DisplayLanguage>`) exposes the current language to all widgets and services that need it.

The farmer picks a language on the first start and can change it from the Home, Settings and result screens. The choice takes effect at once for speech and generated advice. The labels on the screens are in English.

**AI prompts localisation.** The application sends the chosen language with each request. For a language other than English, the server tells the model to write the whole answer in that language but to keep the active ingredient names in English, so that they can be matched on a product label. No separate translation step is needed.

**Spoken scripts.** The spoken summary and treatment steps are written into the application in all four languages, so they do not depend on the language model. The Yoruba, Igbo and Hausa scripts have not yet been reviewed by native speakers.

### 3.8.8 Text-to-Speech

MaizeGuard has two speech engines: YarnGPT, reached through the MaizeGuard server by the `YarnTtsService` class (`lib/services/yarn_tts_service.dart`), and the phone's own voice.

**The phone's own voice.** `flutter_tts ^4.0.2` uses the speech engine of the phone, with no network request. It speaks when YarnGPT is not available, in the closest language the phone has installed. If the phone has no suitable voice, the application says so in plain words instead of failing silently.

**YarnGPT voices.** When a connection is available, `YarnTtsService` sends the text and the language to the server, which adds the key and asks YarnGPT for speech. English uses the voice Jude; the Nigerian languages use:

| Language | YarnGPT Voice | Character |
|---|---|---|
| Yoruba | Idera | Melodic, gentle |
| Igbo | Chinenye | Engaging, warm |
| Hausa | Zainab | Soothing, gentle |

The server returns MP3 audio and keeps a copy for the next request. `YarnTtsService` also saves the file on the phone, so the same words play again without a connection, and plays it via `audioplayers ^6.0.0` using a `DeviceFileSource`. This approach sidesteps the limitations of audioplayers' `BytesSource` on iOS, which does not support MP3 decoding from a raw byte buffer.

**Listen buttons.** A Listen button at the bottom of the result screen reads the diagnosis and the steps aloud in the chosen language, and a second one reads the generated advice. Results can also be read aloud as soon as they open; this can be switched off in Settings.

### 3.8.9 Unified Result Screen, Confidence Gate, Scan Feedback, and OCR Correction

**Unified result screen.** The `ResultScreen` (`result_screen.dart`) shows the whole consultation in one scrollable view, in this order:

- A colour block with the leaf photograph, the name of the disease (or healthy, or not clear), a one-line summary and how sure the application is
- For a sick leaf, the numbered steps under the heading "Do this first"; for a healthy leaf, when to check again; for an unclear photo, how to take a better one
- A safety note: read the label for dose, protective equipment and waiting time before harvest
- What to do next season to prevent the disease
- **More advice:** the generated or built-in text, with its source and reason
- A link to compare the photograph with the other diseases, on a screen that shows all four scores
- The seed label details, if a label was scanned
- Rows to change the language, add a note, or delete the check
- The question "Did we get it right?"
- Buttons fixed at the bottom of the screen: Listen and the steps for a sick leaf, Next leaf for a healthy one, and Take photo again for an unclear one

**Confidence gate (F63).** When the top confidence score is below 60%, the application does not name a disease or a chemical. The screen says "We need a clearer photo", tells the farmer not to treat the maize yet, explains how to take a better photograph, and offers a button to take it again.

**Scan feedback loop (F65).** At the end of the result screen the question "Did we get it right?" has three buttons: Yes, No, and I don't know. The farmer's response is written to the feedback column of the corresponding `scan_records` row via `DatabaseService.updateFeedback()` using the values 1 (correct), 0 (incorrect), or −1 (unsure). The chosen button stays marked, and the answer can be changed later. Feedback data is intended to support future supervised fine-tuning on field-collected labels.

**OCR inline correction (F69).** After OCR extraction on `OcrScreen`, the extracted fields — variety, batch number, and planting date — are pre-filled into editable `TextField` widgets rather than displayed as read-only text. The farmer can review and correct any OCR errors before proceeding. When the farmer taps the attach button, `_attach()` reads values from the corrected `TextEditingController` instances rather than from the raw OCR output, ensuring that corrected values — not unchecked OCR output — propagate to the next scan.
