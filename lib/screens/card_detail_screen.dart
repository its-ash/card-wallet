import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:theme/theme.dart';

import '../app/app_controller.dart';
import '../core/bank_catalog.dart';
import '../core/card_model.dart';
import '../widgets/visual_card.dart';
import 'card_form_screen.dart';

enum _DetailViewMode { card, frontPhoto, backPhoto }

class CardDetailScreen extends StatefulWidget {
  const CardDetailScreen({
    super.key,
    required this.controller,
    required this.cardId,
  });

  final AppController controller;
  final String cardId;

  @override
  State<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends State<CardDetailScreen> {
  _DetailViewMode _viewMode = _DetailViewMode.card;
  bool _showBack = false;
  bool _revealNumber = true;
  bool _revealCvv = false;

  Uint8List? _frontPhoto;
  Uint8List? _backPhoto;
  bool _loadingPhotos = false;

  AppController get _ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onControllerChanged);
    unawaited(_loadPhotos());
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadPhotos() async {
    final card = _ctrl.cardById(widget.cardId);
    if (card == null || !card.hasPhotos) return;
    setState(() => _loadingPhotos = true);
    final front = await _ctrl.loadPhoto(card.frontPhotoId);
    final back = await _ctrl.loadPhoto(card.backPhotoId);
    if (!mounted) return;
    setState(() {
      _frontPhoto = front;
      _backPhoto = back;
      _loadingPhotos = false;
    });
  }

  Future<void> _copy(String value, String label) async {
    if (value.isEmpty) return;
    HapticFeedback.lightImpact();
    await _ctrl.copySensitive(value, label: label);
    if (mounted) {
      context.showToast('$label copied', status: UiStatus.success);
    }
  }

