# E1-C3 — Reversals, returns, corrections and period integrity

**Status:** **NOT ACCEPTED** — pending independent review (DEV SCOPE draft only).  
**Branch:** `feature/e1-core-c3-corrections-integrity`  
**Implementation SHA:** `d32d7e3a6454f000d5ef6b3fb747b8717c3f7aac`  
**CI-observed tip:** `1ddca0534ae65700850a91a0124af64e53ebd7b0` — five CI SUCCESS. Local count on that tip: **731 PASS / 2 SKIP**. Draft PR [#194](https://github.com/sepehrraeisi/ZAR/pull/194). This registration commit does not change tests.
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
| ACC-18 | Distinct effectiveAt/createdAt; backdated return fail-closed | Approved backdated WAC policy |
| ACC-19 | Lock, gap, overlap, replay, later-period correction | Dual-lock production control |
| TX-13 | Partial/full sale return, purchase return, separate refund obligation, cancellation | Paid-purchase supplier receivable is created only when AP is already settled; not a new valuation policy |

## 4. Local verification

| Check | Result |
|-------|--------|
| analyze `--no-fatal-infos` | PASS (25 pre-existing infos) |
| C3 fixtures A–G | 7 PASS |
| flutter test | **731 PASS / 2 SKIP** |
| five CI on `1ddca05` | **SUCCESS** (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian) |

## 5. Limitations kept open

- E1-C3 is **NOT ACCEPTED**.
- Product IDs stay unclosed. ACC-20/21 stay open.
- Two snapshot SKIPs retained.
- Custom currency catalog lifecycle and end-to-end hydration remain later acceptance.
- Historical WAC reconstruction, cost repair, and rejected-effect recovery stay unresolved. A return is rejected when original cost is not still separable.
- Dart/PocketBase parity for the new return commands and `sales_returns` is C5, not this package.
- No C4 reports, no E2, no production activation, no merge.
- Accepted P1–P5, E1-A, E1-B, C1, and C2 are not reopened. C2 accepted SHA remains `34acf6c`.
