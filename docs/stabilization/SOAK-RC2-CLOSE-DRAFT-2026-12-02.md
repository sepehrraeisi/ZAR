# RC2 soak close — draft packet (fill on/after 2026-12-02 UTC)

Do **not** mark Pass before `2026-12-02T00:00:00Z`. Checklist source:
`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`.

## Fill-in

| Field | Value |
|---|---|
| Close UTC | |
| Start | 2026-11-25 (`SOAK-RC2-START-2026-11-25.md`) |
| APK floor | ≥20092 |
| Health / NRestarts / loopback | |
| External probe (TLS days, offsite age) | |
| Off-site latest `zar-*` | |
| Dual-phone cold start | |
| Disposable PB suites | overnight 2026-11-30 Pass (min 5; `SOAK-RC2-PB-SUITES-2026-11-30-overnight.md`) — re-run on close day |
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
