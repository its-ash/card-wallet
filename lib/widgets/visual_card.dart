import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:theme/theme.dart';

import '../core/bank_catalog.dart';
import '../core/card_model.dart';

/// Standard ISO/IEC 7810 ID-1 card aspect ratio (85.6mm × 53.98mm).
const double kCardAspectRatio = 1.586;

class VisualCard extends StatelessWidget {
  const VisualCard({
    super.key,
    required this.card,
    this.revealNumber = false,
    this.showBack = false,
    this.revealCvv = false,
    this.borderRadius = 20,
    this.compact = false,
    this.showShadow = true,
    this.imageCacheWidth,
    this.frontPhotoBytes,
    this.backPhotoBytes,
  });

  final CardItem card;
  final bool revealNumber;
  final bool showBack;
  final bool revealCvv;
  final double borderRadius;
  final bool compact;
  final bool showShadow;
  final int? imageCacheWidth;
  final Uint8List? frontPhotoBytes;
  final Uint8List? backPhotoBytes;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (card.usesCapturedPhoto && !showBack && frontPhotoBytes != null) {
      child = _CapturedPhotoCardFace(
        card: card,
        photoBytes: frontPhotoBytes!,
        revealNumber: revealNumber,
        isBack: false,
        revealCvv: false,
        borderRadius: borderRadius,
        showShadow: showShadow,
        imageCacheWidth: imageCacheWidth,
      );
    } else if (card.usesCapturedPhoto && showBack && backPhotoBytes != null) {
      child = _CapturedPhotoCardFace(
        card: card,
        photoBytes: backPhotoBytes!,
        revealNumber: revealNumber,
        isBack: true,
        revealCvv: revealCvv,
        borderRadius: borderRadius,
        showShadow: showShadow,
        imageCacheWidth: imageCacheWidth,
      );
    } else {
      child = switch (card.kind) {
        CardKind.aadhaar => _AadhaarCardFace(
            card: card,
            revealNumber: revealNumber,
            borderRadius: borderRadius,
            showShadow: showShadow,
          ),
        CardKind.pan => _PanCardFace(
            card: card,
            revealNumber: revealNumber,
            borderRadius: borderRadius,
            showShadow: showShadow,
          ),
        CardKind.payment => showBack
            ? _PaymentCardBack(
                card: card,
                revealCvv: revealCvv,
                borderRadius: borderRadius,
                showShadow: showShadow,
              )
            : _PaymentCardFront(
                card: card,
                revealNumber: revealNumber,
                borderRadius: borderRadius,
                compact: compact,
                showShadow: showShadow,
                imageCacheWidth: imageCacheWidth,
              ),
      };
    }

    return AspectRatio(
      aspectRatio: kCardAspectRatio,
      child: child,
    );
  }
}

/// Crisp mini card badge (e.g. for search result rows) that never overflows.
class VisualCardThumbnail extends StatelessWidget {
  const VisualCardThumbnail({
    super.key,
    required this.card,
    this.width = 64,
    this.photoBytes,
  });

  final CardItem card;
  final double width;
  final Uint8List? photoBytes;

