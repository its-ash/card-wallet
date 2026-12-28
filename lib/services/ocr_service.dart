import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;

import '../core/card_model.dart';
import '../core/card_ocr.dart';
import 'card_image_processor.dart';

class CapturedCardScan {
  const CapturedCardScan({
    required this.photoBytes,
    required this.parsed,
    this.isBackSide = false,
    this.rawSourceBytes,
    this.detectedQuad,
    this.editParams = CardEditParams.autoDefaults,
  });

  final Uint8List photoBytes;
  final CardScanResult parsed;
  final bool isBackSide;

  /// Uncropped, orientation-baked source photo so the user can manually adjust
  /// perspective crop corners or lighting at any time before saving.
  final Uint8List? rawSourceBytes;

  /// Auto-detected 4 perspective corners in normalized coordinates of [rawSourceBytes].
  final CardQuad? detectedQuad;

  /// Auto/manual enhancement parameters applied to produce [photoBytes].
  final CardEditParams editParams;
}

class _PreparedCardImages {
  const _PreparedCardImages({
    required this.bakedSourceJpeg,
    required this.detectedQuad,
    required this.displayJpeg,
    required this.ocrPrimaryJpeg,
    required this.ocrInvertedJpeg,
  });

  final Uint8List bakedSourceJpeg;
  final CardQuad detectedQuad;
  final Uint8List displayJpeg;
  final Uint8List ocrPrimaryJpeg;
  final Uint8List ocrInvertedJpeg;
}

