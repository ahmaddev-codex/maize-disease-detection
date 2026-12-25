# Chapter 5: Discussion, Conclusion, and Future Work

## 5.1 Discussion

### 5.1.1 Model Architecture Choices

The selection of EfficientNetB3 as the classification backbone was motivated by its Pareto-optimal balance of accuracy and parameter count on the ImageNet benchmark. For mobile and edge deployment, parameter efficiency translates directly to model size — a concrete constraint for farmers operating on entry-level Android devices with limited internal storage. Against alternatives that appear in the maize disease detection literature — ResNet-50, VGG-16, and MobileNetV2 — EfficientNetB3 offers comparable or superior classification accuracy with substantially fewer parameters at inference time.

The two-stage training protocol (frozen base with classification head training, followed by selective layer unfreezing) is well-suited to small agricultural datasets. Training the full network from a random weight initialisation on about 2,930 labelled training images would risk severe overfitting. By first training only the classification head and then selectively fine-tuning upper convolutional layers, the model adapts pretrained ImageNet representations to the domain-specific textures of fungal maize lesions while retaining the stable low-level feature detectors learned on millions of natural images.

### 5.1.2 Multimodal Fusion Impact

The fusion model is an architecture, not yet a result. No public dataset pairs a leaf photograph with the seed variety of the same plant, so the metadata was generated, and the controlled test in Section 4.3 found no gain beyond noise (93.79% against 93.63%). The reason for trying it still stands: resistance to disease depends on variety, so a real seed label could help to settle an uncertain photograph. Showing this needs a dataset that does not yet exist. The application therefore uses the image model alone and keeps the seed label as part of the record.

The late-fusion approach — concatenating encoded CNN features with encoded metadata at the penultimate layer — was chosen over early fusion because it allows each modality to be preprocessed and encoded independently before combination. It also lets the model accept a missing label: when OCR yields no variety, the metadata is a vector of zeros and the prediction rests on the image.

### 5.1.3 On-Device vs. Cloud Recommendation

The split between built-in and generated advice reflects a deliberate choice for rural Nigeria, where mobile internet is intermittent and data is expensive relative to farmer incomes. The built-in `RecommendationEngine` names the active ingredients that control each disease and accounts for the season, without a connection. Generated advice adds context when there is a connection, but the diagnosis never depends on it. Neither source is meant to state a dose: the rate, the waiting time before harvest and the protective equipment are left to the product label and an extension officer, because an invented mixing ratio could harm a farmer.

Requests go through the MaizeGuard server to one provider, Groq, within one time limit, and the built-in rules answer when that fails. An earlier design tried several providers in turn so that a failure would be invisible. That was the problem: the farmer could not tell where the words on the screen came from. The present design names the source on every result and saves the text with the scan. Keeping the keys on a server also corrects an earlier weakness, because a key placed inside an application can be read by anyone who has the application file.

This arrangement follows offline-first design for agricultural systems in low-resource settings: every scan gives a diagnosis and advice on the phone, and a connection only adds to them.

### 5.1.4 Geospatial Disease Mapping

The integration of GPS coordinates with scan records addresses a gap in existing disease detection applications, which typically report per-scan results without spatial context. For extension officers managing multiple farms, the map in the My field tab gives a farm-level overview of where sick leaves were found, which supports intervention prioritisation without requiring GIS expertise or specialist hardware.

The map opens zoomed to fit every marker, so the first view covers the farmer's whole scanning area as it grows, rather than staying at the first scan ever recorded.

The UAV module applies the same classifier to drone images of a whole field and draws a heatmap. The classifier was trained on close-up leaf photographs and has never been evaluated on images taken from the air, so the heatmap is only a guide to where to walk and look, not a diagnosis.

### 5.1.5 Image Path Portability

The `PathResolver` service addresses a mobile platform portability challenge that arises specifically on iOS: the application container UUID embedded in the absolute Documents directory path changes each time the app is reinstalled. Storing absolute paths in SQLite causes every image to become inaccessible after a reinstall. The solution — storing only the relative path component (`scans/<filename>.jpg`) and resolving to the current absolute path at display time via a cached `getApplicationDocumentsDirectory()` result — makes all scan records portable across reinstalls on both iOS and Android.

`PathResolver.resolve()` also handles the migration case for records that were persisted with stale absolute paths from a previous installation, by extracting the filename and reconstructing the path under the current container, without requiring a database migration.

### 5.1.6 Limitations

1. **Dataset Domain Shift:** The PlantVillage dataset was collected under controlled conditions with plain backgrounds and consistent lighting. Field conditions in Nigeria involve cluttered backgrounds, variable sunlight, phone camera diversity, and soil or dust on leaf surfaces. The augmentation pipeline partially addresses this gap, but every accuracy figure in this work comes from PlantVillage photographs. No field test set has been collected, so the accuracy of the system on a farm is unknown. This is the largest gap in the work, and fine-tuning on local field images is the first step to closing it.

