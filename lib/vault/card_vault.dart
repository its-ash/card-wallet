import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path_provider/path_provider.dart';

import '../core/card_model.dart';
import '../crypto/vault_cipher.dart';
import '../platform/native_bridge.dart';

/// Encrypted on-disk card & photo vault.
///
/// Layout inside `<appDocs>/card_vault/`:
/// - `vault.json`   : Device Keystore-sealed Vault Master Key (VMK)
/// - `cards.enc`    : AES-256-GCM encrypted JSON list of cards
/// - `photos/<id>`  : AES-256-GCM encrypted JPEG front/back photos
class CardVault {
  CardVault({
    required this.platform,
    Directory? rootDir,
  }) : _overrideRoot = rootDir;

  final CardPlatform platform;
  final Directory? _overrideRoot;

  Directory? _vaultDir;
  SecretKeyData? _vmk;
  SecretKeyData? _indexKey;
  SecretKeyData? _photoKey;

  bool get isOpen => _vmk != null && _indexKey != null && _photoKey != null;

  Future<Directory> _dir() async {
    if (_vaultDir != null) return _vaultDir!;
    final base = _overrideRoot ?? await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/card_vault');
    if (!await dir.exists()) await dir.create(recursive: true);
    final photos = Directory('${dir.path}/photos');
    if (!await photos.exists()) await photos.create(recursive: true);
    _vaultDir = dir;
    return dir;
  }

  /// Opens the encrypted vault (creating a hardware-sealed master key on first launch).
  Future<void> open() async {
    if (isOpen) return;
    final dir = await _dir();
    final headerFile = File('${dir.path}/vault.json');

    Uint8List rawVmk;
    if (await headerFile.exists()) {
      final header = jsonDecode(await headerFile.readAsString()) as Map<String, dynamic>;
      final sealed = base64Decode(header['vmk'] as String);
      rawVmk = await platform.deviceUnseal(Uint8List.fromList(sealed));
    } else {
      rawVmk = VaultCipher.randomBytes(32);
      final sealed = await platform.deviceSeal(rawVmk);
      await _atomicWriteString(
        headerFile,
        jsonEncode({'v': 1, 'vmk': base64Encode(sealed)}),
      );
    }

    _vmk = SecretKeyData(rawVmk, overwriteWhenDestroyed: true);
    _indexKey = await VaultCipher.deriveSubkey(_vmk!, 'card/index/v1');
    _photoKey = await VaultCipher.deriveSubkey(_vmk!, 'card/photo/v1');
  }

  /// Zeroes all in-memory cryptographic keys immediately.
  void close() {
    _indexKey?.destroy();
    _photoKey?.destroy();
    _vmk?.destroy();
    _indexKey = null;
    _photoKey = null;
    _vmk = null;
  }

  Future<List<CardItem>> loadCards() async {
    _requireOpen();
    final dir = await _dir();
    final file = File('${dir.path}/cards.enc');
    if (!await file.exists()) return [];
    final encrypted = await file.readAsBytes();
    final clear = await VaultCipher(_indexKey!).decryptBytes(encrypted);
    final decoded = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
    final list = (decoded['cards'] as List<dynamic>? ?? const []);
    return list
        .cast<Map<String, dynamic>>()
        .map(CardItem.fromJson)
        .toList();
  }

  Future<void> saveCards(List<CardItem> cards) async {
    _requireOpen();
    final dir = await _dir();
    final payload = utf8.encode(
      jsonEncode({'v': 1, 'cards': cards.map((c) => c.toJson()).toList()}),
    );
    final encrypted = await VaultCipher(_indexKey!).encryptBytes(payload);
    await _atomicWriteBytes(File('${dir.path}/cards.enc'), encrypted);
  }

