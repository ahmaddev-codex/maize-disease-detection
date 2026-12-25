import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../design_system/design_system.dart';
import '../navigation/open_scan.dart';
import '../providers/app_provider.dart';
import '../providers/service_providers.dart';
import '../services/crop_geometry.dart';
import '../services/luma.dart';
import '../services/scan_flow.dart';
import '../services/yarn_tts_service.dart';

/// Largest side of the on-screen alignment box, in logical pixels. The painter
/// and the crop geometry must agree on it, so it lives in one place (T19).
const double kReticleSide = 280;

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key, this.openGallery = false});

  /// Opens the phone's photos straight away.
  final bool openGallery;

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isCapturing = false;
  bool _isFlashOn = false;
  String? _brightnessHint;
  String? _cameraError;
  bool _initializing = false;

  /// Size of the rounded viewfinder, measured when it is laid out.
  Size _viewfinder = Size.zero;

  /// The box shrinks on a phone too small for it; the crop uses the same size.
  double get _reticleSide => math.min(kReticleSide, _viewfinder.shortestSide - 32);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
    if (widget.openGallery) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickFromGallery());
    }
  }

  /// takePicture always writes a JPEG file; the format group only decides what
  /// the preview stream delivers, and luma needs a real one (T20).
  CameraController _newController(CameraDescription description) => CameraController(
        description,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888,
      );

  /// Stops the stream, then hands the camera back to the OS.
  Future<void> _releaseController(CameraController controller) async {
    try {
      if (controller.value.isStreamingImages) await controller.stopImageStream();
    } catch (e) {
      debugPrint('[Camera] stream stop failed: $e');
    }
    await controller.dispose();
  }

  Future<void> _initCamera() async {
    if (_initializing) return;
    _initializing = true;
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() => _cameraError = 'This phone has no camera. Choose a photo instead.');
        }
        return;
      }
      final controller = _newController(_cameras.first);
      await controller.initialize();
      if (!mounted) {
        await _releaseController(controller);
        return;
      }
      setState(() {
        _controller = controller;
        _cameraError = null;
      });

      _startBrightnessStream();
    } catch (e) {
      debugPrint('[Camera] unavailable: $e');
      if (mounted) {
        setState(() => _cameraError = 'The camera did not open. Choose a photo instead.');
      }
    } finally {
      _initializing = false;
    }
  }

  void _startBrightnessStream() {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (_controller!.value.isStreamingImages) return;

    // Live brightness feedback — sampled to avoid UI lag
    _controller!.startImageStream((image) {
      final hint = lightingHint(lightingFrom(_lumaOf(image)));
      if (hint != _brightnessHint && mounted) {
        setState(() => _brightnessHint = hint);
      }
    });
  }

  Future<void> _stopBrightnessStream() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!controller.value.isStreamingImages) return;
    try {
      await controller.stopImageStream();
    } catch (e) {
      debugPrint('[Camera] stream stop failed: $e');
    }
  }

  /// 128 (mid-grey) for a layout we cannot read, so no false hint is shown.
  double _lumaOf(CameraImage image) {
    if (image.planes.isEmpty) return 128;
    final plane = image.planes.first;
    return switch (image.format.group) {
      ImageFormatGroup.yuv420 => lumaFromYPlane(
          plane.bytes,
          width: image.width,
          height: image.height,
          bytesPerRow: plane.bytesPerRow,
        ),
      ImageFormatGroup.bgra8888 => lumaFromBgra(
          plane.bytes,
          width: image.width,
          height: image.height,
          bytesPerRow: plane.bytesPerRow,
        ),
      _ => 128,
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      final controller = _controller;
      if (controller == null) return;
      // Cleared first: the build must never touch a controller being disposed.
      setState(() => _controller = null);
      unawaited(_releaseController(controller));
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null) _initCamera();
    }
  }

  Future<void> _toggleFlash() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      final next = !_isFlashOn;
      await _controller!.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      setState(() => _isFlashOn = next);
    } catch (_) {}
  }

  Future<void> _capture() async {
    if (_isCapturing || !(_controller?.value.isInitialized ?? false)) return;
    setState(() => _isCapturing = true);

    try {
      // Stop stream first to prevent Camera2 concurrent access lockup
      if (_controller!.value.isStreamingImages) {
        await _controller!.stopImageStream();
      }
      final file = await _controller!.takePicture();
      await _classify(file.path, fromCamera: true);
    } catch (e) {
      debugPrint('[Camera] capture failed: $e');
      _showError('The photo did not work. Try again.');
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
        _startBrightnessStream();
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _flip() async {
    final previous = _controller;
    if (previous == null) return;
    final next = _cameras.firstWhere(
      (c) => c.lensDirection != previous.description.lensDirection,
      orElse: () => _cameras.first,
    );
    setState(() {
      _controller = null;
      _isFlashOn = false; // the new camera starts with its light off
    });
    await _releaseController(previous);
    final replacement = _newController(next);
    try {
      await replacement.initialize();
    } catch (e) {
      debugPrint('[Camera] flip failed: $e');
      if (mounted) {
        setState(() => _cameraError = 'The camera did not open. Choose a photo instead.');
      }
      return;
    }
    if (!mounted) {
      await _releaseController(replacement);
      return;
    }
    setState(() => _controller = replacement);
    _startBrightnessStream();
  }

  Future<void> _pickFromGallery() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    await _classify(picked.path);
  }

  Future<String> _persistImage(String tempPath) async {
    final dir = Directory(
      p.join((await getApplicationDocumentsDirectory()).path, 'scans'),
    );
    await dir.create(recursive: true);
    final dest = File(
      p.join(dir.path, '${DateTime.now().microsecondsSinceEpoch}.jpg'),
    );
    await File(tempPath).copy(dest.path);
    return dest.path;
  }

  Future<void> _classify(String tempPath, {bool fromCamera = false}) async {
    if (!mounted) return;
    // Read before any await: the crop needs what is on the screen now.
    final previewArea = _viewfinder;
    final reticleSide = _reticleSide;
    // Stop any audio from a previous scan result to prevent stale playback
    YarnTtsService.instance.stop();
    final overlay = _showProcessing();
    int? scanId;
    String? persistedPath;

    try {
      final path = await _persistImage(tempPath);
      persistedPath = path;
      if (fromCamera && ref.read(cropToReticleProvider)) {
        await _cropToReticle(path, previewArea, reticleSide);
      }
      final result = await ref.read(classifierServiceProvider).classify(path);

      // Saved and shown straight away; the GPS fix follows in the background (T18).
      final saved = await saveScan(
        imagePath: path,
        result: result,
        pending: ref.read(pendingOcrProvider),
        scans: ref.read(scanListProvider.notifier),
        location: ref.read(locationServiceProvider),
        db: ref.read(databaseServiceProvider),
      );
      ref.read(pendingOcrProvider.notifier).state = null;
      scanId = saved.id;
    } catch (e) {
      // No record was saved, so the copied photo would be an orphan (T21).
      if (persistedPath != null) {
        await ref.read(scanStorageProvider).deleteImage(persistedPath);
      }
      debugPrint('[Camera] diagnosis failed: $e');
      _showError('The app could not check this photo. Try another one.');
    } finally {
      overlay.remove();
      if (mounted && scanId != null) {
        await _stopBrightnessStream();
        if (mounted) {
          await openScan(context, ref, scanId);
          if (mounted) _startBrightnessStream();
        }
      }
    }
  }

  /// Keeps only what the box framed. A failure leaves the full capture in
  /// place: a whole-frame diagnosis beats no diagnosis.
  Future<void> _cropToReticle(String path, Size previewArea, double reticleSide) async {
    try {
      final file = File(path);
      final bytes = await file.readAsBytes();
      final width = previewArea.width;
      final height = previewArea.height;
      final cropped = await Isolate.run(
        () => cropJpegToReticle(
          bytes,
          previewArea: Size(width, height),
          reticleSide: reticleSide,
          fit: BoxFit.cover, // as the viewfinder shows it
        ),
      );
      if (cropped != null) await file.writeAsBytes(cropped, flush: true);
    } catch (e) {
      debugPrint('[Camera] reticle crop skipped: $e');
    }
  }

  OverlayEntry _showProcessing() {
    final entry = OverlayEntry(builder: (_) => const _ProcessingOverlay());
    Overlay.of(context).insert(entry);
    return entry;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    _controller = null;
    if (controller != null) unawaited(_releaseController(controller));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: UiColors.ink,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: LayoutBuilder(builder: (context, constraints) {
                      _viewfinder = constraints.biggest;
                      return _buildViewfinder();
                    }),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _DockButton(
                        icon: 'gallery-linear',
                        label: 'Photos',
                        onPressed: _pickFromGallery,
                      ),
                    ),
                    _Shutter(busy: _isCapturing, onPressed: _capture),
                    Expanded(
                      child: _cameras.length > 1
                          ? _DockButton(
                              icon: 'camera-rotate-linear',
                              label: 'Flip',
                              onPressed: _flip,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewfinder() {
    final controller = _controller;
    final isInit = controller?.value.isInitialized ?? false;
    final seedLabel = ref.watch(pendingOcrProvider);

    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF20221D)),
        if (isInit)
          FittedBox(
            fit: BoxFit.cover,
            // The sensor reports a landscape size; the app is locked to portrait.
            child: SizedBox(
              width: controller!.value.previewSize!.height,
              height: controller.value.previewSize!.width,
              child: CameraPreview(controller),
            ),
          )
        else
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: _cameraError == null
                  ? const CircularProgressIndicator(color: UiColors.brand)
                  : Text(
                      _cameraError!,
                      textAlign: TextAlign.center,
                      style: UiText.body.copyWith(color: Colors.white),
                    ),
            ),
          ),
        if (isInit)
          Center(
            child: CustomPaint(
              size: Size.square(_reticleSide),
              painter: _ReticlePainter(),
            ),
          ),
        Positioned(
          top: 14,
          left: 14,
          right: 14,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RoundButton(
                    icon: 'close-linear',
                    label: 'Close camera',
                    onPressed: () => context.pop(),
                  ),
                  RoundButton(
                    icon: _isFlashOn ? 'bolt-bold' : 'bolt-linear',
                    label: _isFlashOn ? 'Turn light off' : 'Turn light on',
                    onPressed: isInit ? _toggleFlash : null,
                  ),
                ],
              ),
              // Seed label that will be attached to the next scan (T23)
              if (seedLabel != null) ...[
                const SizedBox(height: 8),
                _SeedLabelNote(
                  name: seedLabel.cropVariety ?? seedLabel.batchNumber ?? 'details only',
                  onClear: () => ref.read(pendingOcrProvider.notifier).state = null,
                ),
              ],
            ],
          ),
        ),
        if (isInit)
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Center(
              child: _Tip(
                icon: _brightnessHint == null ? 'leaf-linear' : 'sun-2-linear',
                text: _brightnessHint ?? 'Fill the box with one leaf',
              ),
            ),
          ),
      ],
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.text});
  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: UiColors.brand,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SolarIcon(icon, size: 22, color: UiColors.ink),
              const SizedBox(width: 8),
              Flexible(child: Text(text, style: UiText.strong.copyWith(color: UiColors.ink))),
            ],
          ),
        ),
      );
}

