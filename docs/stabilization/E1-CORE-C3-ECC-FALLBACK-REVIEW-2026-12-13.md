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

## Integrity-gate review

Independent counterexample: buy 100g/1B, buy 100g/2B, sell 100g at WAC, remaining 100g/1.5B. Returning the first lot at 1B would have left 0g and 500M carrying. The gate rejects that before the layer is mutated. Separability requires the live layer to still equal that purchase's unreturned quantity and original cost, plus a clean operational reconciliation.

Journal-only reversal is limited to manual journals, opening capital, and operating expense. Delivered purchase/sale, collection, payment, cashbox, inventory, deposit, advance, and return journals are rejected. A reason is required. Rejected, conflict, and missing original status are rejected. A reversal dated before the original is rejected. No physical movement is invented for a bookkeeping correction.

Returns apply the C1/C2 status and reconciliation contracts. A rejected, conflict, or missing original, a prior rejected return, a contaminated layer, or a missing trade id fails closed. Another trade's receivable is not consumed. Manual journals are classified by account type as well as role, so `acct-4200` cannot be posted by account id. Cancellation refuses supplier prepayments, customer advances, deposits, and a date before the agreement, and does not erase those obligations.

Zero-COGS sale return is explicitly unsupported. Opening and expense GL reversal remains only because accepted fixtures pin it. No historical WAC policy was added.

## Verification

Local analyze PASS (25 pre-existing infos) and **741 PASS / 2 SKIP** on implementation `2c04b8fa9c13833e6becd61dc5910b2a302f0f3b`. Five CI SUCCESS on docs tip `e28d6b035351235a3f3fd559b959892cd96aecf9`. The earlier draft `d32d7e3` / `dff2dc3` (731/2, five CI SUCCESS) is superseded and was not accepted. E1-C3 remains **NOT ACCEPTED**.
