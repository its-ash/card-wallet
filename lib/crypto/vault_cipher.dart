import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class VaultAuthException implements Exception {
  const VaultAuthException([this.message = 'Authentication failed']);
  final String message;
  @override
  String toString() => 'VaultAuthException: $message';
}

class VaultFormatException implements Exception {
  const VaultFormatException(this.message);
  final String message;
  @override
  String toString() => 'VaultFormatException: $message';
}

/// AES-256-GCM authenticated container (`"CRD1"` | fileId(16) | nonce(12) | ciphertext | mac(16)).
/// Also derives separated HKDF-SHA256 subkeys and passphrase-wrapped `.cardvault` backups.
class VaultCipher {
  VaultCipher(this._key);

  static const _magic = [0x43, 0x52, 0x44, 0x31]; // "CRD1"
  static const _backupMagic = [0x43, 0x42, 0x4B, 0x31]; // "CBK1"
  static const _magicLength = 4;
  static const _fileIdLength = 16;
  static const _nonceLength = 12;
  static const _macLength = 16;
  static const _saltLength = 16;
  static const backupIterations = 250000;

  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  // RFC 5869 Section 2.2: default HKDF salt is HashLen (32) zero bytes.
  // Passing an explicit 32-byte salt also avoids Android JCA SecretKeySpec
  // rejecting an empty HMAC key in cryptography_flutter.
  static final _hkdfSalt = Uint8List(32);

  final SecretKey _key;

  static Uint8List randomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(List.generate(length, (_) => rng.nextInt(256)));
  }

  static Future<SecretKeyData> deriveSubkey(
    SecretKey masterKey,
    String info,
  ) async {
    final derived = await _hkdf.deriveKey(
      secretKey: masterKey,
      nonce: _hkdfSalt,
      info: utf8.encode(info),
    );
    final raw = await derived.extractBytes();
    return SecretKeyData(raw, overwriteWhenDestroyed: true);
  }

  Future<Uint8List> encryptBytes(List<int> plain) async {
    final fileId = randomBytes(_fileIdLength);
    final nonce = _aes.newNonce();
    final box = await _aes.encrypt(
      plain,
      secretKey: _key,
      nonce: nonce,
      aad: fileId,
    );
    final out = Uint8List(
      _magic.length +
          _fileIdLength +
          _nonceLength +
          box.cipherText.length +
          _macLength,
    );
    var offset = 0;
    out.setRange(offset, offset + _magic.length, _magic);
    offset += _magic.length;
    out.setRange(offset, offset + _fileIdLength, fileId);
    offset += _fileIdLength;
    out.setRange(offset, offset + _nonceLength, nonce);
    offset += _nonceLength;
    out.setRange(offset, offset + box.cipherText.length, box.cipherText);
    offset += box.cipherText.length;
    out.setRange(offset, offset + _macLength, box.mac.bytes);
    return out;
  }

  Future<Uint8List> decryptBytes(Uint8List encrypted) async {
    const minLen = _magicLength + _fileIdLength + _nonceLength + _macLength;
    if (encrypted.length < minLen || !_matches(encrypted, _magic)) {
      throw const VaultFormatException('Not a valid Card vault file.');
    }
    final fileIdStart = _magicLength;
    final nonceStart = fileIdStart + _fileIdLength;
    final cipherStart = nonceStart + _nonceLength;
    final macStart = encrypted.length - _macLength;

    final fileId = Uint8List.sublistView(encrypted, fileIdStart, nonceStart);
    final nonce = Uint8List.sublistView(encrypted, nonceStart, cipherStart);
    final cipherText = Uint8List.sublistView(encrypted, cipherStart, macStart);
    final mac = Mac(Uint8List.sublistView(encrypted, macStart));

    try {
      final clear = await _aes.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: _key,
        aad: fileId,
      );
      return clear is Uint8List ? clear : Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const VaultAuthException('Vault integrity check failed.');
    }
  }

  /// Encrypts an exported backup bundle with a user passphrase (PBKDF2-HMAC-SHA256 + AES-256-GCM).
  static Future<Uint8List> encryptBackup(
    List<int> plain,
    String passphrase, {
    int iterations = backupIterations,
  }) async {
    if (passphrase.isEmpty) {
      throw ArgumentError('Passphrase cannot be empty.');
    }
    final salt = randomBytes(_saltLength);
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );
    final header = Uint8List(4 + 4 + _saltLength);
    header.setRange(0, 4, _backupMagic);
    ByteData.sublistView(header).setUint32(4, iterations);
    header.setRange(8, 8 + _saltLength, salt);

    final nonce = _aes.newNonce();
    final box = await _aes.encrypt(
      plain,
      secretKey: key,
      nonce: nonce,
      aad: header,
    );
    final out = Uint8List(
      header.length + _nonceLength + box.cipherText.length + _macLength,
    );
    var offset = 0;
    out.setRange(offset, offset + header.length, header);
    offset += header.length;
    out.setRange(offset, offset + _nonceLength, nonce);
    offset += _nonceLength;
    out.setRange(offset, offset + box.cipherText.length, box.cipherText);
    offset += box.cipherText.length;
    out.setRange(offset, offset + _macLength, box.mac.bytes);
    return out;
  }

  static Future<Uint8List> decryptBackup(
    Uint8List blob,
    String passphrase,
  ) async {
    const headerLen = 4 + 4 + _saltLength;
    const minLen = headerLen + _nonceLength + _macLength;
    if (blob.length < minLen || !_matches(blob, _backupMagic)) {
      throw const VaultFormatException('Not a valid .cardvault backup file.');
    }
    final header = Uint8List.sublistView(blob, 0, headerLen);
    final iterations = ByteData.sublistView(blob).getUint32(4);
    if (iterations < 1000 || iterations > 2000000) {
      throw const VaultFormatException('Invalid backup parameters.');
    }
    final salt = Uint8List.sublistView(blob, 8, headerLen);
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );

    final nonce = Uint8List.sublistView(blob, headerLen, headerLen + _nonceLength);
    final macStart = blob.length - _macLength;
    final cipherText = Uint8List.sublistView(blob, headerLen + _nonceLength, macStart);
    final mac = Mac(Uint8List.sublistView(blob, macStart));

    try {
      final clear = await _aes.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: key,
        aad: header,
      );
      return clear is Uint8List ? clear : Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const VaultAuthException('Wrong passphrase or corrupted backup.');
    }
  }

  static bool _matches(Uint8List data, List<int> prefix) {
    for (var i = 0; i < prefix.length; i++) {
      if (data[i] != prefix[i]) return false;
    }
    return true;
  }
}