class _SeedLabelNote extends StatelessWidget {
  const _SeedLabelNote({required this.name, required this.onClear});
  final String name;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.only(left: 18, right: 6),
        decoration: BoxDecoration(
          color: UiColors.seed,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Seed: $name',
                style: UiText.strong.copyWith(color: UiColors.ink),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              key: const Key('camera-clear-seed-label'),
              style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: onClear,
              child: Text('Clear', style: UiText.label.copyWith(color: UiColors.ink)),
            ),
          ],
        ),
      );
}

class _Shutter extends StatelessWidget {
  const _Shutter({required this.busy, required this.onPressed});
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Take photo',
        child: Container(
          width: 96,
          height: 96,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 5),
          ),
          child: Material(
            color: UiColors.brand,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: busy ? null : onPressed,
              child: busy
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: CircularProgressIndicator(color: UiColors.ink),
                    )
                  : null,
            ),
          ),
        ),
      );
}

class _DockButton extends StatelessWidget {
  const _DockButton({required this.icon, required this.label, required this.onPressed});
  final String icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoundButton(icon: icon, label: label, size: 56, onPressed: onPressed),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Text(label, style: UiText.label.copyWith(color: Colors.white)),
          ),
        ],
      );
}

/// Four rounded corner brackets.
class _ReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const radius = 28.0;
    const arm = 56.0;
    final corner = Path()
      ..moveTo(0, arm)
      ..lineTo(0, radius)
      ..arcToPoint(const Offset(radius, 0), radius: const Radius.circular(radius))
      ..lineTo(arm, 0);
    for (final (x, y) in const [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
      canvas
        ..save()
        ..translate(x < 0 ? size.width : 0, y < 0 ? size.height : 0)
        ..scale(x, y)
        ..drawPath(corner, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _ProcessingOverlay extends StatelessWidget {
  const _ProcessingOverlay();

  @override
  Widget build(BuildContext context) => Material(
        color: UiColors.brand,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Sticker('cob', height: 180),
                const SizedBox(height: 28),
                Text('Checking your leaf',
                    textAlign: TextAlign.center, style: UiText.title.copyWith(color: UiColors.ink)),
                const SizedBox(height: 28),
                const CircularProgressIndicator(color: UiColors.ink),
              ],
            ),
          ),
        ),
      );
}
