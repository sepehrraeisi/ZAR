# E1-C1 — ECC FALLBACK reviews (bounded closure)

**Mode:** ECC not installed / roles unavailable → **honest FALLBACK** per `TITAN-GOLD-ECC-CURSOR-WORKFLOW.md`.  
**No invented agent activity.** Native ECC hooks/MCP/cloud not used.

## Planning (FALLBACK)

- Independent review of PR #192 @ `80eb85e` required bounded corrections; E1-C1 stays NOT ACCEPTED.
- Scope limited to delivery integrity, durable deny evidence, prepay lifecycle, roadmap ID remapping.
- Preserve E1-A/E1-B accepted tips; no reopen of E0/E1-A/E1-B unrelated work; no C2–C5 code.

## Architecture (FALLBACK)

- `postDelivery` now validates obligation scoped integrity for **all** deliveries (not only settle>0).
- Known idempotency keys bypass target-open denial so domain can replay without new effects.
- Deny evidence uses `exportBackup` financial slices + sync outbox contents.

## TDD (FALLBACK)

- Independent expected fixtures A–G; B extended through partial delivery after prepay.
- D/F assert JSON equality of durable rows, not record counts.
- G: positive no-settle delivery; negative unsafe history and rejected opening.

## Independent code review (FALLBACK)

| Finding | Severity | Disposition |
|---------|----------|-------------|
| Delivery without settle skipped obligation integrity | High | `_denyIfDeliveryTargetIneligible` |
| Count-only deny snapshot insufficient | High | Durable `exportBackup` compare |
| Prepay fixture stopped before recognition | Medium | Fixture B lifecycle through 40g receive |
| Roadmap C2–C4 ID map mismatched original meanings | Medium | Corrected; ACC-20/21 remain open |

## Security / database (FALLBACK)

- Denied permission/domain/ineligible target: events/journals/lines/movements/obligations/fulfilments/costBasis/receipts/outbox unchanged.
- No destructive migrations; foundation lab/default-off.
- Stacked CI base unchanged beyond prior allowlist.

## Verification (FALLBACK)

- Local C1 suite PASS (8/8 after corrections); full analyze + full flutter test + five CI on tip (see evidence).
- E1-C1 remains **NOT ACCEPTED** pending independent human review of this correction.
