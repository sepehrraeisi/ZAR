# E2-F — Silver Design and Implementation Scope

**Package status:** **E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**Independent implementation review of original engineering `63ee521…`:** [`6513481498`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513481498) — **NOT ACCEPTED**. Corrected engineering `3b307d8542b2b0a88ad481c35b6cc738dce992b3` was independently reviewed as **NOT ACCEPTED** by [`6513746650`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513746650). Residual-corrected engineering `f2835521e5d21671ff1384d9e6c11172f7de2738` was independently reviewed as **NOT ACCEPTED** by [`6514230939`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514230939). R3b/R4b-corrected engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260` was independently accepted by [`6514459116`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514459116) as **ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY**. Accepted policy in this document is unchanged.  
**Date:** 2026-12-24  
**Closure / scope recording SHA:** `82f7b9918a5e163ca55979f2438a56c9f75ebab8` — docs-only vs reviewed E2-E pointer `ecc1b2c4faec5311c17ca5dd6767d84084a5226e`; not a recursive CI pin.  
**Reviewed documentation HEAD:** `3a025f815f8dcb4e9f2e641fcb9b04a07d08db4f`.  
**Corrected-scope recording SHA:** `6bad93bed3d847acae73afe1671325633c7ba258` — docs-only vs reviewed documentation HEAD `3a025f8…`; not a recursive CI pin.  
**Implementation evidence documentation SHA:** `8c5427a0f35bf0657918fe87d56c78237172c9ea` — docs-only vs engineering `63ee521…`; not a recursive CI pin.  
**Correction evidence documentation SHA:** `e7f2d15903d8445e4a288fd01560408721ac787c` — docs-only vs corrected engineering `3b307d8…`; not a recursive CI pin.  
**Residual evidence documentation SHA:** `8d7daaacf453865b5592eebdc692539424c7a3ff` — docs-only vs residual engineering `f283552…`; not a recursive CI pin.  
**Final independent review of residual engineering:** [`6514230939`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514230939) — **NOT ACCEPTED — TWO NARROW MATERIAL RESIDUAL REGRESSIONS.**  
**R3b/R4b evidence documentation SHA:** `6a7614438f99613ab3bb1b437b3f3aa1c60b1231` — docs-only vs R3b/R4b engineering `fd3ca02…`; not a recursive CI pin.  
**Independent bounded DEV acceptance:** [`6514459116`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514459116) — **ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**Closure recording SHA:** `42f1ab26979c2c22509f0487a56d6202e47293c2` — docs-only vs reviewed pointer `d0eab4d…`; not a recursive CI pin.  
**Accepted corrected-scope pointer:** `79e8bb6bcad3a2286e95a89fa8f3ae1d851bfaa4`. Do **not** treat uncorrected HEAD `3a025f8…` as the accepted scope.  
**Independent E2-F scope review:** Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) review [`6494155394`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494155394) — **E2-F — SCOPE CORRECTION REQUIRED — IMPLEMENTATION NOT AUTHORIZED.**  
**Independent E2-F corrected-scope acceptance:** review [`6494417062`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494417062) — **E2-F — CORRECTED SCOPE ACCEPTED — IMPLEMENTATION NOT AUTHORIZED UNTIL EXPLICIT OWNER POLICY AND IMPLEMENTATION APPROVAL.**  
**Owner policy approval and implementation authorization (2026-12-24):** «سیاست پیشنهادی حسابداری نقره را تأیید می‌کنم و مجوز پیاده‌سازی یکپارچه E2-F در دامنه محدود DEV را صادر می‌کنم.» This supersedes the previous implementation-not-authorized hold exclusively for the approved bounded DEV scope.  
**This document:** authoritative corrected design and implementation-scope contract. Owner authorization now permits the bounded DEV implementation recorded in `docs/stabilization/E2F-SILVER-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-24.md`. It is **not** independent implementation acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Dependencies now closed at DEV scope:** E1-A…E1-C5, E2-A, E2-B1…B5, E2-C1…C3 **ACCEPTED — DEV SCOPE ONLY**; E2-C4 **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**; E2-C5 **ACCEPTED — BOUNDED DEV SCOPE ONLY**; E2-D **ACCEPTED — BOUNDED DEV SCOPE ONLY**; E2-E **ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY** (accepted engineering `4b2bcef3108148a343bb6df824fc38e30b49b675`; reviewed engineering tree `1ca79bc5e7116959e1a168952a6ef681570a79ff`; reviewed pointer `ecc1b2c4faec5311c17ca5dd6767d84084a5226e`; acceptance review [`6494046172`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494046172)).  
**Authoritative silver contracts:** `docs/product/TITAN-GOLD-REQUIREMENTS.csv` SLV-01…SLV-03; `docs/product/TITAN-GOLD-MASTER-HANDOFF.md` industry row «نقره», identity rules, T05 «نقره به gold account نرود», CoA `1410`/`4200`; `docs/product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md` silver row; E2 proposal E2-F row.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **SLV-01**, **SLV-02**, **SLV-03**.  
**Coordination / preservation:** **ACC-03/12/13/14/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **SLV-01** stays DESIGN; this proposal does **not** claim SLV-01 completion. **SLV-02** remains PARTIAL. **SLV-03** remains PLANNED. **TX-14** remains PLANNED. **COIN-01** stays DESIGN; **COIN-02** PARTIAL; **COIN-03** PLANNED; **COIN-04** BASELINE. **FX-01/02/03** remain PARTIAL. **FX-04 / ACC-20/21** remain open. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Proposed bounded implementation label:** **weight-metal silver**. Silver bullion posting and manufactured-silver piece identity remain **deferred** until an owner-approved identity/unit/wage contract exists. Deferral is not deletion of SLV requirements. Product industry name remains silver; SLV-01 still requires five paths, dashboard weight/fineness, bullion, and manufactured silver.

---

## 1. Purpose and boundary

E2-F is the proposed bounded DEV engineering integration of **weight-metal silver** trading on the existing canonical ledger, writer, `ZarReportingEngine`, and cost-layer machinery.

This proposal does **not**:

- invent silver-bullion identity, unit, or valuation;
- invent manufactured-silver piece identity, wage, or jewelry treatment;
- invent official silver valuation, statutory P&L, or tax policy;
- treat operational silver Quick Add, lab widgets, or domain roundtrip as five-path capability completion;
- claim SLV-01 completion;
- reopen accepted E1, E2-A, E2-B, E2-C1–C5, E2-D, or E2-E packages without a concrete regression;
- close GATE-06, RPT-14, E3, or product SLV acceptance;
- migrate Toman to Rial;
- add a second ledger, reporting engine, competing writer, extra cost engine, or extra governance document;
- silently migrate historical silver carrying currently posted to gold inventory `1400`.

The old UI remains a **functional harness**. Presence of a card, button, widget, or green CI is not path completion.

Simple and Professional modes must use **identical** canonical accounting authority. Mode, profile, theme, or widget order posts zero financial events.

---

## 2. Four-way separation (mandatory)

### 2.1 Existing accepted or current behavior

| Item | Evidence / boundary |
| --- | --- |
| Integer Toman monetary authority | ACC-12; stored amounts stay integer Toman |
| Asset identity isolation | ACC-03 / ACC-13: silver grams are not summed with gold grams, coin counts, or currency quantities. `silver:925` ≠ `silver:999` ≠ `gold:925` |
| Operational silver amount/pricing | `ZarSilverAssetAmount`, `ZarSilverDealPricing`, domain roundtrip tests in `test/zar_silver_asset_test.dart` |
| Default UI fineness `925` | `zarDefaultSilverFineness = '925'`. Factory `ZarAssetIdentity.silver()` maps omitted fineness to `silver:925`. Master handoff forbids converting Unknown into a default identity. Posting validation already rejects `silver:unknown` / empty fineness, but the factory default remains a current gap |
| Metal units | Owner-approved: gram is the primary unit; `1 mithqal = 4.6083 g` converts once. Witness: `2 mithqal = 9.2166 g`. Weight conversion is not fineness conversion |
| Fineness validation | Shared metal rule: 3–4 digit, `[1, 1000]` |
| Revenue CoA `4200` «فروش نقره» | Dart `_revenueAccountForAsset` and server `zarAccountingRevenueAccountIdForAssetKey` already map `silver:` → `acct-4200`. Existence is not five-path completion |
| Inventory GL name `1410` «موجودی نقره» | Default chart row exists **without** a `ZarAccountSystemRole`. Current posting maps remaining families including silver to `inventory_gold` / `acct-1400` |
| T05 identity rule | Master handoff T05: «نقره به gold account نرود» |
| C4 accepted witness | `test/accounting/zar_e1_core_c4_reporting_integrity_test.dart` currently asserts gold 10g carrying `10,000,000` + silver 10g carrying `20,000,000` share **one** inventory control totaling `30,000,000`, while identity carrying stays isolated |
| Industry activity `silver` | Six-industry registry and mixed combinations exist at E2-A; `ZarFeatureRegistry.silver` and `silverTradePerformance` remain **undeveloped** |
| Eligibility | `silver:` keys require operational `silver` activity; disabled activity must fail closed for **new** trades |
| Legacy operational Quick Add | When accounting foundation is off, the production shell can persist operational silver deals/settlements |
| Canonical live Quick Add | When foundation is on, silver already uses `ZarSilverDealPricing` and `silver:<fineness>` identity. This is a harness, not five-path completion, independent 1410 inventory, or dedicated cost-pool proof |
| Canonical silver inventory summary | `projectCanonicalSilverInventorySummary` reads owned movements by fineness. Display is not posting completion |
| Accepted E2-C5 / E2-D / E2-E | Preserved. E2-E dedicated `inventoryCoin` / `1420` is the reusable dedicated-inventory pattern. Historical coin `1400` hold is preserved and is not reopened |
| No silver-bullion identity | No `sbar:` / `sbullion:` / `msilver:` identity, catalog, unit parser, or posting path exists. Coin catalog rejects `bar:` / `bullion:` / `silver:` coin IDs |
| No manufactured-silver identity | `ZarAssetType` has gold / silver / currency / coin / manufacturedGold only |

### 2.2 Engineering work supported by existing policy (owner-authorized for bounded DEV)

These items reuse existing agreement / delivery / collection / WAC machinery and identity isolation. Independent corrected-scope acceptance `6494417062` plus the 2026-12-24 owner authorization permit this bounded DEV implementation. Product statuses remain unchanged.

- Independent silver-only workspace and mixed `silver` + gold and/or USD and/or coin workspace, without a ledger fork (PRD-04, MIX-01).
- Canonical identity `silver:<fineness>` for weight-metal silver; never default unknown silver to `gold:*`.
- Exact **positive ExactDecimal grams** as the canonical posting quantity. Owner-approved silver mithqal conversion: `1 mithqal = 4.6083 g`, applied once. Already-gram quantity is not converted again.
- Independent cost pools keyed by economically distinct fineness; `925` is not `999` and is not `gold:925`.
- Dedicated `inventorySilver` mapped to account `1410` for **new** silver inventory postings, following the accepted E2-E dedicated-role pattern. New silver inventory must not post to `1400` (T05).
- Silver revenue account `4200`.
- Agreement / partial delivery / partial settlement / native same-identity obligations on the existing writer.
- Book carrying versus market display; managerial margin distinct from official valuation.
- SQLite durability, PocketBase sync, atomic expected-cost protection, idempotent replay.
- Simple/Professional numerical parity.

### 2.3 Owner-approved bounded DEV cost policy

This section is the **owner-approved** bounded DEV policy for 2026-12-24. It is not statutory/accountant product policy and is not product acceptance.

Approved DEV method for fungible weight-metal silver:

- Moving weighted average **per economically distinct fineness identity** `silver:<fineness>`.
- Each fineness is a homogeneous pool. Do not mix `925` with `999`. Do not mix silver with gold, coin, or currency.
- Sale COGS uses that pool’s historical WAC, never the current board quote.
- Original-cost sale returns reuse existing correction-writer machinery. Zero-cost original-cost returns remain held under the existing E2-E / ACC-16 hold unless separately approved.
- Specific identification is **not** proposed for weight-metal silver. Specific identification remains the jewelry / manufactured-piece path and is out of this bounded package.

The owner confirmed this bounded DEV policy on 2026-12-24 and authorized integrated E2-F implementation within the accepted DEV scope. Formal valuation, NRV, tax, and statutory margin remain ACC-20/21. Visible `925` prefill is permitted; explicit confirmation is required before posting. Dedicated inventory account `1410` and sales account `4200` are approved. Historical silver on `1400` is preserved and remains held.

### 2.4 Explicitly unresolved product requirements

- SLV-01 bullion («شمش») five-path identity and unit.
- SLV-01 manufactured silver («مصنوعات») piece/lot identity.
- SLV-02 wage by product type (TX-14 remains PLANNED).
- Iran-market count vs weight by type (شمش / خام / مصنوعات).
- Official silver valuation and statutory margin (ACC-20/21, SLV-03).
- Product UI / GATE-06.

Do not invent those contracts in this package.

---

## 3. Proposed implementation boundary

### A. Identities, weight, units, fineness, precision (SLV-01 weight slice / SLV-02 / ACC-03 / ACC-13 / ACC-14)

- Every in-scope silver quantity is an exact **positive** ExactDecimal weight on `silver:<fineness>`.
- Canonical posted unit is grams. Gram input is not converted. Owner-approved mithqal/mesghal input converts once by `1 mithqal = 4.6083 g`; already-gram quantity is not converted again. Witness: `2 mithqal = 9.2166 g`.
- `0`, negative, empty, unknown fineness, missing fineness on a **new** trade, unsupported unit, or unsupported identity is rejected with zero durable delta.
- Distinct fineness values keep independent quantities and cost pools.
- Unknown or missing silver fineness must be rejected for **new** canonical trades. Never default missing fineness to `gold:750`, `gold:900`, or a silent `silver:925` at the posting boundary. UI may prefill `925` only if the user can see and change it; posting must persist the confirmed fineness, not a hidden default.
- Display of pure/equivalent fineness posts nothing and does not change identity.
- `gold:925` and `silver:925` remain distinct identities even when the numeric fineness token matches.
- Silver-bullion posting stays **blocked**. Do not park silver bars on `silver:999`, `silver:925`, `coin:other`, or silent `gold:750`.
- Manufactured-silver posting stays **blocked**. Do not park silver pieces on weight-metal `silver:<fineness>` as if they were fungible grams.

Precision: reuse existing ExactDecimal metal quantity rules. Do not invent a new silver decimal scale. Currency-like minor units do not apply.

### B. Silver bullion identity and unit — inspected, not invented

Current source has **no** approved silver-bullion identity, unit, catalog, or posting path.

Observed market/product language (research + SLV-01 + master handoff) names شمش, but does not specify:

- whether a silver bar is a unique piece, a catalogued count, or a weighed lot;
- whether bar fineness is identity or metadata;
- whether the canonical unit is piece count, grams, or both;
- cost method (WAC vs specific).

**Proposed treatment:** defer silver-bullion posting. Record the gap. Do not invent a unit. Owner/accountant must approve identity and unit before any later package can post bars. Deferral does not remove SLV-01.

### C. Five paths (weight-metal silver; SLV-01 remains incomplete)

**Dashboard.** Per-fineness owned grams, Toman cash, native silver person obligations, unfulfilled trade obligations, buy/sell quote with source/timestamp when shown. Silver-only workspace shows silver weight/fineness, not gold fineness/wage fields as if silver were melted gold. Missing quantity/cost/rate is unavailable, not zero.

**Cashbox / inventory.** Silver grams by fineness and location; physical/owned/custody distinction where the existing engine already records it; transfer of silver grams without P&L; sale from a cashbox that lacks owned grams rejected. Canonical cash projector must not throw on silver.

**Purchase.** Agreement creates native silver receive obligation and **executory** Toman pay obligation; recognized AP is **zero** until control transfer. Partial receipt **before payment** recognizes carrying and AP only for the received portion; remaining consideration stays executory. Executory remainder plus recognized AP equals the agreed consideration; the two amounts must not be double-counted. Payment before receipt remains supplier advance. Payment after receipt settles recognized AP and does not re-recognize inventory. Purchase return uses original purchase carrying, reverses the corresponding consideration, and creates **no** sales revenue, sales COGS, or managerial sales margin.

**Sale.** Delivery of native silver allocates that identity’s historical WAC cost under the proposed DEV policy; Toman collection reduces recognized AR without second revenue. Partial delivery and partial collection stay independent. Original-cost sale returns restore the original sale allocation, not the current WAC after an intervening purchase. Full depletion allocates exact residual carrying; remaining quantity and carrying are **0**. Proven documented zero allocated cost is allowed only with explicit zero-cost evidence. Missing cost evidence → incomplete/reject; **not** GP 0. Zero-cost original-cost sale returns remain held under the existing E2-E / ACC-16 correction-writer hold.

**Reports.** One engine: per-fineness inventory, historical carrying, realized managerial margin, person native balances, confirmed vs operational, historical cutoff, completeness. Market remains display-only. RPT-14 professional pages remain out of scope.

Acceptance of these five paths requires actual production purchase and sale submission, not duplicated test-only command construction. Home, Cashbox, Person, and Reports consumers must use comparable explicit scope. Structured and rendered financial outputs remain permission-gated. Exact agreed integer Toman consideration is preserved against a rounded preview.

### D. Quotations and agreed consideration

- Preserve the exact agreed integer Toman consideration and exact grams. The authoritative trade unit price is that exact ratio, with direction (buy vs sell), source, and timestamp of the **trade**.
- Distinguish (1) agreed consideration/quantity ratio; (2) directional market buy or sell quote used only for display; (3) any rounded display representation. Only (1) is posted consideration.
- Existing `ZarSilverDealPricing` may preview a calculated total from weight, fineness, reference fineness, unit, and integer Toman rate. An explicit agreed total, when present, is the posted consideration (Q7 pattern already used for melted gold / FX). Preview must not rewrite the agreed amount. A rounded preview, including a non-terminating fineness or mithqal conversion preview, is not authoritative and must not replace the exact agreed integer Toman consideration.
- If the ratio is non-terminating, retain the exact numerator and denominator.
- Two-way board quotes never auto-post journals, COGS, or profit.
- Integer Toman rates only; fractional Toman silver prices are rejected.

Blocked: wage posting, converting silver grams to gold grams as a trade, treating a display rate as book value, using a missing quote as zero market value.

### E. Native silver obligation settlement

Same-identity settlement of an **existing** native silver obligation uses `postDelivery` with `transferControl` on `silver:<fineness>`. It is not Toman collection/payment.

- Partial native receipt/payment reduces remaining grams exactly.
- Cross-fineness fulfilment, cross-asset fulfilment (`silver:925` from `gold:925` or `silver:999`), wrong person/workspace/cashbox, over-receipt, over-delivery, or over-allocation is rejected with zero durable delta.
- Toman `postCollection` / `postPayablePayment` against a native silver obligation is rejected.
- No Toman substitution and no fabricated carrying cost.
- After `silver` activity is disabled, **existing** open obligations remain completable; new agreements are denied.

Blocked: opening a standalone recognized native silver AR/AP without existing canonical opening support and historical carrying provenance; valuing an opening silver claim from a market quote.

### F. Independent inventory and cost pools; historical 1400 hold

- New silver inventory postings use dedicated `inventorySilver` / `1410`.
- Gold remains `1400`. Coin remains `1420`. Jewelry `1430` remains without a role and out of scope.
- Historical silver journals already posted to `1400` stay immutable. Do not silently reclassify, rewrite, or migrate them.
- Do **not** silently credit `1410` for historical silver carrying recorded on `1400`. A later sale, return, restoration, or synchronization of historically posted silver must not invent a `1410` credit that was never posted.
- The historical carrying hold covers affected lifecycle operations, original-cost returns, restoration, and synchronization, not only new inventory posts. If historical silver carrying on `1400` cannot be proven isolated from gold, the affected operation fail-closes or carrying is unavailable/incomplete.
- Reports must not claim a false gold `1400` reconciliation that treats mixed historical silver as gold, and must not claim a false silver `1410` reconciliation of carrying that remains on `1400`. Duplicate carrying across `1400` and `1410` is forbidden.
- Existing `1410` rows without a role may be hydrated with `inventorySilver` without rewriting journals, analogous to `ensureInventoryCoinRole()`.
- Preserve the accepted historical C4 witness: gold carrying `10,000,000` and silver carrying `20,000,000` stay separate identity amounts, and the accepted historical C4 control currently reports one inventory pair totaling `30,000,000` because that fixture posted both identities to `1400`. Do not weaken that existing regression assertion. This scope does not silently rewrite the accepted C4 test.
- A **fresh** workspace created after dedicated `1410` mapping must prove independent balances: gold `1400` and silver `1410` reconcile separately. That fresh-workspace witness is additional; it does not replace or weaken the historical C4 witness.

### G. Book versus market; confirmed versus operational; cutoff

- Book value = historical carrying from cost layers / journals.
- Market value requires a compatible quote for the exact identity, `quotedAt` ≤ as-of, and never replaces missing carrying.
- Quote change does not auto-post revaluation journals.
- Confirmed vs operational scopes stay honest (ACC-23). Post-cutoff settlement does not rewrite historical open obligations (ACC-24). Degraded reports are not definitive.
- Simple and Professional modes show the same quantities, carrying, AR/AP, cash, and managerial figures.

### H. SQLite, PocketBase, recovery, idempotency

Reuse existing E2-D / E2-E machinery; do not add a second writer, concurrency framework, or accounting engine.

- SQLite is the durable local authority for canonical silver events.
- PocketBase sync remains the existing outbox / snapshot / remap path.
- Crash after commit before ack; identical replay → +0 events / +0 outbox, including after depleted inventory.
- Duplicate idempotency key with a **different** payload is rejected.
- Malformed snapshot → degraded, valid data preserved.
- Dart/PocketBase validation parity for `silver:` identity, fineness, quantity, dedicated inventory role, and revenue `4200`.
- Atomic expected-cost protection already used by E2-D / E2-E remains the guarded DEV offline path, now proposed to cover cost-consuming silver sales. It is not universal production server enforcement.
- Live backup drain SKIP is **not PASS**.

Required executable acceptance, using existing production and HTTP patterns:

1. Actual production purchase and sale submission paths. Duplicated test-only command construction is not sufficient.
2. Actual Home, Cashbox, Person, and Reports consumers with comparable explicit scope (ACC-22).
3. Permission-gated structured and rendered financial outputs. Restricted readers must not receive sensitive silver P&L.
4. Exact agreed integer Toman consideration preserved against a rounded preview.
5. Real HTTP same-pool concurrent receipt committed after a successful client precheck and before server POST.
6. Atomic server expected-cost rejection with no durable financial effects.
7. Independent eligible traffic continues while the mismatched silver sale is held or rejected.
8. Distinct H2 recovery checkpoints: pre-snapshot, post-snapshot, and post-committed, with recoverable holds and exact replay.
9. Lost-ack exact replay, including a depleted-inventory sale.
10. Atomic freeze on cost-only snapshot corruption: quantity unchanged, carrying altered.

### I. Reusable patterns from E2-A through E2-E

| Source | Reuse | Do not copy blindly |
| --- | --- | --- |
| E2-A | Industry eligibility, mixed workspace, no ledger fork | Do not mark `silver` ready before five-path proof |
| E2-C5 | T02/T03 agreement–delivery–settlement lifecycle; Q7 agreed total; native metal obligations | Gold identity and gold `1400` posting are not silver posting |
| E2-D | Identity isolation; missing catalog fail-closed; native obligation settlement; book vs market | FX scale/minor units and FX-04 translation are not silver |
| E2-E | Dedicated inventory role; historical `1400` hold; five-path query read model; HTTP recovery; atomic expected-COGS; catalog fail-closed; managerial-margin lineage | Coin integer counts, coin catalog, and bubble are not silver weight rules |
| E1-C2/C4/C5 | Exact arithmetic, WAC machinery, reporting engine, Dart/PB parity | Do not reopen accepted C4 without a documented current-control consequence |

---

## 4. Actual implementation gaps

Inspected on accepted E2-E engineering `4b2bcef…` / docs pointer `ecc1b2c…`. No E2-F code was changed.

| Gap | Current state | Proposed E2-F treatment |
| --- | --- | --- |
| Dedicated silver inventory role | Missing. `1410` exists without role. Silver posts to `1400` | Add `inventorySilver` → `acct-1410` for new posts; Dart/PB role-map parity |
| Historical silver on `1400` | Mixed with gold in C4 witness | Immutable historical hold covering lifecycle, returns, restore and sync; no silent `1410` credit for `1400` carrying; no false gold or silver reconciliation |
| Independent cost-pool proof | Identity keys exist; shared GL and undeveloped industry prevent five-path proof | Per-fineness WAC pools after owner policy confirmation |
| Default fineness `925` | Factory/UI/local repo default omitted fineness to `925` | New canonical trades fail closed on missing/unknown fineness; UI prefills remain visible |
| Silver bullion | No identity/unit | Deferred; do not invent |
| Manufactured silver | No identity | Deferred to later owner contract; not jewelry E2-G by inference |
| Wage | TX-14 PLANNED | Out of package |
| Feature registry | `silver` and `silverTradePerformance` undeveloped | Remain undeveloped until bounded DEV five-path proof; still not product completion |
| Canonical five-path queries | Coin/FX/melted harnesses exist; no silver five-path query facade | Read model over the one ledger if later authorized |
| Person/dashboard labels | Operational silver labels exist | Must consume canonical silver quantities; labels are not completion |
| Official reports | SLV-03 PLANNED | Managerial figures only; official valuation unavailable |
| C4 shared-GL assertion | Accepted current control | Preserve the historical C4 witness without weakening; add a fresh-workspace `1400`/`1410` split witness |

---

## 5. Numerical witnesses (independent oracles; preserve literals)

Do not rewrite T02, T03, T04, T05 USD, T08, E2-A EUR, or E2-E coin literals.

Opening cash unless a row states otherwise: **1,000,000,000**.

| ID | Witness | Independent expected |
| --- | --- | --- |
| **E2F-T01 identity** | Silver-only or mixed workspace opening: `silver:925` **10g**; `silver:999` **5g**; `gold:750` **10g**; `currency:USD` **100** | Four independent quantities. No cross-identity sum. `gold:925` if later posted is not `silver:925` |
| **E2F-T02 agreement** | Buy **100g** `silver:925` for **5,000,000** Toman; receive none; pay none | Owned **0**; cash **1,000,000,000**; carrying **0**; AP **0**; executory pay **5,000,000**; remaining receive **100g**. Revenue/COGS **0** |
| **E2F-T02 unpaid partial receipt** | After that agreement, receive **40g** only; unpaid | Owned **40g**; cash **1,000,000,000**; carrying **2,000,000**; recognized AP **2,000,000**; remaining executory **3,000,000**; remaining receive **60g**. Executory **3,000,000** + recognized AP **2,000,000** = agreed **5,000,000**. Do **not** keep **5,000,000** executory and also recognize AP **2,000,000** |
| **E2F-T02 funded partial payment** | After the unpaid partial receipt, pay **2,000,000** | Recognized AP **0**; remaining executory **3,000,000**; remaining receive **60g**; carrying still **2,000,000**; cash delta **−2,000,000**; ending cash **998,000,000** |
| **E2F-T02 partial receipt** | After that agreement, receive **40g** and pay **2,000,000** | Owned **40g**; cash **998,000,000**; carrying **2,000,000**; AP **0**; executory **3,000,000**; remaining receive **60g** |
| **E2F-T02 full** | Receive remaining **60g**, then pay remaining **3,000,000** | Owned **100g**; cash **995,000,000**; carrying **5,000,000**; AP **0**; executory **0** |
| **E2F-T03 sale** | Opening **100g** `silver:925` carrying **5,000,000**; sell and deliver **40g** for **2,400,000**; collect in full | Remaining **60g**; carrying **3,000,000**; revenue **2,400,000**; COGS **2,000,000**; managerial margin **400,000**; cash **+2,400,000** |
| **E2F-T04 WAC** | Buy **100g** `silver:925` for **5,000,000**; buy **100g** `silver:925` for **7,000,000**; sell **40g** for **3,000,000** | Pool **200g** / **12,000,000**; WAC **60,000**/g. Sale COGS **2,400,000**; remaining **160g** / **9,600,000**; revenue **3,000,000**; managerial margin **600,000**. First-lot-only COGS **2,000,000** is a negative method comparison, not an accepted result |
| **E2F-T05 discriminatory checkpoint** | Cash opening **100,000,000**; buy **100g** `silver:925` @ **50,000** and full delivery/payment; sell **40g** @ **60,000** and full receipt | Owned **60g**; cash **97,400,000**; historical carrying **3,000,000**; allocated cost **2,000,000**; managerial margin **400,000**. Official silver profit requires policy and is **not** claimed |
| **E2F-T05 pools** | `silver:999` pool independent of `silver:925` | 999 quantity/carrying unchanged by 925 trades |
| **E2F mithqal** | **2** mithqal `silver:925` | Owner-approved: canonical grams **9.2166**. Second conversion of already-gram quantity is forbidden |
| **E2F pricing preview** | Existing domain test: **100g** `silver:925` at **50,000**/g, reference **925** | Preview total **5,000,000**. Preview is not a posted event until agreement |
| **E2F missing fineness** | New trade with omitted / `unknown` silver fineness | Reject; durable state unchanged. Silent factory default to `925` is not an acceptable posting identity |
| **E2F disable** | Disable `silver` with remaining **100g** `silver:925` | Records/inventory/obligations preserved; new silver trading denied; existing obligations remain completable |
| **E2F native receipt** | Existing native receive obligation **100g** `silver:925`; receive **40g**; then receive **60g** | Remaining **60g**, then **0**. Same identity. Toman `postCollection` against the silver obligation rejected. No Toman substitution and no fabricated cost |
| **E2F native delivery** | Existing native deliver obligation on `silver:925`; partial then remaining delivery of that same identity | Remaining native deliver quantity decreases exactly to **0**. Historical silver carrying allocated; Toman `postPayablePayment` against the silver obligation rejected |
| **E2F Toman collection** | Opening AR **100** Toman; collect **40**; then **60** | Cash **+100**; AR **0**. Remains `currency:TOMAN`; not a native silver path |
| **E2F partial collection** | After E2F-T03 sale delivery of **40g** for **2,400,000**, collect **1,000,000** | AR **1,400,000**; revenue/COGS unchanged on collection; silver still **60g** |
| **E2F transfer** | Transfer `silver:925` grams between cashboxes | Entity silver total, carrying, person balances, and profit unchanged |
| **ACC-22** | Same explicit scope on actual Home/Cashbox/Person/Report consumers; structured and rendered outputs | Identical native silver and Toman figures. Restricted readers do not receive sensitive silver P&L |
| **ACC-23** | Confirmed vs pending silver collection | Pending does not change confirmed figures; missing status fail-closed |
| **ACC-24** | Native or Toman settlement after cutoff | Historical obligation remains open at cutoff; degraded report not definitive |
| **Book vs market** | E2F-T05 remaining **60g** / carrying **3,000,000**; board quote **60,000**/g | Book **3,000,000**; market display **3,600,000**; journals/COGS/profit unchanged. Missing quote → market unavailable, book remains |
| **C4 identity isolation** | Historical accepted C4 fixture: gold **10g** carrying **10,000,000** + silver **10g** carrying **20,000,000** | Identity carrying amounts remain those literals. The accepted historical C4 control currently reports one inventory pair totaling **30,000,000**. Preserve that historical witness. Do not weaken the existing regression assertion. A later authorized mapping must not change those identity carrying amounts and must not rewrite historical journals |
| **E2F fresh 1400/1410 split** | Fresh mixed workspace after dedicated mapping: gold **10g** carrying **10,000,000**; silver **10g** `silver:925` carrying **20,000,000** | Gold inventory GL `1400` **10,000,000**; silver inventory GL `1410` **20,000,000**. Independent reconciliations. Shared control **30,000,000** is not the fresh-workspace result. Identity carrying remains **10,000,000** and **20,000,000** |
| **E2F historical 1400 hold** | Existing workspace whose silver carrying was posted to `1400` | Historical journals stay on `1400`. Affected lifecycle, return, restore and sync do not credit `1410` for that historical carrying. Mixed `1400` is not reported as reconciled gold. `1410` is not reported as reconciled silver of `1400` carrying. Unproven isolation → carrying unavailable / affected posting blocked |
| **E2F-T06 original-cost partial return** | After E2F-T04, purchase **40g** more `silver:925` for **3,200,000**; then return **20g** of the T04 sale | After the intervening purchase: qty **200g** / carrying **12,800,000** / current WAC **64,000**/g. Partial return restores original allocated cost **1,200,000** (not current WAC **1,280,000**) and reverses consideration **1,500,000**. Owned **220g**; carrying **14,000,000**; remaining sold **20g**; net revenue **1,500,000**; net COGS **1,200,000**; managerial margin **300,000**. Current-WAC restore **1,280,000** **fails** this oracle |
| **E2F-T07 original-cost full return** | After E2F-T04, purchase **40g** more for **3,200,000**; then return all **40g** of the T04 sale | Restore original allocated cost **2,400,000** (not current WAC **2,560,000**); reverse consideration **3,000,000**. Owned **240g**; carrying **15,200,000**; net revenue **0**; net COGS **0**; managerial margin **0** of that sale. Gross sale figures must not survive as false margin. Current-WAC restore **2,560,000** **fails** |
| **E2F-T08 full depletion residual** | After E2F-T02 full, sell and deliver all **100g** for **6,000,000** | Remaining qty **0**; remaining carrying **0**; COGS **5,000,000** exactly; managerial margin **1,000,000**. No residual carrying on a depleted pool |
| **E2F-T09 WAC residual depletion** | After E2F-T04, sell and deliver remaining **160g** for **12,000,000** | Remaining qty **0**; remaining carrying **0**; allocated COGS **9,600,000** exactly; revenue **12,000,000**; managerial margin **2,400,000** |
| **E2F-T10 purchase return** | After E2F-T02 full, return **40g** of that purchase | Owned **60g**; carrying **3,000,000**; original purchase carrying reversed **2,000,000**; consideration reversed **2,000,000**. Sales revenue **0**; sales COGS **0**; managerial sales margin **0**. Purchase-return inventory credit is not sales COGS and not a managerial sales loss |
| **E2F-T11 documented zero vs missing** | Sell **40g** for **2,400,000** with explicit documented zero allocated cost; separately, the same sale with missing cost evidence | Documented zero: COGS **0**; managerial margin **2,400,000**. Missing evidence: incomplete/reject; margin unavailable; **not** GP 0; **not** documented zero. Zero-cost original-cost return of that documented-zero sale remains held |
| **Gold isolation** | Mixed gold + silver workspace | Gold T02/T04 literals unchanged by silver trades |

### Negative witnesses

- Over-delivery, over-collection, over-payment, wrong person/workspace/cashbox/fineness.
- Cross-pool delivery (`silver:925` obligation fulfilled from `silver:999` or `gold:925` stock).
- Implicit silver→gold, silver→Toman, or silver→coin netting.
- Fabricated Toman cash legs used to simulate silver conversion or fees.
- Toman collection/payment posted against a native silver obligation.
- Native silver opening receivable/payable without carrying-cost provenance.
- Rounded display rate, or a directional market quote, treated as the agreed consideration.
- Missing/unknown fineness posted as `silver:925` or as gold.
- New silver inventory posted to `1400` after dedicated `1410` mapping is authorized.
- Silent rewrite of historical `1400` silver journals.
- Silver bar / bullion / manufactured-silver piece posted as weight-metal `silver:925`.
- Missing cost on sale → incomplete/reject; **not** GP 0.
- Documented zero allocated cost confused with missing cost evidence.
- Current-WAC restore of an original-cost sale return after an intervening different-cost purchase.
- Purchase return classified as sales COGS or managerial sales loss.
- Unpaid partial receipt counted as both full executory consideration and recognized AP.
- Residual carrying left on a depleted silver pool.
- Historical silver carrying on `1400` credited to `1410`.
- False gold `1400` reconciliation of mixed historical silver, or false silver `1410` reconciliation of carrying that remains on `1400`.
- Weakening the accepted historical C4 shared-control assertion.
- Mithqal conversion applied twice, or mithqal confused with fineness conversion.
- Rounded preview replacing the exact agreed integer Toman consideration.
- Test-only duplicated command construction accepted as production purchase/sale submission.
- Home/Cashbox/Reports figures compared without the Person consumer or without comparable explicit scope.
- Future-dated or identity-mismatched quote used as market value.
- Disabled silver new trade.
- Period-locked silver post.
- Duplicate idempotency key with a **different** payload.
- Simple/Pro mode switch that changes any E2F-T05 figure.
- Fractional Toman silver price.
- Zero or negative grams.

### Recovery cases

- Crash after commit before ack; identical replay → +0 events / +0 outbox.
- SQLite reopen after E2F-T05: silver **60g**, cash **97,400,000**, carrying **3,000,000**.
- HTTP pending outbox drain + identity remap; duplicate effects **0**.
- Distinct H2 pre-snapshot / post-snapshot / post-committed checkpoints; recoverable holds; final replay **0**.
- Lost-ack exact replay after a committed sale, including depleted inventory remaining **0g / 0**; replay adds **0**.
- Real HTTP same-pool concurrent receipt between successful client precheck and server POST: expected-cost mismatch rejected; no durable server financial effect; local immutable allocation preserved; independent eligible traffic continues.
- Cost-only snapshot corruption (quantity unchanged, carrying altered) freezes atomically; durable financial identity unchanged.
- Malformed snapshot → degraded, valid data preserved.
- Live backup drain SKIP is **not PASS**.

---

## 6. Policy decisions versus implementable engineering

**Owner-authorized implementable engineering (no new accounting policy invention):** native identities; exact grams; approved mithqal conversion `4.6083`; five harness paths; independent fineness cost pools on the existing MWA machinery; Toman-legged silver purchase/sale; exact agreed consideration versus rounded preview; managerial realized margin; native same-identity settlement; partial delivery/payment/collection; unpaid partial receipt AP/executory split; original-cost sale returns; purchase returns without sales margin; dedicated `1410` new posts; historical `1400` hold covering lifecycle/returns/restore/sync; book vs market display; confirmed/operational/cutoff honesty; reversals/period lock/idempotency/audit; SQLite/PB recovery including H2, lost-ack, concurrent same-pool receipt and cost-only freeze; Simple/Pro identical figures; mixed gold+silver+FX+coin identity isolation; permission-gated structured and rendered financial readers; actual production submission and Home/Cashbox/Person/Reports consumers.

**Requires owner and/or specialist accountant approval; E2-F must not invent:**

| Decision | IDs | Why blocked |
| --- | --- | --- |
| Bounded DEV WAC per `silver:<fineness>` pool | SLV-02, ACC-15, ACC-20 | **Owner-approved** for bounded DEV on 2026-12-24; not statutory product policy |
| Visible `925` prefill with explicit confirmation before posting | SLV-02, ACC-13 | **Owner-approved** for bounded DEV; silent unknown→default identity remains forbidden |
| Silver use of mithqal `4.6083 g` | ACC-14, SLV-02 | **Owner-approved** for bounded DEV; `2 mithqal = 9.2166 g` |
| Silver-bullion identity and unit | SLV-01, SLV-02 | No approved contract exists |
| Manufactured-silver identity, wage, and relation to jewelry | SLV-01, SLV-02, TX-14, JWL-* | No approved piece/wage contract; do not fold into E2-G by inference |
| Official silver valuation / NRV / statutory margin | SLV-03, ACC-20, ACC-21 | Register DECISION; managerial margin ≠ official P&L |
| Versioned cost / recognition / valuation policy changes | ACC-20 | Silent historical rewrite forbidden |
| Historical `1400` silver carrying repair/migration | ACC-20, T05 | Immutable journals; fail-closed hold only |
| Wage / ancillary cost posting | TX-14 | Remains PLANNED |
| Silver-to-gold or silver-to-FX conversion | TX-16 | Remains PLANNED; out of this package |
| Inflation / Rial migration | ACC-21 | Permanently out of this package; Rial migration rejected |

Official silver reports remain unavailable. Managerial figures stay distinct from statutory valuation. Remaining blocked decisions above stay unauthorized.

---

## 7. Smallest coherent implementation mission

Do **not** split E2-F into artificial micro-phases.

The owner authorized **one** bounded weight-metal silver five-path DEV package:

1. Identity fail-closed; gram primary unit plus approved mithqal conversion; dedicated `inventorySilver` / `1410`; historical `1400` hold covering lifecycle, returns, restore and sync.  
2. Independent per-fineness cost pools on the existing WAC machinery under the owner-approved DEV policy.  
3. Five harness paths on the existing writer and actual production submission/consumer paths: dashboard/Home, cashbox/inventory, purchase, sale, reports, plus Person.  
4. Native obligation settlement, unpaid partial receipt AP/executory split, original-cost sale returns, purchase returns, full depletion residual.  
5. Book vs market, managerial margin, Simple/Pro parity, exact agreed consideration versus rounded preview.  
6. SQLite durability, PocketBase parity, H2 checkpoints, lost-ack replay, concurrent same-pool expected-cost rejection, cost-only freeze, idempotency.  
7. Numerical oracles and negative witnesses in §5.  
8. Preserve E2-A…E2-E accepted baselines, including the accepted historical C4 witness.

Independent nonconflicting work that remains outside this mission: E2-G jewelry, E2-TX-core, E3, GATE-06, RPT-14, bullion, manufactured silver, wage, official valuation, production, merge.

---

## 8. Out of scope

- Product SLV-01 completion, including bullion and manufactured-silver five-path shops.
- GATE-06, RPT-14, E3.
- Treating a later bounded DEV WAC confirmation as official statutory/accountant policy or product acceptance.
- Silver-bullion or manufactured-silver identity, unit, wage, or valuation invention.
- Jewelry pieces (E2-G), FX-04, TX-16, fees, FX-to-FX.
- C4 commercial activation; D6/D7/D8; F16.
- Reopening E2-E, E2-D, E2-C5, or E2-C4 without a concrete regression.
- Merge, force-push, production, workflow change, Rial migration.
- Any E2-F expansion beyond the owner-authorized bounded DEV scope, and any claim that bounded DEV implementation is product acceptance.

---

## 9. Authorization gate

**E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**

Corrected scope was independently accepted (`6494417062`). The owner approved the silver accounting policy and authorized integrated bounded DEV implementation. Independent implementation review `6513481498` found E2-F **NOT ACCEPTED**. Residual independent review `6513746650` found corrected engineering `3b307d8542b2b0a88ad481c35b6cc738dce992b3` **NOT ACCEPTED**. Residual-corrected engineering `f2835521e5d21671ff1384d9e6c11172f7de2738` was reviewed `6514230939` **NOT ACCEPTED**. R3b/R4b-corrected engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260` was independently accepted by `6514459116`. Do not reopen without a material regression. E2-G design/scope was independently accepted (`6514581153`). Owner-authorized E2-G implementation is a separate package and is not accepted by this E2-F document.

**STOP: E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-G IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**
