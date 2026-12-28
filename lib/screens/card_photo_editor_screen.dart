import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:theme/theme.dart';

import '../services/card_image_processor.dart';

class EditedCardPhotoResult {
  const EditedCardPhotoResult({
    required this.photoBytes,
    required this.rawSourceBytes,
    required this.quad,
    required this.params,
    required this.rescanDetails,
  });

  final Uint8List photoBytes;
  final Uint8List rawSourceBytes;
  final CardQuad quad;
  final CardEditParams params;
  final bool rescanDetails;
}

enum _EditorTab { adjust, crop }

class CardPhotoEditorScreen extends StatefulWidget {
  const CardPhotoEditorScreen({
    super.key,
    required this.title,
    required this.rawSourceBytes,
    this.initialQuad,
    this.initialParams = CardEditParams.autoDefaults,
    this.initialCropTab = false,
    this.allowRescan = true,
  });

  final String title;
  final Uint8List rawSourceBytes;
  final CardQuad? initialQuad;
  final CardEditParams initialParams;
  final bool initialCropTab;
  final bool allowRescan;

  @override
  State<CardPhotoEditorScreen> createState() => _CardPhotoEditorScreenState();
}

class _CardPhotoEditorScreenState extends State<CardPhotoEditorScreen> {
  late _EditorTab _tab;
  late CardQuad _quad;
  late CardEditParams _params;
  CardEditPreset? _activePreset;

