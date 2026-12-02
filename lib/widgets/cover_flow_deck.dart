import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:theme/theme.dart';

import '../core/bank_catalog.dart';
import '../core/card_model.dart';
import 'visual_card.dart';

/// Cylindrical 3D vertical Rolodex / Cover Flow wheel with an A–Z index rail.
///
/// The highlighted card stays locked at the vertical center while 3–4 cards
/// roll smoothly along a true `sin(θ)/cos(θ)` cylinder above and below, filling
/// the full available screen height edge-to-edge. Loops seamlessly when 5+ cards
/// exist so the drum is always full on both top and bottom.
class CoverFlowCardDeck extends StatefulWidget {
  const CoverFlowCardDeck({
    super.key,
    required this.cards,
    required this.onTapCard,
    this.onLongPressCard,
    this.onQuickCopy,
  });

  final List<CardItem> cards;
  final ValueChanged<CardItem> onTapCard;
  final ValueChanged<CardItem>? onLongPressCard;
  final ValueChanged<CardItem>? onQuickCopy;

  @override
  State<CoverFlowCardDeck> createState() => _CoverFlowCardDeckState();
}

class _CoverFlowCardDeckState extends State<CoverFlowCardDeck> {
  static const int _loopBaseCycles = 4000;
  static const double _stepAngle = 0.34; // ~19.5° per card -> 4 cards per half
  static const double _maxVisibleDelta = 4.4;

  late PageController _pageController;
  int _rawPage = 0;
  String? _scrubbingLetter;

  bool get _canLoop => widget.cards.length >= 5;

  int get _activeIndex {
    final n = widget.cards.length;
    if (n == 0) return 0;
    return ((_rawPage % n) + n) % n;
  }

  int _initialRawPage(int count, int cardIndex) {
    if (count >= 5) return _loopBaseCycles * count + cardIndex;
    return cardIndex.clamp(0, math.max(0, count - 1));
  }

  @override
  void initState() {
    super.initState();
    _rawPage = _initialRawPage(widget.cards.length, 0);
    _pageController = PageController(
      initialPage: _rawPage,
      viewportFraction: 0.20,
    );
  }

