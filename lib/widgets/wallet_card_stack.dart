import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/card_model.dart';
import 'visual_card.dart';

/// Apple Wallet-style overlapping stacked card deck.
/// Each back card peeks cleanly by [peekHeight] showing its bank logo, name,
/// and card skin, while the front card displays its full aspect-ratio face.
class WalletCardStack extends StatelessWidget {
  const WalletCardStack({
    super.key,
    required this.cards,
    required this.onTapCard,
    this.onLongPressCard,
    this.photoLookup,
    this.peekHeight = 56,
  });

  final List<CardItem> cards;
  final ValueChanged<CardItem> onTapCard;
  final ValueChanged<CardItem>? onLongPressCard;
  final Uint8List? Function(String? photoId)? photoLookup;
  final double peekHeight;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cardHeight = width / kCardAspectRatio;
        final totalHeight = cardHeight + (cards.length - 1) * peekHeight;
        final decodeW = (width * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(640, 1024);

        return SizedBox(
          height: totalHeight,
          width: width,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < cards.length; i++)
                Positioned(
                  top: i * peekHeight,
                  left: 0,
                  right: 0,
                  child: _StackedCardSlot(
                    card: cards[i],
                    frontPhotoBytes: photoLookup?.call(cards[i].frontPhotoId),
                    imageCacheWidth: decodeW,
                    onTap: () => onTapCard(cards[i]),
                    onLongPress: onLongPressCard == null
                        ? null
                        : () => onLongPressCard!(cards[i]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StackedCardSlot extends StatefulWidget {
  const _StackedCardSlot({
    required this.card,
    required this.imageCacheWidth,
    required this.onTap,
    this.frontPhotoBytes,
    this.onLongPress,
  });

  final CardItem card;
  final Uint8List? frontPhotoBytes;
  final int imageCacheWidth;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_StackedCardSlot> createState() => _StackedCardSlotState();
}

class _StackedCardSlotState extends State<_StackedCardSlot> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: RepaintBoundary(
          child: Hero(
            tag: 'card-hero-${widget.card.id}',
            flightShuttleBuilder: (context, anim, dir, from, to) =>
                Material(color: Colors.transparent, child: to.widget),
            child: Material(
              color: Colors.transparent,
              child: VisualCard(
                card: widget.card,
                revealNumber: false,
                imageCacheWidth: widget.imageCacheWidth,
                frontPhotoBytes: widget.frontPhotoBytes,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
