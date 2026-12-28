# Card Wallet (package: card / com.itsash.card)

Offline, fingerprint-locked Android wallet for credit/debit cards, Aadhaar, and
PAN cards. On-device camera OCR auto-reads numbers, expiry, names, banks, and
card skins, keeps captured front/back photos encrypted on disk, and offers
one-tap sensitive clipboard copy with auto-clear.

## Security & Crypto Design

- **Always fingerprint-locked**: `CardGate` locks the vault whenever the app
  starts or leaves the foreground (respecting auto-lock delay, default
  immediately), pops pushed routes, wipes decrypted photos and keys from memory,
  and triggers Android `BiometricPrompt` on resume.
- **Hardware-bound AES-256-GCM**: Vault Master Key (32 random bytes) is wrapped
  by a non-exportable Android Keystore AES-256-GCM key (`card_device_v1`) in
  `vault.json`. Separated HKDF-SHA256 subkeys encrypt `cards.enc` (`card/index/v1`)
  and `photos/<id>` (`card/photo/v1`) inside `"CRD1"` authenticated containers.
- **No cloud leaks**: `allowBackup="false"`, `fullBackupContent="false"`, and
  `data_extraction_rules.xml` exclude all data. `FLAG_SECURE` is enabled from
  `MainActivity.onCreate` (toggleable in Settings).
- **Sensitive clipboard**: `copySensitive` marks clipboard entries with
  `EXTRA_IS_SENSITIVE = true` (API 33+) and clears the clipboard automatically
  after the configured delay (default 45 s) if unchanged.
- **Encrypted backups**: `.cardvault` exports use PBKDF2-HMAC-SHA256 (250,000
  iterations) + AES-256-GCM with header AAD.

## Code Layout

- `android/app/src/main/kotlin/com/itsash/card/`: `MainActivity.kt`
  (`FlutterFragmentActivity`, `FLAG_SECURE`), `KeystoreKeys.kt`, `CardChannel.kt`.
- `lib/core/`: `card_model.dart`, `bank_catalog.dart` (30+ Indian & global banks
  and flagship skins + BIN/keyword detection), `card_ocr.dart` (pure Dart Luhn,
  Verhoeff, PAN, expiry, CVV, and name parser).
- `lib/crypto/vault_cipher.dart`: AES-256-GCM container + HKDF + PBKDF2 backup.
- `lib/vault/card_vault.dart`: atomic encrypted card & photo persistence.
- `lib/services/ocr_service.dart`: ML Kit Latin OCR + `Isolate.run` card crop.
- `lib/app/app_controller.dart`: biometric lock lifecycle, CRUD, search, copy timer.
- `lib/widgets/`: `visual_card.dart`, `wallet_card_stack.dart`.
- `lib/screens/`: `lock_screen.dart`, `wallet_screen.dart`, `scanner_screen.dart`,
  `card_form_screen.dart`, `card_detail_screen.dart`, `settings_screen.dart`.

## Commands

- `make run` — run on connected Android device
- `make build` — build release APK
- `make test` — `flutter analyze && flutter test`
- `make clean` — `flutter clean && rm -rf dist`

## Release (Ash Store)

- Uses the shared Ash Store kit (`store.mk`, `store.json`, `index.html`, `CNAME`).
- Release via `make deploy` only. Never hand-craft tags, releases, or asset names.
- Do not edit `store.mk` in place; edit `../ash-store/store-kit/store.mk` and run
  `make store-sync` at the workspace root.
