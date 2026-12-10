# E0 Prioritized engineering backlog

**Not a commitment to start E1.** Owner/reviewer must approve package scope.  
**All 153 IDs remain mandatory.** P6-I1 NOT ACCEPTED.

## P0 — Stop-ship / evidence gates (before or at E1 entry)

1. **SYS-15 CI stacked bases** — confirm five Actions checks on PR #189 HEAD after `fe5e61b` (or document base-branch workflow backport if GitHub still skips).
2. **Retain blockers** — biometric PB lab, workspace 404, journal-without-lines, 2 snapshot skips, financial/industry gaps, GATE-06 (see blockers doc).
3. **ECC pilot review** — adopt only after owner reads pilot report; no global/hooks/MCP.

## P1 — E1 candidate (core contracts & financial correctness)

| Priority | Theme | Example IDs | Outcome |
| --- | --- | --- | --- |
| P1.1 | Canonical writer/reader completeness + independent fixtures | ACC-01..10, ACC-16/17, TX-01..07 | Every write path via commands; UI cannot raw-insert unbalanced journals |
| P1.2 | Exact money / no parallel UI totals as source of truth | ACC-03, TX-07..09 | Single pricing authority; widget displays only |
| P1.3 | Double-entry + hydrate integrity + upgrade story | ACC-02, SYS-17 | Documented migration; fail-closed retained; lab isolation |
| P1.4 | COGS / cost basis with fixtures | ACC-06 | Independent expected amounts |
| P1.5 | Obligations: deliver/pay/advance/custody/reversal | ACC-07/12/13, TX-04/14/15/17 | Lifecycle tests |
| P1.6 | Confirmed vs provisional | ACC-14 | P&L exclusion proven |
| P1.7 | Period lock (accountant-aware) | ACC-11 | Reject posts in locked period |
| P1.8 | P5 report safeguards / TB tie-out | RPT-*, CAP-*, GATE-05, ACC-21/22 | No fabricated P&L |
| P1.9 | SQLite↔domain parity contracts | ACC-24 | Fixture suite |

## P2 — E3 infra blockers (may interleave if blocking E1 proof)

| Theme | IDs | Note |
| --- | --- | --- |
| Disposable PB biometric E2E | UX-16, SYS-13/16 | No auth bypass |
| Workspace resolve | SYS-01 | Fix or isolate lab URL |
| Outbox / snapshot acceptance | PRD-05, SYS / skips | Provide snapshot artifact in lab CI |
| Membership/permissions | SYS-14 | Revoke exists; invite later |

## P3 — E2 six industries

GLD/MLT/FX/COIN/SLV/JWL/MIX + TX-13 bank/POS/check + TX-18 mixed basket — market fixtures; no silent cross-asset conversion.

## P4 — E4 product behavior

Simple/Pro completeness, widgets persistence (partially lab-done), notifications, exports, onboarding — **without** claiming final visuals.

## P5 — E5 then D then R

Engineering acceptance gate → page-by-page visual redesign (GATE-06) → release (GATE-08).

## Explicitly deferred / forbidden now

- P6-I2/I3 visual redesign expansion
- Broad P7 implementation without approved package
- Production deploy / merge of #189
- Accounting-engine rewrite without justified ADR
- Destructive device DB cleanup
