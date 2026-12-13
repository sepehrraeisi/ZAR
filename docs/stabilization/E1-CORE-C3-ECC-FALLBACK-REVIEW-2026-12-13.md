# E1-C3 — ECC FALLBACK

**Mode:** ECC is not installed. This is an honest FALLBACK. No invented agent activity.

## Planner / Architect

Audit before edit: journal reversal, period lock, and posted-journal immutability already existed. Missing were original-cost returns, unfulfilled cancellation, and a subledger-proof manual journal. Those were added beside the existing engine. WAC `allocateCogs` was not rewritten.

## TDD

Independent literals were written in `test/accounting/zar_e1_core_c3_corrections_integrity_test.dart` from the reviewed scenario: sale 30g / revenue 390M / COGS 320M / GP 70M, return 15g restores 160M and 195M, remaining GP 35M; purchase 100g / 1B return 20g leaves 80g / 800M.

## Code review

- Return cost is the original journal amount, proportionally, with the residual on the final slice.
- Equal current quantity is not used as a substitute cost.
- Cancellation does not post inventory or P&L.
- Reversal still creates no physical movement.
- Backdated return before the original effective instant fails closed.

## Security / database

Denied returns and journals roll back. The sale-return excess, wrong person, wrong asset, wrong workspace, and backdated attempts were compared on SQLite export (events, journals, lines, movements, obligations, fulfilments, cost layers, receipts, audits, outbox). A successful book was restored into a separate disposable database.

## Verification

Local analyze and **731 PASS / 2 SKIP** on implementation `d32d7e3a6454f000d5ef6b3fb747b8717c3f7aac`. Five CI SUCCESS on `1ddca0534ae65700850a91a0124af64e53ebd7b0`. E1-C3 remains **NOT ACCEPTED**.
