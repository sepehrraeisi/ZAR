# Evidence — Attribution stamp detail + `updatedBy` (slice A)

تاریخ: 2026-12-01  
شاخه: `feature/settings-hub-redesign` (continuum با settings hub)  
وضعیت: **Client + validate Pass (local)**؛ Device QA دو‌دستگاهی پس از APK build

## Scope shipped

- Domain: `updatedBy` روی people / deals / settlements (اختیاری برای کلاینت قدیمی).
- Bridge: هر upsert موفق `updatedBy = actor` + حفظ `createdBy`.
- Codec: encode/decode اختیاری `updatedBy`.
- UI جزئیات معامله: ردیف‌های ثبت‌کننده / دستگاه / آخرین ویرایش / دستگاه ویرایش؛
  resolve ایمیل از membership snapshot (`actorEmails`).
- UI تعهد: همان stampها به‌صورت meta chip.
- سرور: `zarDomainEnforceUpdatedBy` — اگر حاضر باشد باید با actor authenticated یکی باشد؛
  `createdBy` همچنان immutable.

## Tests

- `flutter analyze --no-fatal-infos` — clean
- `flutter test` — **478** Pass
- `test/zar_legacy_presentation_bridge_test.dart` — create stamps `updatedBy` + activity
- `test/history_detail_test.dart` — meta + email resolve + activity section
- `test/zar_document_activity_test.dart` — cap + map round-trip
- `pocketbase_domain_write_invariants_test.py` — **PASS** `person forged updatedBy denied`

## APK

- Build: `--build-number=18098` → versionCode **20098**
- Path: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- SHA-256: `BE1389014E703579BAB22D0375F09F5EB8D57F4F09174EE8BBB42C651291E01D`
- Server define: `https://app.titangold.ir`

## Device QA

Dual-phone install **Pass** — see `DEVICE-QA-APK-20098-DUAL-PHONE-EVIDENCE-2026-12-01.md`
(Samsung + moto both **20098**; home `گالری طلای مهر` parity; force-stop/reopen Pass).
On-device stamp/hub UI still needs a short manual pass (adb top-chrome taps unreliable).
Soft gate for public advertise still RC2 close ≥2026-12-02 UTC.
Prod hook deploy for `zar_domain_validate.js` (`updatedBy` + activityLog) still needs
owner ok + backup discipline (client optional fields remain forward-compatible).
