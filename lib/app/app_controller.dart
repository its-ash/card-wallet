import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/bank_catalog.dart';
import '../core/card_model.dart';
import '../crypto/vault_cipher.dart';
import '../platform/native_bridge.dart';
import '../vault/card_vault.dart';

enum VaultStatus {
  loading,
  locked,
  unlocked,
  enrollNeeded,
  error,
}

class AppController extends ChangeNotifier {
  AppController({
    required this.platform,
    required this.vault,
    required this.prefs,
  });

  static const _kSecureScreen = 'card_secure_screen';
  static const _kAutoLockSeconds = 'card_auto_lock_seconds';
  static const _kClipboardClearSeconds = 'card_clipboard_clear_seconds';
  static const _kSlideView = 'card_home_slide_view';

  final CardPlatform platform;
  final CardVault vault;
  final SharedPreferences prefs;

  VaultStatus _status = VaultStatus.loading;
  String? _statusMessage;
  BiometricAvailability _bioStatus = BiometricAvailability.available;
  List<CardItem> _cards = const [];
  List<CardItem>? _cachedFiltered;
  final Map<String, Uint8List> _photoCache = {};
  String _searchQuery = '';

  bool _authenticating = false;
  int _suppressCount = 0;
  DateTime? _backgroundedAt;

  Timer? _clipboardTimer;
  DateTime? _clipboardExpiresAt;
  String? _lastCopiedLabel;

  VaultStatus get status => _status;
  String? get statusMessage => _statusMessage;
  BiometricAvailability get bioStatus => _bioStatus;
  bool get isAuthenticating => _authenticating;
  List<CardItem> get allCards => List.unmodifiable(_cards);
  String get searchQuery => _searchQuery;

  bool get secureScreen => prefs.getBool(_kSecureScreen) ?? true;
  int get autoLockSeconds => prefs.getInt(_kAutoLockSeconds) ?? 0;
  int get clipboardClearSeconds => prefs.getInt(_kClipboardClearSeconds) ?? 45;
  bool get slideView => prefs.getBool(_kSlideView) ?? true;

  String? get lastCopiedLabel => _lastCopiedLabel;
  int get clipboardSecondsLeft {
    final exp = _clipboardExpiresAt;
    if (exp == null) return 0;
    final left = exp.difference(DateTime.now()).inSeconds;
    return left > 0 ? left : 0;
  }

  List<CardItem> get filteredCards {
    final cached = _cachedFiltered;
    if (cached != null) return cached;
    final query = _searchQuery.trim();
    final base = query.isEmpty
        ? List<CardItem>.from(_cards)
        : _cards.where((card) {
            final bank = BankCatalog.bankById(card.bankId);
            final design = BankCatalog.designById(card.designId);
            return card.matchesQuery(
              query,
              bankName: bank.name,
              designName: design.name,
            );
          }).toList();
    base.sort((a, b) {
      final aTitle =
          (a.label.trim().isNotEmpty ? a.label.trim() : a.kind.displayName)
              .toLowerCase();
      final bTitle =
          (b.label.trim().isNotEmpty ? b.label.trim() : b.kind.displayName)
              .toLowerCase();
      return aTitle.compareTo(bTitle);
    });
    final frozen = List<CardItem>.unmodifiable(base);
    _cachedFiltered = frozen;
    return frozen;
  }

  void _invalidateFilterCache() {
    _cachedFiltered = null;
  }

  List<CardItem> get paymentCards =>
      filteredCards.where((c) => c.isPayment).toList();

  List<CardItem> get idCards =>
      filteredCards.where((c) => c.isGovernmentId).toList();

  Future<void> initialize() async {
    if (_status == VaultStatus.unlocked) return;
    await platform.setSecure(secureScreen);
    await _refreshBiometricAndPrompt();
  }

  Future<void> _refreshBiometricAndPrompt() async {
    _bioStatus = await platform.biometricStatus();
    if (_bioStatus == BiometricAvailability.noneEnrolled ||
        _bioStatus == BiometricAvailability.unavailable) {
      _status = VaultStatus.enrollNeeded;
      _statusMessage = 'Enroll a fingerprint in Android Settings to unlock Card.';
      notifyListeners();
      return;
    }
    _status = VaultStatus.locked;
    _statusMessage = null;
    notifyListeners();
    await unlock();
  }

