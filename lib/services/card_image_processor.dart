import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Standard ISO/IEC 7810 ID-1 card aspect ratio (85.60 mm / 53.98 mm).
const double kIsoCardAspectRatio = 1.586;

/// A point in normalized `[0.0 .. 1.0]` image coordinates.
class CardPoint {
  const CardPoint(this.x, this.y);

  final double x;
  final double y;

  CardPoint clampUnit() => CardPoint(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));

  double distanceTo(CardPoint o) {
    final dx = x - o.x;
    final dy = y - o.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}

/// Four perspective corners of a card in normalized `[0..1]` image coordinates,
/// ordered clockwise: top-left, top-right, bottom-right, bottom-left.
class CardQuad {
  const CardQuad({
    required this.tl,
    required this.tr,
    required this.br,
    required this.bl,
  });

  static const full = CardQuad(
    tl: CardPoint(0, 0),
    tr: CardPoint(1, 0),
    br: CardPoint(1, 1),
    bl: CardPoint(0, 1),
  );

  factory CardQuad.fromRect(double l, double t, double r, double b) => CardQuad(
        tl: CardPoint(l, t).clampUnit(),
        tr: CardPoint(r, t).clampUnit(),
        br: CardPoint(r, b).clampUnit(),
        bl: CardPoint(l, b).clampUnit(),
      );

  final CardPoint tl;
  final CardPoint tr;
  final CardPoint br;
  final CardPoint bl;

  List<CardPoint> get points => [tl, tr, br, bl];

  CardQuad copyWith({
    CardPoint? tl,
    CardPoint? tr,
    CardPoint? br,
    CardPoint? bl,
  }) =>
      CardQuad(
        tl: tl ?? this.tl,
        tr: tr ?? this.tr,
        br: br ?? this.br,
        bl: bl ?? this.bl,
      );

  /// Sorts any 4 convex points into consistent `[tl, tr, br, bl]` order.
  factory CardQuad.ordered(List<CardPoint> pts) {
    assert(pts.length == 4);
    var cx = 0.0;
    var cy = 0.0;
    for (final p in pts) {
      cx += p.x;
      cy += p.y;
    }
    cx /= 4;
    cy /= 4;

    final sorted = List<CardPoint>.from(pts)
      ..sort(
        (a, b) => math.atan2(a.y - cy, a.x - cx).compareTo(
          math.atan2(b.y - cy, b.x - cx),
        ),
      );

    // Rotate cyclic order so the top-left corner (min x + y) is first.
    var bestIdx = 0;
    var bestSum = double.infinity;
    for (var i = 0; i < 4; i++) {
      final s = sorted[i].x + sorted[i].y;
      if (s < bestSum) {
        bestSum = s;
        bestIdx = i;
      }
    }
    final ordered = [
      for (var i = 0; i < 4; i++) sorted[(bestIdx + i) % 4].clampUnit(),
    ];
    return CardQuad(
      tl: ordered[0],
      tr: ordered[1],
      br: ordered[2],
      bl: ordered[3],
    );
  }

  double get area {
    final pts = points;
    var sum = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % 4];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum.abs() * 0.5;
  }

  bool get isConvex {
    final pts = points;
    var sign = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % 4];
      final c = pts[(i + 2) % 4];
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (cross.abs() < 1e-7) return false;
      if (sign == 0) {
        sign = cross;
      } else if (sign * cross < 0) {
        return false;
      }
    }
    return true;
  }

  /// Rotates normalized coordinates 90° clockwise to match an image rotated 90° CW.
  CardQuad rotated90CW() => CardQuad.ordered([
        CardPoint(1.0 - tl.y, tl.x),
        CardPoint(1.0 - tr.y, tr.x),
        CardPoint(1.0 - br.y, br.x),
        CardPoint(1.0 - bl.y, bl.x),
      ]);
}

enum CardEditPreset {
  auto('Auto'),
  vivid('Vivid'),
  crisp('Crisp'),
  original('Original');

  const CardEditPreset(this.label);
  final String label;
}

/// Auto & manual photo enhancement parameters.
class CardEditParams {
  const CardEditParams({
    this.autoEnhance = true,
    this.brightness = 0.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
    this.sharpness = 0.35,
    this.rotationTurns = 0,
  });

  static const autoDefaults = CardEditParams();
  static const vivid = CardEditParams(
    autoEnhance: true,
    brightness: 0.03,
    contrast: 1.12,
    saturation: 1.24,
    sharpness: 0.45,
  );
  static const crisp = CardEditParams(
    autoEnhance: true,
    brightness: 0.04,
    contrast: 1.26,
    saturation: 0.96,
    sharpness: 0.65,
  );
  static const original = CardEditParams(
    autoEnhance: false,
    brightness: 0.0,
    contrast: 1.0,
    saturation: 1.0,
    sharpness: 0.0,
  );

  final bool autoEnhance;
  final double brightness; // -0.40 .. +0.40
  final double contrast; // 0.65 .. 1.80
  final double saturation; // 0.00 .. 1.80
  final double sharpness; // 0.00 .. 1.00
  final int rotationTurns; // 0..3 clockwise 90° steps

  CardEditParams copyWith({
    bool? autoEnhance,
    double? brightness,
    double? contrast,
    double? saturation,
    double? sharpness,
    int? rotationTurns,
  }) =>
      CardEditParams(
        autoEnhance: autoEnhance ?? this.autoEnhance,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        saturation: saturation ?? this.saturation,
        sharpness: sharpness ?? this.sharpness,
        rotationTurns: (rotationTurns ?? this.rotationTurns) % 4,
      );

  static CardEditParams forPreset(CardEditPreset preset, {int rotationTurns = 0}) =>
      switch (preset) {
        CardEditPreset.auto => autoDefaults.copyWith(rotationTurns: rotationTurns),
        CardEditPreset.vivid => vivid.copyWith(rotationTurns: rotationTurns),
        CardEditPreset.crisp => crisp.copyWith(rotationTurns: rotationTurns),
        CardEditPreset.original => original.copyWith(rotationTurns: rotationTurns),
      };
}

class CardDetectionResult {
  const CardDetectionResult({
    required this.bakedSourceBytes,
    required this.quad,
    required this.detectedAutomatically,
    required this.sourceWidth,
    required this.sourceHeight,
  });

  final Uint8List bakedSourceBytes;
  final CardQuad quad;
  final bool detectedAutomatically;
  final int sourceWidth;
  final int sourceHeight;
}

class CardImageProcessor {
  CardImageProcessor._();

