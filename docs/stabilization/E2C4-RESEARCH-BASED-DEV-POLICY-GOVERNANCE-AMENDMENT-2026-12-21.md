# E2-C4 — Research-based DEV policy governance amendment

**Document type:** Versioned **docs-only** policy-governance amendment.  
**Policy ID / version:** `C4-NOLOSS-DEV-GOV-v0.1`  
**Amendment status:** **PROPOSED — PENDING INDEPENDENT POLICY-GOVERNANCE AMENDMENT REVIEW**  
**Package status:** **E2-C4 — OWNER CONFIRMED RESEARCH-BASED DEV POLICY PATH — PENDING INDEPENDENT POLICY-GOVERNANCE AMENDMENT REVIEW**  
**Date:** 2026-12-21  
**Primary Requirement IDs:** **MLT-03**, **TX-15** (remain **PLANNED / unimplemented**).  
**Coordination only (do not close):** **MLT-02**, **MLT-04**, **ACC-14**, **ACC-15**, **ACC-16**, **ACC-17**, **ACC-20**, **ACC-21**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).  
**ECC:** FALLBACK.

**This document does not:** activate financial policy; record authenticated accountant approval; claim commercial, statutory, tax, or IFRS/Iranian-standard compliance; authorize implementation; change Flutter, engine, schema, PocketBase, workflows, merge, C5, or production.

---

## 1. Authority, provenance, and three distinct gates

| Gate | Disposition |
| --- | --- |
| Independent C4 design acceptance | Recorded. Review `6429515607` on reviewed design HEAD `7dd34ffec12a55cc35df0e3166b552babdb9e700`. Design acceptance ≠ policy activation. |
| Owner candidate **scope** confirmation | Comment [`7884664291`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7884664291). |
| Partial owner-transmitted accountant feedback | Comment [`7895483482`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895483482). **Not** authenticated specialist approval. Recording: `E2C4-ACCOUNTANT-FEEDBACK-AND-RESEARCH-RECONCILIATION-2026-12-21.md`. |
| Owner confirmation of research-based DEV policy path | Comment [`7895609274`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895609274) (`sepehrraeisi`, `author_association: OWNER`, `2026-12-20T22:15:15Z`). Owner replied «بله، تأیید می‌کنم.» |
| Independent review of **this** amendment | **Pending**. Required before any later implementation authorization. |
| Authenticated accountant approval | **Not recorded. Do not fabricate.** Specialist review remains required for commercial / production use. |
| Implementation / C5 / merge / production | **Unauthorized**. |

Owner comment `7895609274` authorizes preparation of this **docs-only, versioned** amendment for independent review. It requires documentation and independent review **before** any separate implementation authorization. It does **not** activate D5/D9, does **not** implement C4, and does **not** convert partial accountant feedback into specialist sign-off.

**Classification of this amendment:** research-backed, owner-authorized **DEV / lab** policy proposal. It is not authenticated accountant approval and not commercial / statutory readiness.

Reviewed technical design HEAD remains `7dd34ffec12a55cc35df0e3166b552babdb9e700`. Pre-amendment docs tip is `0ad74e493ff5d0f780fc05b13789b0811f488981`. Later docs tips are **not** the reviewed design HEAD.

---

## 2. Binding owner constraints (unchanged)

From comments `7895483482` and `7895609274`:

- Preserve **integer Toman** storage and calculations.
- Toman-to-Rial migration is **permanently rejected**. No monetary scaling, currency migration, schema migration, historical amount rewrite, or API / wire-contract change.
- Preserve native weight, actual fineness, assay provenance, lot identity, and distinct `gold:<F>` economic WAC pools.
- 750-equivalent normalization is **reporting only**: no accounting event, no physical movement, no identity rewrite.
- Consider only **actual no-loss physical transformation** under the bounded C4 ADR and this research-supported DEV policy.
- D6 / D7 / D8, C5, PocketBase C4 sync, production, and merge remain blocked.

