import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:theme/theme.dart';

import '../app/app_controller.dart';
import '../core/bank_catalog.dart';
import '../core/card_model.dart';
import '../core/card_ocr.dart';
import '../services/ocr_service.dart';
import '../widgets/visual_card.dart';
import 'scanner_screen.dart';

class CardFormScreen extends StatefulWidget {
  const CardFormScreen({
    super.key,
    required this.controller,
    this.initialKind = CardKind.payment,
    this.initialScan,
    this.editingCard,
  });

  final AppController controller;
  final CardKind initialKind;
  final CapturedCardScan? initialScan;
  final CardItem? editingCard;

  @override
  State<CardFormScreen> createState() => _CardFormScreenState();
}

class _CardFormScreenState extends State<CardFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _numberCtrl = TextEditingController();
  final _expiryCtrl = TextEditingController();
  final _cvvCtrl = TextEditingController();
  final _holderCtrl = TextEditingController();
  final _fatherCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();

  late CardKind _kind;
  PaymentSubType _subType = PaymentSubType.credit;
  CardNumberSource _numberSource = CardNumberSource.front;
  String _bankId = 'generic';
  String _designId = 'generic_obsidian';
  CardNetwork _network = CardNetwork.unknown;
  String _gender = '';
  bool _manualBankChoice = false;
  bool _manualDesignChoice = false;

  Uint8List? _frontPhoto;
  Uint8List? _backPhoto;
  Uint8List? _frontRawPhoto;
  Uint8List? _backRawPhoto;
  bool _frontPhotoDirty = false;
  bool _backPhotoDirty = false;
  bool _removeFront = false;
  bool _removeBack = false;
  bool _saving = false;
  bool _rescanning = false;

  bool get _isEditing => widget.editingCard != null;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingCard;
    final scan = widget.initialScan;

    if (edit != null) {
      _kind = edit.kind;
      _subType = edit.subType;
      _bankId = edit.bankId;
      _designId = edit.designId;
      _network = edit.network;
      _gender = edit.gender;
      _manualBankChoice = true;
      _manualDesignChoice = true;
      _numberCtrl.text = edit.formattedNumber;
      _expiryCtrl.text = edit.expiry;
      _cvvCtrl.text = edit.cvv;
      _holderCtrl.text = edit.holderName;
      _fatherCtrl.text = edit.fatherName;
      _dobCtrl.text = edit.dob;
      _labelCtrl.text = edit.label;
      unawaited(_loadExistingPhotos(edit));
    } else if (scan != null) {
      final p = scan.parsed;
      _kind = p.kind;
      _subType = p.subType;
      _bankId = p.bankId;
      _network = p.network;
      _gender = p.gender;
      if (scan.isBackSide) {
        _numberSource = CardNumberSource.back;
        _backPhoto = scan.photoBytes;
        _backRawPhoto = scan.photoBytes;
        _backPhotoDirty = true;
        _designId = p.designId;
      } else {
        _numberSource = p.number.isEmpty ? CardNumberSource.back : CardNumberSource.front;
        _frontPhoto = scan.photoBytes;
        _frontRawPhoto = scan.photoBytes;
        _frontPhotoDirty = true;
        _designId = kCapturedPhotoDesignId;
        _manualDesignChoice = true;
      }
      _numberCtrl.text = _formatInputForKind(p.number, _kind, _network);
      _expiryCtrl.text = p.expiry;
      _cvvCtrl.text = p.cvv;
      _holderCtrl.text = p.holderName;
      _fatherCtrl.text = p.fatherName;
      _dobCtrl.text = p.dob;
      _labelCtrl.text = p.suggestedLabel;
      if (p.bankId != 'generic') {
        _manualBankChoice = true;
      }
    } else {
      _kind = widget.initialKind;
      _labelCtrl.text = switch (_kind) {
        CardKind.aadhaar => 'Aadhaar Card',
        CardKind.pan => 'PAN Card',
        CardKind.payment => '',
      };
    }

    _numberCtrl.addListener(_onNumberChanged);
  }

  Future<void> _loadExistingPhotos(CardItem card) async {
    final front = await widget.controller.loadPhoto(card.frontPhotoId);
    final back = await widget.controller.loadPhoto(card.backPhotoId);
    if (!mounted) return;
    setState(() {
      _frontPhoto = front;
      _frontRawPhoto = front;
      _backPhoto = back;
      _backRawPhoto = back;
    });
  }

  void _onNumberChanged() {
    if (_kind != CardKind.payment) {
      setState(() {});
      return;
    }
    final digits = CardItem.digitsOnly(_numberCtrl.text);
    final detected = BankCatalog.detectBankAndDesign(digits: digits);
    setState(() {
      _network = detected.network;
      if (!_manualBankChoice && detected.bank.id != 'generic') {
        _bankId = detected.bank.id;
        if (!_manualDesignChoice) {
          _designId = detected.design.id;
        }
        if (_labelCtrl.text.trim().isEmpty) {
          _labelCtrl.text = detected.design.name;
        }
      }
    });
  }

  void _applyParsedFields(
    CardScanResult p, {
    required bool fromBackSide,
    required bool overwriteNumberFromSelectedSide,
  }) {
    final shouldWriteNumber = p.number.isNotEmpty &&
        (_numberCtrl.text.trim().isEmpty || overwriteNumberFromSelectedSide);
    if (shouldWriteNumber) {
      _numberCtrl.text = _formatInputForKind(p.number, _kind, p.network);
    }
    if (p.expiry.isNotEmpty &&
        (_expiryCtrl.text.trim().isEmpty || overwriteNumberFromSelectedSide)) {
      _expiryCtrl.text = p.expiry;
    }
    if (p.cvv.isNotEmpty && (_cvvCtrl.text.trim().isEmpty || fromBackSide)) {
      _cvvCtrl.text = p.cvv;
    }
    if (p.holderName.isNotEmpty && _holderCtrl.text.trim().isEmpty) {
      _holderCtrl.text = p.holderName;
    }
    if (p.fatherName.isNotEmpty && _fatherCtrl.text.trim().isEmpty) {
      _fatherCtrl.text = p.fatherName;
    }
    if (p.dob.isNotEmpty && _dobCtrl.text.trim().isEmpty) {
      _dobCtrl.text = p.dob;
    }
    if (p.gender.isNotEmpty && _gender.isEmpty) {
      _gender = p.gender;
    }
    if (_kind == CardKind.payment &&
        !_manualBankChoice &&
        p.bankId != 'generic') {
      _bankId = p.bankId;
      _network = p.network;
      if (!_manualDesignChoice && _frontPhoto == null) {
        _designId = p.designId;
      }
      if (_labelCtrl.text.trim().isEmpty && p.suggestedLabel.isNotEmpty) {
        _labelCtrl.text = p.suggestedLabel;
      }
    }
  }

  Future<void> _selectNumberSource(CardNumberSource source) async {
    setState(() => _numberSource = source);
    final targetBytes = source == CardNumberSource.back ? _backPhoto : _frontPhoto;
    if (targetBytes == null) {
      await _capturePhoto(
        backSide: source == CardNumberSource.back,
        forNumberExtraction: true,
      );
      return;
    }
    await _rescanPhotoForDetails(
      targetBytes,
      isBackSide: source == CardNumberSource.back,
    );
  }

  Future<void> _rescanPhotoForDetails(
    Uint8List photoBytes, {
    required bool isBackSide,
  }) async {
    if (_rescanning) return;
    setState(() => _rescanning = true);
    final ocr = OcrService();
    try {
      final scan = await ocr.processImageBytes(
        photoBytes,
        hintKind: _kind,
        isBackSide: isBackSide,
        cropToCardRatio: false,
        fromCameraGuide: false,
        autoLevels: false,
      );
      if (!mounted) return;
      setState(() {
        _applyParsedFields(
          scan.parsed,
          fromBackSide: isBackSide,
          overwriteNumberFromSelectedSide: true,
        );
      });
      if (scan.parsed.number.isNotEmpty) {
        context.showToast(
          'Picked number from ${isBackSide ? "back" : "front"} photo',
          status: UiStatus.success,
        );
      } else if (isBackSide && scan.parsed.cvv.isNotEmpty) {
        context.showToast('Picked CVV from back photo', status: UiStatus.info);
      } else {
        context.showToast(
          'No card number detected on ${isBackSide ? "back" : "front"} photo. Try adjusting brightness/contrast.',
          status: UiStatus.warning,
        );
      }
    } finally {
      await ocr.dispose();
      if (mounted) setState(() => _rescanning = false);
    }
  }

  Future<void> _capturePhoto({
    required bool backSide,
    bool forNumberExtraction = false,
  }) async {
    final choice = await UiActionSheet.show<String>(
      context,
      title: backSide ? 'Add Back Photo' : 'Add Front Photo',
      actions: [
        UiSheetAction(
          'Take Photo with Camera',
          value: 'camera',
          icon: Icons.camera_alt_outlined,
          subtitle: backSide
              ? 'Auto-enhances image & reads card number + CVV from back'
              : 'Auto-enhances image & reads card face details',
        ),
        const UiSheetAction(
          'Pick from Gallery',
          value: 'gallery',
          icon: Icons.photo_library_outlined,
          subtitle: 'Crops card edges & boosts brightness/contrast',
        ),
      ],
    );
    if (!mounted || choice == null) return;

    CapturedCardScan? scan;
    if (choice == 'camera') {
      scan = await widget.controller.suppressLock(
        () => Navigator.of(context).push<CapturedCardScan>(
          MaterialPageRoute(
            builder: (_) => ScannerScreen(
              initialKind: _kind,
              isBackSide: backSide,
              lockSide: true,
              title: backSide ? 'Scan Back Side' : 'Scan Front Side',
            ),
          ),
        ),
      );
    } else {
      final ocr = OcrService();
      try {
        final picked = await widget.controller.suppressLock(
          () => ImagePicker().pickImage(source: ImageSource.gallery),
        );
        if (picked != null) {
          scan = await ocr.processImageFile(
            picked.path,
            hintKind: _kind,
            isBackSide: backSide,
            cropToCardRatio: true,
            fromCameraGuide: false,
          );
        }
      } finally {
        await ocr.dispose();
      }
    }

    if (!mounted || scan == null) return;
    final captured = scan;
    setState(() {
      if (backSide) {
        _backPhoto = captured.photoBytes;
        _backRawPhoto = captured.photoBytes;
        _backPhotoDirty = true;
        _removeBack = false;
        if (forNumberExtraction || _numberCtrl.text.trim().isEmpty) {
          _numberSource = CardNumberSource.back;
        }
        _applyParsedFields(
          captured.parsed,
          fromBackSide: true,
          overwriteNumberFromSelectedSide:
              forNumberExtraction || _numberSource == CardNumberSource.back,
        );
      } else {
        _frontPhoto = captured.photoBytes;
        _frontRawPhoto = captured.photoBytes;
        _frontPhotoDirty = true;
        _removeFront = false;
        _designId = kCapturedPhotoDesignId;
        _manualDesignChoice = true;
        if (forNumberExtraction && captured.parsed.number.isNotEmpty) {
          _numberSource = CardNumberSource.front;
        }
        _applyParsedFields(
          captured.parsed,
          fromBackSide: false,
          overwriteNumberFromSelectedSide:
              forNumberExtraction || _numberSource == CardNumberSource.front,
        );
      }
    });
  }

  Future<void> _openPhotoTuneSheet({required bool backSide}) async {
    final base = backSide ? (_backRawPhoto ?? _backPhoto) : (_frontRawPhoto ?? _frontPhoto);
    if (base == null) return;

    final tuned = await showModalBottomSheet<_TunedPhotoResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surfaceRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PhotoBrightnessContrastSheet(
        title: backSide ? 'Enhance Back Photo' : 'Enhance Front Photo',
        baseBytes: base,
      ),
    );
    if (!mounted || tuned == null) return;

    setState(() {
      if (backSide) {
        _backPhoto = tuned.bytes;
        _backPhotoDirty = true;
        _removeBack = false;
      } else {
        _frontPhoto = tuned.bytes;
        _frontPhotoDirty = true;
        _removeFront = false;
      }
    });

    if (tuned.rescanNumber) {
      setState(() {
        _numberSource = backSide ? CardNumberSource.back : CardNumberSource.front;
      });
      await _rescanPhotoForDetails(tuned.bytes, isBackSide: backSide);
    }
  }

  CardItem _previewCard() {
    final now = DateTime.now().toUtc();
    return CardItem(
      id: widget.editingCard?.id ?? 'preview',
      kind: _kind,
      subType: _subType,
      bankId: _bankId,
      designId: _designId,
      network: _network,
      number: _cleanNumber(),
      expiry: _expiryCtrl.text.trim(),
      cvv: _cvvCtrl.text.trim(),
      holderName: _holderCtrl.text.trim(),
      fatherName: _fatherCtrl.text.trim(),
      dob: _dobCtrl.text.trim(),
      gender: _gender,
      label: _resolvedLabel(),
      frontPhotoId: _frontPhoto != null ? 'preview_front' : null,
      backPhotoId: _backPhoto != null ? 'preview_back' : null,
      createdAt: widget.editingCard?.createdAt ?? now,
      updatedAt: now,
    );
  }

  String _cleanNumber() => switch (_kind) {
        CardKind.pan =>
          _numberCtrl.text.replaceAll(RegExp(r'\s+'), '').toUpperCase(),
        CardKind.payment || CardKind.aadhaar =>
          CardItem.digitsOnly(_numberCtrl.text),
      };

  String _resolvedLabel() {
    final typed = _labelCtrl.text.trim();
    if (typed.isNotEmpty) return typed;
    if (_kind == CardKind.aadhaar) return 'Aadhaar Card';
    if (_kind == CardKind.pan) return 'PAN Card';
    final design = BankCatalog.designById(_designId);
    if (design.bankId != 'generic') return design.name;
    final bank = BankCatalog.bankById(_bankId);
    if (bank.id != 'generic') return '${bank.name} ${_subType.displayName}';
    return '${_network.displayName} ${_subType.displayName}';
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toUtc();
      final base = widget.editingCard;
      final useCapturedFace =
          _designId == kCapturedPhotoDesignId && _frontPhoto != null;
      final item = CardItem(
        id: base?.id ?? AppController.newId(),
        kind: _kind,
        subType: _subType,
        bankId: _kind == CardKind.payment ? _bankId : 'generic',
        designId: useCapturedFace
            ? kCapturedPhotoDesignId
            : (_kind == CardKind.payment ? _designId : 'generic_obsidian'),
        network: _kind == CardKind.payment ? _network : CardNetwork.unknown,
        number: _cleanNumber(),
        expiry: _kind == CardKind.payment ? _expiryCtrl.text.trim() : '',
        cvv: _kind == CardKind.payment ? _cvvCtrl.text.trim() : '',
        holderName: _holderCtrl.text.trim(),
        fatherName: _kind == CardKind.pan ? _fatherCtrl.text.trim() : '',
        dob: _kind != CardKind.payment ? _dobCtrl.text.trim() : '',
        gender: _kind == CardKind.aadhaar ? _gender : '',
        label: _resolvedLabel(),
        frontPhotoId: base?.frontPhotoId,
        backPhotoId: base?.backPhotoId,
        sortOrder: base?.sortOrder ?? 0,
        createdAt: base?.createdAt ?? now,
        updatedAt: now,
      );

      await widget.controller.saveCard(
        item,
        newFrontPhoto: _frontPhotoDirty ? _frontPhoto : null,
        newBackPhoto: _backPhotoDirty ? _backPhoto : null,
        removeFrontPhoto: _removeFront,
        removeBackPhoto: _removeBack,
      );
      if (!mounted) return;
      context.showToast(
        _isEditing ? 'Card updated' : 'Card saved',
        status: UiStatus.success,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        context.showToast('Could not save card.', status: UiStatus.danger);
      }
    }
  }

  String? _validateNumber(String? value) {
    final clean = _cleanNumber();
    if (clean.isEmpty) return 'Enter the card number';
    if (_kind == CardKind.payment && (clean.length < 13 || clean.length > 19)) {
      return 'Card number should be 13–19 digits';
    }
    if (_kind == CardKind.aadhaar && clean.length != 12) {
      return 'Aadhaar number must be 12 digits';
    }
    if (_kind == CardKind.pan && !CardOcrParser.panValid(clean)) {
      return 'PAN format: 5 letters, 4 digits, 1 letter (e.g. ABCDE1234F)';
    }
    return null;
  }

  @override
  void dispose() {
    _numberCtrl.removeListener(_onNumberChanged);
    _numberCtrl.dispose();
    _expiryCtrl.dispose();
    _cvvCtrl.dispose();
    _holderCtrl.dispose();
    _fatherCtrl.dispose();
    _dobCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final preview = _previewCard();
    final designs = BankCatalog.designsForBank(_bankId);
    final digits = _cleanNumber();
    final checksumHint = _checksumWarning(digits);
    final frontScannedWithoutNumber =
        _frontPhoto != null && digits.isEmpty && _backPhoto == null;

    return UiScaffold(
      appBar: UiAppBar(
        title: _isEditing
            ? 'Edit Card'
            : (widget.initialScan != null ? 'Confirm Card' : 'Add Card'),
      ),
      scrollable: true,
      bottomBar: UiBottomBar(
        child: UiButton(
          _isEditing ? 'Save Changes' : 'Save Card',
          icon: Icons.check_rounded,
          size: UiSize.lg,
          loading: _saving,
          onPressed: _save,
        ),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (frontScannedWithoutNumber) ...[
              UiAlert(
                'Card number printed on the back? Scan the back side to auto-fill the number, expiry, and CVV.',
                status: UiStatus.info,
                action: UiButton(
                  'Scan Back Side',
                  size: UiSize.sm,
                  icon: Icons.flip_camera_android_rounded,
                  onPressed: () => _capturePhoto(
                    backSide: true,
                    forNumberExtraction: true,
                  ),
                ),
              ),
              const UiGap(UiSpace.md),
            ] else if (widget.initialScan != null) ...[
              UiAlert(
                widget.initialScan!.isBackSide
                    ? 'Scanned number & details from back photo. Optionally add a front photo below.'
                    : 'Scanned & auto-enhanced photo. Verify the number and tap Save.',
                status: UiStatus.info,
              ),
              const UiGap(UiSpace.md),
            ],

            VisualCard(
              card: preview,
              revealNumber: true,
              frontPhotoBytes: _frontPhoto,
              backPhotoBytes: _backPhoto,
            ),
            const UiGap(UiSpace.lg),

            if (!_isEditing) ...[
              UiSegmentedControl<CardKind>(
                const [
                  UiSegment(CardKind.payment, label: 'Card'),
                  UiSegment(CardKind.aadhaar, label: 'Aadhaar'),
                  UiSegment(CardKind.pan, label: 'PAN'),
                ],
                value: _kind,
                expand: true,
                onChanged: (next) {
                  setState(() {
                    _kind = next;
                    if (_labelCtrl.text == 'Aadhaar Card' ||
                        _labelCtrl.text == 'PAN Card') {
                      _labelCtrl.text = '';
                    }
                    if (next == CardKind.aadhaar && _labelCtrl.text.isEmpty) {
                      _labelCtrl.text = 'Aadhaar Card';
                    } else if (next == CardKind.pan && _labelCtrl.text.isEmpty) {
                      _labelCtrl.text = 'PAN Card';
                    }
                  });
                },
              ),
              const UiGap(UiSpace.lg),
            ],

            // Select where to pick the Card / ID Number from (Front Side vs Back Side)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pick Number From',
                    style: text.labelLarge?.copyWith(color: colors.text),
                  ),
                ),
                if (_rescanning)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: UiSpinner(size: 16),
                  ),
                UiButton(
                  _numberSource == CardNumberSource.back
                      ? (_backPhoto == null ? 'Scan Back' : 'Read Back')
                      : (_frontPhoto == null ? 'Scan Front' : 'Read Front'),
                  icon: Icons.document_scanner_outlined,
                  size: UiSize.sm,
                  variant: UiButtonVariant.secondary,
                  onPressed: _rescanning
                      ? null
                      : () => _selectNumberSource(_numberSource),
                ),
              ],
            ),
            const UiGap(UiSpace.xs),
            UiSegmentedControl<CardNumberSource>(
              [
                UiSegment(
                  CardNumberSource.front,
                  label: _frontPhoto != null ? 'Front Side ✓' : 'Front Side',
                  icon: Icons.credit_card_rounded,
                ),
                UiSegment(
                  CardNumberSource.back,
                  label: _backPhoto != null ? 'Back Side ✓' : 'Back Side',
                  icon: Icons.flip_to_back_rounded,
                ),
              ],
              value: _numberSource,
              expand: true,
              onChanged: (src) => unawaited(_selectNumberSource(src)),
            ),
            const UiGap(UiSpace.md),

            // Card / ID Number
            UiTextField(
              controller: _numberCtrl,
              label: switch (_kind) {
                CardKind.payment => 'Card Number',
                CardKind.aadhaar => 'Aadhaar Number',
                CardKind.pan => 'PAN Number',
              },
              hint: switch (_kind) {
                CardKind.payment => '4375 5100 1234 5678',
                CardKind.aadhaar => '2345 6789 0123',
                CardKind.pan => 'ABCDE1234F',
              },
              helper: checksumHint,
              isRequired: true,
              keyboardType: _kind == CardKind.pan
                  ? TextInputType.text
                  : TextInputType.number,
              textCapitalization: _kind == CardKind.pan
                  ? TextCapitalization.characters
                  : TextCapitalization.none,
              inputFormatters: switch (_kind) {
                CardKind.payment => [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(19),
                    _GroupedDigitsFormatter(),
                  ],
                CardKind.aadhaar => [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(12),
                    _GroupedDigitsFormatter(),
                  ],
                CardKind.pan => [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                    LengthLimitingTextInputFormatter(10),
                    _UpperCaseFormatter(),
                  ],
              },
              validator: _validateNumber,
            ),
            const UiGap(UiSpace.md),

            if (_kind == CardKind.payment) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: UiTextField(
                      controller: _expiryCtrl,
                      label: 'Expiry',
                      hint: 'MM/YY',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                        _ExpiryFormatter(),
                      ],
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const UiGap(UiSpace.md),
                  Expanded(
                    child: UiTextField(
                      controller: _cvvCtrl,
                      label: 'CVV',
                      hint: '123',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                    ),
                  ),
                ],
              ),
              const UiGap(UiSpace.md),
              UiTextField(
                controller: _holderCtrl,
                label: 'Cardholder Name',
                hint: 'Name on card',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
              const UiGap(UiSpace.md),
              UiSegmentedControl<PaymentSubType>(
                const [
                  UiSegment(PaymentSubType.credit, label: 'Credit Card'),
                  UiSegment(PaymentSubType.debit, label: 'Debit Card'),
                ],
                value: _subType,
                expand: true,
                onChanged: (v) => setState(() => _subType = v),
              ),
              const UiGap(UiSpace.md),
              UiSelect<String>(
                label: 'Bank',
                searchable: true,
                searchHint: 'Search Indian & global banks',
                value: _bankId,
                options: [
                  for (final b in BankCatalog.banks)
                    UiOption(b.id, b.name),
                ],
                onChanged: (id) {
                  final bank = BankCatalog.bankById(id);
                  setState(() {
                    _bankId = id;
                    _manualBankChoice = true;
                    if (_designId != kCapturedPhotoDesignId) {
                      _designId = bank.defaultDesignId;
                      _manualDesignChoice = false;
                    }
                    if (_labelCtrl.text.trim().isEmpty) {
                      _labelCtrl.text = BankCatalog.designById(bank.defaultDesignId).name;
                    }
                  });
                },
              ),
              const UiGap(UiSpace.md),
              Text(
                'Card Design',
                style: text.labelLarge?.copyWith(color: colors.text),
              ),
              const UiGap(UiSpace.sm),
              SizedBox(
                height: 86,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    if (_frontPhoto != null) ...[
                      _CapturedPhotoDesignTile(
                        photoBytes: _frontPhoto!,
                        selected: _designId == kCapturedPhotoDesignId,
                        onTap: () => setState(() {
                          _designId = kCapturedPhotoDesignId;
                          _manualDesignChoice = true;
                        }),
                      ),
                      const SizedBox(width: 10),
                    ],
                    _CustomPhotoActionTile(
                      hasPhoto: _frontPhoto != null,
                      onTap: () => _capturePhoto(backSide: false),
                    ),
                    for (var idx = 0; idx < designs.length; idx++) ...[
                      const SizedBox(width: 10),
                      Builder(
                        builder: (context) {
                          final d = designs[idx];
                          final selected = d.id == _designId;
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _designId = d.id;
                                _manualDesignChoice = true;
                                if (d.bankId != 'generic') {
                                  _labelCtrl.text = d.name;
                                }
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              width: 132,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                gradient: d.hasArtwork
                                    ? null
                                    : LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: d.gradient,
                                      ),
                                border: Border.all(
                                  color: selected ? colors.accent : colors.border,
                                  width: selected ? 2.5 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (d.hasArtwork)
                                    Image.asset(
                                      d.imageAsset!,
                                      fit: BoxFit.cover,
                                      cacheWidth: 360,
                                      gaplessPlayback: true,
                                      filterQuality: FilterQuality.medium,
                                    ),
                                  if (d.hasArtwork)
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            stops: const [0.45, 1.0],
                                            colors: [
                                              Colors.transparent,
                                              Colors.black.withValues(alpha: 0.78),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Align(
                                          alignment: Alignment.topRight,
                                          child: selected
                                              ? Container(
                                                  decoration: const BoxDecoration(
                                                    color: Colors.black54,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  padding: const EdgeInsets.all(2),
                                                  child: const Icon(
                                                    Icons.check_circle_rounded,
                                                    size: 16,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const SizedBox(height: 20),
                                        ),
                                        Text(
                                          d.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: d.hasArtwork ? Colors.white : d.inkColor,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const UiGap(UiSpace.md),
              UiTextField(
                controller: _labelCtrl,
                label: 'Card Label',
                hint: 'e.g. Regalia Gold, SBI Cashback',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
            ] else if (_kind == CardKind.aadhaar) ...[
              UiTextField(
                controller: _holderCtrl,
                label: 'Full Name',
                hint: 'Name as on Aadhaar',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
              const UiGap(UiSpace.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: UiTextField(
                      controller: _dobCtrl,
                      label: 'DOB / Year',
                      hint: 'DD/MM/YYYY',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const UiGap(UiSpace.md),
                  Expanded(
                    child: UiSelect<String>(
                      label: 'Gender',
                      hint: 'Optional',
                      value: _gender.isEmpty ? null : _gender,
                      options: const [
                        UiOption('Male', 'Male'),
                        UiOption('Female', 'Female'),
                        UiOption('Transgender', 'Transgender'),
                      ],
                      onChanged: (v) => setState(() => _gender = v),
                    ),
                  ),
                ],
              ),
              const UiGap(UiSpace.md),
              UiTextField(
                controller: _labelCtrl,
                label: 'Label',
                hint: 'Aadhaar Card',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
            ] else ...[
              UiTextField(
                controller: _holderCtrl,
                label: 'Full Name',
                hint: 'Name as on PAN',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
              const UiGap(UiSpace.md),
              UiTextField(
                controller: _fatherCtrl,
                label: "Father's Name",
                hint: 'Optional',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
              const UiGap(UiSpace.md),
              UiTextField(
                controller: _dobCtrl,
                label: 'Date of Birth',
                hint: 'DD/MM/YYYY',
                onChanged: (_) => setState(() {}),
              ),
              const UiGap(UiSpace.md),
              UiTextField(
                controller: _labelCtrl,
                label: 'Label',
                hint: 'PAN Card',
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
            ],

            if (_kind != CardKind.payment && _frontPhoto != null) ...[
              const UiGap(UiSpace.md),
              UiSegmentedControl<bool>(
                const [
                  UiSegment(true, label: 'Use Captured Photo', icon: Icons.photo_rounded),
                  UiSegment(false, label: 'Standard Card Face', icon: Icons.badge_outlined),
                ],
                value: _designId == kCapturedPhotoDesignId,
                expand: true,
                onChanged: (usePhoto) {
                  setState(() {
                    _designId = usePhoto ? kCapturedPhotoDesignId : 'generic_obsidian';
                  });
                },
              ),
            ],

            const UiGap(UiSpace.lg),
            Text(
              'Captured Photos (Auto-Enhanced & Encrypted)',
              style: text.labelLarge?.copyWith(color: colors.text),
            ),
            const UiGap(UiSpace.sm),
            Row(
              children: [
                Expanded(
                  child: _PhotoSlot(
                    title: 'Front Photo',
                    bytes: _frontPhoto,
                    onAdd: () => _capturePhoto(backSide: false),
                    onTune: _frontPhoto == null
                        ? null
                        : () => _openPhotoTuneSheet(backSide: false),
                    onRemove: _frontPhoto == null
                        ? null
                        : () => setState(() {
                              _frontPhoto = null;
                              _frontRawPhoto = null;
                              _frontPhotoDirty = false;
                              _removeFront = true;
                              if (_designId == kCapturedPhotoDesignId) {
                                _designId = BankCatalog.bankById(_bankId).defaultDesignId;
                              }
                            }),
                  ),
                ),
                const UiGap(UiSpace.md),
                Expanded(
                  child: _PhotoSlot(
                    title: 'Back Photo',
                    bytes: _backPhoto,
                    onAdd: () => _capturePhoto(backSide: true),
                    onTune: _backPhoto == null
                        ? null
                        : () => _openPhotoTuneSheet(backSide: true),
                    onRemove: _backPhoto == null
                        ? null
                        : () => setState(() {
                              _backPhoto = null;
                              _backRawPhoto = null;
                              _backPhotoDirty = false;
                              _removeBack = true;
                            }),
                  ),
                ),
              ],
            ),
            const UiGap(UiSpace.xl),
          ],
        ),
      ),
    );
  }

  String? _checksumWarning(String digits) {
    if (_kind == CardKind.payment &&
        digits.length >= 15 &&
        !CardOcrParser.luhnValid(digits)) {
      return 'Double-check digits — checksum looks unusual.';
    }
    if (_kind == CardKind.aadhaar &&
        digits.length == 12 &&
        !CardOcrParser.verhoeffValid(digits)) {
      return 'Double-check Aadhaar digits — checksum looks unusual.';
    }
    return null;
  }

  static String _formatInputForKind(
    String raw,
    CardKind kind,
    CardNetwork network,
  ) {
    if (raw.isEmpty) return '';
    if (kind == CardKind.pan) return raw.toUpperCase();
    final digits = CardItem.digitsOnly(raw);
    if (kind == CardKind.payment &&
        network == CardNetwork.amex &&
        digits.length == 15) {
      return '${digits.substring(0, 4)} ${digits.substring(4, 10)} ${digits.substring(10)}';
    }
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return buf.toString();
  }
}

class _TunedPhotoResult {
  const _TunedPhotoResult({required this.bytes, required this.rescanNumber});
  final Uint8List bytes;
  final bool rescanNumber;
}

class _PhotoBrightnessContrastSheet extends StatefulWidget {
  const _PhotoBrightnessContrastSheet({
    required this.title,
    required this.baseBytes,
  });

  final String title;
  final Uint8List baseBytes;

  @override
  State<_PhotoBrightnessContrastSheet> createState() =>
      _PhotoBrightnessContrastSheetState();
}

class _PhotoBrightnessContrastSheetState
    extends State<_PhotoBrightnessContrastSheet> {
  late Uint8List _previewBytes = widget.baseBytes;
  double _brightness = 0.08;
  double _contrast = 1.18;
  bool _autoLevels = true;
  bool _busy = false;
  int _reqGen = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_rebuildPreview());
  }

  Future<void> _rebuildPreview() async {
    final gen = ++_reqGen;
    setState(() => _busy = true);
    final updated = await OcrService.adjustPhotoBytes(
      widget.baseBytes,
      brightnessDelta: _brightness,
      contrastFactor: _contrast,
      autoLevels: _autoLevels,
    );
    if (!mounted || gen != _reqGen) return;
    setState(() {
      _previewBytes = updated;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.title, style: text.titleMedium),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _brightness = 0.0;
                      _contrast = 1.0;
                      _autoLevels = true;
                    });
                    unawaited(_rebuildPreview());
                  },
                  child: const Text('Reset'),
                ),
              ],
            ),
            const UiGap(UiSpace.sm),
            AspectRatio(
              aspectRatio: 1.586,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(
                      _previewBytes,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                    if (_busy)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const UiSpinner(size: 16, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const UiGap(UiSpace.md),
            UiSwitchTile(
              'Auto Brightness & Histogram Contrast',
              value: _autoLevels,
              onChanged: (v) {
                setState(() => _autoLevels = v);
                unawaited(_rebuildPreview());
              },
            ),
            const UiGap(UiSpace.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Brightness', style: text.labelMedium),
                Text(
                  '${_brightness >= 0 ? "+" : ""}${(_brightness * 100).round()}%',
                  style: text.labelMedium?.copyWith(color: colors.accent),
                ),
              ],
            ),
            Slider(
              value: _brightness,
              min: -0.35,
              max: 0.50,
              divisions: 34,
              onChanged: (v) => setState(() => _brightness = v),
              onChangeEnd: (_) => unawaited(_rebuildPreview()),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Contrast', style: text.labelMedium),
                Text(
                  '${(_contrast * 100).round()}%',
                  style: text.labelMedium?.copyWith(color: colors.accent),
                ),
              ],
            ),
            Slider(
              value: _contrast,
              min: 0.80,
              max: 1.80,
              divisions: 25,
              onChanged: (v) => setState(() => _contrast = v),
              onChangeEnd: (_) => unawaited(_rebuildPreview()),
            ),
            const UiGap(UiSpace.sm),
            Row(
              children: [
                Expanded(
                  child: UiButton(
                    'Apply Photo',
                    variant: UiButtonVariant.secondary,
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(
                              _TunedPhotoResult(
                                bytes: _previewBytes,
                                rescanNumber: false,
                              ),
                            ),
                  ),
                ),
                const UiGap(UiSpace.sm),
                Expanded(
                  child: UiButton(
                    'Apply & Read Number',
                    icon: Icons.document_scanner_rounded,
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(
                              _TunedPhotoResult(
                                bytes: _previewBytes,
                                rescanNumber: true,
                              ),
                            ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({
    required this.title,
    required this.bytes,
    required this.onAdd,
    required this.onRemove,
    this.onTune,
  });

  final String title;
  final Uint8List? bytes;
  final VoidCallback onAdd;
  final VoidCallback? onRemove;
  final VoidCallback? onTune;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    return InkWell(
      onTap: onAdd,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 112,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        child: bytes != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(bytes!, fit: BoxFit.cover, gaplessPlayback: true),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (onTune != null)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: GestureDetector(
                          onTap: onTune,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Enhance',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (onRemove != null)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: GestureDetector(
                          onTap: onRemove,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_a_photo_outlined,
                    size: 24,
                    color: colors.textMuted,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: text.labelMedium?.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GroupedDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = CardItem.digitsOnly(newValue.text);
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = CardItem.digitsOnly(newValue.text);
    final formatted = digits.length > 2
        ? '${digits.substring(0, 2)}/${digits.substring(2)}'
        : digits;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

class _CapturedPhotoDesignTile extends StatelessWidget {
  const _CapturedPhotoDesignTile({
    required this.photoBytes,
    required this.selected,
    required this.onTap,
  });

  final Uint8List photoBytes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 136,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? colors.accent : colors.border,
            width: selected ? 2.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(
              photoBytes,
              fit: BoxFit.cover,
              cacheWidth: 360,
              gaplessPlayback: true,
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.35, 1.0],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.78),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: selected
                        ? Container(
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(2),
                            child: const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          )
                        : const SizedBox(height: 20),
                  ),
                  const Text(
                    'Use This Photo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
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

class _CustomPhotoActionTile extends StatelessWidget {
  const _CustomPhotoActionTile({
    required this.hasPhoto,
    required this.onTap,
  });

  final bool hasPhoto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 118,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.crop_original_rounded,
              size: 22,
              color: colors.accent,
            ),
            const SizedBox(height: 6),
            Text(
              hasPhoto ? 'Custom Photo' : 'Use Photo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.text,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
