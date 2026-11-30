# RC2 soak probe — 2026-11-30 late night (read-only)

Operator: agent (owner-authorized continuum). No prod mutate.
Tehran ~22:50 local (~19:20 UTC).

| Check | Result |
|---|---|
| `zar-server` / `caddy` / `zar-backup.timer` | all `active` |
| `NRestarts` | `0` |
| Loopback health `127.0.0.1:8090/api/health` | HTTP `200` |
| Listener | `127.0.0.1:8090` only |
| External `https://app.titangold.ir/api/health` | HTTP `200` |

Same-night context: prod `1793604705`/`1793604706` + silver hooks
deployed (`PROD-DEPLOY-4705-4706-SILVER-EVIDENCE-2026-11-30.md`).

Calendar close still gated ≥**2026-12-02 UTC**
(`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`).
