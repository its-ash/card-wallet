import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:theme/theme.dart';

import '../core/bank_catalog.dart';
import '../core/card_model.dart';
import 'visual_card.dart';

/// Cylindrical 3D vertical Rolodex / Cover Flow wheel with an A–Z index rail.
///
/// Optimized for locked 60/120fps scrolling:
/// - Each card face is built once and cached inside a [RepaintBoundary] GPU layer.
/// - Zero per-card [Opacity] `saveLayer` allocations (smooth static edge vignettes).
/// - Zero full-deck `setState` on page change or rail scrub ([ValueNotifier]s).
/// - Pre-decodes wallet artwork at exact display pixel width via [precacheImage].
class CoverFlowCardDeck extends StatefulWidget {
  const CoverFlowCardDeck({
    super.key,
    required this.cards,
    required this.onTapCard,
    this.onLongPressCard,
    this.onQuickCopy,
    this.photoLookup,
  });

  final List<CardItem> cards;
  final ValueChanged<CardItem> onTapCard;
  final ValueChanged<CardItem>? onLongPressCard;
  final ValueChanged<CardItem>? onQuickCopy;
  final Uint8List? Function(String? photoId)? photoLookup;

  @override
  State<CoverFlowCardDeck> createState() => _CoverFlowCardDeckState();
}

class _CoverFlowCardDeckState extends State<CoverFlowCardDeck> {
  static const int _loopBaseCycles = 4000;
  static const double _stepAngle = 0.34; // ~19.5° per card -> 4 cards per half
  static const double _maxVisibleDelta = 4.35;
  static const BorderRadius _cardRadius = BorderRadius.all(Radius.circular(20));
  static final RegExp _upperAlpha = RegExp(r'[A-Z]');

  static const BoxDecoration _idleDecoration = BoxDecoration();

