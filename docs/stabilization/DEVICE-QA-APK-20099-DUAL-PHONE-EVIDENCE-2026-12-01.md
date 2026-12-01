# Device QA — APK 20099 dual-phone (invite v2 + prod `4707`/`4708`)

تاریخ: 2026-12-01  
Build: `--build-number=18099` → versionCode **20099**  
APK arm64 SHA-256: `DF72AF2B93100F6973F433639BB89DFF876872F5D364DA85DEA7C77B787A807B`  
Server: prod invite v2 deployed (`PROD-DEPLOY-4707-4708-INVITE-V2-EVIDENCE-2026-12-01.md`)

## Install + home smoke

| Device | Serial | Result | versionCode |
|---|---|---|---|
| Samsung SM-N986U | `R5CN70SG2BF` | `adb install -r` **Success**; force-stop/reopen home **گالری طلای مهر** | **20099** |
| moto e13 | `ZY22HS8MV4` | `adb install -r` **Success**; force-stop/reopen home **گالری طلای مهر** | **20099** |

Parity: موجودی صندوق امروز ۲۵۰٬۰۰۰ تومان؛ دریافتنی USD ۲ / SoakAirA214710.

## Deferred manual

- Profile edit (displayName/phone) + invite typeahead / Accept on a second account
- Soft gates: RC2 close ≥2026-12-02 UTC
