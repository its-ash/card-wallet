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
    this.isBackSide = false,
  });

  final Uint8List photoBytes;
  final CardScanResult parsed;
  final bool isBackSide;
}

class _PreparedCardImages {
  const _PreparedCardImages({
    required this.displayJpeg,
    required this.ocrPrimaryJpeg,
    required this.ocrInvertedJpeg,
  });

  final Uint8List displayJpeg;
  final Uint8List ocrPrimaryJpeg;
  final Uint8List ocrInvertedJpeg;
}

/// Runs on-device ML Kit text recognition (with horizontal row reconstruction,
/// dual high-contrast/dark-card OCR passes, and multi-orientation fallback) +
/// off-main-isolate card-edge cropping and adaptive brightness/contrast enhancement.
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
    return processImageBytes(
      rawBytes,
      hintKind: hintKind,
      isBackSide: isBackSide,
      cropToCardRatio: cropToCardRatio,
      fromCameraGuide: fromCameraGuide,
    );
  }

  /// Processes raw image bytes: detects & crops card edges, boosts brightness
  /// and contrast automatically, and runs multi-orientation ML Kit OCR.
  Future<CapturedCardScan> processImageBytes(
    Uint8List rawBytes, {
    CardKind? hintKind,
    bool isBackSide = false,
    bool cropToCardRatio = true,
    bool fromCameraGuide = false,
    double brightnessDelta = 0.0,
    double contrastFactor = 1.0,
    bool autoLevels = true,
  }) async {
    final prepared = await Isolate.run(
      () => _prepareCardImages(
        rawBytes,
        detectEdgesAndCrop: cropToCardRatio,
        fromCameraGuide: fromCameraGuide,
        brightnessDelta: brightnessDelta,
        contrastFactor: contrastFactor,
        autoLevels: autoLevels,
      ),
    );

    var bestDisplayBytes = prepared.displayJpeg;
    var bestParsed = CardScanResult(kind: hintKind ?? CardKind.payment);

    for (final angle in const [0, 90, 270, 180]) {
      final ocrPrimary = angle == 0
          ? prepared.ocrPrimaryJpeg
          : await Isolate.run(() => _rotateJpeg(prepared.ocrPrimaryJpeg, angle));
      var combinedText = await _recognizeBytes(ocrPrimary);

      var candidate = combinedText.trim().isEmpty
          ? CardScanResult(kind: hintKind ?? CardKind.payment)
          : CardOcrParser.parse(
              combinedText,
              hintKind: hintKind,
              isBackSide: isBackSide,
            );

      // If primary high-contrast pass missed the card number (common on dark
      // metallic/matte black cards with silver back-side numbers), run the
      // brightened inverted-contrast pass at angle 0 or winning orientation.
      if (candidate.number.isEmpty && (angle == 0 || combinedText.isNotEmpty)) {
        final ocrInv = angle == 0
            ? prepared.ocrInvertedJpeg
            : await Isolate.run(() => _rotateJpeg(prepared.ocrInvertedJpeg, angle));
        final invText = await _recognizeBytes(ocrInv);
        if (invText.trim().isNotEmpty) {
          final mergedText = '$combinedText\n$invText'.trim();
          final mergedCandidate = CardOcrParser.parse(
            mergedText,
            hintKind: hintKind,
            isBackSide: isBackSide,
          );
          if (_scoreScan(mergedCandidate, isBackSide) >= _scoreScan(candidate, isBackSide)) {
            candidate = mergedCandidate;
            combinedText = mergedText;
          }
        }
      }

      if (combinedText.trim().isEmpty) continue;

      if (angle == 0 || _scoreScan(candidate, isBackSide) > _scoreScan(bestParsed, isBackSide)) {
        bestParsed = candidate;
        if (angle != 0) {
          bestDisplayBytes = await Isolate.run(() => _rotateJpeg(prepared.displayJpeg, angle));
        }
      }

      // Stop probing rotations once we have a strong card/ID number (and CVV if back side).
      final satisfied = isBackSide
          ? (candidate.number.isNotEmpty && (candidate.cvv.isNotEmpty || candidate.kind != CardKind.payment))
          : candidate.number.isNotEmpty;
      if (satisfied) break;
    }

    return CapturedCardScan(
      photoBytes: bestDisplayBytes,
      parsed: bestParsed,
      isBackSide: isBackSide,
    );
  }

  /// Applies user-tuned brightness (`-0.5..+0.6`), contrast (`0.7..2.0`), and
  /// optional automatic histogram brightness/contrast optimization to an existing
  /// cropped card photo off the main isolate.
  static Future<Uint8List> adjustPhotoBytes(
    Uint8List baseBytes, {
    double brightnessDelta = 0.0,
    double contrastFactor = 1.0,
    bool autoLevels = true,
  }) {
    return Isolate.run(() {
      final decoded = img.decodeImage(baseBytes);
      if (decoded == null) return baseBytes;
      final enhanced = enhanceCardImage(
        decoded,
        brightnessDelta: brightnessDelta,
        contrastFactor: contrastFactor,
        autoLevels: autoLevels,
      );
      return Uint8List.fromList(img.encodeJpg(enhanced, quality: 90));
    });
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
      return '$horizontalText\n${recognized.text}';
    } catch (_) {
      return '';
    } finally {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    }
  }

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
    var score = 0;
    if (r.number.isNotEmpty) {
      score += 55;
      if (r.kind == CardKind.payment && CardOcrParser.luhnValid(r.number)) score += 40;
      if (r.kind == CardKind.aadhaar && CardOcrParser.verhoeffValid(r.number)) score += 40;
    }
    if (r.cvv.isNotEmpty) score += isBackSide ? 30 : 12;
    if (r.expiry.isNotEmpty) score += 16;
    if (r.holderName.isNotEmpty) score += 15;
    if (r.bankId != 'generic') score += 10;
    return score;
  }

  Future<void> dispose() => _recognizer.close();

  /// Adaptive brightness, histogram contrast stretch, gamma midtone lift, and
  /// crisp edge sharpening so dim indoor camera captures look vivid and legible.
  static img.Image enhanceCardImage(
    img.Image src, {
    double brightnessDelta = 0.0,
    double contrastFactor = 1.0,
    bool autoLevels = true,
  }) {
    final out = src.clone();
    final hist = Int32List(256);
    var total = 0;

    // Sample luminance across the inner 90% of the card to ignore corner rounded background.
    final x0 = (out.width * 0.05).round();
    final x1 = (out.width * 0.95).round();
    final y0 = (out.height * 0.05).round();
    final y1 = (out.height * 0.95).round();
    for (var y = y0; y < y1; y += 2) {
      for (var x = x0; x < x1; x += 2) {
        final p = out.getPixel(x, y);
        final l = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round().clamp(0, 255);
        hist[l]++;
        total++;
      }
    }

    var low = 0;
    var high = 255;
    var median = 128;
    if (autoLevels && total > 32) {
      final p3Target = (total * 0.03).round();
      final p50Target = (total * 0.50).round();
      final p97Target = (total * 0.97).round();
      var acc = 0;
      var gotLow = false;
      var gotMed = false;
      for (var i = 0; i < 256; i++) {
        acc += hist[i];
        if (!gotLow && acc >= p3Target) {
          low = i;
          gotLow = true;
        }
        if (!gotMed && acc >= p50Target) {
          median = i;
          gotMed = true;
        }
        if (acc >= p97Target) {
          high = i;
          break;
        }
      }
      // Keep natural black/white cards from over-stretching flat backgrounds:
      // limit shadow floor clip to <= 42 and highlight ceiling lift to >= 185.
      low = math.min(low, 42);
      high = math.max(high, 185);
      if (high - low < 70) {
        low = 0;
        high = 255;
      }
    }

    // Automatic midtone brightness lift when photo is dim (median < 138) + baseline contrast boost.
    double gamma = 1.0;
    if (autoLevels && median < 138) {
      final normMed = (median / 255.0).clamp(0.10, 0.54);
      // Lift dark captures toward target ~0.56 midtone brightness (capped smoothly at gamma 0.68).
      gamma = (math.log(0.56) / math.log(normMed)).clamp(0.68, 0.94);
    }

    final effectiveContrast = (autoLevels ? 1.16 : 1.0) * contrastFactor;
    final brightnessShift = brightnessDelta * 255.0 + (autoLevels ? 8.0 : 0.0);
    final span = math.max(1.0, (high - low).toDouble());

    // Precompute a 256-entry lookup table so per-channel pixel mapping runs in O(1) microseconds!
    final lut = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      var v = autoLevels ? ((i - low) / span).clamp(0.0, 1.0) : (i / 255.0);
      if (gamma != 1.0) {
        v = math.pow(v, gamma).toDouble();
      }
      var scaled = ((v - 0.5) * effectiveContrast + 0.5) * 255.0 + brightnessShift;
      lut[i] = scaled.round().clamp(0, 255);
    }

    for (final p in out) {
      p
        ..r = lut[p.r.toInt().clamp(0, 255)]
        ..g = lut[p.g.toInt().clamp(0, 255)]
        ..b = lut[p.b.toInt().clamp(0, 255)];
    }

    // Subtle crispness sharpen + slight color vibrance so embossed & printed digits stand out.
    final sharpened = img.convolution(
      out,
      filter: [
        0, -0.35, 0,
        -0.35, 2.4, -0.35,
        0, -0.35, 0,
      ],
      amount: 0.45,
    );
    return img.adjustColor(sharpened, saturation: 1.05);
  }

  static _PreparedCardImages _prepareCardImages(
    Uint8List rawBytes, {
    required bool detectEdgesAndCrop,
    required bool fromCameraGuide,
    double brightnessDelta = 0.0,
    double contrastFactor = 1.0,
    bool autoLevels = true,
  }) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return _PreparedCardImages(
        displayJpeg: rawBytes,
        ocrPrimaryJpeg: rawBytes,
        ocrInvertedJpeg: rawBytes,
      );
    }
    var current = img.bakeOrientation(decoded);

    if (detectEdgesAndCrop) {
      current = detectAndCropCardEdges(current, fromCameraGuide: fromCameraGuide);
    }

    if (current.width > 1400) {
      current = img.copyResize(current, width: 1400, interpolation: img.Interpolation.linear);
    }

    // 1. Bright, high-contrast, color-true enhanced card photo for wallet display.
    final enhanced = enhanceCardImage(
      current,
      brightnessDelta: brightnessDelta,
      contrastFactor: contrastFactor,
      autoLevels: autoLevels,
    );
    final displayJpeg = Uint8List.fromList(img.encodeJpg(enhanced, quality: 90));

    // 2. Primary OCR buffer: sharpened, high-contrast grayscale from the brightened card.
    final ocrGray = img.adjustColor(img.grayscale(enhanced.clone()), contrast: 1.38);
    final ocrPrimaryJpeg = Uint8List.fromList(img.encodeJpg(ocrGray, quality: 90));

    // 3. Dark-card / silver-digit OCR buffer: inverted + high-contrast grayscale
    // turns light silver/grey numbers on dark cards into dark ink on white paper.
    final ocrInv = img.invert(ocrGray.clone());
    final ocrInvertedJpeg = Uint8List.fromList(img.encodeJpg(ocrInv, quality: 88));

    return _PreparedCardImages(
      displayJpeg: displayJpeg,
      ocrPrimaryJpeg: ocrPrimaryJpeg,
      ocrInvertedJpeg: ocrInvertedJpeg,
    );
  }

  static Uint8List _rotateJpeg(Uint8List jpegBytes, int angleDegrees) {
    final decoded = img.decodeImage(jpegBytes);
    if (decoded == null) return jpegBytes;
    final rotated = img.copyRotate(decoded, angle: angleDegrees);
    final refined = (angleDegrees == 90 || angleDegrees == 270)
        ? detectAndCropCardEdges(rotated, fromCameraGuide: false)
        : rotated;
    return Uint8List.fromList(img.encodeJpg(refined, quality: 88));
  }

  static img.Image detectAndCropCardEdges(
    img.Image src, {
    required bool fromCameraGuide,
  }) {
    const cardRatio = 1.586;
    var work = src;

    if (fromCameraGuide && work.height > work.width) {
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
      work = img.copyRotate(work, angle: 90);
    }

    if (work.width < 64 || work.height < 64) return work;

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
      if (maxVal < math.max(10.0, median * 1.65)) return null;
      final threshold = maxVal * 0.72;
      if (preferOuter) {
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
