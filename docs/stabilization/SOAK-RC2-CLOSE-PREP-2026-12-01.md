# RC2 close-prep — 2026-12-01 (Tehran)

Do **not** mark Pass before `2026-12-02T00:00:00Z`.

| Gate | Snapshot (afternoon 2026-12-01 Tehran) |
|---|---|
| Calendar ≥7d | Not yet (earliest 2026-12-02 UTC) |
| Health / NRestarts | active; NRestarts=**0**; health-check exit 0 |
| Loopback + external health | loopback OK; external **200** |
| TLS / offsite probe | tlsDays≈53; offsite `zar-20261201T102920Z` age &lt;50h |
| Dual-phone ≥20092 | Pass on APK **20101** (`DEVICE-QA-APK-20101-DUAL-PHONE-EVIDENCE-2026-12-01.md`) |
| Disposable PB min suites | overnight Pass (`SOAK-RC2-PB-SUITES-2026-11-30-overnight.md`) — re-run on close day |
| Public advertise | blocked until close Pass |

Afternoon probe: `SOAK-RC2-PROBE-2026-12-01-afternoon.md`.

On/after 2026-12-02 UTC: execute `SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`.
