# RC2 soak close — draft packet (fill on/after 2026-12-02 UTC)

Do **not** mark Pass before `2026-12-02T00:00:00Z`. Checklist source:
`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`.

## Fill-in

| Field | Value |
|---|---|
| Close UTC | **2026-12-02T09:31:00Z** — **Pass** |
| Start | 2026-11-25 (`SOAK-RC2-START-2026-11-25.md`) |
| APK floor | ≥20092 (close day **20106**) |
| Health / NRestarts / loopback | Close day: active; NRestarts=0; `127.0.0.1:8090`; external health 200 |
| External probe (TLS days, offsite age) | health=200, tlsDays≈53 (>14), offsite=`zar-20261202T030159Z` ageHours≈6.5 (<50) |
| Off-site latest `zar-*` | Fresh pull SUCCESS → `zar-20261202T030159Z` |
| Dual-phone cold start | APK **20106** Samsung+moto home Pass |
| Disposable PB suites | Close day EXIT=0 (authz / hard-delete / lineage / transactional restore / multi-device CAS soak) |
| P0/P1 in window | none attributed through close |

## HANDOFF §0 line (template)

`2026-12-02 — RC2 soak close: Pass; start 2026-11-25; end 2026-12-02T09:31:00Z; APK 20106; no P0/P1.`

## After Pass

1. Mark start doc closed
2. LAUNCH «RC soak ≥7d»
3. Owner may public-advertise multi-device
4. Period lock remains accountant-only
5. Prod `1793604705`/`1793604706` + silver hooks already deployed
   (`PROD-DEPLOY-4705-4706-SILVER-EVIDENCE-2026-11-30.md`);
   `PROD-DEPLOY-PENDING-2026-11-30.md` is historical only