  @override
  Widget build(BuildContext context) {
    final height = width / kCardAspectRatio;
    if (card.usesCapturedPhoto && photoBytes != null) {
      final decodeW = (width * MediaQuery.devicePixelRatioOf(context))
          .round()
          .clamp(128, 320);
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.18),
            width: 0.6,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.memory(
          photoBytes!,
          fit: BoxFit.cover,
          cacheWidth: decodeW,
          gaplessPlayback: true,
        ),
      );
    }
    if (card.kind == CardKind.aadhaar) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: const Color(0xFFF8FAFC),
          border: Border.all(color: Colors.black.withValues(alpha: 0.14)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            const Row(
              children: [
                Expanded(child: ColoredBox(color: Color(0xFFFF9933), child: SizedBox(height: 4))),
                Expanded(child: ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox(height: 4))),
                Expanded(child: ColoredBox(color: Color(0xFF138808), child: SizedBox(height: 4))),
              ],
            ),
            Expanded(
              child: Center(
                child: SvgPicture.asset(
                  'assets/logos/aadhaar.svg',
                  width: 24,
                  height: 16,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (card.kind == CardKind.pan) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF7DD3FC), Color(0xFF0284C7)],
          ),
        ),
        child: Center(
          child: SvgPicture.asset(
            'assets/logos/pan.svg',
            width: 22,
            height: 22,
          ),
        ),
      );
    }

    final bank = BankCatalog.bankById(card.bankId);
    final design = BankCatalog.designById(card.designId);
    if (design.hasArtwork) {
      final decodeW = (width * MediaQuery.devicePixelRatioOf(context))
          .round()
          .clamp(128, 320);
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
            width: 0.6,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          design.imageAsset!,
          fit: BoxFit.cover,
          cacheWidth: decodeW,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      );
    }
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: design.gradient,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 0.6,
        ),
      ),
      child: Center(
        child: _BankLogo(bank: bank, color: design.inkColor, size: 20),
      ),
    );
  }
}

/// Interactive 3D flip wrapper for front ↔ back card viewing.
class FlippableVisualCard extends StatelessWidget {
  const FlippableVisualCard({
    super.key,
    required this.card,
    required this.showBack,
    required this.revealNumber,
    required this.revealCvv,
    this.frontPhotoBytes,
    this.backPhotoBytes,
    this.onTap,
  });

  final CardItem card;
  final bool showBack;
  final bool revealNumber;
  final bool revealCvv;
  final Uint8List? frontPhotoBytes;
  final Uint8List? backPhotoBytes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: showBack ? math.pi : 0),
        duration: context.motion(const Duration(milliseconds: 420)),
        curve: Curves.easeInOutCubic,
        builder: (context, angle, _) {
          final isBackVisible = angle > math.pi / 2;
          final transform = Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angle);
          return Transform(
            alignment: Alignment.center,
            transform: transform,
            child: isBackVisible
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: VisualCard(
                      card: card,
                      revealNumber: revealNumber,
                      showBack: true,
                      revealCvv: revealCvv,
                      frontPhotoBytes: frontPhotoBytes,
                      backPhotoBytes: backPhotoBytes,
                    ),
                  )
                : VisualCard(
                    card: card,
                    revealNumber: revealNumber,
                    showBack: false,
                    frontPhotoBytes: frontPhotoBytes,
                    backPhotoBytes: backPhotoBytes,
                  ),
          );
        },
      ),
    );
  }
}

class _CapturedPhotoCardFace extends StatelessWidget {
  const _CapturedPhotoCardFace({
    required this.card,
    required this.photoBytes,
    required this.revealNumber,
    required this.isBack,
    required this.revealCvv,
    required this.borderRadius,
    required this.showShadow,
    this.imageCacheWidth,
  });

  final CardItem card;
  final Uint8List photoBytes;
  final bool revealNumber;
  final bool isBack;
  final bool revealCvv;
  final double borderRadius;
  final bool showShadow;
  final int? imageCacheWidth;

