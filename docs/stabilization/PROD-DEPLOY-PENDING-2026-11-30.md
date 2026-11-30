# Production deploys pending (2026-11-30)

Code is on `master`; **no production mutate** until backup + off-site verify +
owner ok (AGENTS.md §0.3).

| Change | Migration / hooks | Evidence | Status |
|---|---|---|---|
| Multi-cashbox slice 1 | `1793604705` (+ hooks) | `MULTI-CASHBOX-SLICE1-EVIDENCE-2026-11-30.md` | **pending deploy** |
| Membership slice 1 | `1793604706` + `zar_workspace_members*.js`; `1793604800` owners lock | `WORKSPACE-MEMBERSHIP-SLICE1-EVIDENCE-2026-11-30.md` | **pending deploy** |
| Membership slice 2 (client kick) | no new migrate — needs slice 1 hooks live | `WORKSPACE-MEMBERSHIP-SLICE2-EVIDENCE-2026-11-30.md` | **client on master**; useful after `1793604706` deploy |
| Silver restore parity | hooks only (`zar_restore.js`) | `SILVER-RESTORE-PARITY-EVIDENCE-2026-11-30.md` | **pending deploy** (with next hooks push) |

## Operator sequence (when authorized)

1. `sudo /usr/local/sbin/zar-backup` → verify `SHA256SUMS` + METADATA
2. Off-site pull on owner PC (`ZAR-Ops` script)
3. Prefer **one** guarded stop→hooks/migrate→start for all pending rows above
   (cashboxes `1793604705`, owners `1793604706`, silver restore hooks)
4. Schema verify: collections `zar_cashboxes`, workspace `owners` field present
5. Postflight: health, `NRestarts=0`, loopback listener, minute 0/5/15
6. Smoke: owner add/remove member; cashbox list; silver deal create on APK ≥20092
7. Write dated evidence under `docs/stabilization/`

Lineage top remains `1793604800`; never migrate down after receipts.

Client already on `master` for multi-cashbox UI, membership admin + revoke kick,
silver quick-add, PDF attribution, daily cashbox filter — they stay soft until
this deploy lands.
