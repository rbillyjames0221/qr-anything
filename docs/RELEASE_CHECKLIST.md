# Release acceptance checklist

A successful build is not proof of release readiness. Record the device, OS version, commit, result and evidence for each applicable check. A release candidate is complete only after every required test is passed or a scope change is explicitly approved.

| Area | Required evidence |
|---|---|
| Android | Build APK/AAB, verify manifest and signing, install on physical devices, camera/image/PDF scan, test denied permissions and lifecycle |
| iOS | Build and sign archive, install on device, camera, Face ID/passcode, exports, background/foreground transitions |
| Windows | Build x64 release, test camera on supported hardware, file dialogs, printing, Windows Hello, packaging and SmartScreen |
| Barcode compatibility | Independent scanner reads each supported generated format; verify check digits, GS1 separators, Unicode, long payloads, quiet zones and error correction |
| QR creation | Every template, logo/caption, colors, finder/module styling, fixed/automatic version, PNG/SVG round trips and print at actual size |
| Security | AES-GCM tamper rejection, failed password handling, backup migration, OS key storage, app lock, no secret logging, clipboard and screen-capture exposure |
| Offline behavior | Airplane-mode cold start and all core tasks; inspect packaged permissions, DNS/network traffic and third-party dependencies |
| Payment | Original payload unchanged, malformed TLV and checksum failures, provider compatibility; clearly distinguish parsing from payment execution |
| Inventory | Duplicate detection, concurrent or interrupted writes, counts and movement reconciliation, CSV quoting and formula-injection protection |
| PDF, batch, printing | Bound size/pages, memory limits, cancel/retry, malformed files, ZIP integrity, label dimensions and hardware compatibility |
| UX | Keyboard navigation, screen reader labels, contrast, text scaling, localization, responsive layouts and accessibility |
| Distribution | Owner-controlled signing credentials, versioning, release hashes, clean-install and upgrade tests, privacy statement, store review |

## Current scope decisions

- Flutter with the maintained ZXing-C++ wrapper, not a bespoke FFI integration.
- Encrypted local JSON vault instead of SQLCipher; benchmark and migrate if professional-scale use requires it.
- Preview Android signing uses a build-runner test key; production keys must be supplied by the owner via secure CI secrets. Never commit keys.
- iOS unsigned builds are compile-verification artifacts, not installable App Store releases.
- Static Vercel site distributes and documents the app; native scanning is not implemented in the website.
- Specialized barcode encoders, region-specific payment adapters, hardware integrations and advanced inventory/label features remain subject to the original product plan and interoperability testing.

## Build evidence

Initial workflow: https://github.com/rbillyjames0221/qr-anything/actions/runs/47477031589
Expanded implementation workflow: https://github.com/rbillyjames0221/qr-anything/actions/runs/47477551692
Corrected implementation workflow: https://github.com/rbillyjames0221/qr-anything/actions/runs/47477897548

Check the exact run and artifact commit before installation. Do not describe previews as production-signed or physically tested.
