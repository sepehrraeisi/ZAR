# E2-C5 — Melted Five-Path Scope Preparation

**Package status:** **E2-C5 — SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED**  
**Date:** 2026-12-21  
**This document:** proposed bounded scope for independent review and separate owner authorization. It is **not** implementation, **not** acceptance, and **not** a merge/production authorization.  
**Dependencies now closed at DEV scope:** E2-C1, E2-C2, E2-C3 **ACCEPTED — DEV SCOPE ONLY**; E2-C4 **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** (engineering `17109cfc26455b442d6649b754c5392a99a721d9`; review `6446699074`; docs `db5c0d2560d499ccf7ee64f7f4679e8e7781b10c`).  
**Authoritative melted design:** `docs/stabilization/E2C-MELTED-GOLD-DESIGN-CONTRACT-2026-12-18.md` §§10–11, 14, F1–F10.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **MLT-01**, **ACC-22**, **ACC-23**, **ACC-24**.  
**Coordination / preservation:** **MLT-02**, **MLT-04**, **ACC-14/15/16/17**, **TX-01…08**.  
**Remain product-incomplete / open:** **MLT-03**, **TX-15**, **RPT-14**, **GATE-05** product, **GATE-06**, **ACC-20/21**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Purpose and boundary

C5 is the melted-gold **engineering integration** of the five market paths:

1. Dashboard  
2. Cashbox / inventory  
3. Purchase  
4. Sale  
5. Reports  

The old UI remains a **functional harness**. Presence of a card, button, widget, or green CI is not path completion. Final professional UI/UX stays in later page-by-page design (`GATE-06` open; P6.2 rejected).

C5 does **not**:

- reopen accepted E1, E2-A, E2-B, or E2-C1–C4 packages without a concrete regression;
- activate D5/D9 commercially or D6/D7/D8 loss/fee/byproduct policy;
- complete MLT-03 / TX-15 as product requirements;
- close RPT-14, E3, GATE-06, or product GATE-05;
- migrate Toman to Rial;
- invent a second ledger, reporting engine, or competing writer.

---

## 2. Engineering integration vs final professional UI

| Layer | C5 proposed scope | Explicitly later |
| --- | --- | --- |
| Commands / read models | Existing `ZarFinancialCommands` → canonical writer → SQLite; C3 lot binding; C4 lab facts only if already posted under accepted DEV/LAB boundary | New accounting policy |
| Five-path execution | Each path must execute a real melted workflow and show canonical figures in Persian/RTL | Visual hierarchy, motion, brand, glass treatment |
| Simple vs Professional | Same ledger numbers; Simple uses trader terms; Professional may show obligations / WAC / completeness | Final report pages (`RPT-14`) |
| Harness UI | Current home, cashbox, Quick Add, reports hub may be used if they display canonical data | GATE-06 owner design approval |

---

## 3. Existing implementation (audit, not completion)

| Path | What exists now | Remaining gap |
| --- | --- | --- |
| **Dashboard** | Home widget `meltedGoldInventory` titled «موجودی آب‌شده»; canonical `projectCanonicalGoldInventorySummary`; manufactured inventory kept distinct | MLT-01 dashboard still PARTIAL: owned weight **by fineness**, labeled 750-eq and pure, native person balances, unfulfilled trade obligations, pending assays, quote source/basis/timestamp, permission-gated P&L. Melted-only mode must hide unrelated manufactured fields. Unknown must not display as zero. |
| **Cashbox / inventory** | Cashbox and operational inventory show `gold:*` quantity in grams | Missing lot id, assay refs, location, ownership vs custody vs physical, carrying honesty when historical cost is unattributable, mixed-asset identity. Partial cashbox transfer remains deferred. |
| **Purchase** | Quick Add gold deal with fineness; C3 lab `tradeAgreement` → `delivery` → `payablePayment` with `meltedLotId` | Product purchase path does not yet bind lot, quote envelope, receipt qty, payment/obligations, assay uncertainty, or fail-closed preview of inventory/financial effects. C3-bound POSTs remain held (C3-R4b/R4c) until authorized C5 sync. |
| **Sale** | C3 lab sale/delivery/collection/original-cost return; pooled WAC oracles T04/F1/F4/F6 | Product sale path must show available owned at location, correct asset/fineness, consideration, delivery/collection, allocated historical COGS, remaining native obligation, original-return attribution. Missing cost must stay incomplete, not GP 0. |
| **Reports** | `ZarReportingEngine` plus manufactured carrying union to shared `inventory_gold` | Melted native weights, WAC, purchases/sales, realized profit, gold-equivalent positions, carrying vs market, person balances, GL reconciliation, completeness. RPT-14 professional pages remain DESIGN and out of C5. |

