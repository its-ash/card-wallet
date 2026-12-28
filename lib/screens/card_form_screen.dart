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
  String _bankId = 'generic';
  String _designId = 'generic_obsidian';
  CardNetwork _network = CardNetwork.unknown;
  String _gender = '';
  bool _manualBankChoice = false;
  bool _manualDesignChoice = false;

  Uint8List? _frontPhoto;
  Uint8List? _backPhoto;
  bool _frontPhotoDirty = false;
  bool _backPhotoDirty = false;
  bool _removeFront = false;
  bool _removeBack = false;
  bool _saving = false;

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
      _designId = kCapturedPhotoDesignId;
      _network = p.network;
      _gender = p.gender;
      _frontPhoto = scan.photoBytes;
      _frontPhotoDirty = true;
      _manualDesignChoice = true;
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
      _backPhoto = back;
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

  Future<void> _capturePhoto({required bool backSide}) async {
    final choice = await UiActionSheet.show<String>(
      context,
      title: backSide ? 'Add Back Photo' : 'Add Front Photo',
      actions: [
        UiSheetAction(
          'Take Photo with Camera',
          value: 'camera',
          icon: Icons.camera_alt_outlined,
          subtitle: backSide ? 'Also reads CVV automatically' : 'Reads card number automatically',
        ),
        const UiSheetAction(
          'Pick from Gallery',
          value: 'gallery',
          icon: Icons.photo_library_outlined,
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
    setState(() {
      if (backSide) {
        _backPhoto = scan!.photoBytes;
        _backPhotoDirty = true;
        _removeBack = false;
        if (_cvvCtrl.text.trim().isEmpty && scan.parsed.cvv.isNotEmpty) {
          _cvvCtrl.text = scan.parsed.cvv;
        }
      } else {
        _frontPhoto = scan!.photoBytes;
        _frontPhotoDirty = true;
        _removeFront = false;
        _designId = kCapturedPhotoDesignId;
        _manualDesignChoice = true;
        final p = scan.parsed;
        if (_numberCtrl.text.trim().isEmpty && p.number.isNotEmpty) {
          _numberCtrl.text = _formatInputForKind(p.number, _kind, p.network);
        }
        if (_expiryCtrl.text.trim().isEmpty && p.expiry.isNotEmpty) {
          _expiryCtrl.text = p.expiry;
        }
        if (_holderCtrl.text.trim().isEmpty && p.holderName.isNotEmpty) {
          _holderCtrl.text = p.holderName;
        }
        if (_fatherCtrl.text.trim().isEmpty && p.fatherName.isNotEmpty) {
          _fatherCtrl.text = p.fatherName;
        }
        if (_dobCtrl.text.trim().isEmpty && p.dob.isNotEmpty) {
          _dobCtrl.text = p.dob;
        }
        if (_kind == CardKind.payment &&
            !_manualBankChoice &&
            p.bankId != 'generic') {
          _bankId = p.bankId;
          _network = p.network;
        }
      }
    });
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
            if (widget.initialScan != null) ...[
              const UiAlert(
                'Scanned from photo. Verify the number and tap Save.',
                status: UiStatus.info,
              ),
              const UiGap(UiSpace.md),
            ],
            // Live rendered card preview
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
              'Captured Photos (Encrypted)',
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
                    onRemove: _frontPhoto == null
                        ? null
                        : () => setState(() {
                              _frontPhoto = null;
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
                    onRemove: _backPhoto == null
                        ? null
                        : () => setState(() {
                              _backPhoto = null;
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

class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({
    required this.title,
    required this.bytes,
    required this.onAdd,
    required this.onRemove,
  });

  final String title;
  final Uint8List? bytes;
  final VoidCallback onAdd;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    return InkWell(
      onTap: onAdd,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 108,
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
                    Image.memory(bytes!, fit: BoxFit.cover),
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
