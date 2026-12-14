# E1-C5 — ECC FALLBACK

**Mode:** ECC is not installed. This is an honest FALLBACK by the same implementer. No native planner, architect, TDD, reviewer, or security agent was invoked. No invented agent activity. This note does not accept E1-C5.

**Implementation SHA reviewed locally:** `8d7b6deb6b5fbe35a88f9417476d29cbc50defef`.

## Planner / architect

The existing Dart poster and the existing PocketBase hooks already shared `acct-cmd-v1`. The old fixture runner covered only part of that state and must not be read as the parity count. C5 extends that path: one versioned scenario file, a Dart SQLite runner, and a disposable PocketBase runner. No third engine. No server report engine. Reports are the existing `ZarReportingEngine` after `applyServerAccountingSnapshot`.

PocketBase gaps closed inside the C1–C4 contracts: supplier prepayment must name an open trade when `tradeId` is set; sale and purchase returns validate person and cashbox; canonical quantity, deposit kind, opening receivable kind, collection kind, TOMAN transfer balance, sales-returns role, manual journal, eligible reversal, and period lock-in-place were already on this branch before the final verification. Fineness is no longer limited to the old 750/875/900/916/999 list, so 740 matches Dart.

## TDD

Expected amounts were written in `accounting_e1_c5_scenarios.json` from the independent A–E arithmetic, not copied from the first engine output. The first Dart run matched 30 of 32. Rounding showed three payables (33, 33, 34). That is the proportional rule, so the fixture was corrected. The unsafe collection failed because a prepayment named a missing trade. The fixture now posts the agreement, and PocketBase enforces the same check. The second Dart run and the PocketBase run both matched 32 of 32, including the cross-engine comparison.

## Code review (implementer, not independent)

- Comparison uses integer TOMAN and exact quantity strings. Generated ids, order, timestamps, and lab aliases are the only normalizations.
- Rejected steps compare the projection before and after. A rejection that mutates state fails the scenario.
- `canPost: false` in the client payload does not authorize or deny the server. The member token does.
- Replay of a committed key returns before the period lock check, on both engines, so a valid replay after lock stays idempotent. A new key in a locked period is rejected.
- Manual journals cannot post controlled roles, controlled account ids, or person/cashbox lines. `acct-4900` remains the allowed non-role credit, matching Dart. Retained earnings stay blocked.
- Expense and withdrawal still do not reject an overdraft. That policy was not invented.

## Security / database

Disposable PocketBase only. Users are created by the superuser API. Rate limits are disabled only on that process. Record API creates on accounting collections stay denied (existing p2.1 check still passed). Authz and migration lineage passed on the local 0.40.4 binary. No production host, no applied migration edit, and `1793604800` stays last. Hydration refuses a snapshot whose workspace id does not match and refuses `complete: false` or `truncated: true`.

Two hydration defects were fixed without changing amounts: a new cashbox account no longer reuses an existing chart code, and a reversal journal is inserted after its target so the foreign key holds.

## Verification

See `E1-CORE-C5-CROSS-ENGINE-PARITY-EVIDENCE-2026-12-14.md`. On `8d7b6de`: Dart 34 scenarios / 108 steps, aggregate 34, semantic 34, rejection checks 19. PocketBase the same. Cross-engine aggregate 34 and semantic 34. Hydration 34. Sync PASS. Flutter 790 PASS / 1 SKIP. The skip is the v11 live drain without `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. Five CI checks on the previous aggregate HEAD `00ff2cb` are not the result for this correction. The authorization job still does not run the cross-engine or sync gates; `flutter-checks` does.

## Not done

Independent review. Product ACCEPTED. Production activation. Historical WAC, mixed-cost returns, zero-COGS returns, formal FX, inflation, NRV, ACC-20, ACC-21, RPT-14 pages, and a server report engine.
