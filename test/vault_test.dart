import 'dart:io';
import 'dart:typed_data';

import 'package:card/app/app_controller.dart';
import 'package:card/core/card_model.dart';
import 'package:card/crypto/vault_cipher.dart';
import 'package:card/platform/native_bridge.dart';
import 'package:card/vault/card_vault.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCardPlatform implements CardPlatform {
  bool secure = true;
  BiometricAvailability availability = BiometricAvailability.available;
  bool shouldAuthenticate = true;
  int authCalls = 0;
  String? lastCopied;
  int? lastClearAfter;
  bool clipboardCleared = false;
  Uint8List? pendingBackupBytes;

  @override
  Future<void> setSecure(bool on) async => secure = on;

  @override
  Future<BiometricAvailability> biometricStatus() async => availability;

  @override
  Future<bool> authenticate({
    String title = 'Unlock Card',
    String subtitle = 'Use fingerprint to view your cards',
  }) async {
    authCalls++;
    if (!shouldAuthenticate) {
      throw const AuthFailure('cancelled', 'Cancelled');
    }
    return true;
  }

  @override
  Future<void> openSecuritySettings() async {}

  @override
  Future<Uint8List> deviceSeal(Uint8List plain) async =>
      Uint8List.fromList([0xAA, ...plain]);

  @override
  Future<Uint8List> deviceUnseal(Uint8List sealed) async {
    if (sealed.isEmpty || sealed.first != 0xAA) {
      throw const AuthFailure('device_key', 'Bad sealed blob');
    }
    return Uint8List.sublistView(sealed, 1);
  }

  @override
  Future<void> copySensitive(String text, {int clearAfterSeconds = 45}) async {
    lastCopied = text;
    lastClearAfter = clearAfterSeconds;
    clipboardCleared = false;
  }

  @override
  Future<void> clearClipboard() async {
    lastCopied = null;
    clipboardCleared = true;
  }

  @override
  Future<Uint8List?> pickBackupBytes() async => pendingBackupBytes;
}

void main() {
  group('VaultCipher', () {
    test('Encrypts and decrypts authenticated payloads and rejects tampering', () async {
      final key = SecretKey(VaultCipher.randomBytes(32));
      final cipher = VaultCipher(key);
      final plain = Uint8List.fromList(List.generate(256, (i) => i));

      final enc = await cipher.encryptBytes(plain);
      final dec = await cipher.decryptBytes(enc);
      expect(dec, plain);

      // Flip a bit in the ciphertext -> authentication must fail.
      final tampered = Uint8List.fromList(enc);
      tampered[40] ^= 0x01;
      await expectLater(
        cipher.decryptBytes(tampered),
        throwsA(isA<VaultAuthException>()),
      );

      // Wrong key must fail.
      final wrong = VaultCipher(SecretKey(VaultCipher.randomBytes(32)));
      await expectLater(
        wrong.decryptBytes(enc),
        throwsA(isA<VaultAuthException>()),
      );
    });

    test('Backup passphrase encryption round-trips and rejects wrong password', () async {
      final plain = Uint8List.fromList('secret-card-backup'.codeUnits);
      final enc = await VaultCipher.encryptBackup(
        plain,
        'my-secret-pass',
        iterations: 2000,
      );
      final dec = await VaultCipher.decryptBackup(enc, 'my-secret-pass');
      expect(dec, plain);

      await expectLater(
        VaultCipher.decryptBackup(enc, 'wrong-pass'),
        throwsA(isA<VaultAuthException>()),
      );
    });
  });

  group('CardVault & AppController', () {
    late Directory tempDir;
    late FakeCardPlatform platform;
    late SharedPreferences prefs;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('card_vault_test_');
      platform = FakeCardPlatform();
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('Persists encrypted cards + photos, auto-locks on pause, and exports backup', () async {
      final vault = CardVault(platform: platform, rootDir: tempDir);
      final ctrl = AppController(platform: platform, vault: vault, prefs: prefs);

      await ctrl.initialize();
      expect(ctrl.status, VaultStatus.unlocked);
      expect(platform.authCalls, 1);

      final now = DateTime.utc(2026, 2, 1);
      final photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
      final saved = await ctrl.saveCard(
        CardItem(
          id: 'c1',
          kind: CardKind.payment,
          bankId: 'hdfc',
          designId: 'hdfc_regalia',
          network: CardNetwork.visa,
          number: '4532015112830366',
          expiry: '04/29',
          cvv: '321',
          holderName: 'Ashvini',
          label: 'Regalia Gold',
          createdAt: now,
          updatedAt: now,
        ),
        newFrontPhoto: photo,
      );
      expect(saved.frontPhotoId, isNotNull);

      // Encrypted file on disk must not contain plaintext card number.
      final rawDisk = await File('${tempDir.path}/card_vault/cards.enc').readAsBytes();
      expect(String.fromCharCodes(rawDisk).contains('4532015112830366'), isFalse);

      // Export & restore into a brand new vault directory.
      final backupBytes = await vault.exportBackup(
        ctrl.allCards,
        'pass1234',
        iterations: 2000,
      );

      // Pause locks vault immediately (default autoLockSeconds == 0) and wipes memory.
      ctrl.onAppPaused();
      expect(ctrl.status, VaultStatus.locked);
      expect(ctrl.allCards, isEmpty);
      expect(vault.isOpen, isFalse);

      // Re-unlock restores cards and photo cleanly.
      expect(await ctrl.unlock(), isTrue);
      expect(ctrl.allCards.length, 1);
      expect(await ctrl.loadPhoto(saved.frontPhotoId), photo);

      // suppressLock prevents locking while camera/gallery is open.
      await ctrl.suppressLock(() async {
        ctrl.onAppPaused();
        expect(ctrl.status, VaultStatus.unlocked);
      });

      // Sensitive copy + clear.
      await ctrl.copySensitive('4532015112830366', label: 'Card number');
      expect(platform.lastCopied, '4532015112830366');
      expect(platform.lastClearAfter, 45);
      await ctrl.clearClipboardNow();
      expect(platform.clipboardCleared, isTrue);

      // Verify backup restores into an empty vault.
      final tempDir2 = await Directory.systemTemp.createTemp('card_vault_restore_');
      try {
        final vault2 = CardVault(platform: platform, rootDir: tempDir2);
        await vault2.open();
        final restored = await vault2.importBackup(backupBytes, 'pass1234', const []);
        expect(restored.length, 1);
        expect(restored.first.number, '4532015112830366');
        expect(await vault2.readPhoto(restored.first.frontPhotoId!), photo);
        vault2.close();
      } finally {
        await tempDir2.delete(recursive: true);
      }

      ctrl.dispose();
    });
  });
}
