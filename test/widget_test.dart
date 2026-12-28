import 'dart:io';

import 'package:card/app/app_controller.dart';
import 'package:card/core/card_model.dart';
import 'package:card/main.dart';
import 'package:card/screens/settings_screen.dart';
import 'package:card/vault/card_vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:theme/theme.dart';

import 'vault_test.dart';

void main() {
  setUpAll(() {
    UiTypography.useGoogleFonts = false;
  });

  late Directory tempDir;
  late FakeCardPlatform platform;
  late SharedPreferences prefs;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('card_widget_test_');
    platform = FakeCardPlatform();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  testWidgets('Locks on start when fingerprint cancelled, unlocks on tap', (tester) async {
    platform.shouldAuthenticate = false;
    final ctrl = AppController(
      platform: platform,
      vault: CardVault(platform: platform, rootDir: tempDir),
      prefs: prefs,
    );
    await tester.runAsync(() => ctrl.initialize());

    await tester.pumpWidget(CardApp(controller: ctrl));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Card Vault Locked'), findsOneWidget);
    expect(find.text('Unlock with Fingerprint'), findsOneWidget);

    platform.shouldAuthenticate = true;
    await tester.runAsync(() => ctrl.unlock());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Card Wallet'), findsOneWidget);
    expect(find.text('Your offline card vault'), findsOneWidget);
    ctrl.dispose();
  });

  testWidgets('Displays stacked payment + ID cards, searches, and copies number', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final vault = CardVault(platform: platform, rootDir: tempDir);
    final ctrl = AppController(platform: platform, vault: vault, prefs: prefs);
    await tester.runAsync(() async {
      await ctrl.initialize();
      final now = DateTime.utc(2026, 2, 1);
      await ctrl.saveCard(
        CardItem(
          id: 'pay1',
          kind: CardKind.payment,
          bankId: 'hdfc',
          designId: 'hdfc_regalia',
          network: CardNetwork.visa,
          number: '4532015112830366',
          expiry: '04/29',
          cvv: '918',
          holderName: 'Ashvini Jangid',
          label: 'Regalia Gold',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await ctrl.saveCard(
        CardItem(
          id: 'aad1',
          kind: CardKind.aadhaar,
          number: '999999990019',
          holderName: 'Ashvini Jangid',
          dob: '15/08/1996',
          gender: 'Male',
          label: 'Aadhaar Card',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await ctrl.saveCard(
        CardItem(
          id: 'pan1',
          kind: CardKind.pan,
          number: 'ABCPJ1204F',
          holderName: 'Ashvini Jangid',
          fatherName: 'Ramesh Jangid',
          dob: '15/08/1996',
          label: 'PAN Card',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    await tester.pumpWidget(CardApp(controller: ctrl));
    await tester.pumpAndSettle();

    // Default vertical Cover Flow slide view sorts all cards A-Z together (1/3 = Aadhaar Card).
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('P'), findsOneWidget);
    expect(find.text('R'), findsOneWidget);

    // Tapping 'R' on the right-side alphabet rail jumps straight to Regalia Gold (3/3).
    await tester.tap(find.text('R'));
    await tester.pumpAndSettle();
    expect(find.text('Regalia Gold'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);

    // Quick copy from Cover Flow bar copies Regalia Gold's number directly.
    await tester.tap(find.text('Copy').first);
    await tester.pump();
    expect(platform.lastCopied, '4532015112830366');
    await ctrl.clearClipboardNow();
    UiToast.dismissAll();
    await tester.pumpAndSettle();

    // Tapping 'P' jumps straight to PAN Card (2/3).
    await tester.tap(find.text('P'));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);

    // Toggle to unified Wallet Stack view.
    await tester.tap(find.byTooltip('Switch to stack view'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Switch to slide view'), findsOneWidget);

    // Search filters to PAN card and lets user open and copy directly.
    await tester.tap(find.byTooltip('Search cards'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'ABCPJ');
    await tester.pumpAndSettle();

    expect(find.text('PAN Card'), findsOneWidget);
    expect(find.text('Regalia Gold'), findsNothing);

    await tester.tap(find.text('PAN Card'));
    await tester.pumpAndSettle();

    expect(find.text('Copy PAN Number'), findsOneWidget);
    await tester.tap(find.text('Copy PAN Number'));
    await tester.pump();
    expect(platform.lastCopied, 'ABCPJ1204F');

    await ctrl.clearClipboardNow();
    await tester.pump(const Duration(seconds: 5));
    ctrl.dispose();
  });

  testWidgets('Settings ends with Appearance and Updates without Developer', (tester) async {
    final vault = CardVault(platform: platform, rootDir: tempDir);
    final ctrl = AppController(platform: platform, vault: vault, prefs: prefs);
    await tester.runAsync(() => ctrl.initialize());

    await tester.pumpWidget(
      UiApp(
        title: 'Card Wallet',
        home: SettingsScreen(controller: ctrl),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Fingerprint Lock'), findsOneWidget);
    expect(find.text('Always on'), findsOneWidget);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Updates'), findsOneWidget);
    expect(find.text('Developer'), findsNothing);
    ctrl.dispose();
  });
}
