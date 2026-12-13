# E1-C3 — Reversals, returns, corrections and period integrity

**Status:** **ACCEPTED — DEV SCOPE ONLY** at `edc2847749ea2166c29b5dd35675b7def3196d25`. Not product acceptance, not production authorization, and not closure of ACC-09, ACC-10, ACC-11, ACC-18, ACC-19, or TX-13. Independent review confirmed five CI SUCCESS and actual Actions logs **751 PASS / 2 SKIP** on that exact HEAD. The asset-fulfilment regression injects in-memory corruption; it proves command rejection and unchanged durable contents, not a corrupted-database recovery workflow.  
**Branch:** `feature/e1-core-c3-corrections-integrity`  
**Prior draft:** `d32d7e3a6454f000d5ef6b3fb747b8717c3f7aac` (local 731 PASS / 2 SKIP; five CI SUCCESS on `dff2dc3f18de4fd625a243bf31db17afa7ef9764`). That draft is superseded by the gate below and was not accepted.  
**Prior integrity gate:** `2c04b8fa9c13833e6becd61dc5910b2a302f0f3b` (local 741 PASS / 2 SKIP; five CI SUCCESS on `e28d6b035351235a3f3fd559b959892cd96aecf9` and registration `c424f27a9a63a8386d75f4743e8cc1c1bcb9b855`). That gate still allowed GL-only reversal of opening cash and cash expense.  
**Prior residual gate:** `94c38bc8470b4d200436180a3134c127f09d29dd` (local 748 PASS / 2 SKIP; five CI SUCCESS on `4fd26fe2a863d3102d1f21c4d45c3e183ef6ad4c` and registration `70a4b89d38820408aa8b49b822d23b9945a487df`). Superseded only for the effective-date cutoff. Those residual corrections are not reopened.  
**Cutoff implementation SHA:** `e966418e88266cee0ad5a9584db46bdd98982120`  
**Local verification of that SHA:** `flutter analyze --no-fatal-infos` PASS (25 pre-existing infos, exit 0). `flutter test` **751 PASS / 2 SKIP**. Draft PR [#194](https://github.com/sepehrraeisi/ZAR/pull/194).  
**CI-observed docs tip:** `1eba95e9ae51bb00d73c070e62f78e8465bc46f4` — five CI SUCCESS (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian). That commit does not change tests.
**Base:** `feature/e1-core-c2-cost-integrity` after C2 **ACCEPTED — DEV SCOPE ONLY** @ `34acf6c2f28c2dd6d20b3d36fe6037abd67bd015`  
**Primary IDs (remain unclosed):** ACC-09, ACC-10, ACC-11, ACC-18, ACC-19, TX-13  
**Open policy:** ACC-20, ACC-21  
**ECC:** FALLBACK — `docs/stabilization/E1-CORE-C3-ECC-FALLBACK-REVIEW-2026-12-13.md`

## 0. What was already present

Posted journals were already immutable. Journal reversal already mirrors GL lines, keeps the original, and does not invent a physical movement. Period checks already reject a locked, uncovered, or overlapping date and already replay an identical key after lock. This package does not replace those paths.

## 1. Gaps closed

| Gap | Disposition |
|-----|-------------|
| Sale/purchase return had no original-cost command | `ZarCorrectionPosting` reads the original delivery journal. It does not use market price or a fresh WAC allocation |
| Unfulfilled cancellation was not distinct from reversal | Cancellation closes open executory obligations only. No inventory movement, revenue, or COGS |
| Manual journal could not be constrained | Balanced, authorized, open-period journals only. Inventory, cashbox, person, COGS, and sales-return roles are rejected |
| Return cost when the original layer no longer holds that cost | Rejected. No invented repair |
| Backdated return before the original effective time | Rejected. Historical WAC is not recalculated |

## 2. Fixtures (expected = actual)

| Fixture | Test | Expected | Actual |
|---------|------|----------|--------|
| A sale return | `A sale return restores original 160M cost and 195M sales return` | return 15 of 30: inventory +15g, cost +160M, sales returns 195M, COGS credit 160M, remaining GP 35M; excess/person/asset/workspace/backdate denied with durable rows unchanged; second 15g takes the other 160M/195M | PASS |
| B purchase return | `B purchase return 20g restores 80g and 800M without revenue` | 80g / 800M; AP debit 200M; open AP 800M; no sales revenue | PASS |
| C cancellation | `C cancel unfulfilled agreement keeps history and posts no P&L` | no journal, no movement; agreement event remains; obligations closed; second cancel denied | PASS |
| D correction | `D reversal keeps the original and nets to the corrected journal` | original map unchanged; reversal linked and has no movement; replay adds nothing; second reversal denied; net expense 80M | PASS |
| E period | `E open period posts, locked and overlap deny, replay stays idempotent` | open accepted; locked/overlap/uncovered denied; identical replay after lock; conflicting replay denied; reversal inside the locked slice denied; reversal in the next open period accepted and the original stays posted | PASS |
| F manual | `F manual journal is balanced and cannot touch subledgers or roles` | authorized balanced accepted; member, unbalanced, and inventory role denied; rename keeps the role id; disable blocks new posts and keeps the old journal | PASS |
| G dates | `G effectiveAt stays the Tehran UTC instant and is not createdAt` | `2026-06-02 00:00` Tehran stored as `2026-06-01 20:30` UTC; createdAt is later | PASS |

## 3. Requirement mapping

| ID | This package | Still open |
|----|----------------|------------|
| ACC-09 | Immutable original, linked reversal, actor, reason, both dates | Product acceptance |
| ACC-10 | Stable `sales_returns` role `acct-4190`; rename/disable behavior | PocketBase role parity (C5) |
| ACC-11 | Permission, balance, period, subledger block, audit memo | Professional UI |
| ACC-18 | Distinct effectiveAt/createdAt; current and historical obligation scope; later fulfilment blocks a backdated allocation without rewriting today's remaining | Approved backdated correction and WAC policies |
| ACC-19 | Lock, gap, overlap, replay, later-period correction | Dual-lock production control |
| TX-13 | Partial/full sale return, purchase return, separate refund obligation, cancellation | Paid-purchase supplier receivable is created only when AP is already settled; not a new valuation policy |

## 4. Local verification

| Check | Result |
|-------|--------|
| analyze `--no-fatal-infos` | PASS (25 pre-existing infos) |
| C3 fixtures A–G | 7 PASS |
| flutter test on `d32d7e3` | **731 PASS / 2 SKIP** (superseded draft) |
| flutter test on `2c04b8f` | **741 PASS / 2 SKIP** (superseded by the residual gate) |
| flutter test on `94c38bc` | **748 PASS / 2 SKIP** (residual gate; not reopened) |
| flutter test on `e966418` | **751 PASS / 2 SKIP** |
| five CI on `4fd26fe` | **SUCCESS** (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian). Tests unchanged from `94c38bc` |
| five CI on `1eba95e` | **SUCCESS** (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian). Tests unchanged from `e966418` |
| five CI on `dff2dc3` | **SUCCESS** for the superseded draft only |
| five CI on `e28d6b0` and `c424f27` | **SUCCESS** for the prior gate. Tests at that tip were 741 / 2 |

## 5. Limitations kept open

- E1-C3 is **ACCEPTED — DEV SCOPE ONLY** at `edc2847749ea2166c29b5dd35675b7def3196d25`. Product IDs stay unclosed.
- Product IDs stay unclosed. ACC-20/21 stay open.
- Two snapshot SKIPs retained.
- Custom currency catalog lifecycle and end-to-end hydration remain later acceptance.
- Historical WAC reconstruction, cost repair, and rejected-effect recovery stay unresolved. A return is rejected when original cost is not still separable.
- Dart/PocketBase parity for the new return commands and `sales_returns` is C5, not this package.
- No C4 reports, no E2, no production activation, no merge.
- Accepted P1–P5, E1-A, E1-B, C1, and C2 are not reopened. C2 accepted SHA remains `34acf6c`.
- Journal-only reversal is limited to an independent manual journal with no movement, obligation, fulfilment, or cost layer. Opening cash and cash expense are rejected. The old P1/P3 expectations that required those reversals are replaced by denial regressions in `zar_accounting_foundation_test.dart`, `zar_accounting_p3b_vertical_slice_test.dart`, and `zar_accounting_parity_runner_test.dart`. No physical refund is invented.
- A sale return whose original COGS is zero, or whose journal has no positive cost line, is unsupported and fails closed. No zero-cost acquire and no historical WAC reconstruction.
- A purchase return is accepted only when the live layer still equals that purchase's unreturned quantity and unreturned original cost, and operational reconciliation is clean before and after. The mixed pool (100g/1B + 100g/2B, sell 100g, remaining 100g/1.5B) cannot return the first lot at 1B.
- A backdated correction is rejected when a later operational fulfilment exists, or when historical remaining at `effectiveAt` differs from the persisted remaining. Historical remaining is not written onto today's obligation. No approved backdated correction policy exists yet. A later chronological return still creates a separate refund obligation.
- The inconsistent asset-fulfilment test injects an in-memory quantity. It is not a corrupted-database recovery workflow.

## 6. Bounded integrity gate (`2c04b8f`)

| Case | Test | Expected | Actual |
|------|------|----------|--------|
| Mixed WAC purchase return | `mixed WAC purchase return cannot leave zero qty and residual carrying` | after 100g/1B + 100g/2B and a 100g WAC sale, remaining 100g/1.5B; returning the first lot at 1B is denied; SQLite events, journals, lines, movements, obligations, fulfilments, cost layers, receipts, audits, and outbox unchanged; rehydrate still 100g/1.5B | PASS |
| GL-only reversal | `GL-only reversal of a delivered sale or its return is denied` | reversing the delivery journal, or the later return journal, is denied; originals, movements, and obligations stay | PASS |
| Bad original status | `rejected conflict or missing delivery cannot be returned` | rejected, conflict, and missing-status deliveries are denied with durable rows unchanged | PASS |
| Prior rejected return | `a prior rejected return blocks the next return of the same delivery` | the next return fails closed; the rejected history is not treated as consumed quantity | PASS |
| Contaminated layer | `contaminated cost evidence rejects the purchase return` | a rejected sale left on the layer blocks the purchase return; carrying stays 900M | PASS |
| Other-trade AR | `a return does not consume another trade receivable` | return of trade 1 leaves trade 2's receivable map unchanged | PASS |
| Missing trade id | `a return whose asset obligation has no trade id fails closed` | denied; layer quantity and carrying unchanged | PASS |
| Role-less sales account | `manual journal cannot post a role-less operational sales account` | `acct-4200` by account id is denied; no journal is added | PASS |
| Advance cancellation | `cancellation with a supplier advance does not strand or erase it` | supplier prepayment and customer advance stay open with the executory leg; a cancel dated before the agreement is denied | PASS |
| Zero COGS | `zero COGS sale return is unsupported and leaves the layer` | denied; layer unchanged | PASS |
| Preserved A–G | section 2 | unchanged | PASS |

Source: `lib/domain/accounting/zar_correction_posting.dart`, `lib/domain/accounting/zar_post_accounting_event.dart`, `test/accounting/zar_e1_core_c3_corrections_integrity_test.dart`.

## 7. Residual gate (`94c38bc`)

| Case | Test | Expected | Actual |
|------|------|----------|--------|
| Cash expense reversal | `journal-only reversal of a cash expense cannot split GL from cashbox` | opening 1B then expense 100M leaves GL and physical cash at 900M; GL-only reversal denied; rehydrate still 900M / 900M | PASS |
| Clean depleted return | `clean depleted inventory can be returned at the original sale cost` | sell all 10g/100M; layer 0/0; return restores 10g and 100M; rehydrate matches | PASS |
| Missing layer | `positive inventory with a missing cost layer cannot be returned` | 6g owned and no layer; return denied; durable rows unchanged | PASS |
| Leftover carrying | `zero quantity with leftover carrying cannot be returned` | qty 0 and carrying 500; return denied; layer unchanged | PASS |
| Unusable depleted history | `depleted layer with unusable history cannot be returned` | rejected, conflict, and missing status on the acquisition deny the return; durable rows unchanged | PASS |
| Unexplained AR | `a return refuses an AR whose persisted remaining is unexplained` | same-trade receivable remaining rewritten without a fulfilment; return denied | PASS |
| Agreement history | `cancellation refuses rejected or unexplained agreement history` | rejected agreement and an executory remaining that history does not explain are denied; obligations stay open | PASS |

Returns and cancellation call `ZarObligationScope.remaining`. A depleted sale return is accepted only when operational reconciliation discloses zero quantity and zero carrying with usable history. Zero-COGS returns stay unsupported.

## 8. Obligation cutoff (`e966418`)

`_requireScopedObligation` now checks both the current operational remaining and the historical remaining at `asOf: effectiveAt`. Both must be complete. If any operational fulfilment is dated after `effectiveAt`, or the historical remaining differs from the persisted remaining, the command is rejected. Today's obligation is not rewritten with the historical number. The same contract runs on the original fulfilled asset obligation before any cost-layer mutation: workspace, asset identity, movement date, a single matching fulfilment, fulfilment quantity equal to the delivered quantity, and usable event history.

| Case | Test | Expected | Actual |
|------|------|----------|--------|
| Backdated allocation | `backdated return after a later collection is denied` | sale 1 June AR 100M; collection 10 June of 100M; return of 4g / 40M effective 5 June denied; SQLite events, journals, lines, movements, obligations, fulfilments, cost layers, receipts, audits, and outbox unchanged; layer stays 0/0; AR remaining stays 0 | PASS |
| Chronological refund | `a return after collection creates a separate refund obligation` | the same sale and collection; return of 4g on 15 June allowed; collected AR remaining stays 0; a new recognized payable of 40M is opened on the return; layer carrying becomes 20M | PASS |
| Asset fulfilment | `inconsistent original asset fulfilment cannot be returned` | delivery of 4g whose fulfilment quantity was rewritten to 3; return of 4 denied; durable rows and the cost layer unchanged | PASS |
| Preserved A–G, bounded gate, residual gate | sections 2, 6, and 7 | unchanged | PASS |

Source: `lib/domain/accounting/zar_correction_posting.dart` (`_requireScopedObligation`, `_requireOriginalAssetObligation`, `_requireReturnMoneyHistory`), `lib/domain/accounting/zar_obligation_scope.dart` (unchanged C1 contract), `test/accounting/zar_e1_core_c3_corrections_integrity_test.dart` group `C3 obligation cutoff`.
