# QR Anything

Offline QR and barcode toolkit for Windows, Android and iOS. No account, ads, backend or analytics. **Preview source, not a certified production release.**

## Features

- Camera and multiple local image decoding using ZXing-C++.
- Template-based QR creation and supported barcode encoders, with styled PNG round-trip verification.
- PNG/SVG export and printing, searchable encrypted local vault, favorites and collections.
- Payment payload preservation and basic EMV checksum inspection; not a payment processor.
- Local inventory ledger, batch ZIP generation, developer utilities and encrypted backups.

## Build

Install Flutter 3.41+ and the platform toolchain. Run `python3 scripts/bootstrap.py`, then `flutter pub get`, `flutter analyze`, `flutter test`. Run `flutter build apk --release` (Android), `flutter build windows --release` (Windows), or `flutter build ios --release --no-codesign` (macOS). Production signing must use owner-controlled credentials. Generated platform runners are intentionally bootstrapped from Flutter instead of hand-maintained.

See [Actions](https://github.com/rbillyjames0221/qr-anything/actions), [Releases](https://github.com/rbillyjames0221/qr-anything/releases) and [implementation status](docs/STATUS.md).
