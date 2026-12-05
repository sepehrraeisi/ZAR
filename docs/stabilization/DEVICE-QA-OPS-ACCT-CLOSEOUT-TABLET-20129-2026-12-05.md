# Device QA closeout — tablet APK 18129 (2026-12-05)

## Build
- `flutter build apk --release --split-per-abi --target-platform android-arm --dart-define=ZAR_SERVER_URL=https://app.titangold.ir --build-number=18129`
- Installed on tablet serial `1070386021063771` (M8L_Plus) as `com.zarplus.app` (armeabi-v7a). dumpsys `versionCode=19129`.
- Samsung/moto not on USB this session; arm64 APK also built for phones.

## Smoke
| Check | Result |
|---|---|
| Home physical hero + «موقعیت تجاری» link | Pass |
| موقعیت تجاری route opens; subtitle separates from till; مهیار USD ۱۰٬۰۰۰ in pending receive | Pass |
| اشخاص · مهیار | بدهکار · مانده طلب includes **۹٬۰۰۰ USD** (open ۱۰٬۰۰۰ − completed ۱٬۰۰۰) + تومان | Pass |

## Shots
`.tmp-qa-tablet/home-20129b.png`, `commercial-20129.png`, `people-20129.png`