Existing `1 TOMAN = 10 IRR` remains a display/export helper only.

---

## 3. Research basis and explicit limitations

Cited sources support **general** inventory-cost, fine-content, transferred-cost, and policy-governance principles. They do **not** mandate Titan account codes, integer Toman floor division, `gold:<F>` pool architecture, or a named physical scale \(S\). Those are **project DEV decisions** proposed here for independent review.

| Source | Verified content | Limitation for this amendment |
| --- | --- | --- |
| [IFRS IAS 2 official page](https://www.ifrs.org/issued-standards/list-of-standards/ias-2-inventories/) | Inventories at lower of cost and NRV. Cost includes purchase, conversion, and bringing-to-condition costs. Specific identification for non-interchangeable items; FIFO or WAC for ordinarily interchangeable items. Sold inventory carrying is recognized as expense when related revenue is recognized. | Does not authorize collapsing distinct fineness identities. Does not prescribe `gold:<F>` pools, Toman, or C4 journals. NRV remains **ACC-21** and is out of this slice. |
| [FAR Online IAS 2](https://www.faronline.se/dokument/ifrs-english/ias/ias0002_eng/) paras 9, 16, 23–27, 38 | Cost / NRV; abnormal waste excluded; specific identification vs FIFO/WAC; same formula for similar nature and use; different nature or use may justify different formulas; COGS is previously capitalized inventory cost. | Republished IFRS text. Not an Iranian statutory adoption opinion. |
| [IFRS IAS 8 official page](https://www.ifrs.org/issued-standards/list-of-standards/ias-8-basis-of-preparation-of-financial-statements/) | Accounting policies are the principles, bases, conventions, rules and practices applied. Policies for similar transactions are selected and applied consistently. Policy changes have criteria and retrospective application unless impracticable. | Supports **versioned, documented** policy governance. Does not approve this C4 proposal. Titan ACC-20 still requires specialist confirmation. |
| Iranian Standard 8 republished texts ([thdorsan](https://thdorsan.com/law-doc/%D8%A7%D8%B3%D8%AA%D8%A7%D9%86%D8%AF%D8%A7%D8%B1%D8%AF-%D8%AD%D8%B3%D8%A7%D8%A8%D8%AF%D8%A7%D8%B1%DB%8C-%D8%AD%D8%B3%D8%A7%D8%A8%D8%AF%D8%A7%D8%B1%DB%8C-%D9%85%D9%88%D8%AC%D9%88%D8%AF%DB%8C-%D9%85%D9%88%D8%A7%D8%AF-%DA%A9%D8%A7%D9%84%D8%A7-1393-04-12)) paras 6, 18(a), 24, 29 | Cost includes purchase / conversion / bringing-to-condition costs. Abnormal waste excluded from inventory cost. Weighted average = total cost / total quantity; moving or periodic. FIFO / specific identification / weighted average permitted. | Republished text, **not** Audit Organization original PDF. Does not define gold-fineness identity or D6 loss journals. D6 remains blocked. |
| [OpenStax Principles of Accounting, Vol. 2, §5.4](https://openstax.org/books/principles-managerial-accounting/pages/5-4-explain-and-compute-equivalent-units-and-total-cost-of-production-in-a-subsequent-processing-stage) | When units transfer to a subsequent process stage, accumulated cost transfers with them. Transferred-in cost is prior-department work. | Academic process-costing analogy. Does **not** authorize gold-fineness identity rewrite or skipping independent measurement. |
| Horngren / Datar / Rajan, *Cost Accounting* (process costing; transferred-in costs) | Transferred-in costs are previous-department costs carried forward with units. Weighted-average process costing assigns total cost / equivalent units. | Cited as academic literature. Unofficial web extracts were **not** used as publisher-authorized text. Same limitation as OpenStax: analogy only. |
| [LBMA Annex 3](https://www.lbma.org.uk/publications/the-code/annex-3-wholesale-precious-metals-spot-forward-and-deposits-in-precious-metals-basic-market-definitions) | Fine content = gross weight × fineness. Gross weight and fine content are distinct. | Industry measurement identity. Does not authorize silent rewrite of native grams or fineness into a 750 identity. |
| ACC-14 / Master Handoff §3.4 / C2–C3 engines | 100 g @ 740 → pure 74 g and 98.666… g equivalent 750; **no silent identity change**. Workspace WAC keyed by native `gold:<F>`. `allocateCogs` integer division; full depletion consumes residual carrying. | Accepted DEV engines, not product / statutory acceptance. |
| Iran market research | Melted workflows include معادل عیار ۷۵۰ **and** native weight / fineness / melt / shortage as distinct shop facts. | Terminology and workflow research. Not design or policy approval. |
| Partial accountant feedback `7895483482` | 750 is a common accounting reference; conversion to 750-equivalent does not change price or total amount; example 75 g → 74 g with amount constant. | Owner-transmitted; not authenticated specialist approval. Does not approve pooled-vs-distinct WAC, physical transformation, residual rounding, account mapping, or D9. |

**Research-supported conclusions used here (not compliance claims):**

- Cost remains with inventory until sale or approved derecognition.
- Weighted average applies inside a defined similar inventory class.
- Fine content is computed; native weight and fineness remain distinct facts.
- Accumulated carrying can transfer with a real process movement without creating artificial profit or loss.
- Accounting policies should be explicit, versioned, and consistently applied.

**Project DEV decisions proposed here (sources do not mandate them):**

- Integer Toman floor allocation and full-depletion residual.
- Distinct workspace-wide `gold:<F>` WAC pools.
- Existing `inventory_gold` / `acct-1400` / موجودی طلا mapping.
- D9 reject-only for nonrepresentable physical dest grams.
- First-slice operational bounds in §6.

---

## 4. Proposed DEV policy content (`C4-NOLOSS-DEV-GOV-v0.1`)

These rows are the **proposed** research-based DEV policy for independent review. They are **not activated**.

### 4.1 Operation distinctions (mandatory)

| Kind | Rule |
| --- | --- |
| Display-only 750-equivalent normalization | **No** accounting event, journal, movement, outbox, or identity rewrite. Native weight / fineness / lot remain. Amount unchanged. |
| Assay observation | Provenance only. Does not rewrite posted identity or create loss. |
| Actual no-loss physical transformation | Independently recorded source and dest alloy; exact pure-gold conservation; explicit event; allocated source carrying transferred; **no** artificial P&L, cash, AP, or AR. |
| Verified physical loss (D6) | **Blocked**. Pure decrease cannot post. |
| Shortage classification (D7) | **Blocked**. |
| Processing-fee posting (D8) | **Blocked**. |

Partial accountant feedback supports the display-normalization / amount-constancy example. It does **not** by itself approve physical transformation. Physical transformation is proposed here only as an owner-authorized research-based DEV path, still pending independent review.

### 4.2 D5 — pooled WAC carrying transfer (proposed DEV; unactivated)

- Cost comes from the existing workspace-wide WAC pool keyed by `(workspaceId, gold:<Fs>)`.
- Transfer the allocated source-pool carrying into destination pool `gold:<Fd>`.
- Total owned carrying across source + dest pools is **unchanged**.
- No artificial revenue, COGS, cash, AP, or AR.
- **Forbidden** cost sources: market quote, today’s gold price, historical lot acquisition price, per-lot WAC, per-cashbox WAC.
- Distinct pools remain. A homogeneous 750-equivalent pool is **rejected**.

**W2 numerical witness (design oracle; not executed):**

| Item | Value |
| --- | --- |
| Source pool before | 150 g @ 740; carrying **1,500,000,000** |
| Transform | 75 g @ 740 → 74 g @ 750; pure **55.5** both sides |
| Allocated source carrying | \(1{,}500{,}000{,}000 \times 75 / 150 =\) **750,000,000** |
| Existing destination | 26 g @ 750; carrying **260,000,000** |
| Source remaining | **75** g / **750,000,000** |
| Destination after | **100** g / **1,010,000,000** |
| Total carrying | **1,760,000,000** unchanged |
| P&L / cash / AP / AR | **none** |

### 4.3 Exact integer Toman allocation and full-depletion residual (proposed DEV; unactivated)

All amounts remain integer Toman. Aggregate carrying is authoritative. Never derive carrying from rounded `unitCostToman`.

For a partial take of quantity \(q\) from pool remaining quantity \(Q\) and carrying \(C\):

\[
\mathrm{allocated} = \lfloor C \times q / Q \rfloor
\]

using non-negative integer division at a common decimal scale, matching accepted `allocateCogs`. Residual \(C - \mathrm{allocated}\) stays on the source pool.

When the take **fully depletes** source quantity, allocated = **entire** remaining carrying. After that post: source quantity **0** and source carrying **0**.

Destination carrying increases by exactly the allocated (or residual-on-full-depletion) Toman.

**W4-R witness:** source **150** g / carrying **11**; transform **75** → **74**; allocated \(\lfloor 11 \times 75 / 150 \rfloor =\) **5**; source rem **75** / **6**. Then full depletion of remaining **75** transfers residual **6**; source **0** / **0**.

### 4.4 Account mapping (proposed DEV; unactivated)

Existing chart, unchanged by this amendment:

| Surface | Identity |
| --- | --- |
| Shared GL control | system role `inventory_gold` = `acct-1400` / code `1400` / name **موجودی طلا** |
| Melted subledger | economic key `gold:<F>` |
| Manufactured subledger | `mgold:*` (out of this melted path) |

Proposed no-loss journal shape:

| Leg | Role | Amount on W2 |
| --- | --- | ---: |
| Dr | dest subledger `gold:750` through `inventory_gold` / `acct-1400` | **750,000,000** |
| Cr | source subledger `gold:740` through `inventory_gold` / `acct-1400` | **750,000,000** |

Net shared `inventory_gold` GL: **0**. Sources do **not** mandate `acct-1400`. This mapping reuses the accepted engine chart.

### 4.5 D9 — exact pure-gold conservation and reject-only physical representability (proposed DEV; unactivated)

- Store alloy grams as exact decimal strings. No float.
- \(P = A \times F / 1000\), compared as exact rationals.
- No-loss classification requires \(P_s = P_d\) exactly, with strictly positive source/dest alloy and pure quantities.
- Caller-supplied dest alloy must equal the exact no-loss dest \(A_s F_s / F_d\). Do **not** auto-round dest qty into a no-loss transform.
- If \(A_s F_s / F_d\) is **not** a terminating decimal at the stored physical scale, **reject** the no-loss path. Named scale \(S\) is **not** proposed as an approved rounding substitute.
- Independently weighed dest that differs from exact no-loss dest is **not** classified as loss while D6 remains blocked; it is **Reject**.
- Scale-12 display of a non-terminating equivalent is labeled display only.

**Witnesses:**

| ID | Case | Expected |
| --- | --- | --- |
| W1 / F8 | Display-only 100 g @ 740 → equiv @ 750 | Pure **74**; display **`98.666666666667`**; events/journals/movements/outbox **0** |
| W2 | Exact no-loss 75 g @ 740 → 74 g @ 750 | Pure **55.5** both; dest physical **74** only if independently the exact no-loss dest |
| W20 | Auto dest 1 g @ 740 → dest @ 750 from scale-12 | Exact dest \(740/750 = 74/75\) g (repeating). Auto-fill **`0.986666666667`** → **Reject** |
| W11 | Display dest `98.666666666667` used as physical dest | **Reject** |

Never classify display/rounding residue as physical loss.

### 4.6 First-slice operational bounds (proposed; still unauthorized to implement)

| Bound | Rule |
| --- | --- |
| Ownership | `owned` only |
| Source | one explicit `sourceLotId` with C3 authoritative remaining ≥ consume |
| Destination | **child** lot at dest `gold:<Fd>` |
| Cashbox | same `cashboxId` |
| Identity | distinct keys: `gold:<Fs>` ≠ `gold:<Fd>` |
| Quantity | \(A_s > 0\), \(A_d > 0\), \(P_s > 0\), \(P_d > 0\) |
| Workspace | one workspace; melted-capable eligibility preserved |

Out of this slice: custody, multi-source melt, same-key recast, zero recovery, manufactured ↔ melted reclass.

### 4.7 Reversal integrity (C4-D-R1; preserved)

Authorized reversal is a new correcting event. Historical C4 rows stay immutable. Retroactive rewrite of later pooled COGS is forbidden in the first slice.

First-slice reversal is eligible only if **all** hold:

1. Dest **child** remaining equals original dest grams.
2. **No** subsequent cost-consuming effect on **either** affected pool (`gold:Fs` and `gold:Fd`), including unbound / legacy-unattributed sales.
3. Current dest carrying ≥ original transferred carrying; source restore is exact.
4. After restore: no zero quantity with nonzero carrying, no negative carrying, no negative quantity.
5. Period unlocked; original event not already reversed.
6. Reversal uses the **original** `policyId` / `policyVersion`. No quote revaluation.

**W19-P:** after W2, dest **100** / **1,010,000,000**. Sell all **26** g independent legacy `gold:750`: COGS **262,600,000**. Dest becomes **74** / **747,400,000**. Subtracting original **750,000,000** would leave **0** g / **−2,600,000**. **Reject** reversal.

**W18:** reversal with no later pool consumption restores pools; journal Dr source **750,000,000** / Cr dest **750,000,000**; outbox **+1**.

### 4.8 Pre-transport containment (C4-D-R2; preserved)

Until C4 sync is separately authorized, classify **before** remap and HTTP POST:

1. Hold C4 events themselves — **zero** POST.
2. Affected pools = source `gold:Fs` and dest `gold:Fd` of any held C4 event.
3. Hold later cost-dependent posts on those pools, **including** unbound dest sales without `lotId`.
4. Hold durable descendants of those held posts.
5. Independently eligible unrelated traffic still POSTs.

**W16-U:** after local W2 held, sell **1** g legacy `gold:750` with no `lotId`. Local COGS would be **10,100,000**. Server without C4 still sees **26** / **260,000,000** and would allocate **10,000,000**. Required: **zero** POST (hold) or deterministic local rejection.

Accepted C3-R4b/R4c and B5 containment remain in force.

---

## 5. Additional numerical witnesses (design oracles; not executed)

Common opening unless noted: owned source lot `L740` remaining **150** g `gold:740`; pool 150 g / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000**.

| ID | Witness | Expected |
| --- | --- | --- |
| W3 | Fractional no-loss 37.5 g @ 740 → **37** g @ 750 | Pure **27.75** both; allocated **375,000,000**; source rem **112.5** / **1,125,000,000**; dest **63** / **635,000,000**; total **1,760,000,000** |
| W4 | Full depletion: all **150** g @ 740 → **148** g @ 750 | Source **0** / **0**; dest **174** / **1,760,000,000**; journal Dr/Cr **1,500,000,000** |
| Distinct vs homogeneous COGS | Sale 10 g native `gold:740` after 100 g @ 740 / **1,000,000,000** and 100 g @ 750 / **1,200,000,000** | Distinct-pool COGS **100,000,000**. Homogeneous 750-equivalent floor COGS ≈ **109,261,744**. Homogeneous merge **rejected**. |
| Unit-cost drift | 100 g @ 740 carrying **1,000,000,000**; display equiv `98.666666666667` | Keep carrying **1,000,000,000**. Rounded unit rebuild drifts **14** Toman. |

Negative-row invariant: every Reject witness asserts no new event, movement, journal, outbox delta, lot-remaining delta, or policy-provenance write.

W5-A / W5-B / W23 remain **out** because D6 and D8 stay blocked.

---

## 6. Unapproved / blocked items

| Item | Status |
| --- | --- |
| Activation of `C4-NOLOSS-DEV-GOV-v0.1` | **Not activated**. Pending independent review of this amendment. |
| Authenticated accountant approval | **Not recorded**. Required before commercial / production use. |
| D6 verified-loss A/B/C | **Blocked** |
| D7 shortage classification | **Blocked** |
| D8 processing-fee posting | **Blocked** |
| Named physical scale \(S\) as a rounding substitute | **Not proposed**. D9 reject-only. |
| Homogeneous 750-equivalent WAC pool | **Rejected** |
| Toman-to-Rial migration | **Permanently rejected** |
| C5 / PB C4 sync / F9 | **Unauthorized** |
| Implementation | **Unauthorized** until independent amendment review **and** separate owner implementation authorization |
| ACC-20 / ACC-21 | **Open**. No statutory / tax / NRV / FX compliance claim. |
| MLT-03 / TX-15 | Remain **PLANNED / unimplemented** |

---

## 7. Accepted baselines preserved

| Baseline | Exact ref |
| --- | --- |
| E2-B5 | engineering `e7ffd94…` |
| E2-C1 | `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe` |
| E2-C2 | `0d054fba7e4deb76fecb0a13e4b45ba61c02d638` |
| E2-C3 | `215943626209c6d624f2ee98d7c9bf4a1225faf1`; review `6429365878` |
| C4 design | reviewed HEAD `7dd34ffec12a55cc35df0e3166b552babdb9e700`; review `6429515607`; C4-D-R1…R4 closed at design-contract level only |

Do not reopen accepted C1 / C2 / C3 / B5. Do not treat this docs tip as the reviewed design HEAD.

---

## 8. Requirement traceability

| ID | InitialStatus | This amendment | Product / package claim |
| --- | --- | --- | --- |
| **MLT-03** | PLANNED | Research-based DEV policy proposed; pending independent review | **Not closed**; unimplemented |
| **TX-15** | PLANNED | Melt / shortage still unimplemented; loss path blocked | **Not closed**; unimplemented |
| MLT-02 | PARTIAL | Coordination only | Remains **PARTIAL** |
| MLT-04 | PARTIAL | 750-equivalent remains display coordination | Remains **PARTIAL** |
| ACC-14 | BASELINE | Display conversion without silent identity change | Unchanged |
| ACC-15 | BASELINE | Distinct `gold:<F>` WAC pools preserved | Unchanged |
| ACC-16 | PARTIAL | No new sale COGS path | Unchanged |
| ACC-17 | BASELINE | Integer residual-on-full-depletion proposed | Unchanged |
| ACC-20 | DECISION | Versioned policy proposed; specialist commercial gate preserved | **Open** |
| ACC-21 | DECISION | No statutory claim | **Open** |

---

## 9. Governance

- Docs-only. No Flutter, engine, schema, PocketBase, workflow, or production changes.
- No merge of Draft #210 or Draft #211.
- Reviewed C4 design HEAD remains `7dd34ffec12a55cc35df0e3166b552babdb9e700`.
- This amendment is **proposed**, not independently reviewed, not activated, and not implementation authorization.
- Distinguish: owner-authorized research-based DEV policy ≠ authenticated accountant approval ≠ commercial / statutory compliance.
- Actual CI on stacked Draft #211 remains GitGuardian-only unless later checks actually run. Workflows not modified. Not a five-check pass.
- Do not recursively pin documentation CI.

**STOP: E2-C4 — OWNER CONFIRMED RESEARCH-BASED DEV POLICY PATH — PENDING INDEPENDENT POLICY-GOVERNANCE AMENDMENT REVIEW.**

Implementation remains unauthorized.
