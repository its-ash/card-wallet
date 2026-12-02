import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:theme/theme.dart';

import '../app/app_controller.dart';
import '../core/bank_catalog.dart';
import '../core/card_model.dart';
import '../services/ocr_service.dart';
import '../widgets/visual_card.dart';
import '../widgets/wallet_card_stack.dart';
import 'card_detail_screen.dart';
import 'card_form_screen.dart';
import 'scanner_screen.dart';
import 'settings_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searchOpen = false;
  bool _importingGallery = false;

  AppController get _ctrl => widget.controller;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) {
        _searchController.clear();
        _ctrl.setSearchQuery('');
        _searchFocus.unfocus();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocus.requestFocus();
        });
      }
    });
  }

  Future<void> _showAddOptions() async {
    final choice = await UiActionSheet.show<String>(
      context,
      title: 'Add to Card',
      message: 'Scan a card with your camera to auto-read details, or add manually.',
      actions: const [
        UiSheetAction(
          'Scan with Camera',
          value: 'scan',
          icon: Icons.document_scanner_rounded,
          subtitle: 'Auto-reads Credit/Debit, Aadhaar & PAN',
        ),
        UiSheetAction(
          'Import from Gallery',
          value: 'gallery',
          icon: Icons.photo_library_outlined,
          subtitle: 'Read card details from an existing photo',
        ),
        UiSheetAction(
          'Add Credit / Debit Card',
          value: 'manual_payment',
          icon: Icons.credit_card_rounded,
        ),
        UiSheetAction(
          'Add Aadhaar Card',
          value: 'manual_aadhaar',
          icon: Icons.badge_outlined,
        ),
        UiSheetAction(
          'Add PAN Card',
          value: 'manual_pan',
          icon: Icons.assignment_ind_outlined,
        ),
      ],
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'scan':
        await _openCameraScanner();
      case 'gallery':
        await _importFromGallery();
      case 'manual_payment':
        await _openForm(initialKind: CardKind.payment);
      case 'manual_aadhaar':
        await _openForm(initialKind: CardKind.aadhaar);
      case 'manual_pan':
        await _openForm(initialKind: CardKind.pan);
    }
  }

  Future<void> _openCameraScanner({CardKind initialKind = CardKind.payment}) async {
    final result = await _ctrl.suppressLock(
      () => Navigator.of(context).push<CapturedCardScan>(
        MaterialPageRoute(
          builder: (_) => ScannerScreen(initialKind: initialKind),
        ),
      ),
    );
    if (!mounted || result == null) return;
    await _openForm(
      initialKind: result.parsed.kind,
      scan: result,
    );
  }

  Future<void> _importFromGallery() async {
    setState(() => _importingGallery = true);
    final ocr = OcrService();
    try {
      final picked = await _ctrl.suppressLock(
        () => ImagePicker().pickImage(source: ImageSource.gallery),
      );
      if (!mounted || picked == null) return;
      final scan = await ocr.processImageFile(
        picked.path,
        cropToCardRatio: false,
      );
      if (!mounted) return;
      await _openForm(
        initialKind: scan.parsed.kind,
        scan: scan,
      );
    } catch (e) {
      if (mounted) {
        context.showToast('Could not read photo', status: UiStatus.danger);
      }
    } finally {
      await ocr.dispose();
      if (mounted) setState(() => _importingGallery = false);
    }
  }

  Future<void> _openForm({
    CardKind initialKind = CardKind.payment,
    CapturedCardScan? scan,
    CardItem? editing,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CardFormScreen(
          controller: _ctrl,
          initialKind: initialKind,
          initialScan: scan,
          editingCard: editing,
        ),
      ),
    );
  }

  Future<void> _openDetail(CardItem card) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CardDetailScreen(
          controller: _ctrl,
          cardId: card.id,
        ),
      ),
    );
  }

  Future<void> _onCardLongPress(CardItem card) async {
    HapticFeedback.mediumImpact();
    final choice = await UiActionSheet.show<String>(
      context,
      title: card.label.isNotEmpty ? card.label : card.kind.displayName,
      actions: [
        const UiSheetAction(
          'Copy Number',
          value: 'copy',
          icon: Icons.copy_rounded,
        ),
        const UiSheetAction(
          'Move to Front',
          value: 'front',
          icon: Icons.flip_to_front_rounded,
        ),
        const UiSheetAction(
          'Delete Card',
          value: 'delete',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'copy':
        await _copyCardNumber(card);
      case 'front':
        await _ctrl.bringToFront(card.id);
      case 'delete':
        final ok = await UiDialog.confirm(
          context,
          title: 'Delete ${card.label.isNotEmpty ? card.label : "card"}?',
          message: 'The card details and encrypted photos will be permanently deleted from this device.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (ok && mounted) {
          await _ctrl.deleteCard(card.id);
          if (mounted) {
            context.showToast('Card deleted', status: UiStatus.neutral);
          }
        }
    }
  }

  Future<void> _copyCardNumber(CardItem card) async {
    final val = card.copyableNumber;
    if (val.isEmpty) return;
    HapticFeedback.lightImpact();
    await _ctrl.copySensitive(val, label: '${card.kind.displayName} number');
    if (mounted) {
      context.showToast(
        'Copied ${card.kind.displayName.toLowerCase()} number',
        status: UiStatus.success,
      );
    }
  }

  void _openSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(controller: _ctrl),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final isDark = context.isDark;
    final canvasBg = isDark ? const Color(0xFF000000) : colors.background;

    final all = _ctrl.allCards;
    final payment = _ctrl.paymentCards;
    final govIds = _ctrl.idCards;
    final searching = _ctrl.searchQuery.trim().isNotEmpty;

    return UiLoadingOverlay(
      loading: _importingGallery,
      message: 'Reading card…',
      child: Scaffold(
        backgroundColor: canvasBg,
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Card',
                          style: text.displaySmall?.copyWith(
                            color: colors.text,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ),
                      _HeaderCircleButton(
                        icon: _searchOpen
                            ? Icons.close_rounded
                            : Icons.search_rounded,
                        tooltip: _searchOpen ? 'Close search' : 'Search cards',
                        onTap: _toggleSearch,
                      ),
                      const SizedBox(width: 10),
                      _HeaderCircleButton(
                        icon: Icons.settings_outlined,
                        tooltip: 'Settings',
                        onTap: _openSettings,
                      ),
                      const SizedBox(width: 10),
                      _HeaderCircleButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Add card',
                        prominent: true,
                        onTap: _showAddOptions,
                      ),
                    ],
                  ),
                ),
              ),
              if (_searchOpen)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: UiSearchField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      hint: 'Search bank, card, last 4, Aadhaar, PAN…',
                      onChanged: _ctrl.setSearchQuery,
                      onClear: () => _ctrl.setSearchQuery(''),
                    ),
                  ),
                ),
              if (_ctrl.lastCopiedLabel != null &&
                  _ctrl.clipboardSecondsLeft > 0)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: _ClipboardBanner(
                      label: _ctrl.lastCopiedLabel!,
                      secondsLeft: _ctrl.clipboardSecondsLeft,
                      onClear: _ctrl.clearClipboardNow,
                    ),
                  ),
                ),
              if (all.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyWalletView(
                    onScan: _openCameraScanner,
                    onManual: _showAddOptions,
                  ),
                )
              else if (searching)
                _buildSearchResults(context, _ctrl.filteredCards)
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 36),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (payment.isNotEmpty)
                              WalletCardStack(
                                cards: payment,
                                onTapCard: _openDetail,
                                onLongPressCard: _onCardLongPress,
                              ),
                            if (payment.isNotEmpty && govIds.isNotEmpty)
                              const SizedBox(height: 26),
                            if (govIds.isNotEmpty) ...[
                              if (payment.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    bottom: 10,
                                  ),
                                  child: Text(
                                    'ID CARDS',
                                    style: text.labelSmall?.copyWith(
                                      color: colors.textSubtle,
                                      letterSpacing: 1.2,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              WalletCardStack(
                                cards: govIds,
                                onTapCard: _openDetail,
                                onLongPressCard: _onCardLongPress,
                                peekHeight: 54,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResults(BuildContext context, List<CardItem> results) {
    final colors = context.colors;
    final text = context.text;
    if (results.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: UiEmptyState(
          icon: Icons.search_off_rounded,
          title: 'No matching cards',
          message: 'Try searching by bank name, card nickname, last 4 digits, Aadhaar, or PAN.',
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      sliver: SliverList.separated(
        itemCount: results.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final card = results[index];
          final bank = BankCatalog.bankById(card.bankId);
          final subtitle = switch (card.kind) {
            CardKind.payment =>
              '${bank.name}  •  ${card.maskedNumber}',
            CardKind.aadhaar => 'Aadhaar  •  ${card.maskedNumber}',
            CardKind.pan => 'PAN  •  ${card.maskedNumber}',
          };

          return InkWell(
            onTap: () => _openDetail(card),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  VisualCardThumbnail(card: card, width: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.label.isNotEmpty
                              ? card.label
                              : card.kind.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(color: colors.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                        if (card.holderName.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            card.holderName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall?.copyWith(
                              color: colors.textSubtle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  UiIconButton(
                    Icons.copy_rounded,
                    tooltip: 'Copy number',
                    variant: UiButtonVariant.secondary,
                    circular: true,
                    onPressed: () => _copyCardNumber(card),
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

class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.prominent = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final colors = context.colors;
    final bg = prominent
        ? (isDark ? Colors.white : colors.text)
        : (isDark ? const Color(0xFF1C1C1E) : colors.surface);
    final fg = prominent
        ? (isDark ? const Color(0xFF0A0A0C) : colors.background)
        : colors.text;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 21, color: fg),
          ),
        ),
      ),
    );
  }
}

class _ClipboardBanner extends StatelessWidget {
  const _ClipboardBanner({
    required this.label,
    required this.secondsLeft,
    required this.onClear,
  });

  final String label;
  final int secondsLeft;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.tone(UiStatus.success);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tone.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, size: 18, color: tone.onSoft),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$label copied · clears in ${secondsLeft}s',
              style: context.text.labelMedium?.copyWith(color: tone.onSoft),
            ),
          ),
          TextButton(
            onPressed: onClear,
            style: TextButton.styleFrom(
              foregroundColor: tone.onSoft,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

class _EmptyWalletView extends StatelessWidget {
  const _EmptyWalletView({
    required this.onScan,
    required this.onManual,
  });

  final VoidCallback onScan;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.border),
                ),
                child: Icon(
                  Icons.credit_card_rounded,
                  size: 38,
                  color: colors.accent,
                ),
              ),
              const UiGap(UiSpace.xl),
              Text(
                'Your offline card vault',
                textAlign: TextAlign.center,
                style: text.headlineSmall?.copyWith(color: colors.text),
              ),
              const UiGap(UiSpace.sm),
              Text(
                'Scan credit cards, debit cards, Aadhaar, or PAN with your camera. Bank designs, card numbers, and photos stay encrypted on this phone.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: colors.textMuted),
              ),
              const UiGap(UiSpace.xl),
              UiButton(
                'Scan Card with Camera',
                icon: Icons.document_scanner_rounded,
                size: UiSize.lg,
                expand: true,
                onPressed: onScan,
              ),
              const UiGap(UiSpace.sm),
              UiButton(
                'Add Manually or from Gallery',
                variant: UiButtonVariant.secondary,
                size: UiSize.md,
                expand: true,
                onPressed: onManual,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
