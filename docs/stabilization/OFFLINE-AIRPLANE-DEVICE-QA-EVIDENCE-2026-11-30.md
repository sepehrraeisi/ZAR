# Offline airplane device QA — evidence (2026-11-30)

Checklist: `OFFLINE-AIRPLANE-DEVICE-QA-CHECKLIST-2026-11-30.md`  
Operator: agent · Devices: Samsung `R5CN70SG2BF` + moto e13 `ZY22HS8MV4`  
Account: existing UX campaign session (`shahab@zarplus.cloud` restored)

## Builds

| APK | SHA-256 (arm64) | Notes |
|---|---|---|
| 20093 | `084BFD8F…C72F` | First offline-capable build; online load failed (missing prod cashboxes) |
| 20094 | `C37CB567…F97E` | Soft-tolerate missing snapshot `cashboxes`; online hydrate Pass |
| 20095 | `4D34FF20…3903` | Await outbox drain before mirror replace |

Screencaps under `.tmp-airplane-qa/` (local only; not committed).

## Results

| Area | Result | Notes |
|---|---|---|
| A Cold-start offline | **Pass** | Banner «آفلاین — بعداً همگام می‌شود»; home loads with data (20093+) |
| B Outbox writes | **Pass** | Offline create `AirOffQA20095`; people filter **همه ۹** while airplane on |
| C Online drain | **Pass** | After airplane off + cold start: search finds `AirOffQA20095`; count stays **۹** (20095) |
| D Conflict UX | N/A | Optional; skipped this run (single-device outbox path proven) |
| Overall slice 4 | **Pass** | A/B/C on Samsung APK **20095**; moto installed same APK |

## Negatives

- No secrets in screencaps
- UX campaign workspace only
- Prod migrate `1793604705`/`1793604706` still pending (client soft-gate)

## Related PRs

- #145 — missing cashboxes tolerance + awaited outbox drain
