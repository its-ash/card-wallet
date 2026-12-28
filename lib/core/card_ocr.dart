import 'bank_catalog.dart';
import 'card_model.dart';

class CardScanResult {
  const CardScanResult({
    required this.kind,
    this.subType = PaymentSubType.credit,
    this.number = '',
    this.expiry = '',
    this.cvv = '',
    this.holderName = '',
    this.fatherName = '',
    this.dob = '',
    this.gender = '',
    this.bankId = 'generic',
    this.designId = 'generic_obsidian',
    this.network = CardNetwork.unknown,
    this.suggestedLabel = '',
    this.rawText = '',
  });

  final CardKind kind;
  final PaymentSubType subType;
  final String number;
  final String expiry;
  final String cvv;
  final String holderName;
  final String fatherName;
  final String dob;
  final String gender;
  final String bankId;
  final String designId;
  final CardNetwork network;
  final String suggestedLabel;
  final String rawText;
}

class CardOcrParser {
  CardOcrParser._();

  static const _verhoeffD = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    [1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
    [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
    [3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
    [4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
    [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
    [6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
    [7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
    [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
    [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
  ];

  static const _verhoeffP = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    [1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
    [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
    [8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
    [9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
    [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
    [2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
    [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
  ];

  static final _panStrict = RegExp(r'\b[A-Z]{5}[0-9]{4}[A-Z]\b');
  static final _dateRegex = RegExp(r'\b(0?[1-9]|[12]\d|3[01])[/\-.](0?[1-9]|1[0-2])[/\-.]((?:19|20)\d{2})\b');

  static const _cardNoiseWords = {
    'BANK', 'CREDIT', 'DEBIT', 'CARD', 'VALID', 'THRU', 'FROM', 'GOOD',
    'EXPIRES', 'EXPIRY', 'PLATINUM', 'SIGNATURE', 'INFINITE', 'TITANIUM',
    'WORLD', 'ELITE', 'CLASSIC', 'SELECT', 'GOLD', 'SILVER', 'METAL',
    'REWARDS', 'CASHBACK', 'INDIA', 'INTERNATIONAL', 'DOMESTIC', 'GLOBAL',
    'VISA', 'MASTERCARD', 'RUPAY', 'AMEX', 'AMERICAN', 'EXPRESS', 'DINERS',
    'HDFC', 'ICICI', 'AXIS', 'SBI', 'KOTAK', 'IDFC', 'FIRST', 'INDUSIND',
    'YES', 'RBL', 'FEDERAL', 'BARODA', 'CANARA', 'UNION', 'PNB', 'HSBC',
    'STANDARD', 'CHARTERED', 'ONECARD', 'AMAZON', 'PAY', 'FLIPKART', 'SWIGGY',
    'REGALIA', 'INFINIA', 'MILLENNIA', 'CORAL', 'SAPPHIRO', 'RUBYX', 'MAGNUS',
    'SIMPLYCLICK', 'SIMPLYSAVE', 'ACE', 'AIRTEL', 'CHIP', 'CONTACTLESS',
    'ELECTRONIC', 'USE', 'ONLY', 'MEMBER', 'SINCE', 'MONTH', 'YEAR', 'AUTHORIZED',
  };

  static bool luhnValid(String input) {
    final digits = CardItem.digitsOnly(input);
    if (digits.length < 13 || digits.length > 19) return false;
    var sum = 0;
    var alternate = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var n = digits.codeUnitAt(i) - 48;
      if (alternate) {
        n *= 2;
        if (n > 9) n -= 9;
      }
      sum += n;
      alternate = !alternate;
    }
    return sum % 10 == 0;
  }

  static bool verhoeffValid(String input) {
    final digits = CardItem.digitsOnly(input);
    if (digits.length != 12) return false;
    if (digits.startsWith('0') || digits.startsWith('1')) return false;
    var c = 0;
    for (var i = 0; i < digits.length; i++) {
      final d = digits.codeUnitAt(digits.length - 1 - i) - 48;
      c = _verhoeffD[c][_verhoeffP[i % 8][d]];
    }
    return c == 0;
  }

  static bool panValid(String input) =>
      _panStrict.hasMatch(input.trim().toUpperCase()) &&
      input.trim().length == 10;

  static CardScanResult parse(
    String rawText, {
    CardKind? hintKind,
    bool isBackSide = false,
  }) {
    final kind = _detectKind(rawText, hintKind);
    return switch (kind) {
      CardKind.aadhaar => _parseAadhaar(rawText),
      CardKind.pan => _parsePan(rawText),
      CardKind.payment => _parsePayment(rawText, isBackSide: isBackSide),
    };
  }

  static CardKind _detectKind(String raw, CardKind? hint) {
    final lower = raw.toLowerCase();
    if (lower.contains('income tax') ||
        lower.contains('permanent account') ||
        _extractPan(raw).isNotEmpty) {
      return CardKind.pan;
    }
    if (lower.contains('aadhaar') ||
        lower.contains('uidai') ||
        lower.contains('unique identification') ||
        lower.contains('mera aadhaar') ||
        lower.contains('government of india') && _extractAadhaar(raw).isNotEmpty) {
      return CardKind.aadhaar;
    }
    if (hint != null) return hint;
    if (_extractAadhaar(raw, requireVerhoeff: true).isNotEmpty &&
        _extractCardNumber(raw).isEmpty) {
      return CardKind.aadhaar;
    }
    return CardKind.payment;
  }

  static CardScanResult _parsePayment(String raw, {required bool isBackSide}) {
    final number = _extractCardNumber(raw);
    final expiry = _extractExpiry(raw);
    final cvv = isBackSide ? _extractCvv(raw, excludeNumber: number) : '';
    final holder = _extractCardholderName(raw);
    final lower = raw.toLowerCase();
    final subType = lower.contains('debit')
        ? PaymentSubType.debit
        : PaymentSubType.credit;

    final detected = BankCatalog.detectBankAndDesign(
      ocrText: raw,
      digits: number,
    );
    final label = detected.design.tierLabel.isNotEmpty &&
            detected.design.bankId != 'generic'
        ? detected.design.name
        : detected.bank.id != 'generic'
            ? '${detected.bank.name} ${subType.displayName}'
            : '${detected.network.displayName} ${subType.displayName}';

    return CardScanResult(
      kind: CardKind.payment,
      subType: subType,
      number: number,
      expiry: expiry,
      cvv: cvv,
      holderName: holder,
      bankId: detected.bank.id,
      designId: detected.design.id,
      network: detected.network,
      suggestedLabel: label,
      rawText: raw,
    );
  }

  static CardScanResult _parseAadhaar(String raw) {
    final number = _extractAadhaar(raw);
    final dob = _extractDobOrYear(raw);
    final gender = _extractGender(raw);
    final name = _extractAadhaarName(raw);
    return CardScanResult(
      kind: CardKind.aadhaar,
      number: number,
      holderName: name,
      dob: dob,
      gender: gender,
      suggestedLabel: 'Aadhaar Card',
      rawText: raw,
    );
  }

  static CardScanResult _parsePan(String raw) {
    final pan = _extractPan(raw);
    final dob = _extractDobOrYear(raw);
    final names = _extractPanNames(raw, pan);
    return CardScanResult(
      kind: CardKind.pan,
      number: pan,
      holderName: names.$1,
      fatherName: names.$2,
      dob: dob,
      suggestedLabel: 'PAN Card',
      rawText: raw,
    );
  }

  static String _normalizeOcrDigits(String s) {
    final buf = StringBuffer();
    for (final code in s.codeUnits) {
      switch (code) {
        case 79: // O
        case 111: // o
        case 81: // Q
        case 68: // D
          buf.write('0');
        case 73: // I
        case 108: // l
        case 124: // |
          buf.write('1');
        case 90: // Z
        case 122: // z
          buf.write('2');
        case 83: // S
        case 115: // s
          buf.write('5');
        case 71: // G
          buf.write('6');
        case 66: // B
          buf.write('8');
        default:
          buf.writeCharCode(code);
      }
    }
    return buf.toString();
  }

  static String _extractCardNumber(String raw) {
    final lines = raw.split(RegExp(r'[\r\n]+'));
    final candidates = <String>[];

    // 1. Line-by-line 13-19 digit groups: normalize OCR digit confusions ONLY inside
    // tokens that already look numeric so words like "SBI CARD" do not turn into digits.
    for (final line in lines) {
      final tokenNormalized = line.replaceAllMapped(
        RegExp(r'[0-9OQoDIl|ZzSsGB]{3,}'),
        (m) {
          final tok = m.group(0)!;
          final realDigits = RegExp(r'\d').allMatches(tok).length;
          return realDigits * 2 >= tok.length ? _normalizeOcrDigits(tok) : tok;
        },
      );
      for (final m in RegExp(r'(?:\d[\s\-]*){13,19}').allMatches(tokenNormalized)) {
        final d = CardItem.digitsOnly(m.group(0)!);
        if (d.length >= 13 && d.length <= 19) candidates.add(d);
      }
    }

    // 2. Reassemble split horizontal or vertical digit groups (e.g. 4-4-4-4, 4-6-5 Amex,
    // 8-8, or 4-4-8 when ML Kit splits a horizontal embossed credit card across blocks).
    final groups = <String>[];
    for (final tok in raw.split(RegExp(r'[\s,:;|/]+'))) {
      final cleaned = tok.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
      if (cleaned.length < 3 || cleaned.length > 8) continue;
      final realDigits = RegExp(r'\d').allMatches(cleaned).length;
      if (realDigits < 3 || realDigits * 3 < cleaned.length * 2) continue;
      final norm = _normalizeOcrDigits(cleaned);
      if (RegExp(r'^\d{3,8}$').hasMatch(norm)) {
        groups.add(norm);
      }
    }

    for (var i = 0; i < groups.length; i++) {
      final buf = StringBuffer();
      for (var j = i; j < groups.length && j < i + 4; j++) {
        // Avoid merging a 2-digit/4-digit expiry year after we already reached 15-16 digits.
        buf.write(groups[j]);
        final s = buf.toString();
        if (s.length == 15 || s.length == 16) {
          candidates.add(s);
        } else if (s.length > 16) {
          break;
        }
      }
    }

    // Prefer Luhn-valid 16-digit (Visa/MC/RuPay) or 15-digit (Amex) matches first.
    for (final c in candidates) {
      if ((c.length == 16 || c.length == 15) && luhnValid(c)) return c;
    }
    for (final c in candidates) {
      if (luhnValid(c)) return c;
    }
    // Fall back to first plausible 16-digit or 15-digit Amex candidate.
    for (final c in candidates) {
      if (c.length == 16 || (c.length == 15 && (c.startsWith('34') || c.startsWith('37')))) {
        return c;
      }
    }
    return '';
  }

  static String _extractExpiry(String raw) {
    final matches = <(int, String)>[];

    void addIfValid(String mmStr, String yyRaw) {
      final month = int.tryParse(mmStr) ?? 0;
      var yearStr = yyRaw;
      if (yearStr.length == 4) {
        final fullYear = int.tryParse(yearStr) ?? 0;
        if (fullYear < 2018 || fullYear > 2055) return;
        yearStr = yearStr.substring(2);
      }
      final year = int.tryParse(yearStr) ?? 0;
      if (month < 1 || month > 12 || year < 18 || year > 55) return;
      matches.add((year * 100 + month, '${month.toString().padLeft(2, '0')}/$yearStr'));
    }

    // Normalize digit confusions only around slash/date/expiry patterns.
    for (final m in RegExp(r'([0-9OQoDIl|]{2})\s*[/\-.]\s*([0-9OQoDIl|ZzSsGB]{2,4})').allMatches(raw)) {
      final mm = _normalizeOcrDigits(m.group(1)!);
      final yy = _normalizeOcrDigits(m.group(2)!);
      if (RegExp(r'^\d{2}$').hasMatch(mm) && RegExp(r'^\d{2,4}$').hasMatch(yy)) {
        addIfValid(mm, yy);
      }
    }

    // Handle embossed horizontal cards where '/' is faint or misread as space or '1' near VALID/THRU/EXP.
    for (final m in RegExp(
      r'(?:VALID|THRU|EXP(?:IRES|IRY)?|GOOD)\D{0,14}(0[1-9]|1[0-2])[\s1/.\-]?(2\d|3\d|4\d)\b',
      caseSensitive: false,
    ).allMatches(raw)) {
      addIfValid(m.group(1)!, m.group(2)!);
    }

    if (matches.isEmpty) return '';
    // If both VALID FROM and VALID THRU exist, the later date is expiry.
    matches.sort((a, b) => a.$1.compareTo(b.$1));
    return matches.last.$2;
  }

  static String _extractCvv(String raw, {String excludeNumber = ''}) {
    final labelMatch = RegExp(
      r'(?:CVV|CVC|CID|SECURITY\s*CODE)[\s:.\-]*([0-9]{3,4})\b',
      caseSensitive: false,
    ).firstMatch(raw);
    if (labelMatch != null) return labelMatch.group(1)!;
    // Standalone 3-digit token near end of back-side scan
    for (final line in raw.split(RegExp(r'[\r\n]+')).reversed) {
      final t = line.trim();
      if (RegExp(r'^\d{3,4}$').hasMatch(t) && !excludeNumber.endsWith(t)) {
        return t;
      }
    }
    return '';
  }

  static String _extractCardholderName(String raw) {
    final lines = raw
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    String best = '';
    for (final line in lines.reversed) {
      if (RegExp(r'\d').hasMatch(line)) continue;
      final cleaned = line.replaceAll(RegExp(r'[^A-Za-z\s.]'), ' ').trim();
      // Strip trailing/leading network or card-tier words that often sit on the same
      // horizontal bottom row as the cardholder name on landscape credit cards (e.g. "ASHVINI JANGID VISA").
      final rawWords = cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      while (rawWords.isNotEmpty && _cardNoiseWords.contains(rawWords.last.replaceAll('.', '').toUpperCase())) {
        rawWords.removeLast();
      }
      while (rawWords.isNotEmpty && _cardNoiseWords.contains(rawWords.first.replaceAll('.', '').toUpperCase())) {
        rawWords.removeAt(0);
      }
      if (rawWords.length < 2 || rawWords.length > 4) continue;
      final upperWords = rawWords.map((w) => w.replaceAll('.', '').toUpperCase()).toList();
      if (upperWords.any(_cardNoiseWords.contains)) continue;
      final candidate = rawWords.join(' ');
      if (candidate.length < 4 || candidate.length > 30) continue;
      final origLetters = line.replaceAll(RegExp(r'[^A-Za-z]'), '');
      final upperLetters = line.replaceAll(RegExp(r'[^A-Z]'), '');
      final isMostlyUpper = origLetters.isNotEmpty && upperLetters.length * 4 >= origLetters.length * 3;
      if (isMostlyUpper) return _titleCase(candidate);
      if (best.isEmpty) best = _titleCase(candidate);
    }
    return best;
  }

  static String _extractAadhaar(String raw, {bool requireVerhoeff = false}) {
    final lines = raw.split(RegExp(r'[\r\n]+'));
    final candidates = <String>[];
    for (final line in lines) {
      // Skip 16-digit Virtual ID (VID) lines
      if (line.toLowerCase().contains('vid')) continue;
      final norm = _normalizeOcrDigits(line);
      final digitsInLine = CardItem.digitsOnly(norm);
      if (digitsInLine.length == 16) continue;
      for (final m in RegExp(r'\b([2-9]\d{3})[\s\-]?(\d{4})[\s\-]?(\d{4})\b').allMatches(norm)) {
        candidates.add('${m.group(1)}${m.group(2)}${m.group(3)}');
      }
    }
    for (final c in candidates) {
      if (verhoeffValid(c)) return c;
    }
    if (requireVerhoeff) return '';
    return candidates.isNotEmpty ? candidates.first : '';
  }

  static String _extractPan(String raw) {
    final upper = raw.toUpperCase();
    final direct = _panStrict.firstMatch(upper);
    if (direct != null) return direct.group(0)!;
    // Try fixing common OCR confusions in 10-char tokens (LLLLLDDDDL)
    for (final token in upper.split(RegExp(r'[\s,.:;\-/]+'))) {
      if (token.length != 10) continue;
      final fixed = _fixPanToken(token);
      if (fixed != null) return fixed;
    }
    return '';
  }

  static String? _fixPanToken(String token) {
    final chars = token.split('');
    for (var i = 0; i < 10; i++) {
      final isDigitSlot = i >= 5 && i <= 8;
      if (isDigitSlot) {
        chars[i] = switch (chars[i]) {
          'O' || 'Q' || 'D' => '0',
          'I' || 'L' => '1',
          'Z' => '2',
          'S' => '5',
          'G' => '6',
          'B' => '8',
          _ => chars[i],
        };
      } else {
        chars[i] = switch (chars[i]) {
          '0' => 'O',
          '1' => 'I',
          '2' => 'Z',
          '5' => 'S',
          '8' => 'B',
          _ => chars[i],
        };
      }
    }
    final candidate = chars.join();
    return _panStrict.hasMatch(candidate) ? candidate : null;
  }

  static String _extractDobOrYear(String raw) {
    final m = _dateRegex.firstMatch(raw);
    if (m != null) {
      final d = m.group(1)!.padLeft(2, '0');
      final mo = m.group(2)!.padLeft(2, '0');
      final y = m.group(3)!;
      return '$d/$mo/$y';
    }
    final yob = RegExp(r'(?:Year\s*of\s*Birth|YOB)[\s:]*((?:19|20)\d{2})', caseSensitive: false)
        .firstMatch(raw);
    if (yob != null) return yob.group(1)!;
    return '';
  }

  static String _extractGender(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('female')) return 'Female';
    if (lower.contains('transgender')) return 'Transgender';
    if (RegExp(r'\bmale\b').hasMatch(lower)) return 'Male';
    return '';
  }

  static String _extractAadhaarName(String raw) {
    final lines = raw
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains('dob') ||
          lower.contains('year of birth') ||
          _dateRegex.hasMatch(lines[i])) {
        for (var j = i - 1; j >= 0; j--) {
          final cand = lines[j];
          if (_isLikelyPersonName(cand)) return _titleCase(cand);
        }
      }
    }
    for (final line in lines) {
      if (_isLikelyPersonName(line)) return _titleCase(line);
    }
    return '';
  }

  static (String, String) _extractPanNames(String raw, String pan) {
    final lines = raw
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    String name = '';
    String father = '';

    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains('father') && i + 1 < lines.length && _isLikelyPersonName(lines[i + 1])) {
        father = _titleCase(lines[i + 1]);
      } else if ((lower == 'name' || lower.endsWith('/ name') || lower.contains('name')) &&
          !lower.contains('father') &&
          i + 1 < lines.length &&
          _isLikelyPersonName(lines[i + 1])) {
        name = _titleCase(lines[i + 1]);
      }
    }

    if (name.isEmpty) {
      final candidates = <String>[];
      for (final line in lines) {
        if (line.toUpperCase() == pan) continue;
        if (_isLikelyPersonName(line)) candidates.add(_titleCase(line));
      }
      if (candidates.isNotEmpty) name = candidates[0];
      if (father.isEmpty && candidates.length > 1) father = candidates[1];
    }

    return (name, father);
  }

  static bool _isLikelyPersonName(String line) {
    if (RegExp(r'\d').hasMatch(line)) return false;
    final lower = line.toLowerCase();
    const stop = [
      'government', 'india', 'income', 'tax', 'department', 'permanent',
      'account', 'number', 'card', 'signature', 'aadhaar', 'unique',
      'identification', 'authority', 'male', 'female', 'dob', 'birth',
      'father', 'name', 'address', 'help', 'uidai', 'gov', 'mera',
    ];
    if (stop.any(lower.contains)) return false;
    final cleaned = line.replaceAll(RegExp(r'[^A-Za-z\s.]'), '').trim();
    if (cleaned.length < 3 || cleaned.length > 36) return false;
    // Ensure line is predominantly Latin alphabetic characters
    final alphaRatio = cleaned.replaceAll(' ', '').length / line.replaceAll(' ', '').length;
    return alphaRatio >= 0.85;
  }

  static String _titleCase(String input) {
    return input
        .trim()
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty
            ? ''
            : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }
}
