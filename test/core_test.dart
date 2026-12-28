import 'dart:io';

import 'package:card/core/bank_catalog.dart';
import 'package:card/core/card_model.dart';
import 'package:card/core/card_ocr.dart';
import 'package:card/services/ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  group('Checksums & Network detection', () {
    test('Luhn validates payment numbers', () {
      expect(CardOcrParser.luhnValid('4532 0151 1283 0366'), isTrue);
      expect(CardOcrParser.luhnValid('4532 0151 1283 0367'), isFalse);
      expect(CardOcrParser.luhnValid('378282246310005'), isTrue);
    });

    test('Verhoeff validates 12-digit Aadhaar numbers', () {
      // 999999990019 is UIDAI's official sample Verhoeff-valid test Aadhaar.
      expect(CardOcrParser.verhoeffValid('9999 9999 0019'), isTrue);
      expect(CardOcrParser.verhoeffValid('9999 9999 0018'), isFalse);
      expect(CardOcrParser.verhoeffValid('1234 5678 9012'), isFalse);
    });

    test('PAN format validation', () {
      expect(CardOcrParser.panValid('ABCDE1234F'), isTrue);
      expect(CardOcrParser.panValid('12345ABCD6'), isFalse);
      expect(CardOcrParser.panValid('ABCDE1234'), isFalse);
    });

    test('Detects Visa, Mastercard, RuPay, and Amex networks', () {
      expect(BankCatalog.detectNetwork('4375510012345678'), CardNetwork.visa);
      expect(BankCatalog.detectNetwork('5241780012345678'), CardNetwork.mastercard);
      expect(BankCatalog.detectNetwork('2221000012345678'), CardNetwork.mastercard);
      expect(BankCatalog.detectNetwork('6521500012345678'), CardNetwork.rupay);
      expect(BankCatalog.detectNetwork('6070940012345678'), CardNetwork.rupay);
      expect(BankCatalog.detectNetwork('378282246310005'), CardNetwork.amex);
    });
  });

  group('CardOcrParser', () {
    test('Parses HDFC Regalia Gold credit card from OCR text', () {
      const sample = '''
HDFC BANK
REGALIA GOLD
4532 0151 1283 0366
VALID FROM 04/24  VALID THRU 04/29
ASHVINI JANGID
VISA
''';
      final res = CardOcrParser.parse(sample);
      expect(res.kind, CardKind.payment);
      expect(res.number, '4532015112830366');
      expect(res.expiry, '04/29');
      expect(res.holderName, 'Ashvini Jangid');
      expect(res.bankId, 'hdfc');
      expect(res.designId, 'hdfc_regalia');
      expect(res.network, CardNetwork.visa);
    });

    test('Parses vertically stacked SBI Cashback card + back CVV', () {
      const front = '''
SBI Card
CASHBACK
4532
0151
1283
0366
EXP 11/28
ROHAN SHARMA
''';
      final frontRes = CardOcrParser.parse(front);
      expect(frontRes.bankId, 'sbi');
      expect(frontRes.designId, 'sbi_cashback');
      expect(frontRes.number, '4532015112830366');
      expect(frontRes.expiry, '11/28');
      expect(frontRes.holderName, 'Rohan Sharma');

      const back = '''
AUTHORIZED SIGNATURE
CVV 847
''';
      final backRes = CardOcrParser.parse(back, isBackSide: true);
      expect(backRes.cvv, '847');
    });

    test('Parses horizontal credit card with split blocks, embossed OCR noise, and same-row network token', () {
      const horizontalSplit = '''
ICICI BANK   PLATINUM CHIP
4532   O151
VALID THRU 08 29
1283   0366
ASHVINI JANGID   VISA
''';
      final res = CardOcrParser.parse(horizontalSplit);
      expect(res.kind, CardKind.payment);
      expect(res.number, '4532015112830366');
      expect(res.expiry, '08/29');
      expect(res.holderName, 'Ashvini Jangid');
      expect(res.bankId, 'icici');
      expect(res.network, CardNetwork.visa);
    });

    test('detectAndCropCardEdges trims background border around a horizontal card', () {
      // Dark table 800x600 with a bright 560x353 horizontal card centered inside it.
      final canvas = img.Image(width: 800, height: 600);
      img.fill(canvas, color: img.ColorRgb8(24, 26, 30));
      img.fillRect(
        canvas,
        x1: 120,
        y1: 124,
        x2: 680,
        y2: 477,
        color: img.ColorRgb8(220, 185, 95),
      );
      final cropped = OcrService.detectAndCropCardEdges(canvas, fromCameraGuide: false);
      expect(cropped.width, inInclusiveRange(530, 590));
      expect(cropped.height, inInclusiveRange(330, 380));
      expect(cropped.width / cropped.height, closeTo(1.586, 0.14));
    });

    test('Parses back-side numberless-front card with stacked 4x4 number, CVV, expiry, and helpline noise', () {
      const backSideNumberCard = '''
CUSTOMER CARE 1800 102 4455
HDFC BANK  SWIGGY
4532   AUTHORIZED SIGNATURE
0151   CVV 847
1283   VALID THRU 09/29
0366   ASHVINI JANGID
MASTERCARD
''';
      final res = CardOcrParser.parse(backSideNumberCard, isBackSide: true);
      expect(res.kind, CardKind.payment);
      expect(res.number, '4532015112830366');
      expect(res.expiry, '09/29');
      expect(res.cvv, '847');
      expect(res.holderName, 'Ashvini Jangid');
      expect(res.bankId, 'hdfc');
    });

    test('enhanceCardImage boosts brightness and contrast on dim card captures', () {
      final dim = img.Image(width: 240, height: 150);
      img.fill(dim, color: img.ColorRgb8(48, 52, 58));
      // Simulated low-contrast printed digits band
      img.fillRect(dim, x1: 30, y1: 60, x2: 210, y2: 92, color: img.ColorRgb8(108, 112, 118));

      final enhanced = OcrService.enhanceCardImage(dim);
      final beforeBg = dim.getPixel(20, 20).r.toDouble();
      final beforeFg = dim.getPixel(120, 75).r.toDouble();
      final afterBg = enhanced.getPixel(20, 20).r.toDouble();
      final afterFg = enhanced.getPixel(120, 75).r.toDouble();

      expect(afterFg, greaterThan(beforeFg + 25));
      expect(afterFg - afterBg, greaterThan((beforeFg - beforeBg) * 1.25));
    });

    test('Parses Aadhaar card and skips 16-digit VID', () {
      const sample = '''
GOVERNMENT OF INDIA
UNIQUE IDENTIFICATION AUTHORITY OF INDIA
Ashvini Jangid
DOB: 15/08/1996
MALE
9999 9999 0019
VID: 9123 4567 8901 2345
''';
      final res = CardOcrParser.parse(sample);
      expect(res.kind, CardKind.aadhaar);
      expect(res.number, '999999990019');
      expect(res.holderName, 'Ashvini Jangid');
      expect(res.dob, '15/08/1996');
      expect(res.gender, 'Male');
    });

    test('Parses PAN card and repairs OCR confusion characters', () {
      const sample = '''
INCOME TAX DEPARTMENT
GOVT. OF INDIA
Permanent Account Number Card
ABCPJ12O4F
Name
ASHVINI JANGID
Father's Name
RAMESH JANGID
15/08/1996
''';
      final res = CardOcrParser.parse(sample);
      expect(res.kind, CardKind.pan);
      expect(res.number, 'ABCPJ1204F');
      expect(res.holderName, 'Ashvini Jangid');
      expect(res.fatherName, 'Ramesh Jangid');
      expect(res.dob, '15/08/1996');
    });

    test('CardItem search matches bank, last 4, label, and ID types', () {
      final now = DateTime.utc(2026, 1, 1);
      final card = CardItem(
        id: '1',
        kind: CardKind.payment,
        bankId: 'hdfc',
        designId: 'hdfc_regalia',
        network: CardNetwork.visa,
        number: '4532015112830366',
        holderName: 'Ashvini Jangid',
        label: 'Regalia Gold',
        createdAt: now,
        updatedAt: now,
      );
      expect(card.maskedNumber, '•••• 0366');
      expect(card.formattedNumber, '4532 0151 1283 0366');
      expect(card.matchesQuery('hdfc', bankName: 'HDFC Bank'), isTrue);
      expect(card.matchesQuery('0366'), isTrue);
      expect(card.matchesQuery('visa'), isTrue);
      expect(card.matchesQuery('sbi', bankName: 'HDFC Bank'), isFalse);
    });

    test('Disambiguates shared card names across Indian banks and verifies bundled artwork files', () {
      final hdfcM = BankCatalog.detectBankAndDesign(ocrText: 'HDFC BANK MILLENNIA');
      expect(hdfcM.bank.id, 'hdfc');
      expect(hdfcM.design.id, 'hdfc_millennia');
      expect(hdfcM.design.hasArtwork, isTrue);

      final idfcM = BankCatalog.detectBankAndDesign(ocrText: 'IDFC FIRST BANK MILLENNIA');
      expect(idfcM.bank.id, 'idfc');
      expect(idfcM.design.id, 'idfc_millennia');

      final axisSel = BankCatalog.detectBankAndDesign(ocrText: 'AXIS BANK SELECT');
      expect(axisSel.bank.id, 'axis');
      expect(axisSel.design.id, 'axis_select');

      final idfcSel = BankCatalog.detectBankAndDesign(ocrText: 'IDFC FIRST SELECT');
      expect(idfcSel.bank.id, 'idfc');
      expect(idfcSel.design.id, 'idfc_select');

      // Longest-keyword matching prefers specific variants over base names.
      expect(
        BankCatalog.detectBankAndDesign(ocrText: 'AU BANK ZENITH+').design.id,
        'au_zenith_plus',
      );
      expect(
        BankCatalog.detectBankAndDesign(ocrText: 'AU BANK ALTURA+').design.id,
        'au_purple',
      );
      expect(
        BankCatalog.detectBankAndDesign(ocrText: 'BOBCARD ETERNA').design.id,
        'bob_eterna',
      );
      expect(
        BankCatalog.detectBankAndDesign(ocrText: 'INDUSIND EAZYDINER').design.id,
        'indusind_eazydiner',
      );
      expect(
        BankCatalog.detectBankAndDesign(ocrText: 'MARRIOTT BONVOY HDFC').design.id,
        'hdfc_marriott',
      );
      expect(
        BankCatalog.detectBankAndDesign(ocrText: 'PNB RUPAY SELECT').design.id,
        'pnb_rupay_select',
      );

      // Every declared imageAsset in BankCatalog must exist on disk.
      final withArt = BankCatalog.designs.where((d) => d.hasArtwork).toList();
      expect(withArt.length, greaterThanOrEqualTo(110));
      for (final d in withArt) {
        expect(File(d.imageAsset!).existsSync(), isTrue, reason: 'Missing ${d.imageAsset}');
      }
    });
  });
}