2. **Class Imbalance:** The under-representation of GLS (573 images against 1,306 for Rust) limits the model's sensitivity to early-stage GLS lesions. Class weighting mitigates this imbalance but does not eliminate it: GLS remains the weakest class, with an F1 score of 0.938 under FP16 and 0.866 under INT8. Targeted data collection for GLS would be the highest-value dataset improvement.

3. **Single-Leaf Inference:** The model classifies one leaf per scan. Disease symptoms may be distributed non-uniformly across a plant, and a single-leaf sample may not represent overall plant health. A multi-leaf aggregation protocol — scanning three to five leaves per plant and taking the modal class — would reduce diagnostic uncertainty for borderline cases.

4. **iOS Physical Device Testing:** The application was validated on an iPhone 17 Pro simulator (iOS 26.2) and a full iOS build passes codesigning checks. Testing on physical iPhone hardware and submitting to TestFlight for field distribution remained outside the scope of this project and represent a concrete next step toward App Store deployment. Inference time has also not been measured on any range of phones, so no speed is claimed.

5. **Generated Advice Depends on Outside Services:** Generated advice and the YarnGPT voices need a connection, the project's server and two outside providers, and the server allows only a set number of paid requests each day. When any of these is missing, the built-in rules and the phone's own voice take over. The text produced by the language model has not been reviewed by an agronomist, and the Yoruba, Igbo and Hausa scripts have not been reviewed by native speakers.

## 5.2 Contributions

This work makes the following original contributions to the domain of precision agriculture and mobile AI systems:

1. **End-to-end maize disease pipeline for Nigeria:** A complete training and deployment pipeline built on EfficientNetB3 transfer learning, with a disease set, treatment advice and growing-season logic chosen for Nigerian smallholder farming.

2. **Multimodal fusion architecture:** A late-fusion model (Phase 3) that combines image features with seed-label information, tested against the same information shuffled between images, so that a real gain can be told apart from extra parameters. No gain is claimed until real paired data exist.

3. **MaizeGuard Flutter application:** A cross-platform mobile application providing offline-first disease detection, GPS-tagged scan history, geospatial disease mapping, and AI-powered treatment recommendations. The application is built on a clean Riverpod state architecture (`flutter_riverpod ^2.5.1`) with a `ShellRoute` shell, four tabs, and five push routes, and runs on a single Dart codebase across Android and iOS.

4. **PathResolver — portable image path management:** A lightweight service that decouples image storage from container-specific absolute paths by storing relative paths in SQLite and resolving them at display time. The service handles the iOS container UUID rotation problem transparently, including migration of stale absolute paths from previous installations.

5. **`AppEnv` — and a server that keeps the keys:** The application is built with one setting, the address of the MaizeGuard server. The server holds the provider keys, builds the prompt itself from fixed lists, limits requests and saves repeated answers, so farmers need no key and the application contains none.

6. **Built-in recommendation engine with optional generated advice:** An on-device `RecommendationEngine` that names the active ingredients for each disease and weighs the season, the recent trend and the confidence, extended by advice from a language model when there is a connection. The source of the text is always shown.

7. **Four-language support:** Generated advice and speech in English, Yoruba, Igbo and Hausa. The model writes directly in the farmer's language, and the spoken summary and steps are stored in the application in all four languages. The choice is managed by `displayLanguageProvider` and kept between sessions.

8. **YarnGPT text-to-speech integration:** A speech system (`YarnTtsService`) that uses YarnGPT voices through the server: Jude for English, Idera for Yoruba, Chinenye for Igbo and Zainab for Hausa. It saves the audio on the phone and falls back to the phone's own voice. Listen buttons for the result and for the generated advice let farmers hear them without reading.

9. **Unified result and advisory screen:** One scrollable `ResultScreen` that shows the diagnosis, the steps, a safety note, further advice with its source, the seed label and the feedback question, with a separate screen for comparing the scores of the four classes.

10. **Scan feedback loop and confidence gate:** A per-scan feedback mechanism through which farmers can indicate diagnostic correctness (correct / incorrect / unsure), with responses stored in a feedback column added to `scan_records` in database schema version 2 via a non-destructive ALTER TABLE migration. Below 60% confidence, the confidence gate names no disease and no chemical, and explains how to take a better photograph.

11. **OCR inline correction:** Editable `TextField` widgets pre-filled with OCR extraction output on `OcrScreen`, allowing farmers to correct recognition errors before seed label metadata propagates to the scan record. The corrected controller values — not the raw OCR output — are used when attaching metadata to the next scan.

12. **TFLite edge models:** An FP16 model (23.4 MB, 97.77%) that runs in the application without a network, and an INT8 model (13.5 MB, 96.34%) kept as the fallback, both measured on the same 628 test images.

