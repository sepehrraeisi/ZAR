# Second-operator drills — tracker

Runbooks with checklists ready:

| Drill | Runbook | Status |
|---|---|---|
| Restore (clone only) | `RESTORE-RUNBOOK.md` | **Pass** 2026-11-29 (`OPS2-DRILLS-EVIDENCE-2026-11-29.md`) |
| Release (build/install) | `RELEASE-RUNBOOK.md` §7 | **Pass** 2026-11-29 (APK **20092**) |
| Incident (tabletop) | `INCIDENT-RUNBOOK.md` | **Pass** 2026-11-29 |

## First-operator readiness (agent / primary)

- [x] Checklists written and linked from ROADMAP
- [x] Off-site pull path documented (`pull-offsite-backups.ps1`)
- [x] Clone restore tooling exists under `server/scripts/`
- [x] Logged execution by owner-authorized agent as second operator
  (2026-11-29; evidence `OPS2-DRILLS-EVIDENCE-2026-11-29.md`)

## How to log a completed drill

Add one HANDOFF §0 line:

```text
YYYY-MM-DD — Second-operator <restore|release|incident> drill: Pass/Fail;
snapshot/APK id; operator initials; notes.
```

All three Pass lines logged 2026-11-29 — Phase 3 «اپراتور دوم» closed.
