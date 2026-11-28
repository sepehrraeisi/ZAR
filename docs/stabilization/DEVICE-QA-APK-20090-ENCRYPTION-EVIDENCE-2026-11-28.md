# Device QA APK 20090 — Local DB encryption evidence

تاریخ: 2026-11-29 00:49–00:50 +03:30  
مرجع: ADR Option A + `LOCAL-DB-ENCRYPTION-SPIKE-EVIDENCE-2026-11-28.md`

## Build

- Commit base: `077cd1c` (master after encryption spike #95) + QA diag
  (`ZAR_ENCRYPT_DIAG`).
- Command (local-first — **no** `ZAR_SERVER_URL`, so Drift path runs):
  `flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=ZAR_ENCRYPT_DIAG=true --build-number=18090`
- Artifact: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- Package: `com.zarplus.app`
- versionCode: **20090**
- APK SHA-256: `1961FA2DCC88DDAADC1BCD8809DEB0EA66AB046575691A60705FA3D4A1B734B2`
- Signer SHA-256: `d19ad1127403b0f97ca43b0db6a94d5e6a0a1fd06e94466485922c20a57a2667`

## Why local-first APK

Production cloud builds (`ZAR_SERVER_URL=…`) enter `ZarCloudShell` and never
open Drift. Encryption applies to local-first / Firebase entrypoints; this QA
APK exercises that path.

## Install

- Samsung `SM_N986U` / `R5CN70SG2BF`: `adb install -r` Success → versionCode
  **20090** at 2026-11-29 00:49 +03:30.
- moto e13: not attached this session.

## On-device encrypted-file proof

Diag file (adb-readable external files):
`/sdcard/Android/data/com.zarplus.app/files/zar_local_db_enc_diag.txt`

After first schema touch + cold relaunch:

```text
mode=encrypted
dbExists=true
dbPath=/data/user/0/com.zarplus.app/app_flutter/zar_plus_local_enc.sqlite
plaintextRemains=false
headerHex=1f36ccc24a86e134f6d2b0ab452a316f
looksPlainSqlite=false
utc=2026-11-28T21:20:19.532733Z
```

Second cold start (Keystore passphrase reuse): same `headerHex`,
`looksPlainSqlite=false`, pid healthy — encrypted file opens across restarts.

Notes:

- Plaintext magic `SQLite format 3` would be header hex starting `53514c69…`;
  observed header is non-plaintext.
- `plaintextRemains=false` (no leftover `zar_plus_local.sqlite`).

## Follow-up

- Production cloud APK can stay on ≥20089 until a later build; encryption is
  dormant there until/unless Drift is wired into the cloud shell cache.
- Optional: drop `ZAR_ENCRYPT_DIAG` from shipping production APKs (QA-only
  dart-define).