  static final BoxDecoration _focusedDecoration = BoxDecoration(
    borderRadius: _cardRadius,
    border: Border.all(
      color: Colors.white.withValues(alpha: 0.26),
      width: 1.0,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.68),
        blurRadius: 24,
        spreadRadius: 2,
        offset: const Offset(0, 12),
      ),
    ],
  );

  late PageController _pageController;
  late ValueNotifier<int> _rawPageNotifier;
  final ValueNotifier<String?> _scrubbingLetterNotifier = ValueNotifier(null);
  final ValueNotifier<bool> _isScrollingNotifier = ValueNotifier(false);
  late Listenable _deckListenable;
  late Listenable _railListenable;

  Map<String, int> _letterIndex = const {};
  List<String> _letters = const [];
  List<Widget> _cardFaceCache = const [];
  int _cachedDecodeWidth = 0;
  bool _precachedOnce = false;

  bool get _canLoop => widget.cards.length >= 5;

  int _cardIndexFor(int raw) {
    final n = widget.cards.length;
    if (n == 0) return 0;
    return ((raw % n) + n) % n;
  }

  int _initialRawPage(int count, int cardIndex) {
    if (count >= 5) return _loopBaseCycles * count + cardIndex;
    return cardIndex.clamp(0, math.max(0, count - 1));
  }

  static String _letterFor(CardItem card) {
    final title = card.label.trim().isNotEmpty
        ? card.label.trim()
        : card.kind.displayName;
    if (title.isEmpty) return '#';
    final ch = title[0].toUpperCase();
    return _upperAlpha.hasMatch(ch) ? ch : '#';
  }

  void _rebuildLetterIndex() {
    final map = <String, int>{};
    for (var i = 0; i < widget.cards.length; i++) {
      map.putIfAbsent(_letterFor(widget.cards[i]), () => i);
    }
    _letterIndex = map;
    _letters = map.keys.toList(growable: false);
  }

  void _rebuildCardFaceCache(int decodeWidth) {
    _cachedDecodeWidth = decodeWidth;
    _cardFaceCache = List<Widget>.generate(
      widget.cards.length,
      (i) {
        final card = widget.cards[i];
        final photoBytes = widget.photoLookup?.call(card.frontPhotoId);
        return RepaintBoundary(
          key: ValueKey(
            'face_${card.id}_${card.designId}_${photoBytes?.length ?? 0}_${card.updatedAt.millisecondsSinceEpoch}',
          ),
          child: VisualCard(
            card: card,
            revealNumber: false,
            showShadow: false,
            imageCacheWidth: decodeWidth,
            frontPhotoBytes: photoBytes,
          ),
        );
      },
      growable: false,
    );
  }

  void _precacheWalletArtwork(int decodeWidth) {
    if (!mounted) return;
    final seenAssets = <String>{};
    for (final card in widget.cards) {
      if (!card.isPayment) continue;
      final asset = BankCatalog.designById(card.designId).imageAsset;
      if (asset == null || !seenAssets.add(asset)) continue;
      final provider = ResizeImage(AssetImage(asset), width: decodeWidth);
      unawaited(precacheImage(provider, context).catchError((_) {}));
    }
  }

  @override
  void initState() {
    super.initState();
    final initialRaw = _initialRawPage(widget.cards.length, 0);
    _rawPageNotifier = ValueNotifier<int>(initialRaw);
    _pageController = PageController(
      initialPage: initialRaw,
      viewportFraction: 0.20,
    );
    _deckListenable = Listenable.merge([_pageController, _isScrollingNotifier]);
    _railListenable = Listenable.merge([
      _rawPageNotifier,
      _scrubbingLetterNotifier,
    ]);
    _rebuildLetterIndex();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final approxCardW = (size.width - 48).clamp(220.0, 420.0);
    final decodeW = (approxCardW * dpr).round().clamp(640, 1024);
    if (_cardFaceCache.length != widget.cards.length ||
        (_cachedDecodeWidth - decodeW).abs() > 64) {
      _rebuildCardFaceCache(decodeW);
    }
    if (!_precachedOnce) {
      _precachedOnce = true;
      _precacheWalletArtwork(decodeW);
    }
  }

  @override
  void didUpdateWidget(covariant CoverFlowCardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cards, widget.cards)) {
      _rebuildLetterIndex();
      final decodeW = _cachedDecodeWidth > 0 ? _cachedDecodeWidth : 960;
      _rebuildCardFaceCache(decodeW);
      _precacheWalletArtwork(decodeW);
    }
    if (oldWidget.cards.length != widget.cards.length) {
      final n = widget.cards.length;
      final preserved =
          n == 0 ? 0 : _cardIndexFor(_rawPageNotifier.value).clamp(0, n - 1);
      final nextRaw = _initialRawPage(n, preserved);
      _rawPageNotifier.value = nextRaw;
      _pageController.dispose();
      _pageController = PageController(
        initialPage: nextRaw,
        viewportFraction: 0.20,
      );
      _deckListenable = Listenable.merge([_pageController, _isScrollingNotifier]);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _rawPageNotifier.dispose();
    _scrubbingLetterNotifier.dispose();
    _isScrollingNotifier.dispose();
    super.dispose();
  }

  double _currentPage() {
    if (_pageController.hasClients && _pageController.position.haveDimensions) {
      return _pageController.page ?? _rawPageNotifier.value.toDouble();
    }
    return _rawPageNotifier.value.toDouble();
  }

  double _cylinderRadius(double deckH, double cardH) {
    final edgeMargin = math.max(12.0, cardH * 0.10);
    return math.max(cardH * 0.9, (deckH / 2) - edgeMargin);
  }

  /// True circular cylinder projection around vertical center (`deckH / 2`).
  ({double cy, double scale, double angleX, double shade}) _cylinderTransform(
    double delta,
    double deckH,
    double cardH,
  ) {
    final theta = (delta * _stepAngle).clamp(-math.pi * 0.495, math.pi * 0.495);
    final depth = math.cos(theta).clamp(0.0, 1.0);
    final radius = _cylinderRadius(deckH, cardH);

    final cy = (deckH / 2) + radius * math.sin(theta);
    final scale = 0.70 + 0.30 * math.pow(depth, 0.75);
    final angleX = theta * 0.84;
    final shade = (1.0 - depth) * 0.50;

    return (cy: cy, scale: scale, angleX: angleX, shade: shade);
  }

  int _targetRawPageForCard(int targetCardIndex) {
    final n = widget.cards.length;
    if (!_canLoop || n == 0) return targetCardIndex;
    final currentRaw = _rawPageNotifier.value;
    final currentIdx = _cardIndexFor(currentRaw);
    var diff = (targetCardIndex - currentIdx) % n;
    if (diff > n / 2) diff -= n;
    if (diff < -n / 2) diff += n;
    return currentRaw + diff;
  }

  void _jumpToLetter(int targetCardIndex, {required bool animate}) {
    if (!_pageController.hasClients) return;
    final targetRaw = _targetRawPageForCard(targetCardIndex);
    if (targetRaw != _rawPageNotifier.value) {
      HapticFeedback.selectionClick();
    }
    if (animate) {
      _pageController.animateToPage(
        targetRaw,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _pageController.jumpToPage(targetRaw);
    }
  }

  void _handleTap(
    Offset localPos,
    double deckW,
    double deckH,
    double cardW,
    double cardH,
    double page,
  ) {
    final n = widget.cards.length;
    if (n == 0) return;
    final centerX = deckW / 2;
    final base = page.round();
    final minSlot = _canLoop ? base - 4 : math.max(0, base - 4);
    final maxSlot = _canLoop ? base + 4 : math.min(n - 1, base + 4);

    final slots = <int>[for (var s = minSlot; s <= maxSlot; s++) s]
      ..sort((a, b) => (a - page).abs().compareTo((b - page).abs()));

    final activeRaw = _rawPageNotifier.value;
    for (final slot in slots) {
      final delta = slot - page;
      if (delta.abs() > _maxVisibleDelta) continue;
      final t = _cylinderTransform(delta, deckH, cardH);
      final halfW = (cardW * t.scale) / 2;
      final halfH = (cardH * t.scale * math.cos(t.angleX).abs()) / 2;
      final rect = Rect.fromLTRB(
        centerX - halfW,
        t.cy - math.max(halfH, 16),
        centerX + halfW,
        t.cy + math.max(halfH, 16),
      );
      if (rect.contains(localPos)) {
        if (slot == activeRaw) {
          widget.onTapCard(widget.cards[_cardIndexFor(slot)]);
        } else {
          _pageController.animateToPage(
            slot,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          );
        }
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.cards.length;
    if (n == 0) return const SizedBox.shrink();

    final colors = context.colors;
    final text = context.text;
    final isDark = context.isDark;
    final edgeBg = isDark ? const Color(0xFF000000) : colors.background;
    final showRail = n > 1 && _letters.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              // Centered 3D Cylindrical Roll Wheel filling full screen height
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final deckW = constraints.maxWidth;
                    final deckH = constraints.maxHeight;
                    final maxW = (deckW - 14).clamp(220.0, 420.0);
                    final cardH = math.min(
                      maxW / kCardAspectRatio,
                      (deckH * 0.42).clamp(135.0, 255.0),
                    );
                    final cardW = cardH * kCardAspectRatio;
                    final dpr = MediaQuery.devicePixelRatioOf(context);
                    final decodeW = (cardW * dpr).round().clamp(640, 1024);
                    if (_cardFaceCache.length != n ||
                        (_cachedDecodeWidth - decodeW).abs() > 64) {
                      _rebuildCardFaceCache(decodeW);
                    }

                    return ClipRect(
                      child: Stack(
                        children: [
                          // Z-sorted GPU-cached cylindrical cards
                          Positioned.fill(
                            child: IgnorePointer(
                              child: RepaintBoundary(
                                child: AnimatedBuilder(
                                  animation: _deckListenable,
                                  builder: (context, _) {
                                    final page = _currentPage();
                                    final base = page.round();
                                    final minSlot = _canLoop
                                        ? base - 4
                                        : math.max(0, base - 4);
                                    final maxSlot = _canLoop
                                        ? base + 4
                                        : math.min(n - 1, base + 4);

                                    final slots = <int>[
                                      for (var s = minSlot; s <= maxSlot; s++)
                                        if ((s - page).abs() <=
                                            _maxVisibleDelta)
                                          s,
                                    ];
                                    // Furthest cards paint first; center card paints LAST on top.
                                    slots.sort((a, b) => (b - page)
                                        .abs()
                                        .compareTo((a - page).abs()));

                                    final settled =
                                        !_isScrollingNotifier.value;
                                    final activeRaw = _rawPageNotifier.value;

                                    return Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        for (final slot in slots)
                                          _buildCylinderCard(
                                            slot: slot,
                                            page: page,
                                            deckW: deckW,
                                            deckH: deckH,
                                            cardW: cardW,
                                            cardH: cardH,
                                            attachHero:
                                                settled && slot == activeRaw,
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),

                          // Zero-cost top & bottom edge vignette (replaces per-card Opacity saveLayers!)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: 36,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      edgeBg,
                                      edgeBg.withValues(alpha: 0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            height: 36,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      edgeBg,
                                      edgeBg.withValues(alpha: 0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Native vertical PageView gesture surface (smooth momentum + snap)
                          Positioned.fill(
                            child: NotificationListener<ScrollNotification>(
                              onNotification: (n) {
                                if (n is ScrollStartNotification) {
                                  if (!_isScrollingNotifier.value) {
                                    _isScrollingNotifier.value = true;
                                  }
                                } else if (n is ScrollEndNotification) {
                                  if (_isScrollingNotifier.value) {
                                    _isScrollingNotifier.value = false;
                                  }
                                }
                                return false;
                              },
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onTapUp: (details) => _handleTap(
                                  details.localPosition,
                                  deckW,
                                  deckH,
                                  cardW,
                                  cardH,
                                  _currentPage(),
                                ),
                                onLongPress: widget.onLongPressCard == null
                                    ? null
                                    : () => widget.onLongPressCard!(
                                          widget.cards[
                                              _cardIndexFor(_rawPageNotifier.value)],
                                        ),
                                child: PageView.builder(
                                  controller: _pageController,
                                  scrollDirection: Axis.vertical,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: _canLoop ? null : n,
                                  onPageChanged: (raw) {
                                    HapticFeedback.selectionClick();
                                    _rawPageNotifier.value = raw;
                                  },
                                  itemBuilder: (_, _) =>
                                      const SizedBox.expand(),
                                ),
                              ),
                            ),
                          ),

                          // Floating letter indicator while scrubbing the right A–Z rail
                          Positioned(
                            right: 12,
                            top: (deckH - 58) / 2,
                            child: IgnorePointer(
                              child: ValueListenableBuilder<String?>(
                                valueListenable: _scrubbingLetterNotifier,
                                builder: (context, scrubbingLetter, _) {
                                  if (scrubbingLetter == null) {
                                    return const SizedBox.shrink();
                                  }
                                  return Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: colors.text,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.4),
                                          blurRadius: 16,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      scrubbingLetter,
                                      style: text.headlineSmall?.copyWith(
                                        color: colors.background,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Right-side A–Z Alphabet Rail (rebuilds only active pill on page change)
              if (showRail)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: AnimatedBuilder(
                    animation: _railListenable,
                    builder: (context, _) {
                      final active =
                          widget.cards[_cardIndexFor(_rawPageNotifier.value)];
                      final currentLetter =
                          _scrubbingLetterNotifier.value ?? _letterFor(active);
                      return _AlphabetRail(
                        letters: _letters,
                        activeLetter: currentLetter,
                        onTapLetter: (letter) {
                          final idx = _letterIndex[letter];
                          if (idx != null) _jumpToLetter(idx, animate: true);
                        },
                        onScrubLetter: (letter) {
                          _scrubbingLetterNotifier.value = letter;
                          if (letter == null) return;
                          final idx = _letterIndex[letter];
                          if (idx != null) _jumpToLetter(idx, animate: false);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),

        // Compact focused card quick-copy bar (updates via ValueListenableBuilder only)
        ValueListenableBuilder<int>(
          valueListenable: _rawPageNotifier,
          builder: (context, rawPage, _) {
            final activeIdx = _cardIndexFor(rawPage);
            final active = widget.cards[activeIdx];
            final bank = BankCatalog.bankById(active.bankId);

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onTapCard(active),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    active.label.isNotEmpty
                                        ? active.label
                                        : active.kind.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.titleSmall?.copyWith(
                                      color: colors.text,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${activeIdx + 1}/$n',
                                  style: text.labelSmall?.copyWith(
                                    color: colors.textSubtle,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              active.isPayment
                                  ? '${bank.name}  •  ${active.maskedNumber}'
                                  : '${active.kind.displayName}  •  ${active.maskedNumber}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.onQuickCopy != null &&
                        active.copyableNumber.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      UiButton(
                        'Copy',
                        icon: Icons.copy_rounded,
                        variant: UiButtonVariant.secondary,
                        size: UiSize.sm,
                        onPressed: () => widget.onQuickCopy!(active),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCylinderCard({
    required int slot,
    required double page,
    required double deckW,
    required double deckH,
    required double cardW,
    required double cardH,
    required bool attachHero,
  }) {
    final cardIdx = _cardIndexFor(slot);
    final card = widget.cards[cardIdx];
    final delta = slot - page;
    final absDelta = delta.abs();
    final t = _cylinderTransform(delta, deckH, cardH);
    final isFocused = absDelta < 0.35;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0019)
      ..rotateX(t.angleX)
      ..scaleByDouble(t.scale, t.scale, 1.0, 1.0);

    // Reuse cached RepaintBoundary face -> zero VisualCard rebuilds per frame!
    // Keep tree shape 100% static across all deltas so RepaintBoundary never remounts mid-scroll.
    Widget cardBody = DecoratedBox(
      decoration: isFocused ? _focusedDecoration : _idleDecoration,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _cardFaceCache[cardIdx],
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: _cardRadius,
              color: t.shade > 0.012
                  ? Colors.black.withValues(alpha: t.shade)
                  : Colors.transparent,
            ),
          ),
        ],
      ),
    );

    if (attachHero) {
      cardBody = Hero(
        tag: 'card-hero-${card.id}',
        flightShuttleBuilder: (context, anim, dir, from, to) => Material(
          color: Colors.transparent,
          child: to.widget,
        ),
        child: Material(
          color: Colors.transparent,
          child: cardBody,
        ),
      );
    }

    return Positioned(
      key: ValueKey('slot_$slot'),
      left: (deckW - cardW) / 2,
      top: t.cy - cardH / 2,
      width: cardW,
      height: cardH,
      child: Transform(
        alignment: Alignment.center,
        transform: matrix,
        child: cardBody,
      ),
    );
  }
}

class _AlphabetRail extends StatelessWidget {
  const _AlphabetRail({
    required this.letters,
    required this.activeLetter,
    required this.onTapLetter,
    required this.onScrubLetter,
  });

  final List<String> letters;
  final String activeLetter;
  final ValueChanged<String> onTapLetter;
  final ValueChanged<String?> onScrubLetter;

  void _scrubAt(double localY, double totalHeight) {
    if (letters.isEmpty || totalHeight <= 0) return;
    final idx = ((localY / totalHeight) * letters.length)
        .floor()
        .clamp(0, letters.length - 1);
    onScrubLetter(letters[idx]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const itemHeight = 28.0;
    final railHeight = letters.length * itemHeight + 12;

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final clampedHeight = math.min(railHeight, constraints.maxHeight - 16);
          final actualItemH =
              ((clampedHeight - 12) / letters.length).clamp(16.0, 30.0);
          final innerHeight = actualItemH * letters.length;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (d) =>
                _scrubAt(d.localPosition.dy - 6, innerHeight),
            onVerticalDragUpdate: (d) =>
                _scrubAt(d.localPosition.dy - 6, innerHeight),
            onVerticalDragEnd: (_) => onScrubLetter(null),
            onVerticalDragCancel: () => onScrubLetter(null),
            child: Container(
              width: 28,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final letter in letters)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTapLetter(letter),
                      child: SizedBox(
                        width: 28,
                        height: actualItemH,
                        child: Center(
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: letter == activeLetter
                                  ? colors.text
                                  : Colors.transparent,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              letter,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: letter == activeLetter
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: letter == activeLetter
                                    ? colors.background
                                    : colors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
