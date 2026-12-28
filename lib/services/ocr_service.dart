import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;

import '../core/card_model.dart';
import '../core/card_ocr.dart';

class CapturedCardScan {
  const CapturedCardScan({
    required this.photoBytes,
    required this.parsed,
  });

  final Uint8List photoBytes;
  final CardScanResult parsed;
}

class _PreparedCardImages {
  const _PreparedCardImages({
    required this.displayJpeg,
    required this.ocrJpeg,
  });

  final Uint8List displayJpeg;
  final Uint8List ocrJpeg;
}

/// Runs on-device ML Kit text recognition (with horizontal row reconstruction
/// and multi-orientation fallback) + off-main-isolate card-edge detection,
/// cropping, and image optimization.
class OcrService {
  OcrService() : _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  final TextRecognizer _recognizer;

  Future<CapturedCardScan> processImageFile(
    String imagePath, {
    CardKind? hintKind,
    bool isBackSide = false,
    bool cropToCardRatio = true,
    bool fromCameraGuide = true,
  }) async {
    final rawBytes = await File(imagePath).readAsBytes();
    try {
      await File(imagePath).delete();
    } catch (_) {}

    // 1. Detect card edges, crop to physical card boundary, and prepare both a
    // studio-clean display JPEG and a high-contrast OCR JPEG off the UI isolate.
    final prepared = await Isolate.run(
      () => _prepareCardImages(
        rawBytes,
        detectEdgesAndCrop: cropToCardRatio,
        fromCameraGuide: fromCameraGuide,
      ),
    );

    var bestDisplayBytes = prepared.displayJpeg;
    var bestParsed = const CardScanResult(kind: CardKind.payment);

    // 2. Run ML Kit OCR on the cropped horizontal card first; if no card/ID
    // number is found (e.g. horizontal card photographed sideways at 90°/270°/180°),
    // automatically probe rotated orientations and rotate the saved card photo to match!
    for (final angle in const [0, 90, 270, 180]) {
      final ocrBytes = angle == 0
          ? prepared.ocrJpeg
          : await Isolate.run(() => _rotateJpeg(prepared.ocrJpeg, angle));
      final combinedText = await _recognizeBytes(ocrBytes);
      if (combinedText.trim().isEmpty) continue;

      final candidate = CardOcrParser.parse(
        combinedText,
        hintKind: hintKind,
        isBackSide: isBackSide,
      );

      final hasPrimaryField = isBackSide ? candidate.cvv.isNotEmpty : candidate.number.isNotEmpty;
      if (angle == 0 || _scoreScan(candidate, isBackSide) > _scoreScan(bestParsed, isBackSide)) {
        bestParsed = candidate;
        if (angle != 0) {
          bestDisplayBytes = await Isolate.run(() => _rotateJpeg(prepared.displayJpeg, angle));
        }
      }
      if (hasPrimaryField) break;
    }

    return CapturedCardScan(photoBytes: bestDisplayBytes, parsed: bestParsed);
  }

  Future<Uint8List> optimizeOnly(
    String imagePath, {
    bool cropToCardRatio = true,
    bool fromCameraGuide = false,
  }) async {
    final rawBytes = await File(imagePath).readAsBytes();
    try {
      await File(imagePath).delete();
    } catch (_) {}
    final prepared = await Isolate.run(
      () => _prepareCardImages(
        rawBytes,
        detectEdgesAndCrop: cropToCardRatio,
        fromCameraGuide: fromCameraGuide,
      ),
    );
    return prepared.displayJpeg;
  }

  Future<String> _recognizeBytes(Uint8List jpegBytes) async {
    final tmp = File(
      '${Directory.systemTemp.path}/cw_ocr_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    try {
      await tmp.writeAsBytes(jpegBytes, flush: true);
      final recognized = await _recognizer.processImage(InputImage.fromFilePath(tmp.path));
      final horizontalText = _reconstructHorizontalLines(recognized);
      if (horizontalText.isEmpty) return recognized.text;
      if (recognized.text.isEmpty) return horizontalText;
      // Provide both horizontal Y-row reconstructed text and block-order text
      // so both horizontal 4-4-4-4 cards and vertically stacked cards parse reliably.
      return '$horizontalText\n${recognized.text}';
    } catch (_) {
      return '';
    } finally {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    }
  }

