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

Journal-only reversal is limited to an independent manual journal with no movement, obligation, fulfilment, or cost layer. Opening cash and cash expense are rejected because both post physical TOMAN. The old P1/P3 expectations that required those reversals contradicted cashbox integrity and were replaced with denial regressions. Delivered purchase/sale, collection, payment, inventory, deposit, advance, and return journals stay rejected. A reason is required. No physical refund is invented.

Returns and cancellation reuse `ZarObligationScope`. Incomplete history, a rejected or missing agreement, and an unexplained same-trade AR/AP remaining fail closed. Valid partial returns and unfulfilled cancellation stay.

A sale return onto a depleted layer is accepted only when owned quantity, layer quantity, and carrying are all zero and asset history is usable. Positive inventory without a layer, zero quantity with leftover carrying, and rejected, conflict, or missing history on a depleted layer are denied. Reconciliation now classifies that history before disclosing a zero layer. No historical WAC or repair was added.

Zero-COGS sale return stays unsupported.

## Verification

Local analyze PASS (25 pre-existing infos) and **748 PASS / 2 SKIP** on residual implementation `94c38bc8470b4d200436180a3134c127f09d29dd`. Five CI SUCCESS on docs tip `4fd26fe2a863d3102d1f21c4d45c3e183ef6ad4c`. The prior gate `2c04b8f` / `c424f27` (741/2, five CI SUCCESS) is superseded on the opening and expense exception and was not accepted. E1-C3 remains **NOT ACCEPTED**.
