# RC2 soak probe — 2026-11-30 overnight (read-only)

Operator: agent (owner-authorized continuum). No prod mutate.
Tehran ~23:20 local (~19:50 UTC). Post #151 merge (`f150f7c`).

| Check | Result |
|---|---|
| `zar-server` / `caddy` / `zar-backup.timer` / `zar-health-check.timer` | all `active` |
| `NRestarts` | `0` |
| Loopback health `127.0.0.1:8090/api/health` | HTTP `200` |
| Listener | `127.0.0.1:8090` only |
| External `https://app.titangold.ir/api/health` | HTTP `200` |

Soft gate unchanged: RC2 calendar close ≥**2026-12-02 UTC**
(`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`).
