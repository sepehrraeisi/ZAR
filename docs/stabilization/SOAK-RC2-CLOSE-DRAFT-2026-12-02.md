# RC2 soak close — draft packet (fill on/after 2026-12-02 UTC)

Do **not** mark Pass before `2026-12-02T00:00:00Z`. Checklist source:
`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`.

## Fill-in

| Field | Value |
|---|---|
| Close UTC | _(fill on close day)_ |
| Start | 2026-11-25 (`SOAK-RC2-START-2026-11-25.md`) |
| APK floor | ≥20092 (device QA floor now ≥20097 retry) |
| Health / NRestarts / loopback | 2026-11-30 ~19:59Z: `zar-health-check` exit 0; units active; NRestarts=0; `127.0.0.1:8090` only; loopback+external health 200 — re-check on close day |
| External probe (TLS days, offsite age) | 2026-11-30 ~20:00Z: health=200, tlsDays=54 (>14), offsite=`zar-20261130T182446Z` ageHours≈1.6 (<50) — re-check on close day |
| Off-site latest `zar-*` | Local `Documents\ZAR-OffsiteBackups\zar-20261130T182446Z` verified (`last-pull-status.json` ok=true @ 2026-11-30T18:26:49Z) — fresh pull on close day |
| Dual-phone cold start | Mid-window Pass on APK 20092; **also** 2026-12-01 dual smoke Pass on APK **20097** (`DEVICE-QA-APK-20097-DUAL-PHONE-EVIDENCE-2026-11-30.md`) — re-check on close day |
| Disposable PB suites | overnight 2026-11-30 Pass (min 5; `SOAK-RC2-PB-SUITES-2026-11-30-overnight.md`) — **re-run on close day** |
| P0/P1 in window | none attributed through 2026-11-30 overnight |

## HANDOFF §0 line (template)

`2026-12-02 — RC2 soak close: Pass; start 2026-11-25; end <UTC>; APK ≥20092; no P0/P1.`

## After Pass

1. Mark start doc closed
2. LAUNCH «RC soak ≥7d»
3. Owner may public-advertise multi-device
4. Period lock remains accountant-only
5. Prod `1793604705`/`1793604706` + silver hooks already deployed
   (`PROD-DEPLOY-4705-4706-SILVER-EVIDENCE-2026-11-30.md`);
   `PROD-DEPLOY-PENDING-2026-11-30.md` is historical only