  Future<String> savePhoto(Uint8List jpegBytes, {String? photoId}) async {
    _requireOpen();
    final id = photoId ?? _randomHex(16);
    final dir = await _dir();
    final encrypted = await VaultCipher(_photoKey!).encryptBytes(jpegBytes);
    await _atomicWriteBytes(File('${dir.path}/photos/$id'), encrypted);
    return id;
  }

  Future<Uint8List?> readPhoto(String photoId) async {
    _requireOpen();
    if (!_isSafeId(photoId)) return null;
    final dir = await _dir();
    final file = File('${dir.path}/photos/$photoId');
    if (!await file.exists()) return null;
    final encrypted = await file.readAsBytes();
    return VaultCipher(_photoKey!).decryptBytes(encrypted);
  }

  Future<void> deletePhoto(String photoId) async {
    if (!_isSafeId(photoId)) return;
    final dir = await _dir();
    final file = File('${dir.path}/photos/$photoId');
    if (await file.exists()) await file.delete();
  }

  /// Removes unreferenced photo blobs left behind by cancelled edits or crashes.
  Future<void> sweepOrphanPhotos(List<CardItem> cards) async {
    final referenced = <String>{};
    for (final c in cards) {
      if (c.frontPhotoId != null) referenced.add(c.frontPhotoId!);
      if (c.backPhotoId != null) referenced.add(c.backPhotoId!);
    }
    final dir = await _dir();
    final photosDir = Directory('${dir.path}/photos');
    if (!await photosDir.exists()) return;
    await for (final entity in photosDir.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name.endsWith('.tmp')) continue;
      if (!referenced.contains(name)) {
        await entity.delete();
      }
    }
  }

  /// Exports all cards + photos into a passphrase-encrypted `.cardvault` blob.
  Future<Uint8List> exportBackup(
    List<CardItem> cards,
    String passphrase, {
    int iterations = VaultCipher.backupIterations,
  }) async {
    _requireOpen();
    final photos = <String, String>{};
    for (final c in cards) {
      for (final pid in [c.frontPhotoId, c.backPhotoId]) {
        if (pid == null || photos.containsKey(pid)) continue;
        final bytes = await readPhoto(pid);
        if (bytes != null) photos[pid] = base64Encode(bytes);
      }
    }
    final payload = utf8.encode(
      jsonEncode({
        'v': 1,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'cards': cards.map((c) => c.toJson()).toList(),
        'photos': photos,
      }),
    );
    return VaultCipher.encryptBackup(payload, passphrase, iterations: iterations);
  }

  /// Restores cards + photos from a `.cardvault` backup, merging with existing cards.
  Future<List<CardItem>> importBackup(
    Uint8List backupBytes,
    String passphrase,
    List<CardItem> existingCards,
  ) async {
    _requireOpen();
    final clear = await VaultCipher.decryptBackup(backupBytes, passphrase);
    final decoded = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
    final rawCards = (decoded['cards'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(CardItem.fromJson)
        .toList();
    final rawPhotos = (decoded['photos'] as Map<String, dynamic>? ?? const {});

    for (final entry in rawPhotos.entries) {
      if (!_isSafeId(entry.key)) continue;
      final bytes = base64Decode(entry.value as String);
      await savePhoto(Uint8List.fromList(bytes), photoId: entry.key);
    }

    final merged = <String, CardItem>{for (final c in existingCards) c.id: c};
    for (final c in rawCards) {
      merged[c.id] = c;
    }
    final result = merged.values.toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    await saveCards(result);
    return result;
  }

  void _requireOpen() {
    if (!isOpen) {
      throw const VaultAuthException('Card vault is locked.');
    }
  }

  static bool _isSafeId(String id) => RegExp(r'^[a-zA-Z0-9_-]{8,64}$').hasMatch(id);

  static String _randomHex(int byteCount) {
    final bytes = VaultCipher.randomBytes(byteCount);
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _atomicWriteBytes(File target, Uint8List bytes) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(target.path);
  }

  Future<void> _atomicWriteString(File target, String content) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(target.path);
  }
}
