import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../design_system/field_ui.dart';
import '../models/scan_record.dart';
import '../providers/app_provider.dart';
import '../services/ocr_service.dart';

/// Reads a seed bag label; what it says goes with the next leaf check.
class OcrScreen extends ConsumerStatefulWidget {
  const OcrScreen({super.key});
  @override
  ConsumerState<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends ConsumerState<OcrScreen> {
  bool _isProcessing = false;
  String? _error;

  Future<void> _scan(ImageSource source) async {
    setState(() => _error = null);
    // The iOS picker crashes on a device without a camera, such as a simulator.
    if (source == ImageSource.camera) {
      try {
        if ((await availableCameras()).isEmpty) {
          if (mounted) setState(() => _error = 'This phone has no camera. Choose a photo instead.');
          return;
        }
      } catch (e) {
        debugPrint('[OCR] camera check notice: $e');
      }
    }

    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
      );
      if (picked == null || !mounted) return;
      setState(() => _isProcessing = true);
      final fields = await OcrService.instance.extractFields(picked.path);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SeedCheckScreen(fields: fields)),
      );
    } catch (e) {
      debugPrint('[OCR] scanning failed: $e');
      if (mounted) setState(() => _error = 'The label could not be read. Try another photo.');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final pending = ref.watch(pendingOcrProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark, // the top block is light in both themes
      child: Scaffold(
        backgroundColor: c.canvas,
        bottomNavigationBar: BottomButtons(
          main: PillButton(
            label: _isProcessing ? 'Reading' : 'Take photo',
            icon: 'camera-bold',
            loading: _isProcessing,
            onPressed: _isProcessing ? null : () => _scan(ImageSource.camera),
          ),
          side: PillButton(
            label: 'Photos',
            icon: 'gallery-linear',
            kind: PillKind.soft,
            onPressed: _isProcessing ? null : () => _scan(ImageSource.gallery),
          ),
        ),
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 24),
              decoration: const BoxDecoration(
                color: UiColors.seed,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RoundButton(
                    icon: 'arrow-left-linear',
                    label: 'Back',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const Center(child: Sticker('seed-bag', height: 230)),
                  const SizedBox(height: 20),
                  Text('Scan your seed bag', style: UiText.display.copyWith(color: UiColors.ink)),
                  const SizedBox(height: 6),
                  Text('We read the seed name, batch and planting date.',
                      style: UiText.body.copyWith(color: UiColors.ink)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    Note(
                      icon: 'danger-triangle-bold',
                      color: UiColors.sick,
                      text: _error!,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (pending != null) ...[
                    Block(
                      color: UiColors.healthy,
                      padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Saved for your next check: '
                              '${pending.cropVariety ?? pending.batchNumber ?? 'planting date'}',
                              style: UiText.label.copyWith(color: UiColors.ink),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                            onPressed: () => ref.read(pendingOcrProvider.notifier).state = null,
                            child: Text('Clear', style: UiText.label.copyWith(color: UiColors.ink)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text('Lay the bag flat so the printed label is easy to read.',
                      style: UiText.body.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What was read from the label, for the farmer to correct.
class SeedCheckScreen extends ConsumerStatefulWidget {
  const SeedCheckScreen({super.key, required this.fields});
  final OcrFields fields;

  @override
  ConsumerState<SeedCheckScreen> createState() => _SeedCheckScreenState();
}

class _SeedCheckScreenState extends ConsumerState<SeedCheckScreen> {
  late String? _name = widget.fields.cropVariety;
  late String? _batch = widget.fields.batchNumber;
  late String? _planted = widget.fields.plantingDate; // YYYY-MM-DD

  bool get _empty => _name == null && _batch == null && _planted == null;

  Future<void> _edit(String title, String? value, ValueChanged<String?> save) async {
    final text = await editText(context, title: title, initial: value ?? '');
    if (text != null) setState(() => save(text.isEmpty ? null : text));
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final first = DateTime(2000);
    final last = today.add(const Duration(days: 365));
    final read = _planted == null ? null : DateTime.tryParse(_planted!);
    final date = await showDatePicker(
      context: context,
      initialDate: read == null || read.isBefore(first) || read.isAfter(last) ? today : read,
      firstDate: first,
      lastDate: last,
    );
    if (date != null) setState(() => _planted = DateFormat('yyyy-MM-dd').format(date));
  }

  void _save() {
    ref.read(pendingOcrProvider.notifier).state = OcrFields(
      cropVariety: _name,
      batchNumber: _batch,
      plantingDate: _planted,
      rawText: widget.fields.rawText,
    );
    // The seed page is done too: back from the camera goes to where it opened.
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.pushReplacement('/camera');
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final read = _planted == null ? null : DateTime.tryParse(_planted!);
    return Scaffold(
      backgroundColor: c.canvas,
      bottomNavigationBar: BottomButtons(
        main: PillButton(
          label: 'Save and check a leaf',
          icon: 'check-circle-bold',
          onPressed: _empty ? null : _save,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: RoundButton(
                icon: 'arrow-left-linear',
                label: 'Back',
                soft: true,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(height: 10),
            Text(_empty ? 'We could not read it' : 'Is this right?',
                style: UiText.display.copyWith(color: c.text)),
            const SizedBox(height: 6),
            Text(
              _empty
                  ? 'Tap a line to fill it in, or go back and take another photo.'
                  : 'Tap a line to change it.',
              style: UiText.body.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 16),
            _Line('Seed name', _name, () => _edit('Seed name', _name, (v) => _name = v)),
            _Line('Batch', _batch, () => _edit('Batch', _batch, (v) => _batch = v)),
            _Line(
                'Planted', read == null ? null : DateFormat('d MMMM yyyy').format(read), _pickDate),
            if (_planted != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                  onPressed: () => setState(() => _planted = null),
                  child: Text('Remove the date', style: UiText.label.copyWith(color: c.text)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, this.onTap);
  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Block(
        color: c.soft,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: UiText.label.copyWith(color: c.textSecondary)),
                  Text(value ?? 'Not found',
                      style:
                          UiText.heading.copyWith(color: value == null ? c.textSecondary : c.text)),
                ],
              ),
            ),
            SolarIcon('pen-linear', color: c.text),
          ],
        ),
      ),
    );
  }
}