  Future<void> _sharePhoto(Uint8List bytes, String fileName) async {
    File? tmp;
    try {
      final dir = await getTemporaryDirectory();
      tmp = File('${dir.path}/$fileName.jpg');
      await tmp.writeAsBytes(bytes, flush: true);
      await _ctrl.suppressLock(
        () => SharePlus.instance.share(
          ShareParams(files: [XFile(tmp!.path)]),
        ),
      );
    } catch (_) {
      if (mounted) {
        context.showToast('Could not share photo.', status: UiStatus.danger);
      }
    } finally {
      if (tmp != null && await tmp.exists()) {
        try {
          await tmp.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> _edit(CardItem card) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CardFormScreen(
          controller: _ctrl,
          initialKind: card.kind,
          editingCard: card,
        ),
      ),
    );
    if (mounted) {
      setState(() => _viewMode = _DetailViewMode.card);
      await _loadPhotos();
    }
  }

  Future<void> _delete(CardItem card) async {
    final ok = await UiDialog.confirm(
      context,
      title: 'Delete ${card.label.isNotEmpty ? card.label : "card"}?',
      message: 'The card details and captured photos will be permanently deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _ctrl.deleteCard(card.id);
    if (mounted) {
      context.showToast('Card deleted', status: UiStatus.neutral);
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = _ctrl.cardById(widget.cardId);
    if (card == null) {
      return const UiScaffold(
        appBar: UiAppBar(title: 'Card'),
        body: UiEmptyState(title: 'Card not found'),
      );
    }

    final colors = context.colors;
    final text = context.text;
    final bank = BankCatalog.bankById(card.bankId);
    final hasFront = card.frontPhotoId != null;
    final hasBack = card.backPhotoId != null;

    if ((_viewMode == _DetailViewMode.frontPhoto && !hasFront) ||
        (_viewMode == _DetailViewMode.backPhoto && !hasBack)) {
      _viewMode = _DetailViewMode.card;
    }

    return UiScaffold(
      appBar: UiAppBar(
        title: card.label.isNotEmpty ? card.label : card.kind.displayName,
        subtitle: card.isPayment ? bank.name : card.kind.displayName,
        actions: [
          UiIconButton(
            Icons.edit_outlined,
            tooltip: 'Edit card',
            onPressed: () => _edit(card),
          ),
          UiIconButton(
            Icons.delete_outline_rounded,
            tooltip: 'Delete card',
            onPressed: () => _delete(card),
          ),
        ],
      ),
      scrollable: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasFront || hasBack) ...[
            UiSegmentedControl<_DetailViewMode>(
              [
                const UiSegment(_DetailViewMode.card, label: 'Card'),
                if (hasFront)
                  UiSegment(
                    _DetailViewMode.frontPhoto,
                    label: hasBack ? 'Front Photo' : 'Photo',
                  ),
                if (hasBack)
                  const UiSegment(
                    _DetailViewMode.backPhoto,
                    label: 'Back Photo',
                  ),
              ],
              value: _viewMode,
              expand: true,
              onChanged: (v) => setState(() => _viewMode = v),
            ),
            const UiGap(UiSpace.lg),
          ],

          if (_viewMode == _DetailViewMode.card) ...[
            Hero(
              tag: 'card-hero-${card.id}',
              child: Material(
                color: Colors.transparent,
                child: card.isPayment
                    ? FlippableVisualCard(
                        card: card,
                        showBack: _showBack,
                        revealNumber: _revealNumber,
                        revealCvv: _revealCvv,
                        onTap: () => setState(() => _showBack = !_showBack),
                      )
                    : VisualCard(
                        card: card,
                        revealNumber: _revealNumber,
                      ),
              ),
            ),
            const UiGap(UiSpace.md),
            Row(
              children: [
                Expanded(
                  child: UiButton(
                    _revealNumber
                        ? (card.kind == CardKind.aadhaar
                            ? 'Mask Number'
                            : 'Hide Number')
                        : 'Show Number',
                    icon: _revealNumber
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    variant: UiButtonVariant.secondary,
                    size: UiSize.sm,
                    onPressed: () =>
                        setState(() => _revealNumber = !_revealNumber),
                  ),
                ),
                if (card.isPayment) ...[
                  const UiGap(UiSpace.sm),
                  Expanded(
                    child: UiButton(
                      _showBack ? 'Show Front' : 'Flip for CVV',
                      icon: Icons.flip_rounded,
                      variant: UiButtonVariant.secondary,
                      size: UiSize.sm,
                      onPressed: () => setState(() => _showBack = !_showBack),
                    ),
                  ),
                ],
              ],
            ),
          ] else ...[
            _PhotoViewerCard(
              bytes: _viewMode == _DetailViewMode.frontPhoto
                  ? _frontPhoto
                  : _backPhoto,
              loading: _loadingPhotos,
              label: _viewMode == _DetailViewMode.frontPhoto
                  ? 'Captured front photo'
                  : 'Captured back photo',
              onShare: () {
                final bytes = _viewMode == _DetailViewMode.frontPhoto
                    ? _frontPhoto
                    : _backPhoto;
                if (bytes != null) {
                  _sharePhoto(
                    bytes,
                    '${card.kind.name}_${_viewMode == _DetailViewMode.frontPhoto ? "front" : "back"}',
                  );
                }
              },
            ),
          ],

          if (_ctrl.lastCopiedLabel != null &&
              _ctrl.clipboardSecondsLeft > 0) ...[
            const UiGap(UiSpace.md),
            UiAlert(
              '${_ctrl.lastCopiedLabel} copied · auto-clears in ${_ctrl.clipboardSecondsLeft}s',
              status: UiStatus.success,
              action: TextButton(
                onPressed: _ctrl.clearClipboardNow,
                child: const Text('Clear now'),
              ),
            ),
          ],

          const UiGap(UiSpace.lg),
          // Primary one-tap copy button
          UiButton(
            switch (card.kind) {
              CardKind.payment => 'Copy Card Number',
              CardKind.aadhaar => 'Copy Aadhaar Number',
              CardKind.pan => 'Copy PAN Number',
            },
            icon: Icons.copy_rounded,
            size: UiSize.lg,
            expand: true,
            onPressed: card.copyableNumber.isEmpty
                ? null
                : () => _copy(
                      card.copyableNumber,
                      '${card.kind.displayName} number',
                    ),
          ),

          const UiGap(UiSpace.lg),
          // Structured copyable detail rows
          UiListGroup(
            header: 'Quick Copy',
            children: _buildCopyRows(context, card, colors, text),
          ),
          const UiGap(UiSpace.xl),
        ],
      ),
    );
  }

