import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:theme/theme.dart';

import 'app/app_controller.dart';
import 'platform/native_bridge.dart';
import 'screens/lock_screen.dart';
import 'screens/wallet_screen.dart';
import 'vault/card_vault.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep decoded retina card textures resident for zero-stutter 120fps scrolling.
  PaintingBinding.instance.imageCache
    ..maximumSize = 250
    ..maximumSizeBytes = 160 << 20;
  final prefs = await SharedPreferences.getInstance();
  const platform = MethodChannelCardPlatform();
  final vault = CardVault(platform: platform);
  final controller = AppController(
    platform: platform,
    vault: vault,
    prefs: prefs,
  );
  runApp(CardApp(controller: controller));
}

class CardApp extends StatelessWidget {
  const CardApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return UiApp(
      title: 'Card Wallet',
      themeMode: ThemeMode.dark,
      home: CardGate(controller: controller),
    );
  }
}

class CardGate extends StatefulWidget {
  const CardGate({super.key, required this.controller});

  final AppController controller;

  @override
  State<CardGate> createState() => _CardGateState();
}

class _CardGateState extends State<CardGate> with WidgetsBindingObserver {
  VaultStatus _lastStatus = VaultStatus.loading;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onStateChanged);
    unawaited(widget.controller.initialize());
  }

  void _onStateChanged() {
    final next = widget.controller.status;
    if (_lastStatus == VaultStatus.unlocked && next != VaultStatus.unlocked) {
      // Immediately close any open detail/photo/form screens when vault locks.
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    _lastStatus = next;
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        widget.controller.onAppPaused();
      case AppLifecycleState.resumed:
        widget.controller.onAppResumed();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onStateChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.controller.status == VaultStatus.unlocked) {
      return WalletScreen(controller: widget.controller);
    }
    return LockScreen(controller: widget.controller);
  }
}
