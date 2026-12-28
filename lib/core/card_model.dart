const String kCapturedPhotoDesignId = 'captured_photo';

enum CardKind {
  payment,
  aadhaar,
  pan;

  String get displayName => switch (this) {
        CardKind.payment => 'Card',
        CardKind.aadhaar => 'Aadhaar',
        CardKind.pan => 'PAN',
      };

  static CardKind fromName(String? value) => CardKind.values.firstWhere(
        (e) => e.name == value,
        orElse: () => CardKind.payment,
      );
}

enum PaymentSubType {
  credit,
  debit;

  String get displayName => switch (this) {
        PaymentSubType.credit => 'Credit',
        PaymentSubType.debit => 'Debit',
      };

  static PaymentSubType fromName(String? value) =>
      PaymentSubType.values.firstWhere(
        (e) => e.name == value,
        orElse: () => PaymentSubType.credit,
      );
}

enum CardNetwork {
  visa,
  mastercard,
  rupay,
  amex,
  diners,
  discover,
  unknown;

  String get displayName => switch (this) {
        CardNetwork.visa => 'Visa',
        CardNetwork.mastercard => 'Mastercard',
        CardNetwork.rupay => 'RuPay',
        CardNetwork.amex => 'Amex',
        CardNetwork.diners => 'Diners Club',
        CardNetwork.discover => 'Discover',
        CardNetwork.unknown => 'Card',
      };

  String? get logoAsset => switch (this) {
        CardNetwork.visa => 'assets/logos/visa.svg',
        CardNetwork.mastercard => 'assets/logos/mastercard.svg',
        CardNetwork.rupay => 'assets/logos/rupay.svg',
        CardNetwork.amex => 'assets/logos/amex.svg',
        CardNetwork.diners => 'assets/logos/diners.svg',
        CardNetwork.discover => 'assets/logos/discover.svg',
        CardNetwork.unknown => null,
      };

  bool get isMultiColor =>
      this == CardNetwork.mastercard || this == CardNetwork.rupay;

  static CardNetwork fromName(String? value) => CardNetwork.values.firstWhere(
        (e) => e.name == value,
        orElse: () => CardNetwork.unknown,
      );
}

class CardItem {
  const CardItem({
    required this.id,
    required this.kind,
    required this.number,
    required this.holderName,
    required this.label,
    required this.createdAt,
    required this.updatedAt,
    this.subType = PaymentSubType.credit,
    this.bankId = 'generic',
    this.designId = 'generic_obsidian',
    this.network = CardNetwork.unknown,
    this.expiry = '',
    this.cvv = '',
    this.fatherName = '',
    this.dob = '',
    this.gender = '',
    this.frontPhotoId,
    this.backPhotoId,
    this.sortOrder = 0,
  });

  final String id;
  final CardKind kind;
  final PaymentSubType subType;
  final String bankId;
  final String designId;
  final CardNetwork network;
  final String number;
  final String expiry;
  final String cvv;
  final String holderName;
  final String fatherName;
  final String dob;
  final String gender;
  final String label;
  final String? frontPhotoId;
  final String? backPhotoId;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPayment => kind == CardKind.payment;
  bool get isGovernmentId => kind == CardKind.aadhaar || kind == CardKind.pan;
  bool get hasPhotos => frontPhotoId != null || backPhotoId != null;
  bool get usesCapturedPhoto => designId == kCapturedPhotoDesignId;

  /// Raw checkout-ready number (digits only for payment/Aadhaar, uppercase for PAN).
  String get copyableNumber => switch (kind) {
        CardKind.payment => digitsOnly(number),
        CardKind.aadhaar => digitsOnly(number),
        CardKind.pan => number.replaceAll(RegExp(r'\s+'), '').toUpperCase(),
      };

  String get last4 {
    final clean = copyableNumber;
    if (clean.length <= 4) return clean;
    return clean.substring(clean.length - 4);
  }

  /// Human-readable grouped number (4-4-4-4, 4-6-5 for Amex, 4-4-4 for Aadhaar).
  String get formattedNumber {
    final clean = copyableNumber;
    if (clean.isEmpty) return '';
    return switch (kind) {
      CardKind.pan => clean,
      CardKind.aadhaar => _groupEvery(clean, 4),
      CardKind.payment =>
        (network == CardNetwork.amex && clean.length == 15)
            ? '${clean.substring(0, 4)} ${clean.substring(4, 10)} ${clean.substring(10)}'
            : _groupEvery(clean, 4),
    };
  }

