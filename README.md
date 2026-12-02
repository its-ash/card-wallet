# Card

Offline encrypted wallet for credit cards, Aadhaar, and PAN with camera scan and bank designs.

**[Website](https://card.itsash.in)** · **[Download APK](https://github.com/its-ash/card/releases/latest/download/card.apk)** · Get it in **[Ash Store](https://store.itsash.in)**

## Features

- **Wallet-style stacked decks**: overlapping bank cards on top and government IDs (Aadhaar & PAN) below, with smooth flip-to-back CVV reveal.
- **Offline camera scan + confirm**: on-device ML Kit OCR auto-reads credit/debit card numbers (Luhn-checked), expiry, holder name, bank, network, Aadhaar (Verhoeff-checked), and PAN before you confirm and save.
- **Bundled bank logos & card designs**: offline SVG logos and authentic card skins for major Indian and international banks (HDFC, SBI, ICICI, Axis, Kotak, IDFC First, IndusInd, Amex, OneCard, YES, RBL, AU, Federal, BOB, PNB, Canara, Union, HSBC, Standard Chartered, Revolut, Monzo, and more).
- **Encrypted front & back photos**: keeps captured photos AES-256-GCM encrypted inside the app (never in your gallery) with pinch-to-zoom and optional KYC photo share.
- **One-tap copy + auto-clear**: copy card numbers, expiry, CVV, Aadhaar (or Masked Aadhaar), and PAN with Android sensitive clipboard marking and automatic clipboard clearing.
- **Always fingerprint-locked**: Android `BiometricPrompt` gate on every open and resume, Android Keystore hardware-bound AES-256-GCM encryption, `FLAG_SECURE` screenshot blocking, instant search, and passphrase-encrypted `.cardvault` backups.

## Install

- **Ash Store**: install [Ash Store](https://store.itsash.in) once, then install and update Card from it.
- **APK**: download the [latest APK](https://github.com/its-ash/card/releases/latest/download/card.apk) on your phone and open it. Allow your browser to install unknown apps if Android asks.

Requires Android 8.0+.

## Develop

Needs Flutter ≥ 3.44 and the shared theme package at `../theme`.

```bash
make run      # run on a connected device
make build    # release APK
make test     # flutter analyze + flutter test
make deploy   # bump version, build, tag, push, GitHub release (see store.mk)
```

## Release

`make deploy` follows the Ash Store kit (`store.mk`, `store.json`): it bumps the
version in `pubspec.yaml`, builds, commits, tags `vX.Y.Z`, pushes, and publishes
a GitHub release with `card.apk`. Ash Store and the website pick up the new
version from that release.

## Project layout

```
assets/logos/        Bundled SVG bank, network, Aadhaar, and PAN emblems
assets/icon/         Modern vector launcher icon sources & 1024px exports
android/             MainActivity (FLAG_SECURE), KeystoreKeys, CardChannel
lib/core/            CardItem model, BankCatalog (30+ banks/skins), CardOcrParser
lib/crypto/          AES-256-GCM VaultCipher, HKDF subkeys, PBKDF2 backups
lib/vault/           CardVault encrypted disk store & orphan cleanup
lib/services/        ML Kit OcrService & off-main-isolate card cropping
lib/app/             AppController (biometric gate, auto-lock, clipboard timer)
lib/widgets/         VisualCard, FlippableVisualCard, WalletCardStack
lib/screens/         LockScreen, WalletScreen, ScannerScreen, CardFormScreen,
                     CardDetailScreen, SettingsScreen
test/                Unit & widget tests for OCR, bank detection, crypto, vault, UI
```

## License

MIT

Built by [itsash.in](https://itsash.in).
