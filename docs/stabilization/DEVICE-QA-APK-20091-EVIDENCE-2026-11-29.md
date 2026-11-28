# Device QA APK 20091 — Evidence

تاریخ: 2026-11-29 01:32–01:39 +03:30  
مرجع: device label editor (#97) on cloud path after attribution + signup deploy

## Build

- Commit: `b106824` / master after #97 (`1b80724` squash).
- Command:
  `flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=ZAR_SERVER_URL=https://app.titangold.ir --build-number=18091`
- Artifact: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- versionCode: **20091**
- APK SHA-256: `CCFE5DB001F90D50C19DDDDCEBEA8DE2E776B58E602D097D75DD02535CAC22F6`
- Signer SHA-256: `d19ad1127403b0f97ca43b0db6a94d5e6a0a1fd06e94466485922c20a57a2667`

## Client vs 20089/20090

- BackupScreen «این دستگاه» + editable device label (Option B UX)
- Cloud entry (`ZAR_SERVER_URL`) — not the local-first encrypt-diag APK

## Install / account

- Samsung `R5CN70SG2BF`: install Success → **20091**; session restored as
  `shahab@zarplus.cloud` (Keystore); device label set to **Samsung**.
- moto e13 `ZY22HS8MV4`: install Success → **20091**; same account
  `shahab@zarplus.cloud`; device label set to **moto-e13**.

## Smoke

1. Both phones: home loads (گالری طلای مهر workspace visible).
2. Settings shows account card + device label section; labels distinct per phone.
3. Dual-device attribution create (2026-11-29 ~01:52 +03:30):
   - Samsung created person `AttrSmoke015030`.
   - Cloud `zar_people` row: `createdFromDevice.label=Samsung`,
     `installationId=c2522d90a9e65638` (matches Samsung settings id).
   - moto e13 people list showed the same person after sync (scroll).

## Note (product backlog, not this APK)

Shop workspace needs a later **owner/admin membership** slice: invite/add
users, edit roles, and revoke access when a shop assistant leaves — device
labels alone do not replace account membership control.
