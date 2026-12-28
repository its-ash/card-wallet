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
import '../services/card_image_processor.dart';
import '../widgets/visual_card.dart';
import 'card_form_screen.dart';
import 'card_photo_editor_screen.dart';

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

  Future<void> _openPhotoViewer(CardItem card, {required bool initialBack}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullPhotoViewerScreen(
          title: card.label.isNotEmpty ? card.label : card.kind.displayName,
          frontPhoto: _frontPhoto,
          backPhoto: _backPhoto,
          initialBack: initialBack,
          onShare: (bytes, side) =>
              _sharePhoto(bytes, '${card.kind.name}_$side'),
          onSaveEdited: (bytes, isBack) async {
            final latest = _ctrl.cardById(widget.cardId) ?? card;
            await _ctrl.saveCard(
              latest.copyWith(updatedAt: DateTime.now().toUtc()),
              newFrontPhoto: isBack ? null : bytes,
              newBackPhoto: isBack ? bytes : null,
            );
            if (!mounted) return;
            setState(() {
              if (isBack) {
                _backPhoto = bytes;
              } else {
                _frontPhoto = bytes;
              }
            });
          },
        ),
      ),
    );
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
                      frontPhotoBytes: _frontPhoto ?? _ctrl.cachedPhoto(card.frontPhotoId),
                      backPhotoBytes: _backPhoto ?? _ctrl.cachedPhoto(card.backPhotoId),
                      onTap: () => setState(() => _showBack = !_showBack),
                    )
                  : VisualCard(
                      card: card,
                      revealNumber: _revealNumber,
                      frontPhotoBytes: _frontPhoto ?? _ctrl.cachedPhoto(card.frontPhotoId),
                      backPhotoBytes: _backPhoto ?? _ctrl.cachedPhoto(card.backPhotoId),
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
          // Structured copyable detail rows (ends with Cardholder Name / ID details)
          UiListGroup(
            header: 'Quick Copy',
            children: _buildCopyRows(context, card, colors, text),
          ),

          // Captured photo option at the bottom after Cardholder Name
          if (hasFront || hasBack) ...[
            const UiGap(UiSpace.lg),
            UiListGroup(
              header: 'Captured Photo',
              children: [
                if (hasFront)
                  UiListTile(
                    hasBack ? 'Front Photo' : 'View Captured Photo',
                    subtitle: 'Encrypted on device · tap to view, crop & edit',
                    leading: _PhotoThumb(
                      bytes: _frontPhoto,
                      loading: _loadingPhotos,
                    ),
                    chevron: true,
                    onTap: _frontPhoto == null
                        ? null
                        : () => _openPhotoViewer(card, initialBack: false),
                  ),
                if (hasBack)
                  UiListTile(
                    'Back Photo',
                    subtitle: 'Encrypted on device · tap to view, crop & edit',
                    leading: _PhotoThumb(
                      bytes: _backPhoto,
                      loading: _loadingPhotos,
                    ),
                    chevron: true,
                    onTap: _backPhoto == null
                        ? null
                        : () => _openPhotoViewer(card, initialBack: true),
                  ),
              ],
            ),
          ],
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

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.bytes, required this.loading});

  final Uint8List? bytes;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: 52,
      height: 36,
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: loading
          ? const Center(child: UiSpinner(size: 16))
          : bytes == null
              ? Icon(
                  Icons.photo_outlined,
                  size: 18,
                  color: colors.textMuted,
                )
              : Image.memory(bytes!, fit: BoxFit.cover),
    );
  }
}

class _FullPhotoViewerScreen extends StatefulWidget {
  const _FullPhotoViewerScreen({
    required this.title,
    required this.frontPhoto,
    required this.backPhoto,
    required this.initialBack,
    required this.onShare,
    required this.onSaveEdited,
  });

  final String title;
  final Uint8List? frontPhoto;
  final Uint8List? backPhoto;
  final bool initialBack;
  final void Function(Uint8List bytes, String side) onShare;
  final Future<void> Function(Uint8List bytes, bool isBack) onSaveEdited;

  @override
  State<_FullPhotoViewerScreen> createState() => _FullPhotoViewerScreenState();
}

class _FullPhotoViewerScreenState extends State<_FullPhotoViewerScreen> {
  late bool _showingBack;
  Uint8List? _front;
  Uint8List? _back;

  @override
  void initState() {
    super.initState();
    _front = widget.frontPhoto;
    _back = widget.backPhoto;
    _showingBack = widget.initialBack && _back != null;
  }

  Future<void> _editCurrent({bool startOnCrop = false}) async {
    final current = _showingBack ? _back : _front;
    if (current == null) return;
    final edited = await Navigator.of(context).push<EditedCardPhotoResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CardPhotoEditorScreen(
          title: _showingBack ? 'Edit Back Photo' : 'Edit Front Photo',
          rawSourceBytes: current,
          initialQuad: CardQuad.full,
          initialParams: CardEditParams.original,
          initialCropTab: startOnCrop,
          allowRescan: false,
        ),
      ),
    );
    if (!mounted || edited == null) return;
    await widget.onSaveEdited(edited.photoBytes, _showingBack);
    if (!mounted) return;
    setState(() {
      if (_showingBack) {
        _back = edited.photoBytes;
      } else {
        _front = edited.photoBytes;
      }
    });
    context.showToast('Photo saved', status: UiStatus.success);
  }

  @override
  Widget build(BuildContext context) {
    final hasBoth = _front != null && _back != null;
    final currentBytes = _showingBack ? _back : _front;
    final sideLabel = _showingBack ? 'Back' : 'Front';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${widget.title} · $sideLabel'),
        actions: [
          if (currentBytes != null) ...[
            IconButton(
              icon: const Icon(Icons.tune_rounded),
              tooltip: 'Edit contrast, saturation & crop',
              onPressed: () => _editCurrent(startOnCrop: false),
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Share photo',
              onPressed: () => widget.onShare(
                currentBytes,
                _showingBack ? 'back' : 'front',
              ),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (hasBoth)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: UiSegmentedControl<bool>(
                  const [
                    UiSegment(false, label: 'Front Photo'),
                    UiSegment(true, label: 'Back Photo'),
                  ],
                  value: _showingBack,
                  expand: true,
                  onChanged: (v) => setState(() => _showingBack = v),
                ),
              ),
            Expanded(
              child: currentBytes == null
                  ? const Center(
                      child: Text(
                        'Photo unavailable',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  : InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 5.0,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.memory(
                              currentBytes,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            if (currentBytes != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    UiButton(
                      'Perspective Crop',
                      icon: Icons.crop_free_rounded,
                      variant: UiButtonVariant.secondary,
                      size: UiSize.sm,
                      onPressed: () => _editCurrent(startOnCrop: true),
                    ),
                    const SizedBox(width: 10),
                    UiButton(
                      'Adjust Color',
                      icon: Icons.tune_rounded,
                      size: UiSize.sm,
                      onPressed: () => _editCurrent(startOnCrop: false),
                    ),
                  ],
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text(
                  'Pinch to zoom',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