  /// Groups ML Kit [TextLine]s that lie on the same horizontal row (within 60%
  /// of line height) and sorts them left-to-right. Fixes horizontal credit cards
  /// where wide gaps between 4-digit embossed blocks split them across blocks.
  static String _reconstructHorizontalLines(RecognizedText recognized) {
    final allLines = <TextLine>[
      for (final b in recognized.blocks) ...b.lines,
    ];
    if (allLines.isEmpty) return '';

    allLines.sort((a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy));

    final rows = <List<TextLine>>[];
    for (final line in allLines) {
      final box = line.boundingBox;
      if (box.isEmpty) continue;
      final cy = box.center.dy;
      final h = math.max(8.0, box.height);

      List<TextLine>? matchedRow;
      for (final row in rows) {
        final rowCy = row.fold<double>(0, (s, l) => s + l.boundingBox.center.dy) / row.length;
        final rowH = row.fold<double>(0, (s, l) => s + l.boundingBox.height) / row.length;
        if ((cy - rowCy).abs() <= math.max(h, rowH) * 0.62) {
          matchedRow = row;
          break;
        }
      }
      if (matchedRow != null) {
        matchedRow.add(line);
      } else {
        rows.add([line]);
      }
    }

    final buf = StringBuffer();
    for (final row in rows) {
      row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
      buf.writeln(row.map((l) => l.text.trim()).where((t) => t.isNotEmpty).join(' '));
    }
    return buf.toString().trim();
  }

  static int _scoreScan(CardScanResult r, bool isBackSide) {
    if (isBackSide) return r.cvv.isNotEmpty ? 10 : 0;
    var score = 0;
    if (r.number.isNotEmpty) {
      score += 50;
      if (r.kind == CardKind.payment && CardOcrParser.luhnValid(r.number)) score += 40;
    }
    if (r.expiry.isNotEmpty) score += 15;
    if (r.holderName.isNotEmpty) score += 15;
    if (r.bankId != 'generic') score += 10;
    return score;
  }

  Future<void> dispose() => _recognizer.close();

