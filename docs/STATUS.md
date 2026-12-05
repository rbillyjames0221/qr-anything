# Implementation and acceptance status

Pre-release source. Compilation and physical-device validation are not yet verified.
- Offline ZXing-C++ via flutter_zxing 4.0.
- Encrypted local JSON vault using AES-GCM, secure storage, password-encrypted portable backup. This replaces proposed SQLCipher/Drift for initial scope; large databases and transaction-level recovery remain unproven.
- Payment: preserve imported original payload, inspect basic EMV TLV and CRC; no payment execution or recipient verification.
- Before claiming complete: real-device tests, professional format interoperability, accessibility, PDF input, advanced label and hardware integration, inventory and developer parity, performance and memory testing, backup hardening, production signing, store submission, privacy network audit.

## Expanded preview
Added device-authentication gate, PDF scanning using the bundled printing renderer, private scan session, configurable vector label sheets, logo/caption/finder controls and QR version selection. Native and device-level checks remain required. PDF processing is limited to 25 MB / 50 pages per import. Barcode generation coverage is driven by the library; original plan's specialized Zint-only formats are not all implemented.
