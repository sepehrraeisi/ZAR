# RC2 soak probe — 2026-11-30 afternoon (read-only)

Operator: agent (owner-authorized continuum). No prod mutate.
Tehran ~16:30 local (~13:00 UTC).

| Check | Result |
|---|---|
| `zar-server` / `caddy` / `zar-backup.timer` | all `active` |
| `NRestarts` | `0` |
| Loopback health `127.0.0.1:8090/api/health` | HTTP `200` |
| Listener | `127.0.0.1:8090` only |
| External `https://app.titangold.ir/api/health` | HTTP `200` |

Calendar close still gated ≥**2026-12-02 UTC**
(`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md` / `SOAK-RC2-CLOSE-DRAFT-2026-12-02.md`).

Prod migrate pending unchanged: `PROD-DEPLOY-PENDING-2026-11-30.md`.
