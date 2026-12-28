# E2-C4 — Partial accountant feedback and research reconciliation

**Document type:** Docs-only **recording and reconciliation**.  
**Package status:** **E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** (later independent review `6446699074`; this recording is not authenticated specialist approval).  
**Later owner path confirmation:** comment [`7895609274`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895609274). This recording remains the verbatim partial-feedback source. It is **not** authenticated specialist approval. DEV policy amendment: `E2C4-RESEARCH-BASED-DEV-POLICY-GOVERNANCE-AMENDMENT-2026-12-21.md` (`C4-NOLOSS-DEV-GOV-v0.2` accepted DEV/LAB governance @ `e4a3ba9…` / review `6432882886`; reviewed `v0.1` @ `8f1eee1…` **NOT ACCEPTED** by review `6432855199`).  
**Date:** 2026-12-21  
**Primary Requirement IDs:** **MLT-03**, **TX-15** (remain **PLANNED / unimplemented**).  
**Coordination only (do not close):** **MLT-02**, **MLT-04**, **ACC-14**, **ACC-15**, **ACC-16**, **ACC-17**, **ACC-20**, **ACC-21**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).  
**ECC:** FALLBACK.

**This document does not:** independently authenticate a specialist accountant; record D5/D9 activation; approve pooled-vs-distinct WAC, physical transformation, residual rounding, account mapping, or D9 precision; select D6/D7/D8; authorize implementation; change Flutter, engine, schema, PocketBase, workflows, merge, C5, or production.

---

## 1. Source and provenance