  @override
  void didUpdateWidget(covariant CoverFlowCardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cards.length != widget.cards.length) {
      final n = widget.cards.length;
      final preserved = n == 0 ? 0 : _activeIndex.clamp(0, n - 1);
      final nextRaw = _initialRawPage(n, preserved);
      _rawPage = nextRaw;
      _pageController.dispose();
      _pageController = PageController(
        initialPage: nextRaw,
        viewportFraction: 0.20,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  static String _letterFor(CardItem card) {
    final title = card.label.trim().isNotEmpty
        ? card.label.trim()
        : card.kind.displayName;
    if (title.isEmpty) return '#';
    final ch = title[0].toUpperCase();
    return RegExp(r'[A-Z]').hasMatch(ch) ? ch : '#';
  }

  Map<String, int> _buildLetterIndex() {
    final map = <String, int>{};
    for (var i = 0; i < widget.cards.length; i++) {
      map.putIfAbsent(_letterFor(widget.cards[i]), () => i);
    }
    return map;
  }

  double _currentPage() {
    if (_pageController.hasClients && _pageController.position.haveDimensions) {
      return _pageController.page ?? _rawPage.toDouble();
    }
    return _rawPage.toDouble();
  }

  double _cylinderRadius(double deckH, double cardH) {
    // Stretch top and bottom rolled cards cleanly to ~14dp of the viewport edges.
    final edgeMargin = math.max(12.0, cardH * 0.10);
    return math.max(cardH * 0.9, (deckH / 2) - edgeMargin);
  }

  /// True circular cylinder projection around vertical center (`deckH / 2`).
  ({double cy, double scale, double angleX, double shade, double opacity})
      _cylinderTransform(double delta, double deckH, double cardH) {
    final theta = (delta * _stepAngle).clamp(-math.pi * 0.495, math.pi * 0.495);
    final depth = math.cos(theta).clamp(0.0, 1.0); // 1 at center -> 0 at horizon
    final radius = _cylinderRadius(deckH, cardH);

    final cy = (deckH / 2) + radius * math.sin(theta);
    final scale = 0.70 + 0.30 * math.pow(depth, 0.75);
    // Physically authentic 3D cylinder pitch: outer edges recede away from viewer.
    final angleX = theta * 0.84;
    // Ambient cylinder shadow darkening cards as they roll away from center light.
    final shade = (1.0 - depth) * 0.48;

    final absD = delta.abs();
    final double opacity;
    if (absD <= 3.6) {
      opacity = 1.0;
    } else if (absD <= _maxVisibleDelta) {
      opacity = ((_maxVisibleDelta - absD) / (_maxVisibleDelta - 3.6))
          .clamp(0.0, 1.0);
    } else {
      opacity = 0.0;
    }

    return (
      cy: cy,
      scale: scale,
      angleX: angleX,
      shade: shade,
      opacity: opacity,
    );
  }

  int _targetRawPageForCard(int targetCardIndex) {
    final n = widget.cards.length;
    if (!_canLoop || n == 0) return targetCardIndex;
    final currentIdx = _activeIndex;
    var diff = (targetCardIndex - currentIdx) % n;
    if (diff > n / 2) diff -= n;
    if (diff < -n / 2) diff += n;
    return _rawPage + diff;
  }

  void _jumpToLetter(int targetCardIndex, {required bool animate}) {
    if (!_pageController.hasClients) return;
    final targetRaw = _targetRawPageForCard(targetCardIndex);
    if (targetRaw != _rawPage) {
      HapticFeedback.selectionClick();
    }
    if (animate) {
      _pageController.animateToPage(
        targetRaw,
        duration: const Duration(milliseconds: 360),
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

    // Hit-test front-to-back so the centered popped-up card always wins first.
    final slots = <int>[for (var s = minSlot; s <= maxSlot; s++) s]
      ..sort((a, b) => (a - page).abs().compareTo((b - page).abs()));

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
        if (slot == _rawPage) {
          final cardIdx = ((slot % n) + n) % n;
          widget.onTapCard(widget.cards[cardIdx]);
        } else {
          _pageController.animateToPage(
            slot,
            duration: const Duration(milliseconds: 340),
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

    final activeIdx = _activeIndex;
    final active = widget.cards[activeIdx];
    final activeLetter = _letterFor(active);
    final letterIndex = _buildLetterIndex();
    final letters = letterIndex.keys.toList();
    final showRail = n > 1 && letters.isNotEmpty;

    final colors = context.colors;
    final text = context.text;
    final bank = BankCatalog.bankById(active.bankId);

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

                    return ClipRect(
                      child: Stack(
                        children: [
                          // Visual Z-sorted cylindrical cards (center card always dead-center on top)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: _pageController,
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
                                      if ((s - page).abs() <= _maxVisibleDelta)
                                        s,
                                  ];
                                  // Furthest cards paint first; center card paints LAST on top.
                                  slots.sort((a, b) => (b - page)
                                      .abs()
                                      .compareTo((a - page).abs()));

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
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),

                          // Native vertical PageView gesture surface (smooth momentum + snap)
                          Positioned.fill(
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
                                  : () => widget.onLongPressCard!(active),
                              child: PageView.builder(
                                controller: _pageController,
                                scrollDirection: Axis.vertical,
                                physics: const BouncingScrollPhysics(),
                                itemCount: _canLoop ? null : n,
                                onPageChanged: (raw) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _rawPage = raw);
                                },
                                itemBuilder: (_, _) => const SizedBox.expand(),
                              ),
                            ),
                          ),

                          // Floating letter indicator while scrubbing the right A–Z rail
                          if (_scrubbingLetter != null)
                            Positioned(
                              right: 12,
                              top: (deckH - 58) / 2,
                              child: IgnorePointer(
                                child: Container(
                                  width: 58,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    color: colors.text,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.4),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _scrubbingLetter!,
                                    style: text.headlineSmall?.copyWith(
                                      color: colors.background,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Right-side A–Z Alphabet Rail
              if (showRail)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _AlphabetRail(
                    letters: letters,
                    activeLetter: _scrubbingLetter ?? activeLetter,
                    onTapLetter: (letter) {
                      final idx = letterIndex[letter];
                      if (idx != null) _jumpToLetter(idx, animate: true);
                    },
                    onScrubLetter: (letter) {
                      if (letter == null) {
                        setState(() => _scrubbingLetter = null);
                        return;
                      }
                      setState(() => _scrubbingLetter = letter);
                      final idx = letterIndex[letter];
                      if (idx != null) _jumpToLetter(idx, animate: false);
                    },
                  ),
                ),
            ],
          ),
        ),

        // Compact focused card quick-copy bar pinned cleanly at bottom
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
  }) {
    final n = widget.cards.length;
    final cardIdx = ((slot % n) + n) % n;
    final card = widget.cards[cardIdx];
    final delta = slot - page;
    final absDelta = delta.abs();
    final t = _cylinderTransform(delta, deckH, cardH);
    final isFocused = absDelta < 0.35;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0019)
      ..rotateX(t.angleX)
      ..scaleByDouble(t.scale, t.scale, 1.0, 1.0);

    Widget cardView = VisualCard(
      card: card,
      revealNumber: false,
    );

    if (t.shade > 0.01) {
      cardView = ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            cardView,
            ColoredBox(color: Colors.black.withValues(alpha: t.shade)),
          ],
        ),
      );
    }

    if (isFocused) {
      cardView = Hero(
        tag: 'card-hero-${card.id}',
        flightShuttleBuilder: (context, anim, dir, from, to) => Material(
          color: Colors.transparent,
          child: to.widget,
        ),
        child: Material(
          color: Colors.transparent,
          child: cardView,
        ),
      );
    }

    return Positioned(
      left: (deckW - cardW) / 2,
      top: t.cy - cardH / 2,
      width: cardW,
      height: cardH,
      child: Opacity(
        opacity: t.opacity,
        child: Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: Container(
            decoration: isFocused
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.24),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.72),
                        blurRadius: 32,
                        spreadRadius: 3,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  )
                : null,
            child: cardView,
          ),
        ),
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
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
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