  static _PreparedCardImages _prepareCardImages(
    Uint8List rawBytes, {
    required bool detectEdgesAndCrop,
    required bool fromCameraGuide,
  }) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return _PreparedCardImages(displayJpeg: rawBytes, ocrJpeg: rawBytes);
    }
    var current = img.bakeOrientation(decoded);

    if (detectEdgesAndCrop) {
      current = detectAndCropCardEdges(current, fromCameraGuide: fromCameraGuide);
    }

    if (current.width > 1400) {
      current = img.copyResize(current, width: 1400, interpolation: img.Interpolation.linear);
    }

    // Gentle polish for visual card face so colors & text stay crisp.
    final polished = img.adjustColor(current.clone(), contrast: 1.05, saturation: 1.03);
    final displayJpeg = Uint8List.fromList(img.encodeJpg(polished, quality: 88));

    // High-contrast monochrome copy helps ML Kit read low-contrast metallic/embossed digits.
    final ocrImg = img.adjustColor(img.grayscale(current.clone()), contrast: 1.34);
    final ocrJpeg = Uint8List.fromList(img.encodeJpg(ocrImg, quality: 88));

    return _PreparedCardImages(displayJpeg: displayJpeg, ocrJpeg: ocrJpeg);
  }

  static Uint8List _rotateJpeg(Uint8List jpegBytes, int angleDegrees) {
    final decoded = img.decodeImage(jpegBytes);
    if (decoded == null) return jpegBytes;
    final rotated = img.copyRotate(decoded, angle: angleDegrees);
    // If rotated 90/270 into horizontal landscape, re-crop card edges cleanly.
    final refined = (angleDegrees == 90 || angleDegrees == 270)
        ? detectAndCropCardEdges(rotated, fromCameraGuide: false)
        : rotated;
    return Uint8List.fromList(img.encodeJpg(refined, quality: 88));
  }

  /// Pure-Dart card boundary detector & aspect-aligned cropper (ISO/IEC 7810 1.586:1).
  ///
  /// 1. When [fromCameraGuide] is true, starts from the camera overlay cutout region
  ///    (`center = (w/2, h*0.46)`, `width = w*0.88`, `height = width/1.586` + 8% margin).
  /// 2. Projects horizontal and vertical luminance gradients across the 4 border bands
  ///    to snap onto the physical card's outer edges and trim surrounding background.
  static img.Image detectAndCropCardEdges(
    img.Image src, {
    required bool fromCameraGuide,
  }) {
    const cardRatio = 1.586;
    var work = src;

    if (fromCameraGuide && work.height > work.width) {
      // Match _CardFramePainter's exact guide position (centerY = 0.46 * h, width = 0.88 * w).
      final guideW = work.width * 0.88;
      final guideH = guideW / cardRatio;
      final padX = guideW * 0.07;
      final padY = guideH * 0.09;
      final cx = work.width * 0.5;
      final cy = work.height * 0.46;
      final left = (cx - guideW / 2 - padX).round().clamp(0, work.width - 2);
      final top = (cy - guideH / 2 - padY).round().clamp(0, work.height - 2);
      final right = (cx + guideW / 2 + padX).round().clamp(left + 2, work.width);
      final bottom = (cy + guideH / 2 + padY).round().clamp(top + 2, work.height);
      work = img.copyCrop(work, x: left, y: top, width: right - left, height: bottom - top);
    } else if (!fromCameraGuide && work.height > work.width * 1.22) {
      // Portrait gallery photo of a horizontal card tilted 90°: check if rotating makes card fit.
      work = img.copyRotate(work, angle: 90);
    }

    if (work.width < 64 || work.height < 64) return work;

    // Downsample luminance buffer (~320px wide) for fast 1D gradient edge projection.
    final scale = work.width > 320 ? 320.0 / work.width : 1.0;
    final smallW = math.max(48, (work.width * scale).round());
    final smallH = math.max(32, (work.height * scale).round());
    final small = scale < 1.0
        ? img.copyResize(work, width: smallW, height: smallH, interpolation: img.Interpolation.average)
        : work;

    final luma = Float32List(smallW * smallH);
    for (var y = 0; y < smallH; y++) {
      for (var x = 0; x < smallW; x++) {
        final p = small.getPixel(x, y);
        luma[y * smallW + x] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
      }
    }

    // Horizontal edge energy per row (for top and bottom card borders).
    final rowGrad = Float32List(smallH);
    final xStart = (smallW * 0.12).round();
    final xEnd = (smallW * 0.88).round();
    final xSpan = math.max(1, xEnd - xStart);
    for (var y = 1; y < smallH - 1; y++) {
      var sum = 0.0;
      final rowAbove = (y - 1) * smallW;
      final rowBelow = (y + 1) * smallW;
      for (var x = xStart; x < xEnd; x++) {
        sum += (luma[rowBelow + x] - luma[rowAbove + x]).abs();
      }
      rowGrad[y] = sum / xSpan;
    }

    // Vertical edge energy per column (for left and right card borders).
    final colGrad = Float32List(smallW);
    final yStart = (smallH * 0.12).round();
    final yEnd = (smallH * 0.88).round();
    final ySpan = math.max(1, yEnd - yStart);
    for (var x = 1; x < smallW - 1; x++) {
      var sum = 0.0;
      for (var y = yStart; y < yEnd; y++) {
        final base = y * smallW;
        sum += (luma[base + x + 1] - luma[base + x - 1]).abs();
      }
      colGrad[x] = sum / ySpan;
    }

    int? findStrongPeak(Float32List profile, int start, int end, {required bool preferOuter}) {
      if (end <= start + 2) return null;
      final slice = <double>[for (var i = start; i <= end; i++) profile[i]]..sort();
      final median = slice[slice.length ~/ 2];
      var maxVal = 0.0;
      var maxIdx = start;
      for (var i = start; i <= end; i++) {
        if (profile[i] > maxVal) {
          maxVal = profile[i];
          maxIdx = i;
        }
      }
      // Require distinct edge contrast above background noise.
      if (maxVal < math.max(10.0, median * 1.65)) return null;
      final threshold = maxVal * 0.72;
      if (preferOuter) {
        // Outer side towards `start` (top or left) vs towards `end` (bottom or right).
        return maxIdx;
      }
      for (var i = end; i >= start; i--) {
        if (profile[i] >= threshold) return i;
      }
      return maxIdx;
    }

    final topPeak = findStrongPeak(
      rowGrad,
      1,
      (smallH * 0.30).round().clamp(2, smallH - 2),
      preferOuter: true,
    );
    final bottomPeak = findStrongPeak(
      rowGrad,
      (smallH * 0.70).round().clamp(1, smallH - 3),
      smallH - 2,
      preferOuter: false,
    );
    final leftPeak = findStrongPeak(
      colGrad,
      1,
      (smallW * 0.30).round().clamp(2, smallW - 2),
      preferOuter: true,
    );
    final rightPeak = findStrongPeak(
      colGrad,
      (smallW * 0.70).round().clamp(1, smallW - 3),
      smallW - 2,
      preferOuter: false,
    );

    var cropLeft = leftPeak != null ? (leftPeak / scale).round() : 0;
    var cropRight = rightPeak != null ? (rightPeak / scale).round() : work.width;
    var cropTop = topPeak != null ? (topPeak / scale).round() : 0;
    var cropBottom = bottomPeak != null ? (bottomPeak / scale).round() : work.height;

    final detectedEdges =
        (topPeak != null ? 1 : 0) +
        (bottomPeak != null ? 1 : 0) +
        (leftPeak != null ? 1 : 0) +
        (rightPeak != null ? 1 : 0);

    if (detectedEdges < 2) {
      // Fallback: trim camera guide margin or center-crop cleanly to 1.586:1.
      if (fromCameraGuide) {
        final targetW = (work.width * 0.88).round().clamp(1, work.width);
        final targetH = (targetW / cardRatio).round().clamp(1, work.height);
        cropLeft = ((work.width - targetW) / 2).round();
        cropTop = ((work.height - targetH) / 2).round();
        cropRight = cropLeft + targetW;
        cropBottom = cropTop + targetH;
      } else {
        final curRatio = work.width / work.height;
        if ((curRatio - cardRatio).abs() <= 0.22) {
          return work;
        }
        if (curRatio > cardRatio) {
          final targetW = (work.height * cardRatio).round().clamp(1, work.width);
          cropLeft = ((work.width - targetW) / 2).round();
          cropRight = cropLeft + targetW;
          cropTop = 0;
          cropBottom = work.height;
        } else {
          final targetH = (work.width / cardRatio).round().clamp(1, work.height);
          cropTop = ((work.height - targetH) / 2).round();
          cropBottom = cropTop + targetH;
          cropLeft = 0;
          cropRight = work.width;
        }
      }
    } else {
      // Harmonize detected box towards card aspect ratio [1.45 .. 1.68] if 1 side was missed.
      var w = (cropRight - cropLeft).clamp(1, work.width);
      var h = (cropBottom - cropTop).clamp(1, work.height);
      final r = w / h;
      if (r > 1.72) {
        final targetW = (h * cardRatio).round().clamp(1, work.width);
        if (leftPeak == null && rightPeak != null) {
          cropLeft = (cropRight - targetW).clamp(0, cropRight - 1);
        } else if (rightPeak == null && leftPeak != null) {
          cropRight = (cropLeft + targetW).clamp(cropLeft + 1, work.width);
        } else {
          final cx = (cropLeft + cropRight) ~/ 2;
          cropLeft = (cx - targetW ~/ 2).clamp(0, work.width - 1);
          cropRight = (cropLeft + targetW).clamp(cropLeft + 1, work.width);
        }
      } else if (r < 1.42) {
        final targetH = (w / cardRatio).round().clamp(1, work.height);
        if (topPeak == null && bottomPeak != null) {
          cropTop = (cropBottom - targetH).clamp(0, cropBottom - 1);
        } else if (bottomPeak == null && topPeak != null) {
          cropBottom = (cropTop + targetH).clamp(cropTop + 1, work.height);
        } else {
          final cy = (cropTop + cropBottom) ~/ 2;
          cropTop = (cy - targetH ~/ 2).clamp(0, work.height - 1);
          cropBottom = (cropTop + targetH).clamp(cropTop + 1, work.height);
        }
      }
    }

    final finalX = cropLeft.clamp(0, work.width - 2);
    final finalY = cropTop.clamp(0, work.height - 2);
    final finalW = (cropRight - finalX).clamp(2, work.width - finalX);
    final finalH = (cropBottom - finalY).clamp(2, work.height - finalY);
    return img.copyCrop(work, x: finalX, y: finalY, width: finalW, height: finalH);
  }
}