| Item | Value |
| --- | --- |
| Recording authority | Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895483482`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895483482) |
| Comment author | `sepehrraeisi` |
| `author_association` | `OWNER` |
| Created / updated | `2026-12-20T22:07:03Z` |
| Pre-recording docs tip | `082c6bf8a4788358c201f68566ef52c223e3aadc` |
| Reviewed C4 design HEAD | `7dd34ffec12a55cc35df0e3166b552babdb9e700` — **not** this later docs tip |
| Prior owner scope comment | [`7884664291`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7884664291) |

**Provenance class:** owner-transmitted accountant feedback. The GitHub comment is the owner’s transmission of text the owner states was supplied in a ChatGPT conversation dated 2026-12-21. It is **not** an independently authenticated specialist identity, signature, letterhead, or ACC-20 policy approval.

Independent specialist approval remains **unrecorded**. Do not treat owner transmission as specialist sign-off.

---

## 2. Binding owner constraint — Toman storage preserved

Verbatim owner constraint from comment `7895483482`:

> «پیشنهاد کلاد که گفته بود از تومان به ریال مهاجرت کنیم، به کل کنسله و اصلاً همچین کاری نکن.»

Binding effect for this project:

- Toman-to-Rial migration is **permanently rejected**.
- Preserve existing **integer Toman** storage and calculations.
- No monetary scaling, currency migration, schema migration, historical amount rewrite, or API / wire-contract change.
- Existing exact display conversion `1 TOMAN = 10 IRR` remains a display/export helper only (`ZarExactMoneyAndMetal.tomanToIrr`). That helper is **not** a storage migration.
- This is a **project constraint**, not a statutory determination of official currency.

**Pending recommendation removed:** Claude’s supplementary suggestion to migrate stored amounts to integer Rial is **cancelled**. It is not adopted as policy, ADR text, implementation plan, or open decision. Repository C4 docs contained **no** pending Rial-migration recommendation before this recording; this section records the owner cancellation so that recommendation cannot be revived from chat memory.

---

## 3. Verbatim Persian accountant feedback

Quoted exactly from comment `7895483482`. Numerals are mixed in the source (`750` Latin; `۷۵۰` Persian) and are preserved.

> در سیستم حسابداری کلا عیار طلا ملاک 750 همیشه طلا و بر هر عیاری باشه تبدیل میشه به ۷۵۰، ولی قیمت تغییری نمی‌کنه، قیمت هر چیزی بوده ثابت می‌مونه؛ پس باید الان عیار طلا به ۷۵۰ تبدیل بشه و هفتاد و پنج گرم تبدیل به هفتاد و چهار گرم بشه، ولی قیمتش هیچ تغییری نمی‌کنه و مبلغ کل هم ثابت است.

Owner-supplied interpretation in the same comment, recorded as **owner transmission**, not as independently authenticated specialist language:

- The text supports **750-equivalent normalization** and preservation of aggregate consideration / carrying amount in the stated example.
- It does **not** establish approval of pooled-vs-distinct WAC, actual physical transformation, D5/D9 activation, exact residual / precision / account mapping, or D6–D8.

The quoted wording uses «تبدیل». That word is recorded verbatim. Engineering interpretation below does **not** treat that verb as approval of a physical identity rewrite.

---

## 4. Three distinct operations — do not collapse them

| Operation | What it is | What it is not | Current C4 disposition |
| --- | --- | --- | --- |
| **A. 750-equivalent accounting normalization** | Display / managerial conversion of native grams to a 750-equivalent weight. No new financial event. No physical movement. No inventory-identity rewrite. Price / aggregate carrying remain unchanged. | Not a posted melt. Not dest physical quantity. Not a WAC-pool merge. | Supported by the recorded feedback **for the stated example**. Already accepted as display-only under ACC-14 / F7 / F8 / `equivalentFinenessGrams`. |
| **B. Actual physical fineness transformation** | Independently measured input and output; explicit event; approved carrying transfer; later eligibility rules. | Not implied by display conversion. Not implied by the word «تبدیل» in the quote. | **Not approved** by this partial feedback. D5 remains **unactivated**. |
| **C. Separate economic WAC pools** | Accepted workspace-wide WAC keyed by native `gold:<F>` (`gold:740` ≠ `gold:750`). Sale of native 740 uses the 740 pool. | Not a homogeneous 750-equivalent pool. | **Preserved**. Feedback does **not** approve collapsing pools. |

Preserved native facts: native weight, actual fineness, assay provenance, lot identity, and accepted `gold:<F>` pools.

---

## 5. What the recorded example supports — and what it does not

The recorded example is **75 g** converted such that **74 g** remains after 750-equivalent conversion, with **price unchanged** and **total amount constant**.

Exact arithmetic of that example:

| Quantity | Value |
| --- | --- |
| Native alloy | 75 g |
| Native fineness in the C4 / F8 oracle | 740 |
| Pure gold | \(75 \times 740 / 1000 = 55.5\) |
| 750-equivalent | \(75 \times 740 / 750 = 74\) |
| Aggregate carrying / price | unchanged |

**Supported by the quoted text, as owner-transmitted feedback:**

- 750 is a common accounting / market reference for converting gold of other fineness.
- Conversion to 750-equivalent does not change the price or the total amount.
- In this example, 75 g becomes 74 g of 750-equivalent while the amount stays constant.

**Not established by the quoted text:**

- That native inventory identity must be rewritten from `gold:740` to `gold:750`.
- That 74 g is a physically weighed dest quantity rather than 750-equivalent display.
- That distinct `gold:<F>` WAC pools should be merged.
- That a no-loss physical transform may post carrying from `gold:740` to `gold:750` without a later D5 decision.
- Integer residual / full-depletion rounding.
- `inventory_gold` / `acct-1400` mapping.
- D9 physical scale or reject-only precision.
- D6 / D7 / D8.
- Implementation authorization.

**This feedback recording itself does not confirm final policy scope.** Later owner comment `7895609274` confirmed the research-based DEV policy path for a separate amendment. Silence on D5/D9 details in the quoted feedback is still not specialist approval.

---

## 6. Aggregate carrying remains authoritative

Accepted engine facts (unchanged; not reopened):

- `allocateCogs` uses integer division of **aggregate carrying** × take / remaining.
- Full depletion consumes residual carrying.
- `unitCostToman` is **managerial display only** (`ZarCostBasisLayer.unitCostToman`).

Do **not** derive carrying from a rounded unit cost.

Illustrative drift witnesses (engineering arithmetic; not accountant oracles):

| Witness | Authoritative carrying | Rounded integer unit × qty | Drift |
| --- | ---: | ---: | ---: |
| 100 g @ 740; display equiv @ 750 `98.666666666667`; carrying **1,000,000,000** | **1,000,000,000** | unit floor **10,135,135** × `98.666666666667` → **999,999,986** | **14** Toman |
| 75 g @ 740; 750-equivalent **74**; carrying **750,000,000** | **750,000,000** | unit floor **10,135,135** × 74 → **749,999,990** | **10** Toman |

Keep the aggregate Toman carrying. Never rebuild it from a rounded unit cost.

---

## 7. Distinct-pool vs homogeneous 750-equivalent COGS counterexample

This is an **engineering assessment**, not accountant approval.

**Opening (synthetic):**

| Lot | Native identity | Native qty | Carrying Toman |
| --- | --- | ---: | ---: |
| A | `gold:740` | 100 g | **1,000,000,000** |
| B | `gold:750` | 100 g | **1,200,000,000** |

Sale: **10 g native `gold:740`**.

**Accepted distinct pools (C2 / C3 / ACC-15 / F2):**

- Pool `gold:740`: qty 100; carrying **1,000,000,000**.
- COGS = \(1{,}000{,}000{,}000 \times 10 / 100 =\) **100,000,000**.
- Pool `gold:750` unchanged.
- 750-equivalent display of lot A remains **`98.666666666667`** and does **not** change identity or COGS.

**Hypothetical homogeneous 750-normalized pool (not authorized):**

- Lot A equivalent = \(100 \times 740 / 750 = 98.\overline{6}\) g.
- Lot B equivalent = 100 g.
- Mixed equivalent qty ≈ **198.666…** g; mixed carrying **2,200,000,000**.
- Sale take in equivalent grams = \(10 \times 740 / 750 = 9.8\overline{6}\) g.
- Integer-floor COGS ≈ **109,261,744**.

The two treatments produce **different COGS**. Display conversion must not rewrite identity. Accepted engines keep distinct `gold:<F>` pools. This feedback does not authorize the homogeneous treatment.

F2 remains the accepted design oracle: cross-pool depletion of a `gold:740` obligation using `gold:750` quantity is **Reject**.

---

## 8. Research verification (supplementary; not specialist sign-off)

Claude local analysis is **supplementary research only**. It is not formal accountant approval. Sources below were re-checked for this recording. Paragraph numbers from republished Iranian texts are **not** Audit Organization original PDF citations.

| Source | What was verified | What it does **not** authorize |
| --- | --- | --- |
| [IFRS IAS 2 official page](https://www.ifrs.org/issued-standards/list-of-standards/ias-2-inventories/) | Inventories measured at lower of cost and NRV. Cost assigned by specific identification for items not ordinarily interchangeable; FIFO or WAC for ordinarily interchangeable items. | Collapsing distinct `gold:<F>` identities. Physical transformation without measurement. Toman-to-Rial migration. |
| [FAR Online IAS 2](https://www.faronline.se/dokument/ifrs-english/ias/ias0002_eng/) paras 9, 16, 23–27, 38 | Cost / NRV; abnormal waste excluded; specific identification vs FIFO/WAC; same formula for similar nature and use; different nature or use may justify different formulas; COGS is previously capitalized inventory cost. | Silent identity rewrite. Homogeneous 750 pool. Statutory Iran compliance. |
| Iranian Standard 8 republished texts ([thdorsan](https://thdorsan.com/law-doc/%D8%A7%D8%B3%D8%AA%D8%A7%D9%86%D8%AF%D8%A7%D8%B1%D8%AF-%D8%AD%D8%B3%D8%A7%D8%A8%D8%AF%D8%A7%D8%B1%DB%8C-%D8%AD%D8%B3%D8%A7%D8%A8%D8%AF%D8%A7%D8%B1%DB%8C-%D9%85%D9%88%D8%AC%D9%88%D8%AF%DB%8C-%D9%85%D9%88%D8%A7%D8%AF-%DA%A9%D8%A7%D9%84%D8%A7-1393-04-12); [tadbirtp](https://tadbirtp.ir/inventory-of-materials-and-goods/)) paras 6, 18(a), 24, 29 | Cost includes purchase / conversion / bringing-to-condition costs. Abnormal waste excluded from inventory cost. Weighted average = total cost / total quantity; moving or periodic. FIFO / specific identification / weighted average permitted. | Gold-fineness identity policy. D6 loss treatment. Official Audit Organization citation. |
| [LBMA Annex 3](https://www.lbma.org.uk/publications/the-code/annex-3-wholesale-precious-metals-spot-forward-and-deposits-in-precious-metals-basic-market-definitions) | Fine content = gross weight × fineness. Gross weight and fine content are distinct. | Silent rewrite of native grams or fineness into a 750 identity. |
| ACC-14 / Master Handoff §3.4 | 100 g @ 740 → pure 74 g and 98.666… g equivalent 750; **no silent identity change**. | Using equivalent grams as physical dest quantity. |
| Iran market research | Melted workflows include معادل عیار ۷۵۰ **and** native weight / fineness / melt / shortage as distinct shop facts. | Design approval or implementation. |

**Research-supported conclusions (not owner/accountant policy activation):**

- 750-equivalent conversion is a recognized display / comparison quantity.
- Carrying / consideration can remain constant across that display conversion.
- Weighted average applies to a defined similar inventory class; it does not by itself merge distinct fineness identities.
- Fine content is computed; it is not a substitute for native identity.

**Engineering decisions that remain gated:**

- Whether a later physical no-loss transform uses D5 pooled WAC transfer.
- Integer residual and D9 precision.
- Account mapping.
- Any D6 / D7 / D8 path.

PwC Viewpoint was not re-fetched successfully in prior work (HTTP 403) and is not used as a source here. HelloBooks UAE gold article remains a weak secondary source and is not authority.

---

## 9. D5 / D9 / D6 / D7 / D8 disposition

| Item | Status after this recording |
| --- | --- |
| D5 pooled WAC carrying transfer | **Unactivated**. Partial feedback does not approve it. |
| D9 precision / residual | **Unactivated**. Partial feedback does not approve reject-only or a named scale \(S\). |
| D6 verified-loss A/B/C | **Blocked** |
| D7 shortage classification | **Blocked** |
| D8 processing-fee posting | **Blocked** |
| ACC-20 specialist approval | **Open** — owner-transmitted feedback ≠ recorded specialist approval |
| Implementation / C5 | **Unauthorized** |

The accountant recording block in `E2C4-NO-LOSS-TRANSFORMATION-ACCOUNTANT-POLICY-DECISION-2026-12-20.md` remains **pending** for D5, residual, account mapping, D9, first-slice bounds, reversal/containment, and witness matrix.

---

## 10. Accepted baselines preserved

| Baseline | Exact ref |
| --- | --- |
| E2-B5 | engineering `e7ffd94…` |
| E2-C1 | `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe` |
| E2-C2 | `0d054fba7e4deb76fecb0a13e4b45ba61c02d638` |
| E2-C3 | `215943626209c6d624f2ee98d7c9bf4a1225faf1`; review `6429365878` |
| C4 design | reviewed HEAD `7dd34ffec12a55cc35df0e3166b552babdb9e700`; review `6429515607` |
| Integer Toman storage | preserved; Rial migration rejected |

Do not reopen accepted C1 / C2 / C3 / B5. Do not treat this docs tip as the reviewed design HEAD. Do not recursively pin documentation CI.

---

## 11. Requirement traceability

| ID | InitialStatus | This recording | Product / package claim |
| --- | --- | --- | --- |
| **MLT-03** | PLANNED | Partial owner-transmitted feedback recorded | **Not closed**; unimplemented |
| **TX-15** | PLANNED | Inventory adjust / melt / shortage still unimplemented; loss path blocked | **Not closed**; unimplemented |
| MLT-02 | PARTIAL | Coordination only | Remains **PARTIAL** |
| MLT-04 | PARTIAL | Coordination only; 750-equivalent remains display coordination | Remains **PARTIAL** |
| ACC-14 | BASELINE | Display conversion without silent identity change preserved | Unchanged |
| ACC-15 | BASELINE | Distinct `gold:<F>` WAC pools preserved; homogeneous merge not approved | Unchanged |
| ACC-16 | PARTIAL | No new sale COGS path | Unchanged |
| ACC-17 | BASELINE | Aggregate carrying / residual coordination unchanged | Unchanged |
| ACC-20 | DECISION | Specialist approval still required | **Open** |
| ACC-21 | DECISION | No statutory claim | **Open** |

---

## 12. Governance

- Docs-only. No Flutter, engine, schema, PocketBase, workflow, or production changes.
- No merge of Draft #210 or Draft #211.
- Reviewed C4 design HEAD remains `7dd34ffec12a55cc35df0e3166b552babdb9e700`.
- Actual CI on stacked Draft #211 remains GitGuardian-only unless later checks actually run. Workflows not modified. Not a five-check pass.
- Do not recursively pin documentation CI.
- Do not treat this recording as independently authenticated specialist approval or policy activation.
- Later owner path confirmation `7895609274` authorized a separate DEV policy amendment. Review `6432855199` marked `v0.1` **NOT ACCEPTED**. Review `6432882886` accepted `v0.2` at DEV/LAB policy-governance scope only. This recording is not specialist approval.

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**

This recording remains partial owner-transmitted feedback, not authenticated specialist approval. C5 implementation remains unauthorized.