  List<Widget> _buildCopyRows(
    BuildContext context,
    CardItem card,
    UiColors colors,
    TextTheme text,
  ) {
    final rows = <Widget>[];

    rows.add(
      UiListTile(
        switch (card.kind) {
          CardKind.payment => 'Card Number',
          CardKind.aadhaar => 'Aadhaar Number',
          CardKind.pan => 'PAN Number',
        },
        subtitle: _revealNumber ? card.formattedNumber : card.maskedNumber,
        icon: Icons.tag_rounded,
        trailing: UiIconButton(
          Icons.copy_rounded,
          tooltip: 'Copy number',
          onPressed: () => _copy(
            card.copyableNumber,
            '${card.kind.displayName} number',
          ),
        ),
        onTap: () => _copy(
          card.copyableNumber,
          '${card.kind.displayName} number',
        ),
      ),
    );

    if (card.isPayment) {
      if (card.expiry.isNotEmpty) {
        rows.add(
          UiListTile(
            'Expiry',
            subtitle: card.expiry,
            icon: Icons.calendar_today_outlined,
            trailing: UiIconButton(
              Icons.copy_rounded,
              tooltip: 'Copy expiry',
              onPressed: () => _copy(card.expiry, 'Expiry'),
            ),
            onTap: () => _copy(card.expiry, 'Expiry'),
          ),
        );
      }
      if (card.cvv.isNotEmpty) {
        rows.add(
          UiListTile(
            'CVV',
            subtitle: _revealCvv ? card.cvv : '•••',
            icon: Icons.password_rounded,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                UiIconButton(
                  _revealCvv
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  tooltip: _revealCvv ? 'Hide CVV' : 'Show CVV',
                  onPressed: () => setState(() => _revealCvv = !_revealCvv),
                ),
                UiIconButton(
                  Icons.copy_rounded,
                  tooltip: 'Copy CVV',
                  onPressed: () => _copy(card.cvv, 'CVV'),
                ),
              ],
            ),
            onTap: () => _copy(card.cvv, 'CVV'),
          ),
        );
      }
    }

    if (card.holderName.isNotEmpty) {
      rows.add(
        UiListTile(
          card.isPayment ? 'Cardholder Name' : 'Name',
          subtitle: card.holderName,
          icon: Icons.person_outline_rounded,
          trailing: UiIconButton(
            Icons.copy_rounded,
            tooltip: 'Copy name',
            onPressed: () => _copy(card.holderName, 'Name'),
          ),
          onTap: () => _copy(card.holderName, 'Name'),
        ),
      );
    }

    if (card.kind == CardKind.pan && card.fatherName.isNotEmpty) {
      rows.add(
        UiListTile(
          "Father's Name",
          subtitle: card.fatherName,
          icon: Icons.badge_outlined,
          trailing: UiIconButton(
            Icons.copy_rounded,
            tooltip: "Copy father's name",
            onPressed: () => _copy(card.fatherName, "Father's name"),
          ),
          onTap: () => _copy(card.fatherName, "Father's name"),
        ),
      );
    }

    if (card.isGovernmentId && card.dob.isNotEmpty) {
      rows.add(
        UiListTile(
          'Date of Birth',
          subtitle: card.dob,
          icon: Icons.cake_outlined,
          trailing: UiIconButton(
            Icons.copy_rounded,
            tooltip: 'Copy DOB',
            onPressed: () => _copy(card.dob, 'Date of birth'),
          ),
          onTap: () => _copy(card.dob, 'Date of birth'),
        ),
      );
    }

    if (card.kind == CardKind.aadhaar) {
      rows.add(
        UiListTile(
          'Masked Aadhaar',
          subtitle: card.maskedNumber,
          icon: Icons.shield_outlined,
          trailing: UiIconButton(
            Icons.copy_rounded,
            tooltip: 'Copy masked Aadhaar',
            onPressed: () => _copy(card.maskedNumber, 'Masked Aadhaar'),
          ),
          onTap: () => _copy(card.maskedNumber, 'Masked Aadhaar'),
        ),
      );
    }

    return rows;
  }
}

class _PhotoViewerCard extends StatelessWidget {
  const _PhotoViewerCard({
    required this.bytes,
    required this.loading,
    required this.label,
    required this.onShare,
  });

  final Uint8List? bytes;
  final bool loading;
  final String label;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: kCardAspectRatio,
          child: Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: loading
                ? const Center(child: UiSpinner())
                : bytes == null
                    ? const UiEmptyState(
                        icon: Icons.broken_image_outlined,
                        title: 'Photo unavailable',
                        compact: true,
                      )
                    : InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Image.memory(bytes!, fit: BoxFit.contain),
                      ),
          ),
        ),
        const UiGap(UiSpace.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                '$label · pinch to zoom',
                style: context.text.bodySmall?.copyWith(color: colors.textMuted),
              ),
            ),
            if (bytes != null)
              UiButton(
                'Share Photo',
                icon: Icons.share_outlined,
                variant: UiButtonVariant.secondary,
                size: UiSize.sm,
                onPressed: onShare,
              ),
          ],
        ),
      ],
    );
  }
}
