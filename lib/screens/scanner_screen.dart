import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:theme/theme.dart';

import '../core/card_model.dart';
import '../services/ocr_service.dart';
import '../widgets/visual_card.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    this.initialKind = CardKind.payment,
    this.isBackSide = false,
    this.lockSide = false,
    this.title,
  });

  final CardKind initialKind;
  final bool isBackSide;
  final bool lockSide;
  final String? title;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _ocr = OcrService();
  CameraController? _camera;
  late CardKind _kind;
  late bool _isBackSide;
  bool _initializing = true;
  bool _capturing = false;
  bool _flashOn = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind;
    _isBackSide = widget.isBackSide;
    unawaited(_initCamera());
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _initializing = false;
            _error = 'No camera available on this device.';
          });
        }
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      await controller.setFocusMode(FocusMode.auto);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _initializing = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _error = 'Camera permission is needed to scan cards.';
        });
      }
    }
  }

  Future<void> _toggleFlash() async {
    final cam = _camera;
    if (cam == null || !cam.value.isInitialized) return;
    try {
      final next = !_flashOn;
      await cam.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flashOn = next);
    } catch (_) {}
  }

  Future<void> _capture() async {
    final cam = _camera;
    if (cam == null || !cam.value.isInitialized || _capturing) return;
    setState(() => _capturing = true);
    try {
      final file = await cam.takePicture();
      if (_flashOn) {
        try {
          await cam.setFlashMode(FlashMode.off);
        } catch (_) {}
      }
      final scan = await _ocr.processImageFile(
        file.path,
        hintKind: _kind,
        isBackSide: _isBackSide,
        cropToCardRatio: true,
      );
      if (!mounted) return;
      Navigator.of(context).pop(scan);
    } catch (e) {
      if (mounted) {
        setState(() => _capturing = false);
        context.showToast('Capture failed. Try again.', status: UiStatus.danger);
      }
    }
  }

  Future<void> _pickGallery() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) {
        if (mounted) setState(() => _capturing = false);
        return;
      }
      final scan = await _ocr.processImageFile(
        picked.path,
        hintKind: _kind,
        isBackSide: _isBackSide,
        cropToCardRatio: true,
        fromCameraGuide: false,
      );
      if (!mounted) return;
      Navigator.of(context).pop(scan);
    } catch (_) {
      if (mounted) {
        setState(() => _capturing = false);
        context.showToast('Could not open photo.', status: UiStatus.danger);
      }
    }
  }

  @override
  void dispose() {
    final cam = _camera;
    if (cam != null) {
      unawaited(cam.dispose());
    }
    unawaited(_ocr.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cam = _camera;
    final label = widget.title ??
        (_isBackSide
            ? 'Scan Back Side (Number / CVV)'
            : 'Align ${_kind.displayName} Front in Frame');

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (cam != null && cam.value.isInitialized)
            Center(
              child: AspectRatio(
                aspectRatio: 1 / cam.value.aspectRatio,
                child: CameraPreview(cam),
              ),
            )
          else if (_initializing)
            const Center(child: UiSpinner(size: 32, color: Colors.white))
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_rounded,
                      size: 48,
                      color: Colors.white70,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _error ?? 'Camera unavailable',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    const SizedBox(height: 20),
                    UiButton(
                      'Pick Photo from Gallery',
                      icon: Icons.photo_library_outlined,
                      onPressed: _pickGallery,
                    ),
                  ],
                ),
              ),
            ),

          if (cam != null && cam.value.isInitialized)
            IgnorePointer(
              child: CustomPaint(
                painter: _CardFramePainter(),
              ),
            ),

          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      _OverlayCircleButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Close',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _OverlayCircleButton(
                        icon: _flashOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        tooltip: _flashOn ? 'Flash off' : 'Flash on',
                        active: _flashOn,
                        onTap: _toggleFlash,
                      ),
                    ],
                  ),
                ),
                if (!widget.lockSide) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final k in CardKind.values)
                            GestureDetector(
                              onTap: () => setState(() => _kind = k),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: _kind == k
                                      ? Colors.white
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  k.displayName,
                                  style: TextStyle(
                                    color: _kind == k
                                        ? Colors.black
                                        : Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Front vs Back side selector so cards with numbers on the back scan directly!
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final (back, textLabel) in const [
                            (false, 'Number on Front'),
                            (true, 'Number on Back'),
                          ])
                            GestureDetector(
                              onTap: () => setState(() => _isBackSide = back),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _isBackSide == back
                                      ? Colors.white.withValues(alpha: 0.92)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  textLabel,
                                  style: TextStyle(
                                    color: _isBackSide == back
                                        ? Colors.black
                                        : Colors.white70,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    _isBackSide
                        ? 'Auto perspective-crops, enhances contrast & saturation, and reads number + CVV'
                        : 'Auto perspective-crops, enhances contrast & saturation, and reads card offline',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.80),
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _OverlayCircleButton(
                        icon: Icons.photo_library_outlined,
                        tooltip: 'Gallery',
                        size: 50,
                        onTap: _pickGallery,
                      ),
                      GestureDetector(
                        onTap: _capturing ? null : _capture,
                        child: Container(
                          width: 76,
                          height: 76,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3.5),
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: _capturing
                                ? const Center(
                                    child: SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.8,
                                        color: Colors.black,
                                      ),
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_rounded,
                                    color: Colors.black,
                                    size: 28,
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 50),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayCircleButton extends StatelessWidget {
  const _OverlayCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.size = 42,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? Colors.white : Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              color: active ? Colors.black : Colors.white,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }
}

class _CardFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final frameW = (size.width * 0.88).clamp(240.0, 440.0);
    final frameH = frameW / kCardAspectRatio;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.46),
      width: frameW,
      height: frameH,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(18));

    final scrim = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.58),
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