Cross-cutting C3 limitation still open: **PB C3 binding persistence/remap** and **F9** executable recovery were **not claimed** at C3 acceptance. Residual C3-R4b/R4c holds C3-bound accounting POST, including dependent AP/AR settlements, until C5.

**F16** melted PocketBase cross-device lot/assay sync remains **NOT IMPLEMENTED / DEFERRED** from C1. Proposed C5 default: keep F16 deferred; do not invent a melted-lot PB collection unless separately authorized. C5 recovery work is F9 native `gold:*` obligation identity plus C3 binding remap, not silent F16 completion.

---

## 4. Per-path expected behavior

### A. Dashboard
- Owned melted weight by `gold:<fineness>`; labeled 750-equivalent and pure-gold display; display conversion posts nothing.
- Native person balances; unfulfilled gold and Toman obligations kept separate.
- Pending assays visible without rewriting economic identity.
- Quote source/basis/timestamp when a quote is shown; missing/stale quote labeled honestly.
- Restricted P&L/capital by permission; Simple/Pro switch does not change figures.
- Melted-only workspace does not show manufactured SKU/piece fields as if they were melted stock.

### B. Cashbox / inventory
- Lot id, physical weight, fineness, location, ownership.
- Assay refs; declared vs assayed mismatch does not rewrite posted history.
- Carrying shown only with evidence; otherwise incomplete/unavailable.
- Physical / custody / owned views; mixed assets identifiable.
- Home, cashbox, person, and report surfaces with the same filter/scope show the same balances (**ACC-22**).

### C. Purchase
- Person, enabled asset, weight/unit, fineness, quote basis, consideration.
- Agreement creates obligations only (T02 / F1); no inventory/P&L JE until delivery.
- Receipt binds authoritative `meltedLotId`; wrong lot / over-delivery rejected with zero durable delta.
- Payment after delivery recognizes AP then cash; pay-before-delivery remains advance.
- Assay uncertainty labeled; unknown fineness fail-closed.
- Preview uses the same command path; UI does not compute a parallel cost.

### D. Sale
- Available owned at location; correct `gold:<fineness>`; cross-pool delivery rejected (F2/F5).
- Delivery allocates pooled WAC COGS, not lot-specific fabricated COGS (F1 negative).
- Collection reduces AR without second revenue.
- Original-cost return restores carrying (F6).
- Missing cost evidence → incomplete/reject; **not** a GP 0 claim.

### E. Reports
- One engine: native weights, WAC, purchases/sales, realized profit, gold-equivalent positions, carrying vs market, person balances, GL reconciliation, completeness.
- Owned melted + manufactured carrying reconcile to shared `inventory_gold` without hiding missing cost/ownership.
- Confirmed vs operational scope (**ACC-23** / T07); historical/snapshot completeness (**ACC-24**).
- Degraded/unknown is not presented as a complete confirmed report.

---

## 5. Numerical witnesses (independent oracles; preserve literals)

Preserve accepted T02, T04, Q7, F1–F8, and C4 W2. Do not alter E1-C5 or B5 expected values.

