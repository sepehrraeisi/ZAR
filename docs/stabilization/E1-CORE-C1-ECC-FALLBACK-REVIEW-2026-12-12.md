# E1-C1 — ECC FALLBACK reviews

**Mode:** ECC not installed / roles unavailable → **honest FALLBACK** (planning, architecture, TDD, independent code review, security/database, verification) per `TITAN-GOLD-ECC-CURSOR-WORKFLOW.md`.  
**No invented agent activity.** Native ECC hooks/MCP/cloud not used.

## Planning (FALLBACK)

- Read SoT + Engineering First ADR + E1 Core roadmap.
- Scope only ACC-01/02/06/07/08/22/23/24 integrity gaps.
- Preserve E1-A/E1-B accepted tips; no reopen of E0/E1-A/E1-B unrelated work.

## Architecture (FALLBACK)

- Command → domain writer → transactional SQLite persist (+ optional outbox).
- Query → authority → domain projectors → presentation adapters (identity).
- Reuse existing domain algorithms; net advances in purchase-position read only.

## TDD (FALLBACK)

- Independent expected fixtures A–F written before relying on engine outputs.
- Tests assert application contracts + durable SQLite/outbox, not UI.

## Independent code review (FALLBACK)

| Finding | Severity | Disposition |
|---------|----------|-------------|
| Domain rejects must not throw through app ports | High | Fixed via `_captureDomainWrite` |
| Remaining payment omitted supplier advances | Medium | Fixed in `projectPurchasePosition` |
| Custody path missing on app delivery | Medium | `transferControl` exposed |
| Product IDs must not flip to ACCEPTED | Gate | Documented NOT ACCEPTED / PARTIAL |

## Security / database (FALLBACK)

- Denied permission and domain rejection: journals/movements/obligations/fulfilments/events/outbox counts unchanged (fixture F).
- No destructive migrations; foundation remains lab/default-off.
- No secrets; stacked CI base allowlist only (`feature/e1b-layer-boundaries`).

## Verification (FALLBACK)

- Local: C1 suite PASS (6/6); full analyze + full flutter test + five CI on tip (see evidence).
- E1-C1 remains **NOT ACCEPTED** pending independent human review.