  Future<bool> unlock() async {
    if (_authenticating) return false;
    _bioStatus = await platform.biometricStatus();
    if (_bioStatus == BiometricAvailability.noneEnrolled ||
        _bioStatus == BiometricAvailability.unavailable) {
      _status = VaultStatus.enrollNeeded;
      _statusMessage = 'Enroll a fingerprint in Android Settings to unlock Card.';
      notifyListeners();
      return false;
    }

    _authenticating = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final ok = await platform.authenticate(
        title: 'Unlock Card',
        subtitle: 'Use fingerprint to view your cards',
      );
      if (!ok) {
        _status = VaultStatus.locked;
        return false;
      }
      await vault.open();
      final loaded = await vault.loadCards();
      loaded.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      _cards = loaded;
      for (final c in _cards) {
        if (c.frontPhotoId != null) await loadPhoto(c.frontPhotoId);
        if (c.backPhotoId != null) await loadPhoto(c.backPhotoId);
      }
      _invalidateFilterCache();
      await vault.sweepOrphanPhotos(_cards);
      _status = VaultStatus.unlocked;
      _statusMessage = null;
      return true;
    } on AuthFailure catch (e) {
      if (e.isNotEnrolled) {
        _status = VaultStatus.enrollNeeded;
        _statusMessage = e.message;
      } else {
        _status = VaultStatus.locked;
        _statusMessage = e.isCancelled ? null : e.message;
      }
      return false;
    } catch (e, st) {
      debugPrint('Card unlock failed: $e\n$st');
      _status = VaultStatus.error;
      _statusMessage = 'Could not open card vault. Please try again.';
      return false;
    } finally {
      _authenticating = false;
      notifyListeners();
    }
  }

  void lock() {
    if (_status != VaultStatus.unlocked) return;
    _photoCache.clear();
    _cards = const [];
    _searchQuery = '';
    _invalidateFilterCache();
    vault.close();
    _status = VaultStatus.locked;
    _statusMessage = null;
    notifyListeners();
  }

  Future<T> suppressLock<T>(Future<T> Function() action) async {
    _suppressCount++;
    try {
      return await action();
    } finally {
      _suppressCount = (_suppressCount - 1).clamp(0, 100);
      _backgroundedAt = null;
    }
  }

  void onAppPaused() {
    if (_suppressCount > 0 || _status != VaultStatus.unlocked) return;
    _backgroundedAt = DateTime.now();
    if (autoLockSeconds == 0) {
      lock();
    }
  }

  void onAppResumed() {
    if (_suppressCount > 0) return;
    if (_status == VaultStatus.enrollNeeded) {
      unawaited(_refreshBiometricAndPrompt());
      return;
    }
    if (_status == VaultStatus.unlocked && _backgroundedAt != null) {
      final elapsed = DateTime.now().difference(_backgroundedAt!).inSeconds;
      _backgroundedAt = null;
      if (elapsed >= autoLockSeconds) {
        lock();
        unawaited(unlock());
      }
    } else if (_status == VaultStatus.locked && !_authenticating) {
      unawaited(unlock());
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _invalidateFilterCache();
    notifyListeners();
  }

  CardItem? cardById(String id) {
    for (final c in _cards) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<CardItem> saveCard(
    CardItem item, {
    Uint8List? newFrontPhoto,
    Uint8List? newBackPhoto,
    bool removeFrontPhoto = false,
    bool removeBackPhoto = false,
  }) async {
    var updated = item;
    final old = cardById(item.id);

    if (removeFrontPhoto && old?.frontPhotoId != null) {
      await vault.deletePhoto(old!.frontPhotoId!);
      _photoCache.remove(old.frontPhotoId);
      updated = updated.copyWith(clearFrontPhoto: true);
    }
    if (removeBackPhoto && old?.backPhotoId != null) {
      await vault.deletePhoto(old!.backPhotoId!);
      _photoCache.remove(old.backPhotoId);
      updated = updated.copyWith(clearBackPhoto: true);
    }

    if (newFrontPhoto != null) {
      if (old?.frontPhotoId != null) {
        await vault.deletePhoto(old!.frontPhotoId!);
        _photoCache.remove(old.frontPhotoId);
      }
      final pid = await vault.savePhoto(newFrontPhoto);
      _photoCache[pid] = newFrontPhoto;
      updated = updated.copyWith(frontPhotoId: pid);
    }
    if (newBackPhoto != null) {
      if (old?.backPhotoId != null) {
        await vault.deletePhoto(old!.backPhotoId!);
        _photoCache.remove(old.backPhotoId);
      }
      final pid = await vault.savePhoto(newBackPhoto);
      _photoCache[pid] = newBackPhoto;
      updated = updated.copyWith(backPhotoId: pid);
    }

    final list = List<CardItem>.from(_cards);
    final idx = list.indexWhere((c) => c.id == updated.id);
    if (idx >= 0) {
      list[idx] = updated.copyWith(updatedAt: DateTime.now().toUtc());
    } else {
      final nextOrder = list.isEmpty
          ? 0
          : list.map((c) => c.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
      updated = updated.copyWith(sortOrder: nextOrder);
      list.add(updated);
    }
    _cards = list;
    _invalidateFilterCache();
    await vault.saveCards(_cards);
    notifyListeners();
    return updated;
  }

  Future<void> deleteCard(String id) async {
    final target = cardById(id);
    if (target == null) return;
    if (target.frontPhotoId != null) {
      await vault.deletePhoto(target.frontPhotoId!);
      _photoCache.remove(target.frontPhotoId);
    }
    if (target.backPhotoId != null) {
      await vault.deletePhoto(target.backPhotoId!);
      _photoCache.remove(target.backPhotoId);
    }
    _cards = _cards.where((c) => c.id != id).toList();
    _invalidateFilterCache();
    await vault.saveCards(_cards);
    notifyListeners();
  }

  /// Brings [id] to the front (bottom-most visible full card) of its deck.
  Future<void> bringToFront(String id) async {
    final target = cardById(id);
    if (target == null) return;
    final maxOrder = _cards.isEmpty
        ? 0
        : _cards.map((c) => c.sortOrder).reduce((a, b) => a > b ? a : b);
    if (target.sortOrder == maxOrder) return;
    _cards = _cards
        .map((c) => c.id == id ? c.copyWith(sortOrder: maxOrder + 1) : c)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _invalidateFilterCache();
    await vault.saveCards(_cards);
    notifyListeners();
  }

  Uint8List? cachedPhoto(String? photoId) =>
      photoId == null ? null : _photoCache[photoId];

  Future<Uint8List?> loadPhoto(String? photoId) async {
    if (photoId == null) return null;
    final cached = _photoCache[photoId];
    if (cached != null) return cached;
    final bytes = await vault.readPhoto(photoId);
    if (bytes != null) _photoCache[photoId] = bytes;
    return bytes;
  }

  Future<void> copySensitive(String value, {required String label}) async {
    final secs = clipboardClearSeconds;
    await platform.copySensitive(value, clearAfterSeconds: secs);
    _clipboardTimer?.cancel();
    _lastCopiedLabel = label;
    if (secs > 0) {
      _clipboardExpiresAt = DateTime.now().add(Duration(seconds: secs));
      _clipboardTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (clipboardSecondsLeft <= 0) {
          timer.cancel();
          _clipboardExpiresAt = null;
          _lastCopiedLabel = null;
        }
        notifyListeners();
      });
    } else {
      _clipboardExpiresAt = null;
    }
    notifyListeners();
  }

  Future<void> clearClipboardNow() async {
    _clipboardTimer?.cancel();
    _clipboardExpiresAt = null;
    _lastCopiedLabel = null;
    await platform.clearClipboard();
    notifyListeners();
  }

  Future<void> setSecureScreen(bool on) async {
    await prefs.setBool(_kSecureScreen, on);
    await platform.setSecure(on);
    notifyListeners();
  }

  Future<void> setAutoLockSeconds(int seconds) async {
    await prefs.setInt(_kAutoLockSeconds, seconds);
    notifyListeners();
  }

  Future<void> setClipboardClearSeconds(int seconds) async {
    await prefs.setInt(_kClipboardClearSeconds, seconds);
    notifyListeners();
  }

  Future<void> setSlideView(bool slide) async {
    await prefs.setBool(_kSlideView, slide);
    notifyListeners();
  }

  Future<File> createBackupFile(String passphrase) async {
    final bytes = await vault.exportBackup(_cards, passphrase);
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final file = File('${tmp.path}/card-backup-$stamp.cardvault');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<int> restoreBackupBytes(Uint8List bytes, String passphrase) async {
    final before = _cards.length;
    _cards = await vault.importBackup(bytes, passphrase, _cards);
    _invalidateFilterCache();
    _photoCache.clear();
    for (final c in _cards) {
      if (c.frontPhotoId != null) await loadPhoto(c.frontPhotoId);
      if (c.backPhotoId != null) await loadPhoto(c.backPhotoId);
    }
    notifyListeners();
    return (_cards.length - before).clamp(0, _cards.length);
  }

  static String newId() =>
      VaultCipher.randomBytes(12).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  @override
  void dispose() {
    _clipboardTimer?.cancel();
    vault.close();
    super.dispose();
  }
}