  /// Decodes raw bytes, bakes EXIF orientation, and automatically detects the
  /// 4 perspective corners of the card (works on white, dark, and textured surfaces).
  static Future<CardDetectionResult> detectCardFromBytes(
    Uint8List rawBytes, {
    bool fromCameraGuide = false,
  }) {
    return Isolate.run(() {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) {
        return CardDetectionResult(
          bakedSourceBytes: rawBytes,
          quad: CardQuad.full,
          detectedAutomatically: false,
          sourceWidth: 1,
          sourceHeight: 1,
        );
      }
      var baked = img.bakeOrientation(decoded);
      if (math.max(baked.width, baked.height) > 2000) {
        baked = baked.width >= baked.height
            ? img.copyResize(baked, width: 2000, interpolation: img.Interpolation.linear)
            : img.copyResize(baked, height: 2000, interpolation: img.Interpolation.linear);
      }
      final bakedJpeg = Uint8List.fromList(img.encodeJpg(baked, quality: 92));
      final (quad, confident) = detectCardQuad(
        baked,
        fromCameraGuide: fromCameraGuide,
      );
      return CardDetectionResult(
        bakedSourceBytes: bakedJpeg,
        quad: quad,
        detectedAutomatically: confident,
        sourceWidth: baked.width,
        sourceHeight: baked.height,
      );
    });
  }

  /// Renders a perspective-cropped and auto/manually enhanced card JPEG off the main isolate.
  static Future<Uint8List> renderCardBytes(
    Uint8List sourceBytes, {
    required CardQuad quad,
    CardEditParams params = const CardEditParams(),
    int maxOutputWidth = 1400,
    int jpegQuality = 90,
  }) {
    return Isolate.run(() {
      final decoded = img.decodeImage(sourceBytes);
      if (decoded == null) return sourceBytes;
      final warped = warpPerspectiveCard(
        decoded,
        quad,
        maxWidth: maxOutputWidth,
      );
      final rotated = params.rotationTurns == 0
          ? warped
          : img.copyRotate(warped, angle: params.rotationTurns * 90);
      final enhanced = enhanceCardImage(rotated, params: params);
      return Uint8List.fromList(img.encodeJpg(enhanced, quality: jpegQuality));
    });
  }

  /// Fast preview renderer for live editor sliders (capped at 720 px wide).
  static Future<Uint8List> renderPreviewBytes(
    Uint8List warpedBaseBytes, {
    required CardEditParams params,
  }) {
    return Isolate.run(() {
      final decoded = img.decodeImage(warpedBaseBytes);
      if (decoded == null) return warpedBaseBytes;
      final rotated = params.rotationTurns == 0
          ? decoded
          : img.copyRotate(decoded, angle: params.rotationTurns * 90);
      final enhanced = enhanceCardImage(rotated, params: params);
      return Uint8List.fromList(img.encodeJpg(enhanced, quality: 84));
    });
  }

  /// Warps the source bytes to a preview-sized cropped base JPEG (un-enhanced)
  /// so subsequent slider moves don't have to re-run perspective warping.
  static Future<Uint8List> warpPreviewBaseBytes(
    Uint8List sourceBytes, {
    required CardQuad quad,
    int maxWidth = 760,
  }) {
    return Isolate.run(() {
      final decoded = img.decodeImage(sourceBytes);
      if (decoded == null) return sourceBytes;
      final warped = warpPerspectiveCard(decoded, quad, maxWidth: maxWidth);
      return Uint8List.fromList(img.encodeJpg(warped, quality: 90));
    });
  }

  // ---------------------------------------------------------------------------
  // 1. MULTI-STRATEGY PERSPECTIVE QUAD DETECTOR (WHITE, DARK & TILTED CARDS)
  // ---------------------------------------------------------------------------

  /// Returns `(quad, confident)` in normalized `[0..1]` coordinates of `src`.
  static (CardQuad, bool) detectCardQuad(
    img.Image src, {
    bool fromCameraGuide = false,
  }) {
    final w = src.width;
    final h = src.height;
    if (w < 64 || h < 64) return (CardQuad.full, false);

    // Downscale to max 320px for fast, noise-resistant geometry analysis.
    const maxDim = 320;
    final scale = math.max(w, h) > maxDim ? maxDim / math.max(w, h) : 1.0;
    final sw = math.max(48, (w * scale).round());
    final sh = math.max(48, (h * scale).round());
    final small = scale < 1.0
        ? img.copyResize(src, width: sw, height: sh, interpolation: img.Interpolation.average)
        : src;

    // Extract RGB & luma planes.
    final n = sw * sh;
    final rPlane = Float32List(n);
    final gPlane = Float32List(n);
    final bPlane = Float32List(n);
    final luma = Float32List(n);
    for (var y = 0; y < sh; y++) {
      final row = y * sw;
      for (var x = 0; x < sw; x++) {
        final p = small.getPixel(x, y);
        final r = p.r.toDouble();
        final g = p.g.toDouble();
        final b = p.b.toDouble();
        rPlane[row + x] = r;
        gPlane[row + x] = g;
        bPlane[row + x] = b;
        luma[row + x] = 0.299 * r + 0.587 * g + 0.114 * b;
      }
    }

    // 3x3 Gaussian blur on RGB planes to suppress paper grain & sensor noise.
    final rBlur = _blur3x3(rPlane, sw, sh);
    final gBlur = _blur3x3(gPlane, sw, sh);
    final bBlur = _blur3x3(bPlane, sw, sh);

    // Multi-channel Sobel edge magnitude (catches color-only & white-on-white shadow edges).
    final grad = Float32List(n);
    final gx = Float32List(n);
    final gy = Float32List(n);
    for (var y = 1; y < sh - 1; y++) {
      final row = y * sw;
      for (var x = 1; x < sw - 1; x++) {
        final (rx, ry) = _sobelAt(rBlur, sw, x, y);
        final (gxC, gyC) = _sobelAt(gBlur, sw, x, y);
        final (bx, by) = _sobelAt(bBlur, sw, x, y);

        final mr = math.sqrt(rx * rx + ry * ry);
        final mg = math.sqrt(gxC * gxC + gyC * gyC);
        final mb = math.sqrt(bx * bx + by * by);
        final maxM = math.max(mr, math.max(mg, mb));
        final lx = 0.299 * rx + 0.587 * gxC + 0.114 * bx;
        final ly = 0.299 * ry + 0.587 * gyC + 0.114 * by;
        final ml = math.sqrt(lx * lx + ly * ly);
        grad[row + x] = maxM * 0.72 + ml * 0.28;

        // Dominant gradient direction from strongest channel.
        if (mr >= mg && mr >= mb) {
          gx[row + x] = rx;
          gy[row + x] = ry;
        } else if (mg >= mb) {
          gx[row + x] = gxC;
          gy[row + x] = gyC;
        } else {
          gx[row + x] = bx;
          gy[row + x] = by;
        }
      }
    }

    final candidates = <CardQuad>[];

    // Strategy 1: 2D planar illumination background subtraction + chroma + edge closure.
    // Specifically engineered for white/light desks with lighting gradients AND dark tables.
    final bgModel = _fitPlanarBackground(rBlur, gBlur, bBlur, sw, sh);
    final bgDist = Float32List(n);
    for (var y = 0; y < sh; y++) {
      final row = y * sw;
      for (var x = 0; x < sw; x++) {
        final i = row + x;
        final dr = rBlur[i] - bgModel.evalR(x, y);
        final dg = gBlur[i] - bgModel.evalG(x, y);
        final db = bBlur[i] - bgModel.evalB(x, y);
        final dColor = math.sqrt(dr * dr + dg * dg + db * db);
        // Add chroma deviation (helps white-table vs lightly tinted card border).
        final pxChroma = math.max(rBlur[i], math.max(gBlur[i], bBlur[i])) -
            math.min(rBlur[i], math.min(gBlur[i], bBlur[i]));
        final bgR = bgModel.evalR(x, y);
        final bgG = bgModel.evalG(x, y);
        final bgB = bgModel.evalB(x, y);
        final bgChroma =
            math.max(bgR, math.max(bgG, bgB)) - math.min(bgR, math.min(bgG, bgB));
        final dChroma = (pxChroma - bgChroma).abs();
        bgDist[i] = dColor + dChroma * 0.55;
      }
    }

    // Try multiple adaptive sensitivities: ultra-sensitive (white card on white desk),
    // sensitive, balanced, and strict (handles shadows on bright white backgrounds).
    final thresholds = <double>[
      math.max(7.5, bgModel.mad * 1.8),
      math.max(13.0, bgModel.mad * 2.5),
      math.max(21.0, bgModel.mad * 3.6),
      math.max(32.0, bgModel.mad * 5.2),
    ];
    final edgeThresh = _percentile(grad, 0.90).clamp(11.0, 90.0);

    for (final thresh in thresholds) {
      final quad = _quadFromBackgroundMask(
        bgDist: bgDist,
        grad: grad,
        w: sw,
        h: sh,
        distThreshold: thresh,
        edgeThreshold: edgeThresh,
      );
      if (quad != null) candidates.add(quad);
    }

    // Strategy 2: Multi-channel oriented line projection (handles cluttered / patterned desks).
    final houghQuad = _quadFromOrientedEdges(
      grad: grad,
      gx: gx,
      gy: gy,
      w: sw,
      h: sh,
      fromCameraGuide: fromCameraGuide,
    );
    if (houghQuad != null) candidates.add(houghQuad);

    // Strategy 3: Axis-aligned multi-channel gradient peaks (clean fallback for straight shots).
    final axisQuad = _quadFromAxisGradients(
      grad: grad,
      w: sw,
      h: sh,
      fromCameraGuide: fromCameraGuide,
    );
    if (axisQuad != null) candidates.add(axisQuad);

    // Score all candidates and pick the strongest valid card quadrilateral.
    CardQuad? bestQuad;
    var bestScore = -1e9;
    for (final q in candidates) {
      if (!q.isConvex) continue;
      final score = _scoreQuad(
        q,
        rBlur: rBlur,
        gBlur: gBlur,
        bBlur: bBlur,
        grad: grad,
        bgDist: bgDist,
        bgMad: bgModel.mad,
        w: sw,
        h: sh,
        fromCameraGuide: fromCameraGuide,
      );
      if (score > bestScore) {
        bestScore = score;
        bestQuad = q;
      }
    }

    if (bestQuad != null && bestScore >= 28.0) {
      return (bestQuad, true);
    }

    // Fallback when image is already tightly cropped or completely un-detectable.
    final imgRatio = w / h;
    if (!fromCameraGuide &&
        ((imgRatio - kIsoCardAspectRatio).abs() <= 0.24 ||
            (imgRatio - 1.0 / kIsoCardAspectRatio).abs() <= 0.16)) {
      return (CardQuad.full, false);
    }

    // Camera guide fallback matching ScannerScreen's frame overlay.
    if (fromCameraGuide && h > w) {
      final guideW = 0.88;
      final guideH = (guideW * w / kIsoCardAspectRatio) / h;
      const cy = 0.46;
      final left = ((1.0 - guideW) / 2).clamp(0.02, 0.45);
      final top = (cy - guideH / 2).clamp(0.02, 0.45);
      final right = (left + guideW).clamp(0.55, 0.98);
      final bottom = (top + guideH).clamp(0.55, 0.98);
      return (CardQuad.fromRect(left, top, right, bottom), false);
    }

    // Centered ID-1 crop fallback.
    if (imgRatio > kIsoCardAspectRatio) {
      final targetW = (h * kIsoCardAspectRatio) / w;
      final l = ((1.0 - targetW) / 2).clamp(0.0, 0.45);
      return (CardQuad.fromRect(l, 0.04, 1.0 - l, 0.96), false);
    } else {
      final targetH = (w / kIsoCardAspectRatio) / h;
      final t = ((1.0 - targetH) / 2).clamp(0.0, 0.45);
      return (CardQuad.fromRect(0.04, t, 0.96, 1.0 - t), false);
    }
  }

  static CardQuad? _quadFromBackgroundMask({
    required Float32List bgDist,
    required Float32List grad,
    required int w,
    required int h,
    required double distThreshold,
    required double edgeThreshold,
  }) {
    final n = w * h;
    final mask = Uint8List(n);
    for (var i = 0; i < n; i++) {
      if (bgDist[i] >= distThreshold || grad[i] >= edgeThreshold) {
        mask[i] = 1;
      }
    }

    // Clear 1px outer frame so background flood-fill reaches all edges.
    for (var x = 0; x < w; x++) {
      mask[x] = 0;
      mask[(h - 1) * w + x] = 0;
    }
    for (var y = 0; y < h; y++) {
      mask[y * w] = 0;
      mask[y * w + (w - 1)] = 0;
    }

    // Morphological closing (dilate 3, erode 3) to fuse card perimeter & inner elements.
    var closed = _morphDilate(mask, w, h, 3);
    closed = _morphErode(closed, w, h, 3);

    // Fill all enclosed interior holes (critical for white Aadhaar/credit cards!).
    _fillInteriorHoles(closed, w, h);

    // Light opening (erode 1, dilate 1) to trim stray specks without eroding faint white-card borders.
    var clean = _morphErode(closed, w, h, 1);
    clean = _morphDilate(clean, w, h, 1);

    // Find best interior connected component.
    final visited = Uint8List(n);
    final queue = Int32List(n);
    List<int>? bestComp;
    var bestCompScore = -1.0;

    for (var y = 2; y < h - 2; y++) {
      for (var x = 2; x < w - 2; x++) {
        final start = y * w + x;
        if (clean[start] == 0 || visited[start] != 0) continue;

        var head = 0;
        var tail = 0;
        queue[tail++] = start;
        visited[start] = 1;
        var sumX = 0.0;
        var sumY = 0.0;
        var minX = x;
        var maxX = x;
        var minY = y;
        var maxY = y;
        final boundary = <int>[];

        while (head < tail) {
          final idx = queue[head++];
          final cx = idx % w;
          final cy = idx ~/ w;
          sumX += cx;
          sumY += cy;
          if (cx < minX) minX = cx;
          if (cx > maxX) maxX = cx;
          if (cy < minY) minY = cy;
          if (cy > maxY) maxY = cy;

          var isEdge = false;
          // 4-connected neighbors
          if (cx > 0) {
            final ni = idx - 1;
            if (clean[ni] == 1) {
              if (visited[ni] == 0) {
                visited[ni] = 1;
                queue[tail++] = ni;
              }
            } else {
              isEdge = true;
            }
          }
          if (cx < w - 1) {
            final ni = idx + 1;
            if (clean[ni] == 1) {
              if (visited[ni] == 0) {
                visited[ni] = 1;
                queue[tail++] = ni;
              }
            } else {
              isEdge = true;
            }
          }
          if (cy > 0) {
            final ni = idx - w;
            if (clean[ni] == 1) {
              if (visited[ni] == 0) {
                visited[ni] = 1;
                queue[tail++] = ni;
              }
            } else {
              isEdge = true;
            }
          }
          if (cy < h - 1) {
            final ni = idx + w;
            if (clean[ni] == 1) {
              if (visited[ni] == 0) {
                visited[ni] = 1;
                queue[tail++] = ni;
              }
            } else {
              isEdge = true;
            }
          }
          if (isEdge) boundary.add(idx);
        }

        final areaFrac = tail / n;
        if (areaFrac < 0.06 || areaFrac > 0.93) continue;
        final bw = maxX - minX + 1;
        final bh = maxY - minY + 1;
        if (bw < 24 || bh < 24) continue;
        final fillRatio = tail / (bw * bh);
        if (fillRatio < 0.45) continue;

        final meanX = (sumX / tail) / w;
        final meanY = (sumY / tail) / h;
        final centerPenalty = 1.0 -
            ((meanX - 0.5).abs() * 0.9 + (meanY - 0.5).abs() * 0.9)
                .clamp(0.0, 0.7);
        final score = areaFrac * fillRatio * centerPenalty;
        if (score > bestCompScore) {
          bestCompScore = score;
          bestComp = boundary;
        }
      }
    }

    if (bestComp == null || bestComp.length < 16) return null;

    final boundaryPts = [
      for (final idx in bestComp)
        CardPoint((idx % w).toDouble(), (idx ~/ w).toDouble()),
    ];
    final hull = _convexHull(boundaryPts);
    if (hull.length < 4) return null;

    // Fit 4 straight lines to the convex hull & boundary points, then intersect
    // them to recover exact sharp corners (even on rounded-corner cards!).
    final quadPx = _fitQuadFromHullAndBoundary(hull, boundaryPts);
    if (quadPx == null) return null;

    return CardQuad.ordered([
      for (final p in quadPx) CardPoint(p.x / (w - 1), p.y / (h - 1)),
    ]);
  }

  /// Simplifies a convex hull to 4 corners by iteratively merging the vertex
  /// whose removal adds the smallest exterior triangle (exact 4-line extension),
  /// then refines each of the 4 sides via least-squares line fitting on boundary points.
  static List<CardPoint>? _fitQuadFromHullAndBoundary(
    List<CardPoint> hull,
    List<CardPoint> boundary,
  ) {
    final poly = List<CardPoint>.from(hull);

    // Iteratively reduce convex polygon to 4 vertices by picking the edge/vertex
    // with minimal interior triangle area loss.
    while (poly.length > 4) {
      var minArea = double.infinity;
      var removeIdx = 0;
      final m = poly.length;
      for (var i = 0; i < m; i++) {
        final prev = poly[(i - 1 + m) % m];
        final curr = poly[i];
        final next = poly[(i + 1) % m];
        final triArea = ((curr.x - prev.x) * (next.y - prev.y) -
                (curr.y - prev.y) * (next.x - prev.x))
            .abs() *
            0.5;
        if (triArea < minArea) {
          minArea = triArea;
          removeIdx = i;
        }
      }
      poly.removeAt(removeIdx);
    }

    if (poly.length != 4) return null;

    // Refine each of the 4 sides using boundary points lying near that edge
    // (excludes rounded corners by keeping the middle 76% of each side).
    final lines = <_Line2D>[];
    for (var i = 0; i < 4; i++) {
      final a = poly[i];
      final b = poly[(i + 1) % 4];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final edgeLen = math.sqrt(dx * dx + dy * dy);
      if (edgeLen < 10) return poly;
      final ux = dx / edgeLen;
      final uy = dy / edgeLen;

      final sidePts = <CardPoint>[];
      for (final p in boundary) {
        final px = p.x - a.x;
        final py = p.y - a.y;
        final proj = px * ux + py * uy;
        if (proj < edgeLen * 0.12 || proj > edgeLen * 0.88) continue;
        final perp = (px * (-uy) + py * ux).abs();
        if (perp <= 4.5) {
          sidePts.add(p);
        }
      }

      if (sidePts.length >= 6) {
        lines.add(_fitLineTLS(sidePts));
      } else {
        lines.add(_Line2D.fromPoints(a, b));
      }
    }

    // Intersect consecutive fitted lines to get sharp perspective corners.
    final corners = <CardPoint>[];
    for (var i = 0; i < 4; i++) {
      final inter = _intersectLines(lines[(i + 3) % 4], lines[i]);
      if (inter == null) return poly;
      corners.add(inter);
    }
    return corners;
  }

  /// Strategy 2: Oriented edge line projection (handles angled cards on textured/busy tables).
  static CardQuad? _quadFromOrientedEdges({
    required Float32List grad,
    required Float32List gx,
    required Float32List gy,
    required int w,
    required int h,
    required bool fromCameraGuide,
  }) {
    final thresh = _percentile(grad, 0.84).clamp(14.0, 90.0);
    final horizPts = <(double, double, double)>[];
    final vertPts = <(double, double, double)>[];

    final xMin = (w * 0.04).round();
    final xMax = (w * 0.96).round();
    final yMin = (h * 0.04).round();
    final yMax = (h * 0.96).round();

    for (var y = yMin; y < yMax; y++) {
      final row = y * w;
      for (var x = xMin; x < xMax; x++) {
        final m = grad[row + x];
        if (m < thresh) continue;
        final ax = gx[row + x].abs();
        final ay = gy[row + x].abs();
        if (ay > ax * 1.15) {
          horizPts.add((x.toDouble(), y.toDouble(), m));
        } else if (ax > ay * 1.15) {
          vertPts.add((x.toDouble(), y.toDouble(), m));
        }
      }
    }
    if (horizPts.length < 24 || vertPts.length < 24) return null;

    final cx = w * 0.5;
    final cy = fromCameraGuide && h > w ? h * 0.46 : h * 0.5;

    _Line2D? bestTop;
    _Line2D? bestBottom;
    var bestTopScore = 0.0;
    var bestBottomScore = 0.0;

    // Sweep top & bottom edge angles from -18° to +18° (2° steps).
    for (var deg = -18; deg <= 18; deg += 2) {
      final rad = deg * math.pi / 180.0;
      final c = math.cos(rad);
      final s = math.sin(rad);
      // Normal is (-s, c). Distance along normal from image center: d = -s*(x-cx) + c*(y-cy).
      final bins = Float32List(h * 2);
      final offset = h;
      for (final (px, py, m) in horizPts) {
        final d = (-s * (px - cx) + c * (py - cy)).round() + offset;
        if (d >= 1 && d < bins.length - 1) {
          bins[d] += m;
          bins[d - 1] += m * 0.5;
          bins[d + 1] += m * 0.5;
        }
      }

      // Top half: d in [-0.46*h .. -0.10*h]
      final topLo = (offset - h * 0.46).round().clamp(1, offset - 8);
      final topHi = (offset - h * 0.10).round().clamp(topLo + 1, offset - 2);
      var tBest = 0.0;
      var tBin = topLo;
      for (var i = topLo; i <= topHi; i++) {
        if (bins[i] > tBest) {
          tBest = bins[i];
          tBin = i;
        }
      }
      if (tBest > bestTopScore) {
        bestTopScore = tBest;
        final d = (tBin - offset).toDouble();
        // -s*(x-cx) + c*(y-cy) = d  =>  -s*x + c*y + (s*cx - c*cy - d) = 0
        bestTop = _Line2D(-s, c, s * cx - c * cy - d);
      }

      // Bottom half: d in [+0.10*h .. +0.46*h]
      final botLo = (offset + h * 0.10).round().clamp(offset + 2, bins.length - 3);
      final botHi = (offset + h * 0.46).round().clamp(botLo + 1, bins.length - 2);
      var bBest = 0.0;
      var bBin = botLo;
      for (var i = botLo; i <= botHi; i++) {
        if (bins[i] > bBest) {
          bBest = bins[i];
          bBin = i;
        }
      }
      if (bBest > bestBottomScore) {
        bestBottomScore = bBest;
        final d = (bBin - offset).toDouble();
        bestBottom = _Line2D(-s, c, s * cx - c * cy - d);
      }
    }

    _Line2D? bestLeft;
    _Line2D? bestRight;
    var bestLeftScore = 0.0;
    var bestRightScore = 0.0;

    // Sweep left & right edge angles from -18° to +18° around vertical.
    for (var deg = -18; deg <= 18; deg += 2) {
      final rad = deg * math.pi / 180.0;
      final c = math.cos(rad);
      final s = math.sin(rad);
      // Normal is (c, s). Distance from center: d = c*(x-cx) + s*(y-cy).
      final bins = Float32List(w * 2);
      final offset = w;
      for (final (px, py, m) in vertPts) {
        final d = (c * (px - cx) + s * (py - cy)).round() + offset;
        if (d >= 1 && d < bins.length - 1) {
          bins[d] += m;
          bins[d - 1] += m * 0.5;
          bins[d + 1] += m * 0.5;
        }
      }

      final leftLo = (offset - w * 0.47).round().clamp(1, offset - 8);
      final leftHi = (offset - w * 0.12).round().clamp(leftLo + 1, offset - 2);
      var lBest = 0.0;
      var lBin = leftLo;
      for (var i = leftLo; i <= leftHi; i++) {
        if (bins[i] > lBest) {
          lBest = bins[i];
          lBin = i;
        }
      }
      if (lBest > bestLeftScore) {
        bestLeftScore = lBest;
        final d = (lBin - offset).toDouble();
        bestLeft = _Line2D(c, s, -c * cx - s * cy - d);
      }

      final rightLo = (offset + w * 0.12).round().clamp(offset + 2, bins.length - 3);
      final rightHi = (offset + w * 0.47).round().clamp(rightLo + 1, bins.length - 2);
      var rBest = 0.0;
      var rBin = rightLo;
      for (var i = rightLo; i <= rightHi; i++) {
        if (bins[i] > rBest) {
          rBest = bins[i];
          rBin = i;
        }
      }
      if (rBest > bestRightScore) {
        bestRightScore = rBest;
        final d = (rBin - offset).toDouble();
        bestRight = _Line2D(c, s, -c * cx - s * cy - d);
      }
    }

    if (bestTop == null ||
        bestBottom == null ||
        bestLeft == null ||
        bestRight == null) {
      return null;
    }

    final tl = _intersectLines(bestTop, bestLeft);
    final tr = _intersectLines(bestTop, bestRight);
    final br = _intersectLines(bestBottom, bestRight);
    final bl = _intersectLines(bestBottom, bestLeft);
    if (tl == null || tr == null || br == null || bl == null) return null;

    return CardQuad.ordered([
      CardPoint(tl.x / (w - 1), tl.y / (h - 1)),
      CardPoint(tr.x / (w - 1), tr.y / (h - 1)),
      CardPoint(br.x / (w - 1), br.y / (h - 1)),
      CardPoint(bl.x / (w - 1), bl.y / (h - 1)),
    ]);
  }

  /// Strategy 3: Multi-channel axis-aligned gradient peaks (fast fallback for straight shots).
  static CardQuad? _quadFromAxisGradients({
    required Float32List grad,
    required int w,
    required int h,
    required bool fromCameraGuide,
  }) {
    final rowG = Float32List(h);
    final colG = Float32List(w);
    final x0 = (w * 0.10).round();
    final x1 = (w * 0.90).round();
    final y0 = (h * 0.10).round();
    final y1 = (h * 0.90).round();

    for (var y = 2; y < h - 2; y++) {
      var s = 0.0;
      final row = y * w;
      for (var x = x0; x < x1; x++) {
        s += grad[row + x];
      }
      rowG[y] = s / math.max(1, x1 - x0);
    }
    for (var x = 2; x < w - 2; x++) {
      var s = 0.0;
      for (var y = y0; y < y1; y++) {
        s += grad[y * w + x];
      }
      colG[x] = s / math.max(1, y1 - y0);
    }

    int? pickPeak(Float32List p, int lo, int hi) {
      if (hi <= lo + 2) return null;
      final vals = [for (var i = lo; i <= hi; i++) p[i]]..sort();
      final med = vals[vals.length ~/ 2];
      var bestV = 0.0;
      var bestI = lo;
      for (var i = lo; i <= hi; i++) {
        if (p[i] > bestV) {
          bestV = p[i];
          bestI = i;
        }
      }
      if (bestV < math.max(9.0, med * 1.55)) return null;
      return bestI;
    }

    final cy = fromCameraGuide && h > w ? (h * 0.46).round() : h ~/ 2;
    final top = pickPeak(rowG, 2, (cy - h * 0.10).round().clamp(4, h - 4));
    final bottom = pickPeak(rowG, (cy + h * 0.10).round().clamp(3, h - 5), h - 3);
    final left = pickPeak(colG, 2, (w * 0.36).round().clamp(4, w - 4));
    final right = pickPeak(colG, (w * 0.64).round().clamp(3, w - 5), w - 3);
    if (top == null || bottom == null || left == null || right == null) return null;

    return CardQuad.fromRect(
      left / (w - 1),
      top / (h - 1),
      right / (w - 1),
      bottom / (h - 1),
    );
  }

  /// Evaluates a candidate quadrilateral on saturated edge support, exterior
  /// background cleanliness (prevents cropping onto inner stripes on white cards),
  /// inside-vs-outside contrast, ID-1 card aspect ratio, and geometry sanity.
  static double _scoreQuad(
    CardQuad q, {
    required Float32List rBlur,
    required Float32List gBlur,
    required Float32List bBlur,
    required Float32List grad,
    required Float32List bgDist,
    required double bgMad,
    required int w,
    required int h,
    required bool fromCameraGuide,
  }) {
    final area = q.area;
    if (area < 0.06 || area > 0.96) return -1e6;

    // Pixel coordinates of corners
    final pts = [
      CardPoint(q.tl.x * (w - 1), q.tl.y * (h - 1)),
      CardPoint(q.tr.x * (w - 1), q.tr.y * (h - 1)),
      CardPoint(q.br.x * (w - 1), q.br.y * (h - 1)),
      CardPoint(q.bl.x * (w - 1), q.bl.y * (h - 1)),
    ];

    final topW = pts[0].distanceTo(pts[1]);
    final botW = pts[3].distanceTo(pts[2]);
    final leftH = pts[0].distanceTo(pts[3]);
    final rightH = pts[1].distanceTo(pts[2]);
    if (math.min(topW, botW) < 20 || math.min(leftH, rightH) < 20) return -1e6;

    // Opposite sides shouldn't differ wildly in length (mild perspective is fine).
    final wSym = math.min(topW, botW) / math.max(topW, botW);
    final hSym = math.min(leftH, rightH) / math.max(leftH, rightH);
    if (wSym < 0.58 || hSym < 0.58) return -1e6;

    final avgW = (topW + botW) * 0.5;
    final avgH = (leftH + rightH) * 0.5;
    final ratio = avgW / avgH;
    final invRatio = avgH / avgW;
    final ratioErr = math.min(
      (ratio - kIsoCardAspectRatio).abs(),
      (invRatio - kIsoCardAspectRatio).abs(),
    );
    if (ratioErr > 0.55) return -1e6;

    // Sample multi-channel edge gradient, contrast & exterior background cleanliness.
    var sideMinEdge = double.infinity;
    var edgeSum = 0.0;
    var contrastSum = 0.0;
    var extBgCleanSum = 0.0;
    var intFgSum = 0.0;
    final bgCleanThresh = math.max(9.0, bgMad * 2.4);
    final cx = (pts[0].x + pts[1].x + pts[2].x + pts[3].x) * 0.25;
    final cy = (pts[0].y + pts[1].y + pts[2].y + pts[3].y) * 0.25;

    for (var s = 0; s < 4; s++) {
      final a = pts[s];
      final b = pts[(s + 1) % 4];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final len = math.max(1.0, math.sqrt(dx * dx + dy * dy));
      // Outward normal pointing away from quad centroid.
      var nx = dy / len;
      var ny = -dx / len;
      final mx = (a.x + b.x) * 0.5;
      final my = (a.y + b.y) * 0.5;
      if ((mx + nx - cx) * (mx + nx - cx) + (my + ny - cy) * (my + ny - cy) <
          (mx - nx - cx) * (mx - nx - cx) + (my - ny - cy) * (my - ny - cy)) {
        nx = -nx;
        ny = -ny;
      }

      const samples = 24;
      var sEdge = 0.0;
      var sContrast = 0.0;
      var sExtClean = 0.0;
      var sIntFg = 0.0;
      for (var k = 2; k < samples - 2; k++) {
        final t = k / (samples - 1);
        final px = a.x + dx * t;
        final py = a.y + dy * t;

        // Best edge response within ±2px perpendicular (capped at 40 so inner
        // high-contrast printed bars don't beat softer outer card edges).
        var localMax = 0.0;
        for (var off = -2; off <= 2; off++) {
          final sx = (px + nx * off).round().clamp(1, w - 2);
          final sy = (py + ny * off).round().clamp(1, h - 2);
          final gVal = grad[sy * w + sx];
          if (gVal > localMax) localMax = gVal;
        }
        sEdge += math.min(localMax, 40.0);

        // Color contrast 4px inside vs 4px outside (capped at 45).
        final ix = (px - nx * 4).round().clamp(0, w - 1);
        final iy = (py - ny * 4).round().clamp(0, h - 1);
        final ox = (px + nx * 4).round().clamp(0, w - 1);
        final oy = (py + ny * 4).round().clamp(0, h - 1);
        final ii = iy * w + ix;
        final oi = oy * w + ox;
        final dr = rBlur[ii] - rBlur[oi];
        final dg = gBlur[ii] - gBlur[oi];
        final db = bBlur[ii] - bBlur[oi];
        sContrast += math.min(math.sqrt(dr * dr + dg * dg + db * db), 45.0);

        // Exterior cleanliness 5px outside: true outer card edges sit on background.
        final ex = (px + nx * 5).round().clamp(0, w - 1);
        final ey = (py + ny * 5).round().clamp(0, h - 1);
        if (bgDist[ey * w + ex] <= bgCleanThresh) sExtClean += 1.0;

        // Interior foreground 4px inside: should differ from background.
        if (bgDist[ii] >= bgCleanThresh * 0.75) sIntFg += 1.0;
      }
      final cnt = (samples - 4).toDouble();
      final meanEdge = sEdge / cnt;
      final meanContrast = sContrast / cnt;
      if (meanEdge < sideMinEdge) sideMinEdge = meanEdge;
      edgeSum += meanEdge;
      contrastSum += meanContrast;
      extBgCleanSum += sExtClean / cnt;
      intFgSum += sIntFg / cnt;
    }

    final avgEdge = edgeSum * 0.25;
    final avgContrast = contrastSum * 0.25;
    final avgExtClean = extBgCleanSum * 0.25;
    final avgIntFg = intFgSum * 0.25;

    final ratioBonus = math.exp(-(ratioErr * ratioErr) / (2 * 0.16 * 0.16)) * 28.0;
    final targetCy = fromCameraGuide && h > w ? 0.46 : 0.50;
    final centerDist =
        math.sqrt(math.pow(cx / w - 0.5, 2) + math.pow(cy / h - targetCy, 2));
    final centerBonus = (1.0 - centerDist.clamp(0.0, 0.5) * 1.4) * 10.0;
    final symBonus = (wSym + hSym) * 6.0;
    final boundaryMaskBonus = (avgExtClean * 22.0) + (avgIntFg * 14.0);
    final areaBonus = math.min(area, 0.78) * 14.0;

    return avgEdge * 0.55 +
        sideMinEdge * 0.35 +
        avgContrast * 0.35 +
        ratioBonus +
        centerBonus +
        symBonus +
        boundaryMaskBonus +
        areaBonus;
  }

  // ---------------------------------------------------------------------------
  // 2. EXACT PROJECTIVE HOMOGRAPHY PERSPECTIVE WARP (BILINEAR)
  // ---------------------------------------------------------------------------

  /// Warps the 4-corner perspective `quad` in `src` into a clean upright rectangle.
  static img.Image warpPerspectiveCard(
    img.Image src,
    CardQuad quad, {
    int maxWidth = 1400,
  }) {
    final sw = src.width;
    final sh = src.height;
    final tl = CardPoint(quad.tl.x * (sw - 1), quad.tl.y * (sh - 1));
    final tr = CardPoint(quad.tr.x * (sw - 1), quad.tr.y * (sh - 1));
    final br = CardPoint(quad.br.x * (sw - 1), quad.br.y * (sh - 1));
    final bl = CardPoint(quad.bl.x * (sw - 1), quad.bl.y * (sh - 1));

    final topW = tl.distanceTo(tr);
    final botW = bl.distanceTo(br);
    final leftH = tl.distanceTo(bl);
    final rightH = tr.distanceTo(br);

    final estW = math.max(topW, botW);
    final estH = math.max(leftH, rightH);
    if (estW < 16 || estH < 16) return src;

    var outW = estW.round().clamp(64, maxWidth);
    var outH = estH.round().clamp(64, maxWidth);

    // If aspect ratio is close to standard ID-1 card, normalize cleanly to 1.586:1
    // so horizontal cards fill VisualCard without letterbox gaps.
    final rawRatio = estW / estH;
    if ((rawRatio - kIsoCardAspectRatio).abs() <= 0.25) {
      outH = math.max(64, (outW / kIsoCardAspectRatio).round());
    } else if ((estH / estW - kIsoCardAspectRatio).abs() <= 0.25) {
      outW = math.max(64, (outH / kIsoCardAspectRatio).round());
    } else if (outW > maxWidth) {
      outH = math.max(64, (outH * (maxWidth / outW)).round());
      outW = maxWidth;
    }

    // Solve homography mapping destination rectangle corners -> source quad corners.
    final hMat = _solveHomography(
      dstPts: [
        const CardPoint(0, 0),
        CardPoint((outW - 1).toDouble(), 0),
        CardPoint((outW - 1).toDouble(), (outH - 1).toDouble()),
        CardPoint(0, (outH - 1).toDouble()),
      ],
      srcPts: [tl, tr, br, bl],
    );
    if (hMat == null) {
      // Fallback axis-aligned crop if degenerate.
      final l = math.min(tl.x, bl.x).round().clamp(0, sw - 2);
      final t = math.min(tl.y, tr.y).round().clamp(0, sh - 2);
      final r = math.max(tr.x, br.x).round().clamp(l + 2, sw);
      final b = math.max(bl.y, br.y).round().clamp(t + 2, sh);
      return img.copyCrop(src, x: l, y: t, width: r - l, height: b - t);
    }

    final h0 = hMat[0];
    final h1 = hMat[1];
    final h2 = hMat[2];
    final h3 = hMat[3];
    final h4 = hMat[4];
    final h5 = hMat[5];
    final h6 = hMat[6];
    final h7 = hMat[7];

    final out = img.Image(width: outW, height: outH);
    final maxSx = sw - 1;
    final maxSy = sh - 1;

    for (var v = 0; v < outH; v++) {
      final hvX = h1 * v + h2;
      final hvY = h4 * v + h5;
      final hvW = h7 * v + 1.0;

      for (var u = 0; u < outW; u++) {
        final denom = h6 * u + hvW;
        if (denom.abs() < 1e-8) continue;
        final invD = 1.0 / denom;
        final sx = (h0 * u + hvX) * invD;
        final sy = (h3 * u + hvY) * invD;

        final x0 = sx.floor().clamp(0, maxSx);
        final y0 = sy.floor().clamp(0, maxSy);
        final x1 = (x0 + 1).clamp(0, maxSx);
        final y1 = (y0 + 1).clamp(0, maxSy);
        final fx = (sx - x0).clamp(0.0, 1.0);
        final fy = (sy - y0).clamp(0.0, 1.0);
        final ifx = 1.0 - fx;
        final ify = 1.0 - fy;

        final p00 = src.getPixel(x0, y0);
        final p10 = src.getPixel(x1, y0);
        final p01 = src.getPixel(x0, y1);
        final p11 = src.getPixel(x1, y1);

        final w00 = ifx * ify;
        final w10 = fx * ify;
        final w01 = ifx * fy;
        final w11 = fx * fy;

        final rr = (p00.r * w00 + p10.r * w10 + p01.r * w01 + p11.r * w11)
            .round()
            .clamp(0, 255);
        final gg = (p00.g * w00 + p10.g * w10 + p01.g * w01 + p11.g * w11)
            .round()
            .clamp(0, 255);
        final bb = (p00.b * w00 + p10.b * w10 + p01.b * w01 + p11.b * w11)
            .round()
            .clamp(0, 255);

        out.setPixelRgb(u, v, rr, gg, bb);
      }
    }

    return out;
  }

  // ---------------------------------------------------------------------------
  // 3. AUTO + MANUAL IMAGE ENHANCEMENT (WB, EXPOSURE, CONTRAST, SATURATION, SHARP)
  // ---------------------------------------------------------------------------

  /// Applies automated white-balance, adaptive exposure/levels, contrast,
  /// vibrance/saturation, and sharpening, combined with any manual user overrides.
  static img.Image enhanceCardImage(
    img.Image src, {
    CardEditParams params = const CardEditParams(),
  }) {
    final out = src.clone();
    final histL = Int32List(256);
    final histR = Int32List(256);
    final histG = Int32List(256);
    final histB = Int32List(256);
    var total = 0;
    var sumL = 0.0;
    var sumL2 = 0.0;
    var sumSat = 0.0;

    final x0 = (out.width * 0.05).round();
    final x1 = (out.width * 0.95).round();
    final y0 = (out.height * 0.05).round();
    final y1 = (out.height * 0.95).round();
    final step = out.width > 800 ? 3 : 2;

    for (var y = y0; y < y1; y += step) {
      for (var x = x0; x < x1; x += step) {
        final p = out.getPixel(x, y);
        final r = p.r.toInt().clamp(0, 255);
        final g = p.g.toInt().clamp(0, 255);
        final b = p.b.toInt().clamp(0, 255);
        final l = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
        histL[l]++;
        histR[r]++;
        histG[g]++;
        histB[b]++;
        sumL += l;
        sumL2 += l * l;

        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        if (maxC > 0) {
          sumSat += (maxC - minC) / maxC;
        }
        total++;
      }
    }

    var low = 0;
    var high = 255;
    var median = 128;
    var wbGainR = 1.0;
    var wbGainG = 1.0;
    var wbGainB = 1.0;
    var autoGamma = 1.0;
    var autoContrast = 1.0;
    var autoSat = 1.0;
    var autoBrightShift = 0.0;

    if (params.autoEnhance && total > 32) {
      low = _histPercentile(histL, total, 0.025);
      median = _histPercentile(histL, total, 0.50);
      high = _histPercentile(histL, total, 0.975);

      low = math.min(low, 44);
      high = math.max(high, 190);
      if (high - low < 68) {
        low = 0;
        high = 255;
      }

      // Gentle auto white balance based on 97th-percentile highlight white point.
      final r97 = _histPercentile(histR, total, 0.97).toDouble().clamp(64.0, 255.0);
      final g97 = _histPercentile(histG, total, 0.97).toDouble().clamp(64.0, 255.0);
      final b97 = _histPercentile(histB, total, 0.97).toDouble().clamp(64.0, 255.0);
      final ref = (r97 + g97 + b97) / 3.0;
      // Blend 42% toward neutral white point so brand colors stay authentic.
      wbGainR = (1.0 + ((ref / r97) - 1.0) * 0.42).clamp(0.88, 1.14);
      wbGainG = (1.0 + ((ref / g97) - 1.0) * 0.42).clamp(0.88, 1.14);
      wbGainB = (1.0 + ((ref / b97) - 1.0) * 0.42).clamp(0.88, 1.14);

      // Adaptive midtone exposure correction.
      if (median < 138) {
        final normMed = (median / 255.0).clamp(0.10, 0.54);
        autoGamma = (math.log(0.56) / math.log(normMed)).clamp(0.68, 0.95);
        autoBrightShift = 6.0;
      } else if (median > 218) {
        // Gently pull down over-bright white glare so printed text pops.
        autoGamma = 1.08;
      }

      // Adaptive contrast tuned to image's own luminance stdDev.
      final meanL = sumL / total;
      final variance = math.max(0.0, (sumL2 / total) - meanL * meanL);
      final stdDev = math.sqrt(variance);
      if (stdDev < 46) {
        autoContrast = 1.22;
      } else if (stdDev < 68) {
        autoContrast = 1.15;
      } else {
        autoContrast = 1.07;
      }

      // Adaptive saturation/vibrance boost for flat/washed-out camera captures.
      final meanSat = sumSat / total;
      if (meanSat < 0.18) {
        autoSat = 1.18;
      } else if (meanSat < 0.32) {
        autoSat = 1.12;
      } else {
        autoSat = 1.05;
      }
    }

    final totalContrast = autoContrast * params.contrast;
    final totalSat = autoSat * params.saturation;
    final brightShift = params.brightness * 255.0 + autoBrightShift;
    final span = math.max(1.0, (high - low).toDouble());

    // Build per-channel LUTs (includes white-balance + levels + gamma + contrast + brightness).
    Uint8List buildLut(double wbGain) {
      final lut = Uint8List(256);
      for (var i = 0; i < 256; i++) {
        final balanced = (i * wbGain).clamp(0.0, 255.0);
        var v = params.autoEnhance
            ? ((balanced - low) / span).clamp(0.0, 1.0)
            : (balanced / 255.0);
        if (autoGamma != 1.0) {
          v = math.pow(v, autoGamma).toDouble();
        }
        final scaled =
            ((v - 0.5) * totalContrast + 0.5) * 255.0 + brightShift;
        lut[i] = scaled.round().clamp(0, 255);
      }
      return lut;
    }

    final lutR = buildLut(wbGainR);
    final lutG = buildLut(wbGainG);
    final lutB = buildLut(wbGainB);
    final applySat = (totalSat - 1.0).abs() > 0.005;

    for (final p in out) {
      var r = lutR[p.r.toInt().clamp(0, 255)].toDouble();
      var g = lutG[p.g.toInt().clamp(0, 255)].toDouble();
      var b = lutB[p.b.toInt().clamp(0, 255)].toDouble();
      if (applySat) {
        final luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        r = luma + (r - luma) * totalSat;
        g = luma + (g - luma) * totalSat;
        b = luma + (b - luma) * totalSat;
      }
      p
        ..r = r.round().clamp(0, 255)
        ..g = g.round().clamp(0, 255)
        ..b = b.round().clamp(0, 255);
    }

    final sharpAmt = params.sharpness.clamp(0.0, 1.0);
    if (sharpAmt > 0.02) {
      return img.convolution(
        out,
        filter: [
          0, -0.35, 0,
          -0.35, 2.4, -0.35,
          0, -0.35, 0,
        ],
        amount: sharpAmt * 0.85,
      );
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // INTERNAL MATH & MORPHOLOGY HELPERS
  // ---------------------------------------------------------------------------

  static Float32List _blur3x3(Float32List src, int w, int h) {
    final dst = Float32List(w * h);
    for (var y = 0; y < h; y++) {
      final ym = math.max(0, y - 1) * w;
      final yc = y * w;
      final yp = math.min(h - 1, y + 1) * w;
      for (var x = 0; x < w; x++) {
        final xm = math.max(0, x - 1);
        final xp = math.min(w - 1, x + 1);
        dst[yc + x] = (src[ym + xm] +
                src[ym + x] * 2 +
                src[ym + xp] +
                src[yc + xm] * 2 +
                src[yc + x] * 4 +
                src[yc + xp] * 2 +
                src[yp + xm] +
                src[yp + x] * 2 +
                src[yp + xp]) /
            16.0;
      }
    }
    return dst;
  }

  static (double, double) _sobelAt(Float32List p, int w, int x, int y) {
    final r0 = (y - 1) * w;
    final r1 = y * w;
    final r2 = (y + 1) * w;
    final gx = -p[r0 + x - 1] +
        p[r0 + x + 1] -
        2 * p[r1 + x - 1] +
        2 * p[r1 + x + 1] -
        p[r2 + x - 1] +
        p[r2 + x + 1];
    final gy = -p[r0 + x - 1] -
        2 * p[r0 + x] -
        p[r0 + x + 1] +
        p[r2 + x - 1] +
        2 * p[r2 + x] +
        p[r2 + x + 1];
    return (gx * 0.25, gy * 0.25);
  }

  static _PlanarBg _fitPlanarBackground(
    Float32List r,
    Float32List g,
    Float32List b,
    int w,
    int h,
  ) {
    final border = <int>[];
    final mx = math.max(3, (w * 0.05).round());
    final my = math.max(3, (h * 0.05).round());
    for (var y = 0; y < h; y += 2) {
      for (var x = 0; x < w; x += 2) {
        if (x < mx || x >= w - mx || y < my || y >= h - my) {
          border.add(y * w + x);
        }
      }
    }

    _Plane3 fitChannel(List<int> idxs, Float32List ch) {
      var sxx = 0.0, sxy = 0.0, sx = 0.0;
      var syy = 0.0, sy = 0.0, n = 0.0;
      var sxz = 0.0, syz = 0.0, sz = 0.0;
      for (final i in idxs) {
        final x = (i % w).toDouble();
        final y = (i ~/ w).toDouble();
        final z = ch[i];
        sxx += x * x;
        sxy += x * y;
        sx += x;
        syy += y * y;
        sy += y;
        n += 1.0;
        sxz += x * z;
        syz += y * z;
        sz += z;
      }
      final sol = _solve3x3(
        [
          [sxx, sxy, sx],
          [sxy, syy, sy],
          [sx, sy, n],
        ],
        [sxz, syz, sz],
      );
      if (sol == null) return _Plane3(0, 0, n > 0 ? sz / n : 128);
      return _Plane3(sol[0], sol[1], sol[2]);
    }

    // Pass 1: coarse planar fit across full border ring.
    var pr = fitChannel(border, r);
    var pg = fitChannel(border, g);
    var pb = fitChannel(border, b);

    // Pass 2: trim top 30% outlier border pixels (e.g. finger or edge overlap).
    final residuals = <(int, double)>[];
    for (final i in border) {
      final x = (i % w).toDouble();
      final y = (i ~/ w).toDouble();
      final dr = r[i] - pr.eval(x, y);
      final dg = g[i] - pg.eval(x, y);
      final db = b[i] - pb.eval(x, y);
      residuals.add((i, math.sqrt(dr * dr + dg * dg + db * db)));
    }
    residuals.sort((a, b) => a.$2.compareTo(b.$2));
    final keepCount = math.max(12, (residuals.length * 0.70).round());
    final inliers = [for (var k = 0; k < keepCount; k++) residuals[k].$1];
    final mad = residuals[keepCount ~/ 2].$2;

    pr = fitChannel(inliers, r);
    pg = fitChannel(inliers, g);
    pb = fitChannel(inliers, b);
    return _PlanarBg(pr, pg, pb, mad);
  }

  static Uint8List _morphDilate(Uint8List src, int w, int h, int radius) {
    final tmp = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        var on = 0;
        final lo = math.max(0, x - radius);
        final hi = math.min(w - 1, x + radius);
        for (var k = lo; k <= hi; k++) {
          if (src[row + k] != 0) {
            on = 1;
            break;
          }
        }
        tmp[row + x] = on;
      }
    }
    final dst = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final lo = math.max(0, y - radius);
      final hi = math.min(h - 1, y + radius);
      for (var x = 0; x < w; x++) {
        var on = 0;
        for (var k = lo; k <= hi; k++) {
          if (tmp[k * w + x] != 0) {
            on = 1;
            break;
          }
        }
        dst[y * w + x] = on;
      }
    }
    return dst;
  }

  static Uint8List _morphErode(Uint8List src, int w, int h, int radius) {
    final tmp = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        var on = 1;
        final lo = math.max(0, x - radius);
        final hi = math.min(w - 1, x + radius);
        for (var k = lo; k <= hi; k++) {
          if (src[row + k] == 0) {
            on = 0;
            break;
          }
        }
        tmp[row + x] = on;
      }
    }
    final dst = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final lo = math.max(0, y - radius);
      final hi = math.min(h - 1, y + radius);
      for (var x = 0; x < w; x++) {
        var on = 1;
        for (var k = lo; k <= hi; k++) {
          if (tmp[k * w + x] == 0) {
            on = 0;
            break;
          }
        }
        dst[y * w + x] = on;
      }
    }
    return dst;
  }

  static void _fillInteriorHoles(Uint8List mask, int w, int h) {
    final n = w * h;
    final exterior = Uint8List(n);
    final queue = Int32List(n);
    var head = 0;
    var tail = 0;

    void enqueue(int i) {
      if (mask[i] == 0 && exterior[i] == 0) {
        exterior[i] = 1;
        queue[tail++] = i;
      }
    }

    for (var x = 0; x < w; x++) {
      enqueue(x);
      enqueue((h - 1) * w + x);
    }
    for (var y = 0; y < h; y++) {
      enqueue(y * w);
      enqueue(y * w + (w - 1));
    }

    while (head < tail) {
      final i = queue[head++];
      final x = i % w;
      final y = i ~/ w;
      if (x > 0) enqueue(i - 1);
      if (x < w - 1) enqueue(i + 1);
      if (y > 0) enqueue(i - w);
      if (y < h - 1) enqueue(i + w);
    }

    for (var i = 0; i < n; i++) {
      if (exterior[i] == 0) mask[i] = 1;
    }
  }

  static List<CardPoint> _convexHull(List<CardPoint> pts) {
    if (pts.length <= 3) return pts;
    final sorted = List<CardPoint>.from(pts)
      ..sort((a, b) => a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y));

    double cross(CardPoint o, CardPoint a, CardPoint b) =>
        (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);

    final lower = <CardPoint>[];
    for (final p in sorted) {
      while (lower.length >= 2 &&
          cross(lower[lower.length - 2], lower.last, p) <= 0) {
        lower.removeLast();
      }
      lower.add(p);
    }

    final upper = <CardPoint>[];
    for (var i = sorted.length - 1; i >= 0; i--) {
      final p = sorted[i];
      while (upper.length >= 2 &&
          cross(upper[upper.length - 2], upper.last, p) <= 0) {
        upper.removeLast();
      }
      upper.add(p);
    }

    lower.removeLast();
    upper.removeLast();
    return [...lower, ...upper];
  }

  static _Line2D _fitLineTLS(List<CardPoint> pts) {
    var mx = 0.0;
    var my = 0.0;
    for (final p in pts) {
      mx += p.x;
      my += p.y;
    }
    mx /= pts.length;
    my /= pts.length;

    var sxx = 0.0;
    var syy = 0.0;
    var sxy = 0.0;
    for (final p in pts) {
      final dx = p.x - mx;
      final dy = p.y - my;
      sxx += dx * dx;
      syy += dy * dy;
      sxy += dx * dy;
    }

    // Smallest eigenvector of 2x2 covariance matrix gives the line normal (a, b).
    final theta = 0.5 * math.atan2(2 * sxy, sxx - syy);
    final nx = -math.sin(theta);
    final ny = math.cos(theta);
    return _Line2D(nx, ny, -(nx * mx + ny * my));
  }

  static CardPoint? _intersectLines(_Line2D l1, _Line2D l2) {
    final det = l1.a * l2.b - l2.a * l1.b;
    if (det.abs() < 1e-6) return null;
    final x = (l1.b * l2.c - l2.b * l1.c) / det;
    final y = (l2.a * l1.c - l1.a * l2.c) / det;
    if (!x.isFinite || !y.isFinite) return null;
    return CardPoint(x, y);
  }

  static double _percentile(Float32List data, double q) {
    if (data.isEmpty) return 0;
    final step = math.max(1, data.length ~/ 4096);
    final sample = <double>[
      for (var i = 0; i < data.length; i += step) data[i],
    ]..sort();
    return sample[(sample.length * q).floor().clamp(0, sample.length - 1)];
  }

  static int _histPercentile(Int32List hist, int total, double q) {
    final target = (total * q).round();
    var acc = 0;
    for (var i = 0; i < 256; i++) {
      acc += hist[i];
      if (acc >= target) return i;
    }
    return 255;
  }

  static List<double>? _solve3x3(List<List<double>> a, List<double> b) {
    final m = [
      [a[0][0], a[0][1], a[0][2], b[0]],
      [a[1][0], a[1][1], a[1][2], b[1]],
      [a[2][0], a[2][1], a[2][2], b[2]],
    ];
    return _gaussianElimination(m, 3);
  }

  static List<double>? _solveHomography({
    required List<CardPoint> dstPts,
    required List<CardPoint> srcPts,
  }) {
    final mat = List.generate(8, (_) => List<double>.filled(9, 0.0));
    for (var i = 0; i < 4; i++) {
      final u = dstPts[i].x;
      final v = dstPts[i].y;
      final x = srcPts[i].x;
      final y = srcPts[i].y;
      final r1 = i * 2;
      final r2 = r1 + 1;

      mat[r1][0] = u;
      mat[r1][1] = v;
      mat[r1][2] = 1;
      mat[r1][6] = -x * u;
      mat[r1][7] = -x * v;
      mat[r1][8] = x;

      mat[r2][3] = u;
      mat[r2][4] = v;
      mat[r2][5] = 1;
      mat[r2][6] = -y * u;
      mat[r2][7] = -y * v;
      mat[r2][8] = y;
    }
    return _gaussianElimination(mat, 8);
  }

  static List<double>? _gaussianElimination(List<List<double>> m, int n) {
    for (var col = 0; col < n; col++) {
      var pivot = col;
      var maxAbs = m[col][col].abs();
      for (var row = col + 1; row < n; row++) {
        final v = m[row][col].abs();
        if (v > maxAbs) {
          maxAbs = v;
          pivot = row;
        }
      }
      if (maxAbs < 1e-10) return null;
      if (pivot != col) {
        final tmp = m[col];
        m[col] = m[pivot];
        m[pivot] = tmp;
      }
      final div = m[col][col];
      for (var j = col; j <= n; j++) {
        m[col][j] /= div;
      }
      for (var row = 0; row < n; row++) {
        if (row == col) continue;
        final factor = m[row][col];
        if (factor.abs() < 1e-12) continue;
        for (var j = col; j <= n; j++) {
          m[row][j] -= factor * m[col][j];
        }
      }
    }
    return [for (var i = 0; i < n; i++) m[i][n]];
  }
}

class _Line2D {
  const _Line2D(this.a, this.b, this.c);

  factory _Line2D.fromPoints(CardPoint p1, CardPoint p2) {
    final a = p1.y - p2.y;
    final b = p2.x - p1.x;
    final norm = math.max(1e-8, math.sqrt(a * a + b * b));
    final na = a / norm;
    final nb = b / norm;
    return _Line2D(na, nb, -(na * p1.x + nb * p1.y));
  }

  final double a;
  final double b;
  final double c;
}

class _Plane3 {
  const _Plane3(this.a, this.b, this.c);
  final double a;
  final double b;
  final double c;
  double eval(double x, double y) => a * x + b * y + c;
}

class _PlanarBg {
  const _PlanarBg(this.r, this.g, this.b, this.mad);
  final _Plane3 r;
  final _Plane3 g;
  final _Plane3 b;
  final double mad;

  double evalR(int x, int y) => r.eval(x.toDouble(), y.toDouble());
  double evalG(int x, int y) => g.eval(x.toDouble(), y.toDouble());
  double evalB(int x, int y) => b.eval(x.toDouble(), y.toDouble());
}
