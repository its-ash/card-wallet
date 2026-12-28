# Card Wallet

Offline encrypted wallet for credit cards, Aadhaar, and PAN with camera scan and bank designs.

**[Website](https://card-wallet.itsash.in)** · **[Download APK](https://github.com/its-ash/card-wallet/releases/latest/download/card-wallet.apk)** · Get it in **[Ash Store](https://store.itsash.in)**

## Features

- **3D cylindrical vertical roll + A–Z rail**: scroll smoothly through all your credit cards, debit cards, Aadhaar, and PAN together with the highlighted card locked dead-center, a right-side A–Z index rail, one-tap copy bar, and a toggle to classic Card Wallet Stack view.
- **111 bundled Indian bank card designs**: high-resolution retina WebP card artwork for HDFC, SBI, ICICI, Axis, IDFC FIRST, BOBCARD, AU, IndusInd, Amex, Standard Chartered, Kotak, RBL, YES, HSBC, Federal/Jupiter, OneCard, PNB, and Union Bank — auto-matched on camera scan or entry.
- **Offline camera scan + confirm**: on-device ML Kit OCR auto-reads credit/debit card numbers (Luhn-checked), expiry, holder name, bank, network, Aadhaar (Verhoeff-checked), and PAN before you confirm and save.
- **Encrypted front & back photos**: keeps captured photos AES-256-GCM encrypted inside the app (never in your gallery), accessible below Cardholder Name with full-screen pinch-to-zoom and optional KYC share.
- **One-tap copy + auto-clear**: copy card numbers, expiry, CVV, Aadhaar (or Masked Aadhaar), and PAN with Android sensitive clipboard marking and automatic clipboard clearing.
- **Always fingerprint-locked**: Android `BiometricPrompt` gate on every open and resume, Android Keystore hardware-bound AES-256-GCM encryption, `FLAG_SECURE` screenshot blocking, instant search, and passphrase-encrypted `.cardvault` backups.

## Install

- **Ash Store**: install [Ash Store](https://store.itsash.in) once, then install and update Card Wallet from it.
- **APK**: download the [latest APK](https://github.com/its-ash/card-wallet/releases/latest/download/card-wallet.apk) on your phone and open it. Allow your browser to install unknown apps if Android asks.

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
a GitHub release with `card-wallet.apk`. Ash Store and the website pick up the new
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