| ID | Witness | Independent expected |
| --- | --- | --- |
| **T02** | Purchase agreement / receive / pay | Agreement posts no inventory JE; delivery recognizes AP and `inventory_gold`; payment clears AP |
| **T04 / F1** | Two lots, one `gold:750` pool, partial sale | After F1: owned **70** g; carrying **700000000**; GP **90000000**. Lot-specific COGS **270000000** is a **FAIL** oracle. Pooled COGS **300000000**. |
| **F2** | Distinct 740 vs 750 pools | Buy 100@740 / 1,000,000,000 and 50@750 / 600,000,000; sell 30 from 750 → 750 pool **20** / **240000000**; COGS **360000000**; GP **30000000**. Cross-pool delivery rejected. |
| **F4** | Partial delivery + partial collection | After deliver 30 of 60: owned **70**; gold obl **30**; AR **390000000**; COGS **300000000**. Collect 150000000 → cash **150000000**; AR **240000000**. No double-count of executory 390000000 with recognized AR. |
| **F5** | Native gold-weight obligation | Sell 50 g `gold:740`; deliver 20 → obl **30**; fulfil 10 g as `gold:750` **Reject**; implicit gold→Toman convert **Reject**. |
| **F6** | Original-cost return | After T04 end 120 / 1,280,000,000: return 30 restores **150** / **1,600,000,000**; final exit COGS **1600000000**; residual **0**. |
| **F7 / F8 display** | 100 g @740 → labeled 750-eq `98.666666666667`; pure **74** | events/outbox/movements/journals **0** |
| **F9** | Real-HTTP compound + H2-style recovery | 4 events; gold deliver obl remaining **10**; remap retains native identity; duplicate effects **0**; SQLite reopen unchanged. Design oracle only until executable witnesses exist. |
| **F10** | Negatives | Wrong lot/workspace, duplicate grams, invalid assay, changed quote basis, over-delivery, overpayment, missing cost: reject; durable state unchanged; outbox +0 |
| **Q7** | Agreed quotation handoff | `295000000` preserved at trade boundary |
| **C4 W2 display** | If C4 lab facts exist | Source 150 g @740 / 1,500,000,000 → 75 g / 750,000,000 and dest 100 g @750 / 1,010,000,000 may be **read**; C5 must not commercially activate D5/D9 or post D6/D7/D8 |
| **ACC-22** | Same scope on Home/Cashbox/Person/Report | Identical balances |
| **ACC-23 / T07** | Confirmed 100M + pending collection 40M | Operational **60M**; missing status fail-closed |
| **ACC-24** | Settlement after cutoff | Historical receivable remains open; degraded report not definitive |

---

## 6. Durability, parity, and recovery

When implementation is later authorized, C5 must preserve:

- workspace isolation and real authorization;
- E2-A trading-asset eligibility;
- local-first durability, idempotency, fingerprint;
- one outbox row per fresh accepted event;
- atomic rollback;
- exact snapshot hydration;
- B5 H2 pre-snapshot / post-snapshot / post-committed remap;
- period-lock; immutable events + linked reversals.

C5-specific recovery:

1. Lift C3-R4b/R4c POST hold **only after** C3 bindings and native gold obligation identity survive HTTP sync + SQLite reopen.
2. Execute F9 fault-injection checkpoints; intermediate outbox assertions required.
3. Independent non-C3 traffic continues to POST.
4. Replay identical payloads → +0 events / +0 outbox.
5. Aggregate + identity-preserving semantic parity for new melted scenarios; negatives for identity, fineness, person, cashbox, dates, assay refs, quote basis, amounts, missing cost.
6. F16 remains deferred unless a later authorization expands C5.

Live backup drain SKIP (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`) is **not PASS**.

---

## 7. Proposed acceptance criteria (for a future authorized C5 package)

C5 may be independently reviewed for bounded DEV acceptance only if all of the following are evidenced on an exact engineering SHA:

1. Each of the five paths executes a real melted workflow against the canonical engine; widget presence is insufficient.
2. F1–F10 / T02 / T04 / Q7 literals match independent expected values; F1 lot-specific COGS remains a negative.
3. ACC-22/23/24 same-scope figures match across dashboard, cashbox, and reports.
4. C3-bound POST hold is replaced by proven persistence/remap; F9 executable checkpoints pass; duplicates = 0.
5. Existing C1–C4, E1-C5 34/34, and B5 parity/sync baselines remain green; no accepted package reopened without a concrete regression.
6. Mandatory local suites, `flutter analyze --no-fatal-infos`, full Flutter with C5/B5 gates, web release, and five CI checks on the exact engineering SHA.
7. MLT-01/02/04 remain honestly PARTIAL unless product evidence later closes them; MLT-03/TX-15 remain product-incomplete.
8. GATE-06, RPT-14, E3, D6/D7/D8, commercial D5/D9, integer Toman, and 153 IDs/InitialStatus preserved.

This preparation document does **not** satisfy those criteria.

---

## 8. Out of scope / blocked

- C5 implementation, merge, force-push, production, workflow modification, Rial migration.
- Commercial no-loss transformation or any D6/D7/D8 path.
- Professional report pages (`RPT-14`) and final visual design (`GATE-06`).
- Shared PB industry config (E3).
- Formal gold-weight profit definition (owner/accountant).
- Iranian market مظنه convention approval via fixtures.
- F16 melted PB lot/assay cross-device sync, unless separately authorized.
- E2-D…H.

---

## 9. Authorization gate

**E2-C5 — SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**

Next authorized action: independent review of this proposed scope, then **separate owner authorization** before any C5 implementation. C4 bounded DEV/LAB acceptance does not authorize C5.

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**  
**STOP: E2-C5 — SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**
