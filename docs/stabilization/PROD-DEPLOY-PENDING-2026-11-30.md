# Production deploys pending (2026-11-30)

**Status: DEPLOYED 2026-11-30 night** — see
`PROD-DEPLOY-4705-4706-SILVER-EVIDENCE-2026-11-30.md`.

| Change | Migration / hooks | Evidence | Status |
|---|---|---|---|
| Multi-cashbox slice 1 | `1793604705` (+ hooks) | `MULTI-CASHBOX-SLICE1-EVIDENCE-2026-11-30.md` | **deployed** |
| Membership slice 1 | `1793604706` + `zar_workspace_members*.js` | `WORKSPACE-MEMBERSHIP-SLICE1-EVIDENCE-2026-11-30.md` | **deployed** |
| Membership slice 2 (client kick) | no new migrate | `WORKSPACE-MEMBERSHIP-SLICE2-EVIDENCE-2026-11-30.md` | **live** (hooks + client) |
| Silver restore parity | hooks (`zar_restore.js` + related) | `SILVER-RESTORE-PARITY-EVIDENCE-2026-11-30.md` | **deployed** |

Backup used: `zar-20261130T182446Z` (off-site hash match).
Lineage tip remains `1793604800`.
