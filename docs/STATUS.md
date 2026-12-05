# Implementation and acceptance status

Pre-release source. Compilation and physical-device validation are not yet verified.
- Offline ZXing-C++ via flutter_zxing 4.0.
- Encrypted local JSON vault using AES-GCM, secure storage, password-encrypted portable backup. This replaces proposed SQLCipher/Drift for initial scope; large databases and transaction-level recovery remain unproven.
- Payment: preserve imported original payload, inspect basic EMV TLV and CRC; no payment execution or recipient verification.
- Before claiming complete: real-device tests, professional format interoperability, accessibility, PDF input, advanced label and hardware integration, inventory and developer parity, performance and memory testing, backup hardening, production signing, store submission, privacy network audit.