/// Runs on-device ML Kit text recognition (with horizontal row reconstruction,
/// dual high-contrast/dark-card OCR passes, and multi-orientation fallback) +
/// off-main-isolate perspective card-quad detection, homography warping, and
/// automated white-balance, brightness, contrast, saturation, and sharpening.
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

  /// Processes raw image bytes: auto-detects 4 perspective corners, warps to a
  /// clean card rectangle, auto-enhances brightness/contrast/saturation/sharpness,
  /// and runs multi-orientation ML Kit OCR.
  Future<CapturedCardScan> processImageBytes(
    Uint8List rawBytes, {
    CardKind? hintKind,
    bool isBackSide = false,
    bool cropToCardRatio = true,
    bool fromCameraGuide = false,
    CardQuad? overrideQuad,
    CardEditParams? editParams,
    double brightnessDelta = 0.0,
    double contrastFactor = 1.0,
    double saturationFactor = 1.0,
    bool autoLevels = true,
  }) async {
    final effectiveParams = editParams ??
        CardEditParams(
          autoEnhance: autoLevels,
          brightness: brightnessDelta,
          contrast: contrastFactor,
          saturation: saturationFactor,
          sharpness: autoLevels ? 0.35 : 0.0,
        );

    final prepared = await Isolate.run(
      () => _prepareCardImages(
        rawBytes,
        detectEdgesAndCrop: cropToCardRatio,
        fromCameraGuide: fromCameraGuide,
        overrideQuad: overrideQuad,
        params: effectiveParams,
      ),
    );

    var bestDisplayBytes = prepared.displayJpeg;
    var bestAngle = 0;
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
        bestAngle = angle;
        if (angle != 0) {
          bestDisplayBytes = await Isolate.run(() => _rotateJpeg(prepared.displayJpeg, angle));
        }
      }

      final satisfied = isBackSide
          ? (candidate.number.isNotEmpty &&
              (candidate.cvv.isNotEmpty || candidate.kind != CardKind.payment))
          : candidate.number.isNotEmpty;
      if (satisfied) break;
    }

    final extraTurns = (bestAngle ~/ 90) % 4;
    return CapturedCardScan(
      photoBytes: bestDisplayBytes,
      parsed: bestParsed,
      isBackSide: isBackSide,
      rawSourceBytes: prepared.bakedSourceJpeg,
      detectedQuad: prepared.detectedQuad,
      editParams: effectiveParams.copyWith(
        rotationTurns: (effectiveParams.rotationTurns + extraTurns) % 4,
      ),
    );
  }

  /// Applies user-tuned brightness, contrast, saturation, sharpness, and
  /// optional automatic optimization to a card photo off the main isolate.
  static Future<Uint8List> adjustPhotoBytes(
    Uint8List baseBytes, {
    double brightnessDelta = 0.0,
    double contrastFactor = 1.0,
    double saturationFactor = 1.0,
    double sharpness = 0.35,
    bool autoLevels = true,
  }) {
    final params = CardEditParams(
      autoEnhance: autoLevels,
      brightness: brightnessDelta,
      contrast: contrastFactor,
      saturation: saturationFactor,
      sharpness: sharpness,
    );
    return CardImageProcessor.renderPreviewBytes(baseBytes, params: params);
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

  /// Adaptive white-balance, brightness, contrast, saturation, and sharpening.
  static img.Image enhanceCardImage(
    img.Image src, {
    double brightnessDelta = 0.0,
    double contrastFactor = 1.0,
    double saturationFactor = 1.0,
    double sharpness = 0.35,
    bool autoLevels = true,
  }) {
    return CardImageProcessor.enhanceCardImage(
      src,
      params: CardEditParams(
        autoEnhance: autoLevels,
        brightness: brightnessDelta,
        contrast: contrastFactor,
        saturation: saturationFactor,
        sharpness: sharpness,
      ),
    );
  }

  /// Auto-detects 4 perspective card corners and warps to a clean rectangle.
  static img.Image detectAndCropCardEdges(
    img.Image src, {
    required bool fromCameraGuide,
  }) {
    final (quad, _) = CardImageProcessor.detectCardQuad(
      src,
      fromCameraGuide: fromCameraGuide,
    );
    return CardImageProcessor.warpPerspectiveCard(src, quad);
  }

  static _PreparedCardImages _prepareCardImages(
    Uint8List rawBytes, {
    required bool detectEdgesAndCrop,
    required bool fromCameraGuide,
    CardQuad? overrideQuad,
    required CardEditParams params,
  }) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return _PreparedCardImages(
        bakedSourceJpeg: rawBytes,
        detectedQuad: CardQuad.full,
        displayJpeg: rawBytes,
        ocrPrimaryJpeg: rawBytes,
        ocrInvertedJpeg: rawBytes,
      );
    }
    var baked = img.bakeOrientation(decoded);
    if (math.max(baked.width, baked.height) > 2000) {
      baked = baked.width >= baked.height
          ? img.copyResize(baked, width: 2000, interpolation: img.Interpolation.linear)
          : img.copyResize(baked, height: 2000, interpolation: img.Interpolation.linear);
    }
    final bakedSourceJpeg = Uint8List.fromList(img.encodeJpg(baked, quality: 92));

    CardQuad quad = CardQuad.full;
    img.Image current = baked;

    if (overrideQuad != null) {
      quad = overrideQuad;
      current = CardImageProcessor.warpPerspectiveCard(baked, quad, maxWidth: 1400);
    } else if (detectEdgesAndCrop) {
      final (detected, _) = CardImageProcessor.detectCardQuad(
        baked,
        fromCameraGuide: fromCameraGuide,
      );
      quad = detected;
      current = CardImageProcessor.warpPerspectiveCard(baked, quad, maxWidth: 1400);
    } else if (current.width > 1400) {
      current = img.copyResize(current, width: 1400, interpolation: img.Interpolation.linear);
    }

    if (params.rotationTurns != 0) {
      current = img.copyRotate(current, angle: params.rotationTurns * 90);
    }

    // 1. Bright, balanced, crisp enhanced card photo for wallet display.
    final enhanced = CardImageProcessor.enhanceCardImage(current, params: params);
    final displayJpeg = Uint8List.fromList(img.encodeJpg(enhanced, quality: 90));

    // 2. Primary OCR buffer: sharpened, high-contrast grayscale from enhanced card.
    final ocrGray = img.adjustColor(img.grayscale(enhanced.clone()), contrast: 1.38);
    final ocrPrimaryJpeg = Uint8List.fromList(img.encodeJpg(ocrGray, quality: 90));

    // 3. Dark-card / silver-digit OCR buffer: inverted high-contrast grayscale.
    final ocrInv = img.invert(ocrGray.clone());
    final ocrInvertedJpeg = Uint8List.fromList(img.encodeJpg(ocrInv, quality: 88));

    return _PreparedCardImages(
      bakedSourceJpeg: bakedSourceJpeg,
      detectedQuad: quad,
      displayJpeg: displayJpeg,
      ocrPrimaryJpeg: ocrPrimaryJpeg,
      ocrInvertedJpeg: ocrInvertedJpeg,
    );
  }

  static Uint8List _rotateJpeg(Uint8List jpegBytes, int angleDegrees) {
    final decoded = img.decodeImage(jpegBytes);
    if (decoded == null) return jpegBytes;
    final rotated = img.copyRotate(decoded, angle: angleDegrees);
    return Uint8List.fromList(img.encodeJpg(rotated, quality: 88));
  }
}