  ui.Image? _sourceUiImage;
  Uint8List? _warpedBaseBytes;
  Uint8List? _previewBytes;
  bool _quadDirty = true;
  bool _rendering = true;
  bool _saving = false;
  bool _comparingOriginal = false;
  int _renderGen = 0;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialCropTab ? _EditorTab.crop : _EditorTab.adjust;
    _quad = widget.initialQuad ?? CardQuad.full;
    _params = widget.initialParams;
    _activePreset = _detectPreset(_params);
    unawaited(_initImages());
  }

  Future<void> _initImages() async {
    final decoded = await _decodeUiImage(widget.rawSourceBytes);
    if (!mounted) {
      decoded?.dispose();
      return;
    }
    setState(() => _sourceUiImage = decoded);

    if (widget.initialQuad == null) {
      final det = await CardImageProcessor.detectCardFromBytes(
        widget.rawSourceBytes,
        fromCameraGuide: false,
      );
      if (!mounted) return;
      setState(() {
        _quad = det.quad;
        _quadDirty = true;
      });
    }
    await _rebuildPreview(rewarp: true);
  }

  Future<ui.Image?> _decodeUiImage(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  CardEditPreset? _detectPreset(CardEditParams p) {
    if (p.autoEnhance &&
        p.brightness == 0.0 &&
        p.contrast == 1.0 &&
        p.saturation == 1.0 &&
        (p.sharpness - 0.35).abs() < 0.02) {
      return CardEditPreset.auto;
    }
    if (!p.autoEnhance &&
        p.brightness == 0.0 &&
        p.contrast == 1.0 &&
        p.saturation == 1.0 &&
        p.sharpness == 0.0) {
      return CardEditPreset.original;
    }
    return null;
  }

  Future<void> _rebuildPreview({required bool rewarp}) async {
    final gen = ++_renderGen;
    if (mounted) setState(() => _rendering = true);

    Uint8List? base = _warpedBaseBytes;
    if (rewarp || _quadDirty || base == null) {
      base = await CardImageProcessor.warpPreviewBaseBytes(
        widget.rawSourceBytes,
        quad: _quad,
        maxWidth: 820,
      );
      if (!mounted || gen != _renderGen) return;
      _warpedBaseBytes = base;
      _quadDirty = false;
    }

    final rendered = await CardImageProcessor.renderPreviewBytes(
      base,
      params: _params,
    );
    if (!mounted || gen != _renderGen) return;
    setState(() {
      _previewBytes = rendered;
      _rendering = false;
    });
  }

  Future<void> _autoDetectQuad() async {
    setState(() => _rendering = true);
    final det = await CardImageProcessor.detectCardFromBytes(
      widget.rawSourceBytes,
      fromCameraGuide: false,
    );
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() {
      _quad = det.quad;
      _quadDirty = true;
    });
    await _rebuildPreview(rewarp: true);
    if (mounted) {
      context.showToast(
        det.detectedAutomatically
            ? 'Card corners detected automatically'
            : 'Adjusted to standard card frame',
        status: UiStatus.info,
      );
    }
  }

  void _applyPreset(CardEditPreset preset) {
    HapticFeedback.selectionClick();
    setState(() {
      _activePreset = preset;
      _params = CardEditParams.forPreset(
        preset,
        rotationTurns: _params.rotationTurns,
      );
    });
    unawaited(_rebuildPreview(rewarp: false));
  }

  void _rotate90() {
    HapticFeedback.selectionClick();
    setState(() {
      _params = _params.copyWith(rotationTurns: (_params.rotationTurns + 1) % 4);
    });
    unawaited(_rebuildPreview(rewarp: false));
  }

  Future<void> _commit({required bool rescanDetails}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final finalBytes = await CardImageProcessor.renderCardBytes(
        widget.rawSourceBytes,
        quad: _quad,
        params: _params,
        maxOutputWidth: 1400,
        jpegQuality: 90,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        EditedCardPhotoResult(
          photoBytes: finalBytes,
          rawSourceBytes: widget.rawSourceBytes,
          quad: _quad,
          params: _params,
          rescanDetails: rescanDetails,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        context.showToast('Could not process photo.', status: UiStatus.danger);
      }
    }
  }

  @override
  void dispose() {
    _sourceUiImage?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;

    return Scaffold(
      backgroundColor: const Color(0xFF0E0F12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0F12),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.rotate_90_degrees_cw_rounded),
            tooltip: 'Rotate 90°',
            onPressed: _rotate90,
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _activePreset = CardEditPreset.auto;
                _params = CardEditParams.autoDefaults;
                _quadDirty = true;
              });
              unawaited(_autoDetectQuad());
            },
            child: const Text(
              'Auto Reset',
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Mode Switcher: Adjust vs Perspective Crop
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1E24),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _TabPill(
                      icon: Icons.tune_rounded,
                      label: 'Enhance & Color',
                      selected: _tab == _EditorTab.adjust,
                      onTap: () {
                        if (_tab != _EditorTab.adjust) {
                          setState(() => _tab = _EditorTab.adjust);
                          if (_quadDirty) unawaited(_rebuildPreview(rewarp: true));
                        }
                      },
                    ),
                    _TabPill(
                      icon: Icons.crop_free_rounded,
                      label: 'Perspective Crop',
                      selected: _tab == _EditorTab.crop,
                      onTap: () => setState(() => _tab = _EditorTab.crop),
                    ),
                  ],
                ),
              ),
            ),

            // Main Canvas Area
            Expanded(
              child: _tab == _EditorTab.crop
                  ? _PerspectiveCropCanvas(
                      image: _sourceUiImage,
                      quad: _quad,
                      onChanged: (next) {
                        setState(() {
                          _quad = next;
                          _quadDirty = true;
                        });
                      },
                    )
                  : _buildAdjustPreview(),
            ),

            // Bottom Controls Panel
            Container(
              decoration: const BoxDecoration(
                color: Color(0xFF16181D),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_tab == _EditorTab.crop)
                    _buildCropToolbar(text)
                  else
                    _buildAdjustControls(colors, text),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (widget.allowRescan) ...[
                        Expanded(
                          child: UiButton(
                            'Apply Photo',
                            variant: UiButtonVariant.secondary,
                            size: UiSize.md,
                            loading: _saving,
                            onPressed: _saving
                                ? null
                                : () => _commit(rescanDetails: false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: UiButton(
                            'Apply & Read',
                            icon: Icons.document_scanner_rounded,
                            size: UiSize.md,
                            loading: _saving,
                            onPressed: _saving
                                ? null
                                : () => _commit(rescanDetails: true),
                          ),
                        ),
                      ] else
                        Expanded(
                          child: UiButton(
                            'Save Edited Photo',
                            icon: Icons.check_rounded,
                            size: UiSize.lg,
                            loading: _saving,
                            onPressed: _saving
                                ? null
                                : () => _commit(rescanDetails: false),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdjustPreview() {
    final displayBytes =
        _comparingOriginal ? (_warpedBaseBytes ?? _previewBytes) : _previewBytes;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (displayBytes != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.memory(
                  displayBytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              )
            else
              const UiSpinner(size: 32, color: Colors.white),
            if (_rendering)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    shape: BoxShape.circle,
                  ),
                  child: const UiSpinner(size: 16, color: Colors.white),
                ),
              ),
            if (_warpedBaseBytes != null)
              Positioned(
                bottom: 10,
                right: 10,
                child: GestureDetector(
                  onTapDown: (_) => setState(() => _comparingOriginal = true),
                  onTapUp: (_) => setState(() => _comparingOriginal = false),
                  onTapCancel: () => setState(() => _comparingOriginal = false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _comparingOriginal
                          ? Colors.white
                          : Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.compare_rounded,
                          size: 14,
                          color: _comparingOriginal ? Colors.black : Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _comparingOriginal ? 'Original' : 'Hold to compare',
                          style: TextStyle(
                            color: _comparingOriginal ? Colors.black : Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCropToolbar(TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Drag the 4 corner handles onto the card corners to straighten perspective.',
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _DarkActionChip(
                icon: Icons.auto_fix_high_rounded,
                label: 'Auto Detect',
                onTap: _autoDetectQuad,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DarkActionChip(
                icon: Icons.fullscreen_rounded,
                label: 'Full Frame',
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _quad = CardQuad.full;
                    _quadDirty = true;
                  });
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DarkActionChip(
                icon: Icons.check_circle_outline_rounded,
                label: 'Preview',
                onTap: () {
                  setState(() => _tab = _EditorTab.adjust);
                  unawaited(_rebuildPreview(rewarp: true));
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAdjustControls(UiColors colors, TextTheme text) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 280),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Presets row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final preset in CardEditPreset.values) ...[
                    _PresetChip(
                      label: preset.label,
                      selected: _activePreset == preset,
                      onTap: () => _applyPreset(preset),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Auto Enhance switch
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: Color(0xFF8AB4F8),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Auto Enhance',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Auto white balance, exposure, contrast & saturation',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _params.autoEnhance,
                  activeThumbColor: const Color(0xFF8AB4F8),
                  onChanged: (v) {
                    setState(() {
                      _activePreset = null;
                      _params = _params.copyWith(autoEnhance: v);
                    });
                    unawaited(_rebuildPreview(rewarp: false));
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),

            _EditorSlider(
              label: 'Brightness',
              valueLabel:
                  '${_params.brightness >= 0 ? "+" : ""}${(_params.brightness * 100).round()}%',
              value: _params.brightness,
              min: -0.40,
              max: 0.40,
              onChanged: (v) => setState(() {
                _activePreset = null;
                _params = _params.copyWith(brightness: v);
              }),
              onChangeEnd: (_) => unawaited(_rebuildPreview(rewarp: false)),
            ),
            _EditorSlider(
              label: 'Contrast',
              valueLabel: '${(_params.contrast * 100).round()}%',
              value: _params.contrast,
              min: 0.65,
              max: 1.80,
              onChanged: (v) => setState(() {
                _activePreset = null;
                _params = _params.copyWith(contrast: v);
              }),
              onChangeEnd: (_) => unawaited(_rebuildPreview(rewarp: false)),
            ),
            _EditorSlider(
              label: 'Saturation',
              valueLabel: '${(_params.saturation * 100).round()}%',
              value: _params.saturation,
              min: 0.0,
              max: 1.80,
              onChanged: (v) => setState(() {
                _activePreset = null;
                _params = _params.copyWith(saturation: v);
              }),
              onChangeEnd: (_) => unawaited(_rebuildPreview(rewarp: false)),
            ),
            _EditorSlider(
              label: 'Sharpness',
              valueLabel: '${(_params.sharpness * 100).round()}%',
              value: _params.sharpness,
              min: 0.0,
              max: 1.0,
              onChanged: (v) => setState(() {
                _activePreset = null;
                _params = _params.copyWith(sharpness: v);
              }),
              onChangeEnd: (_) => unawaited(_rebuildPreview(rewarp: false)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PerspectiveCropCanvas extends StatefulWidget {
  const _PerspectiveCropCanvas({
    required this.image,
    required this.quad,
    required this.onChanged,
  });

  final ui.Image? image;
  final CardQuad quad;
  final ValueChanged<CardQuad> onChanged;

  @override
  State<_PerspectiveCropCanvas> createState() => _PerspectiveCropCanvasState();
}

class _PerspectiveCropCanvasState extends State<_PerspectiveCropCanvas> {
  int? _draggingIndex;

  Rect _fittedImageRect(Size box, ui.Image image) {
    final imgW = image.width.toDouble();
    final imgH = image.height.toDouble();
    const pad = 20.0;
    final availW = math.max(1.0, box.width - pad * 2);
    final availH = math.max(1.0, box.height - pad * 2);
    final scale = math.min(availW / imgW, availH / imgH);
    final drawW = imgW * scale;
    final drawH = imgH * scale;
    final left = (box.width - drawW) / 2;
    final top = (box.height - drawH) / 2;
    return Rect.fromLTWH(left, top, drawW, drawH);
  }

  Offset _toScreen(CardPoint p, Rect imgRect) => Offset(
        imgRect.left + p.x * imgRect.width,
        imgRect.top + p.y * imgRect.height,
      );

  CardPoint _toNormalized(Offset pos, Rect imgRect) => CardPoint(
        ((pos.dx - imgRect.left) / imgRect.width).clamp(0.0, 1.0),
        ((pos.dy - imgRect.top) / imgRect.height).clamp(0.0, 1.0),
      );

  void _onPanStart(DragStartDetails details, Rect imgRect) {
    final pts = widget.quad.points;
    var bestIdx = -1;
    var bestDist = 52.0; // generous 52dp touch radius
    for (var i = 0; i < 4; i++) {
      final d = (_toScreen(pts[i], imgRect) - details.localPosition).distance;
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    if (bestIdx >= 0) {
      HapticFeedback.selectionClick();
      setState(() => _draggingIndex = bestIdx);
    }
  }

  void _onPanUpdate(DragUpdateDetails details, Rect imgRect) {
    final idx = _draggingIndex;
    if (idx == null) return;
    final nextPt = _toNormalized(details.localPosition, imgRect);
    final candidate = switch (idx) {
      0 => widget.quad.copyWith(tl: nextPt),
      1 => widget.quad.copyWith(tr: nextPt),
      2 => widget.quad.copyWith(br: nextPt),
      _ => widget.quad.copyWith(bl: nextPt),
    };
    if (candidate.isConvex && candidate.area >= 0.03) {
      widget.onChanged(candidate);
    }
  }

  void _onPanEnd(DragEndDetails _) {
    if (_draggingIndex != null) {
      setState(() => _draggingIndex = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = widget.image;
    if (img == null) {
      return const Center(child: UiSpinner(size: 32, color: Colors.white));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final box = Size(constraints.maxWidth, constraints.maxHeight);
        final imgRect = _fittedImageRect(box, img);
        final activeIdx = _draggingIndex;
        final activePt = activeIdx != null ? widget.quad.points[activeIdx] : null;
        // Place magnifier loupe on the opposite side of the dragged corner so finger never blocks it.
        final loupeOnRight = activePt != null && activePt.x < 0.5;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => _onPanStart(d, imgRect),
          onPanUpdate: (d) => _onPanUpdate(d, imgRect),
          onPanEnd: _onPanEnd,
          onPanCancel: () => setState(() => _draggingIndex = null),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _QuadOverlayPainter(
                  image: img,
                  imageRect: imgRect,
                  quad: widget.quad,
                  activeIndex: activeIdx,
                ),
              ),
              if (activePt != null)
                Positioned(
                  top: 14,
                  left: loupeOnRight ? null : 16,
                  right: loupeOnRight ? 16 : null,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CustomPaint(
                      painter: _LoupePainter(
                        image: img,
                        focalPoint: activePt,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _QuadOverlayPainter extends CustomPainter {
  const _QuadOverlayPainter({
    required this.image,
    required this.imageRect,
    required this.quad,
    required this.activeIndex,
  });

  final ui.Image image;
  final Rect imageRect;
  final CardQuad quad;
  final int? activeIndex;

  Offset _pt(CardPoint p) => Offset(
        imageRect.left + p.x * imageRect.width,
        imageRect.top + p.y * imageRect.height,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final srcRect = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(
      image,
      srcRect,
      imageRect,
      Paint()..filterQuality = FilterQuality.medium,
    );

    final tl = _pt(quad.tl);
    final tr = _pt(quad.tr);
    final br = _pt(quad.br);
    final bl = _pt(quad.bl);

    final quadPath = Path()
      ..moveTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(bl.dx, bl.dy)
      ..close();

    // Darken area outside the detected/manual quad.
    final scrim = Path()
      ..addRect(imageRect)
      ..addPath(quadPath, Offset.zero)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.58),
    );

    // Subtle rule-of-thirds perspective grid lines inside the quad.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.30)
      ..strokeWidth = 1.0;
    for (final t in const [1 / 3, 2 / 3]) {
      canvas.drawLine(
        Offset.lerp(tl, tr, t)!,
        Offset.lerp(bl, br, t)!,
        gridPaint,
      );
      canvas.drawLine(
        Offset.lerp(tl, bl, t)!,
        Offset.lerp(tr, br, t)!,
        gridPaint,
      );
    }

    // Crisp quad border.
    canvas.drawPath(
      quadPath,
      Paint()
        ..color = const Color(0xFF4C9AFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // 4 draggable corner handles.
    final handles = [tl, tr, br, bl];
    for (var i = 0; i < 4; i++) {
      final c = handles[i];
      final isActive = i == activeIndex;
      final r = isActive ? 15.0 : 12.0;

      canvas.drawCircle(
        c,
        r + 3,
        Paint()..color = Colors.black.withValues(alpha: 0.45),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = isActive ? const Color(0xFF4C9AFF) : Colors.white
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = isActive ? Colors.white : const Color(0xFF4C9AFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _QuadOverlayPainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.imageRect != imageRect ||
      oldDelegate.quad != quad ||
      oldDelegate.activeIndex != activeIndex;
}

class _LoupePainter extends CustomPainter {
  const _LoupePainter({required this.image, required this.focalPoint});

  final ui.Image image;
  final CardPoint focalPoint;

  @override
  void paint(Canvas canvas, Size size) {
    final fx = focalPoint.x * image.width;
    final fy = focalPoint.y * image.height;
    final halfSpan = math.min(image.width, image.height) * 0.11;
    final src = Rect.fromCenter(
      center: Offset(fx, fy),
      width: halfSpan * 2,
      height: halfSpan * 2,
    );
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    canvas.drawImageRect(
      image,
      src,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );

    final cx = size.width / 2;
    final cy = size.height / 2;
    final cross = Paint()
      ..color = const Color(0xFF4C9AFF)
      ..strokeWidth = 1.6;
    canvas.drawLine(Offset(cx - 12, cy), Offset(cx + 12, cy), cross);
    canvas.drawLine(Offset(cx, cy - 12), Offset(cx, cy + 12), cross);
    canvas.drawCircle(
      Offset(cx, cy),
      3,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _LoupePainter oldDelegate) =>
      oldDelegate.focalPoint != focalPoint || oldDelegate.image != image;
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.black : Colors.white70,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.black : Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF8AB4F8) : const Color(0xFF252830),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.white70,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _DarkActionChip extends StatelessWidget {
  const _DarkActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF252830),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorSlider extends StatelessWidget {
  const _EditorSlider({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              valueLabel,
              style: const TextStyle(
                color: Color(0xFF8AB4F8),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
            activeTrackColor: const Color(0xFF8AB4F8),
            inactiveTrackColor: Colors.white24,
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ],
    );
  }
}
