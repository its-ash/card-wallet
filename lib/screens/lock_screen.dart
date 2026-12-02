import 'package:flutter/material.dart';
import 'package:theme/theme.dart';

import '../app/app_controller.dart';

class LockScreen extends StatelessWidget {
  const LockScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final isEnroll = controller.status == VaultStatus.enrollNeeded;
    final isLoading = controller.status == VaultStatus.loading;
    final isError = controller.status == VaultStatus.error;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(UiSpace.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.border),
                    ),
                    child: Icon(
                      isEnroll
                          ? Icons.fingerprint_rounded
                          : Icons.lock_outline_rounded,
                      size: 40,
                      color: colors.accent,
                    ),
                  ),
                  const UiGap(UiSpace.xl),
                  Text(
                    isEnroll ? 'Fingerprint Required' : 'Card Vault Locked',
                    textAlign: TextAlign.center,
                    style: text.headlineSmall?.copyWith(color: colors.text),
                  ),
                  const UiGap(UiSpace.sm),
                  Text(
                    controller.statusMessage ??
                        (isEnroll
                            ? 'Add a fingerprint in Android Settings to protect your cards and IDs.'
                            : 'Verify with your fingerprint to access saved cards, Aadhaar, and PAN.'),
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(color: colors.textMuted),
                  ),
                  const UiGap(UiSpace.xxl),
                  if (isLoading)
                    const UiSpinner(size: 28)
                  else if (isEnroll) ...[
                    UiButton(
                      'Open Fingerprint Settings',
                      icon: Icons.settings_rounded,
                      expand: true,
                      size: UiSize.lg,
                      onPressed: () => controller.platform.openSecuritySettings(),
                    ),
                    const UiGap(UiSpace.md),
                    UiButton(
                      'Check Again',
                      variant: UiButtonVariant.secondary,
                      expand: true,
                      onPressed: controller.unlock,
                    ),
                  ] else ...[
                    UiButton(
                      isError ? 'Retry Unlock' : 'Unlock with Fingerprint',
                      icon: Icons.fingerprint_rounded,
                      expand: true,
                      size: UiSize.lg,
                      loading: controller.isAuthenticating,
                      onPressed: controller.unlock,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
