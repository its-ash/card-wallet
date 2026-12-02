import 'package:flutter/services.dart';

enum BiometricAvailability {
  available,
  credentialOnly,
  noneEnrolled,
  unavailable,
}

class AuthFailure implements Exception {
  const AuthFailure(this.code, this.message);
  final String code;
  final String message;

  bool get isCancelled => code == 'cancelled';
  bool get isNotEnrolled => code == 'not_enrolled';

  @override
  String toString() => 'AuthFailure($code): $message';
}

abstract class CardPlatform {
  Future<void> setSecure(bool on);
  Future<BiometricAvailability> biometricStatus();
  Future<bool> authenticate({
    String title = 'Unlock Card',
    String subtitle = 'Use fingerprint to view your cards',
  });
  Future<void> openSecuritySettings();
  Future<Uint8List> deviceSeal(Uint8List plain);
  Future<Uint8List> deviceUnseal(Uint8List sealed);
  Future<void> copySensitive(String text, {int clearAfterSeconds = 45});
  Future<void> clearClipboard();
  Future<Uint8List?> pickBackupBytes();
}

class MethodChannelCardPlatform implements CardPlatform {
  const MethodChannelCardPlatform();

  static const _channel = MethodChannel('com.itsash.card/native');

  @override
  Future<void> setSecure(bool on) async {
    try {
      await _channel.invokeMethod<void>('setSecure', {'on': on});
    } on PlatformException {
      // Non-fatal on platforms without FLAG_SECURE.
    }
  }

  @override
  Future<BiometricAvailability> biometricStatus() async {
    try {
      final raw = await _channel.invokeMethod<String>('biometricStatus');
      return switch (raw) {
        'available' => BiometricAvailability.available,
        'credential_only' => BiometricAvailability.credentialOnly,
        'none_enrolled' => BiometricAvailability.noneEnrolled,
        _ => BiometricAvailability.unavailable,
      };
    } on PlatformException {
      return BiometricAvailability.unavailable;
    }
  }

  @override
  Future<bool> authenticate({
    String title = 'Unlock Card',
    String subtitle = 'Use fingerprint to view your cards',
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('authenticate', {
        'title': title,
        'subtitle': subtitle,
      });
      return ok ?? false;
    } on PlatformException catch (e) {
      throw AuthFailure(e.code, e.message ?? 'Authentication failed.');
    }
  }

  @override
  Future<void> openSecuritySettings() async {
    try {
      await _channel.invokeMethod<void>('openSecuritySettings');
    } on PlatformException {
      // Ignore if activity cannot resolve settings intent.
    }
  }

  @override
  Future<Uint8List> deviceSeal(Uint8List plain) async {
    final res = await _channel.invokeMethod<Uint8List>('deviceSeal', {
      'data': plain,
    });
    if (res == null) throw const AuthFailure('device_key', 'Seal returned null.');
    return res;
  }

  @override
  Future<Uint8List> deviceUnseal(Uint8List sealed) async {
    final res = await _channel.invokeMethod<Uint8List>('deviceUnseal', {
      'data': sealed,
    });
    if (res == null) {
      throw const AuthFailure('device_key', 'Unseal returned null.');
    }
    return res;
  }

  @override
  Future<void> copySensitive(String text, {int clearAfterSeconds = 45}) async {
    try {
      await _channel.invokeMethod<void>('copySensitive', {
        'text': text,
        'clearAfterSeconds': clearAfterSeconds,
      });
    } on PlatformException {
      await Clipboard.setData(ClipboardData(text: text));
    }
  }

  @override
  Future<void> clearClipboard() async {
    try {
      await _channel.invokeMethod<void>('clearClipboard');
    } on PlatformException {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
  }

  @override
  Future<Uint8List?> pickBackupBytes() async {
    return _channel.invokeMethod<Uint8List>('pickBackupBytes');
  }
}