13. **UAV integration pipeline:** A Phase 5 aerial survey pipeline processing drone orthomosaic images with sliding-window inference, generating interactive HTML and static PNG disease heatmaps as a scouting aid. It has not been evaluated on real aerial images.

## 5.3 Future Work

1. **Field Data Collection and Domain Adaptation:** Partner with IITA Nigeria or the Lake Chad Research Institute (LCRI) to collect and label maize disease images captured under Nigerian farming conditions using farmer-owned smartphones. Fine-tuning on this data would close the domain gap between PlantVillage's controlled imagery and real-world field variation.

2. **Federated Learning:** As MaizeGuard is deployed across multiple farms, scan records with user-confirmed labels could participate in a federated learning protocol to improve the shared model incrementally without centralising farmer data or compromising privacy.

3. **Disease Severity Staging:** Extend the classification task from class identification to a four-level severity scale (none / mild / moderate / severe). This would allow more precise advice on whether and when to treat, and is likely to be more actionable for farmers making spray timing decisions. A labelled severity dataset and a revised regression or ordinal classification head would be required.

4. **Multi-Disease Co-occurrence:** Nigerian maize crops frequently present with multiple simultaneous diseases on the same plant. The current single-label softmax architecture cannot model co-occurrence. A multi-label classification head with per-class sigmoid outputs and binary cross-entropy loss would address this.

5. **Extended Voice Interface and Voice Input:** MaizeGuard has implemented text-to-speech output for Yoruba, Igbo, and Hausa via the YarnGPT API in the current version, for diagnosis results, treatment steps, and generated advice. Remaining directions include expanding TTS coverage to additional Nigerian languages such as Fulfulde and Kanuri, improving prosodic quality and agricultural vocabulary in synthesised speech, and introducing voice-based input — allowing farmers to describe symptoms or confirm actions by speaking rather than typing — which would further reduce the literacy barrier for application use.

6. **iOS Physical Device Distribution:** Complete the physical iPhone hardware validation, obtain Apple Developer Program provisioning, and distribute MaizeGuard through TestFlight for structured field trials before App Store submission.

7. **Offline Map Tiles:** Pre-cache OpenStreetMap tiles for key maize farming corridors (Benue, Kano, Kaduna, Oyo) to make the full field map available in the absence of internet connectivity, consistent with the application's offline-first design principle.

8. **Integration with Agricultural Extension Services:** Extend the MaizeGuard server to receive aggregated, anonymised disease heatmap data from the MaizeGuard user base, enabling national-scale early-warning systems for disease outbreak detection in coordination with platforms such as FMARD's AgroMoni.

## 5.4 Conclusion

This dissertation has presented MaizeGuard, a complete, multi-phase AI system for the detection and management of maize leaf diseases in Nigerian smallholder agriculture. Beginning from a raw PlantVillage image dataset, the project designed and implemented the following interconnected components:

- A training pipeline for an EfficientNetB3 convolutional neural network with two-stage transfer learning and class-weighted training
- An adaptive OCR system for extracting structured crop metadata from seed label photographs, with editable inline correction for farmer-reviewed accuracy
- An experimental late-fusion model combining visual and seed-label features, with a controlled test that found no gain on generated metadata
- FP16 and INT8 TFLite models for use on the phone without a connection
- A cross-platform Flutter mobile application integrating all components with GPS-tagged scan history, geospatial disease mapping, and AI-powered agronomic recommendations
- A server that holds the provider keys and supplies generated advice, with built-in rules when it cannot be reached and the source always shown
- A four-language support system (English, Yoruba, Igbo, Hausa) with AI advice generated in the farmer's chosen language and speech in the same languages via YarnGPT
- A single result screen with the diagnosis, the steps, further advice, the confidence gate and the feedback question
- A scan feedback loop that collects farmer-reported correctness assessments to support future supervised model improvement

The system addresses a critical need in Nigerian smallholder agriculture, where maize yield losses of 20–40% attributable to Northern Corn Leaf Blight, Common Rust, and Gray Leaf Spot are substantially driven by delayed or incorrect disease identification and consequently suboptimal treatment decisions. The classifier reached 97.77% accuracy on laboratory photographs and runs on the phone without a connection. Whether it performs as well on Nigerian farms, and whether it reduces losses, must now be tested in the field with farmers, agronomists and native speakers of the languages it uses.

The architecture's offline-first design, portable image storage via `PathResolver`, built-in advice with an online extension, four-language support, and geospatial disease mapping distinguish MaizeGuard from generic plant disease classification applications. The open system design — standard TFLite inference, open-source Flutter framework, OpenStreetMap tiles — means the diagnosis can be maintained, extended, and reproduced without paid services; only generated advice and online voices depend on outside providers. This makes it a viable foundation for future agricultural AI work in resource-constrained deployment contexts.