  /// Masked display for wallet stack and privacy previews.
  String get maskedNumber {
    final clean = copyableNumber;
    if (clean.isEmpty) return '';
    return switch (kind) {
      CardKind.payment =>
        clean.length >= 4 ? '•••• ${clean.substring(clean.length - 4)}' : clean,
      CardKind.aadhaar => clean.length >= 4
          ? 'XXXX XXXX ${clean.substring(clean.length - 4)}'
          : clean,
      CardKind.pan => clean.length >= 6
          ? '${clean.substring(0, 2)}••••${clean.substring(clean.length - 4)}'
          : clean,
    };
  }

  bool matchesQuery(String query, {String bankName = '', String designName = ''}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final cleanQ = q.replaceAll(RegExp(r'\s+'), '');
    final haystack = [
      label,
      holderName,
      fatherName,
      bankName,
      designName,
      kind.displayName,
      if (isPayment) subType.displayName,
      if (isPayment) network.displayName,
      number,
      copyableNumber,
      last4,
    ].join(' ').toLowerCase();
    return haystack.contains(q) ||
        copyableNumber.toLowerCase().contains(cleanQ);
  }

  CardItem copyWith({
    String? id,
    CardKind? kind,
    PaymentSubType? subType,
    String? bankId,
    String? designId,
    CardNetwork? network,
    String? number,
    String? expiry,
    String? cvv,
    String? holderName,
    String? fatherName,
    String? dob,
    String? gender,
    String? label,
    String? frontPhotoId,
    bool clearFrontPhoto = false,
    String? backPhotoId,
    bool clearBackPhoto = false,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CardItem(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      subType: subType ?? this.subType,
      bankId: bankId ?? this.bankId,
      designId: designId ?? this.designId,
      network: network ?? this.network,
      number: number ?? this.number,
      expiry: expiry ?? this.expiry,
      cvv: cvv ?? this.cvv,
      holderName: holderName ?? this.holderName,
      fatherName: fatherName ?? this.fatherName,
      dob: dob ?? this.dob,
      gender: gender ?? this.gender,
      label: label ?? this.label,
      frontPhotoId:
          clearFrontPhoto ? null : (frontPhotoId ?? this.frontPhotoId),
      backPhotoId: clearBackPhoto ? null : (backPhotoId ?? this.backPhotoId),
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'subType': subType.name,
        'bankId': bankId,
        'designId': designId,
        'network': network.name,
        'number': number,
        'expiry': expiry,
        'cvv': cvv,
        'holderName': holderName,
        'fatherName': fatherName,
        'dob': dob,
        'gender': gender,
        'label': label,
        'frontPhotoId': frontPhotoId,
        'backPhotoId': backPhotoId,
        'sortOrder': sortOrder,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static CardItem fromJson(Map<String, dynamic> map) {
    final now = DateTime.now().toUtc();
    return CardItem(
      id: map['id'] as String,
      kind: CardKind.fromName(map['kind'] as String?),
      subType: PaymentSubType.fromName(map['subType'] as String?),
      bankId: (map['bankId'] as String?) ?? 'generic',
      designId: (map['designId'] as String?) ?? 'generic_obsidian',
      network: CardNetwork.fromName(map['network'] as String?),
      number: (map['number'] as String?) ?? '',
      expiry: (map['expiry'] as String?) ?? '',
      cvv: (map['cvv'] as String?) ?? '',
      holderName: (map['holderName'] as String?) ?? '',
      fatherName: (map['fatherName'] as String?) ?? '',
      dob: (map['dob'] as String?) ?? '',
      gender: (map['gender'] as String?) ?? '',
      label: (map['label'] as String?) ?? '',
      frontPhotoId: map['frontPhotoId'] as String?,
      backPhotoId: map['backPhotoId'] as String?,
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse((map['createdAt'] as String?) ?? '') ?? now,
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ?? now,
    );
  }

  static String digitsOnly(String value) =>
      value.replaceAll(RegExp(r'\D'), '');

  static String _groupEvery(String input, int size) {
    final buf = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      if (i > 0 && i % size == 0) buf.write(' ');
      buf.write(input[i]);
    }
    return buf.toString();
  }
}