  @override
  Widget build(BuildContext context) {
    final decodeW = imageCacheWidth ??
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(640, 1024);
    final numberText = revealNumber ? card.formattedNumber : card.maskedNumber;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: const Color(0xFF14161B),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 0.8,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.42),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(
              photoBytes,
              fit: BoxFit.cover,
              cacheWidth: decodeW,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1.2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.08),
                      Colors.white.withValues(alpha: 0.34),
                      Colors.white.withValues(alpha: 0.08),
                    ],
                  ),
                ),
              ),
            ),
            if (isBack && card.cvv.isNotEmpty)
              Positioned(
                right: 14,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'CVV ${revealCvv ? card.cvv : '•••'}',
                    style: UiTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              )
            else if (!isBack && !revealNumber && numberText.isNotEmpty)
              Positioned(
                left: 14,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.64),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                      width: 0.6,
                    ),
                  ),
                  child: Text(
                    numberText,
                    style: UiTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ).copyWith(letterSpacing: 1.0),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentCardFront extends StatelessWidget {
  const _PaymentCardFront({
    required this.card,
    required this.revealNumber,
    required this.borderRadius,
    required this.compact,
    required this.showShadow,
    this.imageCacheWidth,
  });

  final CardItem card;
  final bool revealNumber;
  final double borderRadius;
  final bool compact;
  final bool showShadow;
  final int? imageCacheWidth;

  @override
  Widget build(BuildContext context) {
    final bank = BankCatalog.bankById(card.bankId);
    final design = BankCatalog.designById(card.designId);

    // Render authentic bundled Indian bank card image when available.
    if (design.hasArtwork) {
      return _ArtworkPaymentCardFront(
        card: card,
        bank: bank,
        design: design,
        revealNumber: revealNumber,
        borderRadius: borderRadius,
        showShadow: showShadow,
        imageCacheWidth: imageCacheWidth,
      );
    }

    final ink = design.inkColor;
    final muted = design.mutedInkColor;
    final numberText =
        revealNumber ? card.formattedNumber : card.maskedNumber;
    final tier = card.label.trim().isNotEmpty
        ? card.label.trim()
        : (design.tierLabel.isNotEmpty
            ? design.tierLabel
            : card.subType.displayName);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: design.gradient,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: design.darkText ? 0.35 : 0.16),
          width: 0.8,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          children: [
            // Subtle ambient highlight arc for physical card depth
            Positioned(
              right: -46,
              top: -54,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      design.accent.withValues(alpha: design.metallic ? 0.28 : 0.20),
                      design.accent.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            if (design.metallic)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: const Alignment(-1.1, -0.7),
                      end: const Alignment(1.1, 0.7),
                      stops: const [0.0, 0.45, 0.52, 1.0],
                      colors: [
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(alpha: 0.05),
                        Colors.white.withValues(alpha: 0.14),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.all(compact ? 16 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header strip (visible when stacked!)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _BankLogo(bank: bank, color: ink, size: 22),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          bank.id == 'generic'
                              ? (card.label.isNotEmpty ? card.label : 'CARD')
                              : bank.shortName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          tier,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: muted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Minimal EMV chip mark + contactless icon
                  Row(
                    children: [
                      _EmvChip(dark: design.darkText),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.wifi_rounded,
                        size: 16,
                        color: muted.withValues(alpha: 0.75),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Bottom row: Number + Expiry + Holder | Network logo
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              numberText.isEmpty ? '•••• ••••' : numberText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: UiTypography.mono(
                                fontSize: revealNumber ? 16.5 : 15,
                                fontWeight: FontWeight.w600,
                                color: ink,
                              ).copyWith(letterSpacing: revealNumber ? 1.1 : 1.5),
                            ),
                            if (card.holderName.isNotEmpty ||
                                (revealNumber && card.expiry.isNotEmpty)) ...[
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  if (card.holderName.isNotEmpty)
                                    Flexible(
                                      child: Text(
                                        card.holderName.toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: muted,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                                  if (revealNumber &&
                                      card.expiry.isNotEmpty) ...[
                                    if (card.holderName.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Text(
                                          '•',
                                          style: TextStyle(
                                            color: muted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      card.expiry,
                                      style: UiTypography.mono(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: ink,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      _NetworkBadge(network: card.network, ink: ink),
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
}

class _ArtworkPaymentCardFront extends StatelessWidget {
  const _ArtworkPaymentCardFront({
    required this.card,
    required this.bank,
    required this.design,
    required this.revealNumber,
    required this.borderRadius,
    required this.showShadow,
    this.imageCacheWidth,
  });

  final CardItem card;
  final BankInfo bank;
  final CardDesign design;
  final bool revealNumber;
  final double borderRadius;
  final bool showShadow;
  final int? imageCacheWidth;

  @override
  Widget build(BuildContext context) {
    final numberText =
        revealNumber ? card.formattedNumber : card.maskedNumber;
    final hasBottomMeta = numberText.isNotEmpty ||
        (revealNumber && (card.holderName.isNotEmpty || card.expiry.isNotEmpty));
    final decodeW = imageCacheWidth ??
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(640, 1024);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: design.gradient.first,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 0.8,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.44),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              design.imageAsset!,
              fit: BoxFit.cover,
              cacheWidth: decodeW,
              gaplessPlayback: true,
              isAntiAlias: true,
              filterQuality: FilterQuality.medium,
            ),
            // Crisp specular top border highlight for stacked cards
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1.2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.08),
                      Colors.white.withValues(alpha: 0.34),
                      Colors.white.withValues(alpha: 0.08),
                    ],
                  ),
                ),
              ),
            ),
            if (revealNumber && hasBottomMeta)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.0),
                        Colors.black.withValues(alpha: 0.82),
                        Colors.black.withValues(alpha: 0.92),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (numberText.isNotEmpty)
                        Text(
                          numberText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UiTypography.mono(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ).copyWith(letterSpacing: 1.2),
                        ),
                      if (card.holderName.isNotEmpty || card.expiry.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (card.holderName.isNotEmpty)
                              Expanded(
                                child: Text(
                                  card.holderName.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.84),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                            if (card.expiry.isNotEmpty)
                              Text(
                                'EXP ${card.expiry}',
                                style: UiTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.92),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else if (numberText.isNotEmpty)
              Positioned(
                left: 14,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                      width: 0.6,
                    ),
                  ),
                  child: Text(
                    numberText,
                    style: UiTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ).copyWith(letterSpacing: 1.1),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentCardBack extends StatelessWidget {
  const _PaymentCardBack({
    required this.card,
    required this.revealCvv,
    required this.borderRadius,
    required this.showShadow,
  });

  final CardItem card;
  final bool revealCvv;
  final double borderRadius;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final bank = BankCatalog.bankById(card.bankId);
    final design = BankCatalog.designById(card.designId);
    final ink = design.inkColor;
    final muted = design.mutedInkColor;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: design.gradient,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 0.8,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 22),
            // Magnetic stripe
            Container(
              height: 42,
              color: const Color(0xFF0A0B0E),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        card.holderName.isNotEmpty
                            ? card.holderName
                            : bank.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF334155),
                          fontStyle: FontStyle.italic,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      card.cvv.isEmpty
                          ? '---'
                          : (revealCvv ? card.cvv : '•••'),
                      style: UiTypography.mono(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Row(
                children: [
                  _BankLogo(bank: bank, color: ink, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      card.expiry.isNotEmpty
                          ? 'EXP ${card.expiry}'
                          : bank.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'Tap to flip',
                    style: TextStyle(
                      color: muted.withValues(alpha: 0.7),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AadhaarCardFace extends StatelessWidget {
  const _AadhaarCardFace({
    required this.card,
    required this.revealNumber,
    required this.borderRadius,
    required this.showShadow,
  });

  final CardItem card;
  final bool revealNumber;
  final double borderRadius;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final numberText =
        revealNumber ? card.formattedNumber : card.maskedNumber;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFCFCFD), Color(0xFFF1F5F9)],
        ),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.12),
          width: 0.8,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.30),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Tricolor header band
            Row(
              children: const [
                Expanded(child: ColoredBox(color: Color(0xFFFF9933), child: SizedBox(height: 6))),
                Expanded(child: ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox(height: 6))),
                Expanded(child: ColoredBox(color: Color(0xFF138808), child: SizedBox(height: 6))),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SvgPicture.asset(
                          'assets/logos/aadhaar.svg',
                          width: 30,
                          height: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'GOVERNMENT OF INDIA',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            card.label.isNotEmpty ? card.label : 'Aadhaar',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFB91C1C),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    if (card.holderName.isNotEmpty)
                      Text(
                        card.holderName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (card.dob.isNotEmpty || card.gender.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (card.dob.isNotEmpty) 'DOB: ${card.dob}',
                          if (card.gender.isNotEmpty) card.gender,
                        ].join('  •  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF475569),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0).withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              numberText.isEmpty
                                  ? 'XXXX XXXX XXXX'
                                  : numberText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: UiTypography.mono(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ).copyWith(letterSpacing: 1.4),
                            ),
                          ),
                          if (card.hasPhotos)
                            const Icon(
                              Icons.photo_camera_outlined,
                              size: 16,
                              color: Color(0xFF64748B),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const ColoredBox(
              color: Color(0xFFDC2626),
              child: SizedBox(height: 4),
            ),
          ],
        ),
      ),
    );
  }
}

class _PanCardFace extends StatelessWidget {
  const _PanCardFace({
    required this.card,
    required this.revealNumber,
    required this.borderRadius,
    required this.showShadow,
  });

  final CardItem card;
  final bool revealNumber;
  final double borderRadius;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final numberText =
        revealNumber ? card.copyableNumber : card.maskedNumber;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF7DD3FC),
            Color(0xFF38BDF8),
            Color(0xFF0284C7),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 0.8,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SvgPicture.asset(
                    'assets/logos/pan.svg',
                    width: 24,
                    height: 24,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'INCOME TAX DEPARTMENT',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFF0C2D48),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Text(
                    card.label.isNotEmpty ? card.label : 'PAN',
                    style: const TextStyle(
                      color: Color(0xFF0C2D48),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                'PERMANENT ACCOUNT NUMBER',
                style: TextStyle(
                  color: const Color(0xFF0C2D48).withValues(alpha: 0.72),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                numberText.isEmpty ? 'ABCDE1234F' : numberText,
                style: UiTypography.mono(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF082032),
                ).copyWith(letterSpacing: 2.0),
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (card.holderName.isNotEmpty)
                          Text(
                            card.holderName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF082032),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (card.fatherName.isNotEmpty)
                          Text(
                            card.fatherName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFF082032).withValues(alpha: 0.75),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (card.dob.isNotEmpty)
                    Text(
                      card.dob,
                      style: UiTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF082032),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BankLogo extends StatelessWidget {
  const _BankLogo({
    required this.bank,
    required this.color,
    required this.size,
  });

  final BankInfo bank;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      bank.logoAsset,
      width: size,
      height: size,
      colorFilter: bank.logoMultiColor
          ? null
          : ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}

class _NetworkBadge extends StatelessWidget {
  const _NetworkBadge({required this.network, required this.ink});

  final CardNetwork network;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final asset = network.logoAsset;
    if (asset == null) return const SizedBox.shrink();
    if (network == CardNetwork.rupay) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'RuPay',
            style: TextStyle(
              color: ink,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              fontStyle: FontStyle.italic,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(width: 2),
          SvgPicture.asset(asset, width: 18, height: 15),
        ],
      );
    }
    return SvgPicture.asset(
      asset,
      height: network == CardNetwork.mastercard ? 26 : 22,
      colorFilter: network.isMultiColor
          ? null
          : ColorFilter.mode(ink, BlendMode.srcIn),
    );
  }
}

class _EmvChip extends StatelessWidget {
  const _EmvChip({required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 25,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFFCBD5E1), Color(0xFF94A3B8)]
              : const [Color(0xFFF3D999), Color(0xFFC49A45)],
        ),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.25),
          width: 0.7,
        ),
      ),
      child: CustomPaint(painter: _ChipLinesPainter()),
    );
  }
}

class _ChipLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final y1 = size.height * 0.35;
    final y2 = size.height * 0.65;
    final x1 = size.width * 0.32;
    final x2 = size.width * 0.68;
    canvas.drawLine(Offset(0, y1), Offset(x1, y1), paint);
    canvas.drawLine(Offset(x2, y1), Offset(size.width, y1), paint);
    canvas.drawLine(Offset(0, y2), Offset(x1, y2), paint);
    canvas.drawLine(Offset(x2, y2), Offset(size.width, y2), paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(x1, 2, x2, size.height - 2),
        const Radius.circular(2),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
