import 'dart:io';
import 'dart:isolate';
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

/// Runs on-device ML Kit text recognition + off-main-isolate JPEG optimization/crop.
class OcrService {
  OcrService()
      : _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  final TextRecognizer _recognizer;

  Future<CapturedCardScan> processImageFile(
    String imagePath, {
    CardKind? hintKind,
    bool isBackSide = false,
    bool cropToCardRatio = true,
  }) async {
    final input = InputImage.fromFilePath(imagePath);
    String rawText = '';
    try {
      final recognized = await _recognizer.processImage(input);
      rawText = recognized.text;
    } catch (_) {
      rawText = '';
    }

    final rawBytes = await File(imagePath).readAsBytes();
    final photoBytes = await Isolate.run(
      () => _optimizeCardPhoto(rawBytes, cropToCardRatio),
    );
    // Remove temporary camera/picker staging file when inside cache.
    try {
      await File(imagePath).delete();
    } catch (_) {}

    final parsed = CardOcrParser.parse(
      rawText,
      hintKind: hintKind,
      isBackSide: isBackSide,
    );
    return CapturedCardScan(photoBytes: photoBytes, parsed: parsed);
  }

  Future<Uint8List> optimizeOnly(
    String imagePath, {
    bool cropToCardRatio = false,
  }) async {
    final rawBytes = await File(imagePath).readAsBytes();
    final photoBytes = await Isolate.run(
      () => _optimizeCardPhoto(rawBytes, cropToCardRatio),
    );
    try {
      await File(imagePath).delete();
    } catch (_) {}
    return photoBytes;
  }

  Future<void> dispose() => _recognizer.close();

  static Uint8List _optimizeCardPhoto(Uint8List rawBytes, bool cropToCardRatio) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;
    var current = img.bakeOrientation(decoded);

    if (cropToCardRatio) {
      // ISO/IEC 7810 ID-1 card aspect ratio (~1.586:1), centered with slight margin.
      const cardRatio = 1.586;
      final w = current.width;
      final h = current.height;
      int cropW;
      int cropH;
      if (w / h > cardRatio) {
        cropH = (h * 0.86).round();
        cropW = (cropH * cardRatio).round().clamp(1, w);
      } else {
        cropW = (w * 0.92).round();
        cropH = (cropW / cardRatio).round().clamp(1, h);
      }
      final x = ((w - cropW) / 2).round().clamp(0, w - 1);
      final y = ((h - cropH) / 2).round().clamp(0, h - 1);
      current = img.copyCrop(current, x: x, y: y, width: cropW, height: cropH);
    }

    if (current.width > 1400) {
      current = img.copyResize(current, width: 1400);
    }
    return Uint8List.fromList(img.encodeJpg(current, quality: 86));
  }
}
