import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:theme/theme.dart';

import '../app/app_controller.dart';
import '../crypto/vault_cipher.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  AppController get _ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onChanged);
    super.dispose();
  }

  Future<void> _pickAutoLock() async {
    final choice = await UiActionSheet.show<int>(
      context,
      title: 'Auto-lock Vault',
      actions: const [
        UiSheetAction('Immediately', value: 0, icon: Icons.lock_clock_outlined),
        UiSheetAction('After 30 seconds', value: 30, icon: Icons.timer_outlined),
        UiSheetAction('After 1 minute', value: 60, icon: Icons.timer_outlined),
      ],
    );
    if (choice != null) await _ctrl.setAutoLockSeconds(choice);
  }

  Future<void> _pickClipboardClear() async {
    final choice = await UiActionSheet.show<int>(
      context,
      title: 'Auto-clear Copied Numbers',
      actions: const [
        UiSheetAction('After 30 seconds', value: 30),
        UiSheetAction('After 45 seconds', value: 45),
        UiSheetAction('After 60 seconds', value: 60),
        UiSheetAction('Off', value: 0),
      ],
    );
    if (choice != null) await _ctrl.setClipboardClearSeconds(choice);
  }

  Future<void> _exportBackup() async {
    if (_ctrl.allCards.isEmpty) {
      context.showToast('No cards to export yet.', status: UiStatus.warning);
      return;
    }
    final passphrase = await UiDialog.prompt(
      context,
      title: 'Encrypt Backup',
      message: 'Choose a passphrase to lock your .cardvault backup file.',
      label: 'Passphrase',
      hint: 'At least 6 characters',
      obscureText: true,
      confirmLabel: 'Export',
      validator: (v) => v.length < 6 ? 'Use at least 6 characters' : null,
    );
    if (!mounted || passphrase == null) return;

    setState(() => _busy = true);
    try {
      final file = await _ctrl.createBackupFile(passphrase);
      try {
        await _ctrl.suppressLock(
          () => SharePlus.instance.share(
            ShareParams(
              files: [XFile(file.path)],
              text: 'Encrypted Card backup',
            ),
          ),
        );
      } finally {
        if (await file.exists()) await file.delete();
      }
    } catch (_) {
      if (mounted) {
        context.showToast('Backup export failed.', status: UiStatus.danger);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final bytes = await _ctrl.suppressLock(() => _ctrl.platform.pickBackupBytes());
    if (!mounted || bytes == null) return;

    final passphrase = await UiDialog.prompt(
      context,
      title: 'Decrypt Backup',
      message: 'Enter the passphrase used when creating this .cardvault file.',
      label: 'Passphrase',
      obscureText: true,
      confirmLabel: 'Restore',
      validator: (v) => v.isEmpty ? 'Enter passphrase' : null,
    );
    if (!mounted || passphrase == null) return;

    setState(() => _busy = true);
    try {
      final added = await _ctrl.restoreBackupBytes(bytes, passphrase);
      if (mounted) {
        context.showToast(
          added > 0 ? 'Restored $added new card(s).' : 'Backup restored.',
          status: UiStatus.success,
        );
      }
    } on VaultAuthException catch (e) {
      if (mounted) context.showToast(e.message, status: UiStatus.danger);
    } on VaultFormatException catch (e) {
      if (mounted) context.showToast(e.message, status: UiStatus.danger);
    } catch (_) {
      if (mounted) {
        context.showToast('Could not restore backup.', status: UiStatus.danger);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _autoLockLabel(int secs) => switch (secs) {
        0 => 'Immediately',
        30 => '30 seconds',
        60 => '1 minute',
        _ => '${secs}s',
      };

  String _clipboardLabel(int secs) => secs == 0 ? 'Off' : '${secs}s';

  @override
  Widget build(BuildContext context) {
    return UiLoadingOverlay(
      loading: _busy,
      message: 'Working…',
      child: UiScaffold(
        appBar: const UiAppBar(title: 'Settings'),
        scrollable: true,
        maxWidth: 720,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            UiListGroup(
              header: 'Security',
              children: [
                const UiListTile(
                  'Fingerprint Lock',
                  subtitle: 'Always required when opening Card',
                  icon: Icons.fingerprint_rounded,
                  value: 'Always on',
                ),
                UiListTile(
                  'Auto-lock',
                  subtitle: 'Lock vault after leaving the app',
                  icon: Icons.lock_clock_outlined,
                  value: _autoLockLabel(_ctrl.autoLockSeconds),
                  chevron: true,
                  onTap: _pickAutoLock,
                ),
                UiSwitchTile(
                  'Block Screenshots & Recents',
                  subtitle: 'Hide card numbers from screenshots and app switcher',
                  value: _ctrl.secureScreen,
                  onChanged: _ctrl.setSecureScreen,
                ),
                UiListTile(
                  'Auto-clear Clipboard',
                  subtitle: 'Clears copied card numbers & CVV automatically',
                  icon: Icons.content_paste_off_outlined,
                  value: _clipboardLabel(_ctrl.clipboardClearSeconds),
                  chevron: true,
                  onTap: _pickClipboardClear,
                ),
              ],
            ),
            const UiGap(UiSpace.lg),
            UiListGroup(
              header: 'Encrypted Backup',
              children: [
                UiListTile(
                  'Export .cardvault Backup',
                  subtitle: 'Passphrase-encrypted file with cards and photos',
                  icon: Icons.upload_file_outlined,
                  chevron: true,
                  onTap: _exportBackup,
                ),
                UiListTile(
                  'Restore from Backup',
                  subtitle: 'Merge cards from a saved .cardvault file',
                  icon: Icons.download_outlined,
                  chevron: true,
                  onTap: _restoreBackup,
                ),
              ],
            ),
            const UiGap(UiSpace.lg),
            const UiAppearanceSection(),
            const UiGap(UiSpace.lg),
            const UiUpdateSection(storeId: 'card'),
            const UiGap(UiSpace.lg),
            const UiDeveloperSection(),
            const UiGap(UiSpace.xl),
          ],
        ),
      ),
    );
  }
}
