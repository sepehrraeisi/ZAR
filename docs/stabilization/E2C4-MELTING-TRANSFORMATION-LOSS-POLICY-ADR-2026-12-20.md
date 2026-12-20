# E2-C4 — Melting, Fineness Transformation & Verified Loss

**Document type:** Accounting **Policy ADR** + technical design contract (proposal).  
**Package status:** **E2-C4 — POLICY DESIGN PROPOSED — NOT ACCEPTED — PENDING INDEPENDENT DESIGN REVIEW AND OWNER/ACCOUNTANT POLICY APPROVAL**  
**Owner authorization (2026-12-20):** **POLICY DESIGN ONLY**. Implementation is **NOT AUTHORIZED**.  
**Not:** product acceptance; financial-policy activation; Flutter / engine / schema / PocketBase / production change; merge; C5; self-acceptance; statutory / tax / accounting-standard compliance claim.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **MLT-03**, **TX-15**.  
**Coordination only (do not close):** **MLT-02**, **MLT-04**, **ACC-14**, **ACC-15**, **ACC-16**, **ACC-17**, **ACC-20**, **ACC-21**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Authoritative baseline

| Role | Exact SHA / ref |
| --- | --- |
| Accepted E2-C design | `2acd182a71ca0fa5a2e110e94428639b17f6e9e8` — `E2C-MELTED-GOLD-DESIGN-CONTRACT-2026-12-18.md` §§4, 8, 9, F8 |
| Frozen E2-C1 engineering | `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe` |
| Frozen E2-C2 engineering | `0d054fba7e4deb76fecb0a13e4b45ba61c02d638` |
| **Accepted E2-C3 engineering (frozen)** | **`215943626209c6d624f2ee98d7c9bf4a1225faf1`** |
| C3 independent acceptance review | `6429365878` |
| C3 CI-verified documentation boundary | `9ef83621d3ef023b005033e50948c963b5ac8088` |
| **C3 acceptance closure (this branch base)** | **`bfecdd7fd27152800cdbcc3e3886f2960556e188`** |
| C3 Draft PR | [#210](https://github.com/sepehrraeisi/ZAR/pull/210) — Draft/unmerged; **do not merge** |
| Design branch | `feature/e2c4-melting-transformation-loss-policy-design` from `bfecdd7…` |
| Design Draft PR | [#211](https://github.com/sepehrraeisi/ZAR/pull/211) — Draft/unmerged |
| Design Draft PR base | `feature/e2c3-melted-purchase-sale-lot-binding` |
| Observed CI on proposal HEAD `4fa4ae21c737a136a3ff3539a20348dadeb9fb45` | GitGuardian **pass**; Phase A2 / Supply / secrets-scan / SBOM **not triggered** (base allowlist; workflows **not** modified) |

Do **not** reopen accepted C1 / C2 / C3 packages, accepted E1 engines, T02/T04, or F8 mass oracles. Do **not** treat C3 docs tip `bfecdd7…` as the C3 engineering freeze.

---

## 2. Decision matrix (proposal — nothing selected)

| ID | Decision | Proposed stance | Who must decide | Status |
| --- | --- | --- | --- | --- |
| D1 | Five operation kinds remain distinct | Display-only / assay / physical transform / verified loss / processing expense are **separate** types | Owner + independent design review | **Proposed** |
| D2 | Display-only never posts | Zero events, journals, movements, outbox | Design (preserve ACC-14 / F8) | **Proposed invariant** |
| D3 | Assay mismatch ≠ physical loss | Unresolved mismatch stays provenance; no auto transform / loss / COGS release | Owner + design review | **Proposed** |
| D4 | Pure-gold conservation identity | `pureGrams = alloyGrams × fineness / 1000` exact rational | Preserve accepted math | **Proposed invariant** |
| D5 | No-loss cost transfer | Transfer **allocated source-pool WAC carrying** to destination pool; total carrying unchanged | Owner/accountant to confirm before impl | **Proposed DEV alternative — not approved** |
| D6 | Verified-loss financial treatment | Alternatives **A expense**, **B capitalize**, **C other approved** | **Owner + specialist accountant** | **POLICY-BLOCKED — not selected** |
| D7 | Normal vs abnormal loss; unexplained shortage | Explicit classification + approval; unsupported remains blocked | Owner/accountant | **Open** |
| D8 | Processing charges | Separate expense event; do **not** silently capitalize into dest carrying unless later approved | Owner/accountant | **Proposed default: separate; capitalization POLICY-BLOCKED** |
| D9 | Physical precision | Reject quantities whose exact rational is not finitely representable at an **explicitly approved** physical scale; never classify rounding residue as loss | Owner + design review | **Proposed fail-closed** |
| D10 | First impl bound (when later authorized) | Owned stock; one explicit source lot; destination **child** lot; same cashbox | Owner impl auth (separate) | **Proposed bound** |
| D11 | Unsupported C4 sync | Hold C4 events and dependents **pre-transport** until separately authorized C4/C5 sync | Preserve C3-R4b/R4c + B5 | **Proposed** |
| D12 | Policy ID/version | Immutable `policyId` + version + approver provenance on every loss/transform that needs policy | ACC-20 | **Proposed** |

**This ADR does not activate D5–D8.** Those remain proposals until owner/accountant approval recorded in a later decision.

---

## 3. Proposed scope and non-goals

### 3.1 In scope for this design

- Explicit operation taxonomy and effects.
- Exact pure-gold math and F8 oracle preservation.
- Financial **alternatives** for no-loss transfer and verified loss (not selection).
- Canonical-engine + workspace-wide WAC integration design.
- Lot lineage / audit / recognition rules.
- Integrity, fail-closed, reversal, restore, and sync-containment **prospective** requirements.
- Deterministic **design-level** witness matrix (not executed).

### 3.2 First implementation bound (proposal only; still unauthorized)

When a later package is separately authorized:

- `ownership=owned` only.
- Explicit `sourceLotId` with C3 authoritative remaining.
- Destination **child** lot (`derivedFromLotId` / `originalLotId`) at destination `gold:<F>`.
- Same `cashboxId` (no partial cashbox transfer).
- One workspace; existing homogeneous WAC pools keyed by `(workspaceId, gold:<F>)`.

### 3.3 Deferred / blocked (must remain fail-closed)

- Unresolved assay mismatch used as if it were a completed identity change.
- Custody / consignment transformation.
- Multi-source melt (several lots into one dest) without a later authorized allocation rule.
- Partial cashbox transfer of a transforming lot.
- Manufactured ↔ melted reclass.
- Formal FX / inflation / NRV (**ACC-21**).
- Display-only conversion posted as physical movement.
- Automatic loss from scale-12 display residue.
- C5 UI/reporting, PB C3/C4 binding persistence, F9 executable recovery.
- RPT-14, GATE-06, E3 shared industry config.

---

## 4. Mandatory operation distinctions

| Kind | What it is | Physical movement | Financial / WAC | Assay / provenance | Outbox |
| --- | --- | ---: | --- | --- | --- |
| **1. Display-only normalization** | Show equivalent grams at a reference fineness (750 or other) | **0** | **0** | Unchanged | **0** |
| **2. Assay observation or correction** | Record pending/confirmed/rejected/superseded assay | **0** | **0**; historical posts unchanged | Append-only | **0** for assay-only |
| **3. Actual physical transformation** | Melt / refine / recast that changes economic identity and recorded alloy | Source − / dest + | No-loss: cost **transfer** (D5 proposal) | New dest assay may be recorded; does not rewrite source history | **+1** per accepted event (when impl authorized) |
| **4. Verified physical loss** | Weighed pure-metal decrease with evidence | Source consumed; dest recorded; loss grams recorded | **POLICY-BLOCKED** A/B/C | Evidence refs required | **+1** if accepted |
| **5. Processing expenses** | Cash/AP payment to melter, lab, transport | **0** inventory qty | Separate expense (proposed); not silent dest capitalization | Optional evidence | **+1** if accepted |

**Hard:** Assay mismatch must **not** automatically become physical loss. Display normalization must **never** generate financial or physical movements.

Iranian market labels (research only; not new IDs): ذوب، تبدیل عیار، کسری، ری‌گیری / جواب ری‌گیری، انگ. Terminology does not change accounting distinctions.

---

## 5. Physical accounting — exact pure-gold conservation

### 5.1 Identity

\[
\mathrm{pureGrams} = \frac{\mathrm{alloyGrams} \times \mathrm{fineness}}{1000}
\]

Compare **exact rationals**. Do **not** use binary floating-point. Existing helpers `ZarExactMoneyAndMetal.pureGoldGrams` / `equivalentFinenessGrams` divide at **scale-12 half-up** for **display / calc**. That rounding is **not** a physical movement quantity.

Fineness keys remain the accepted C design canonical form (`gold:740`, `gold:750`, `gold:1000`, …). Unknown / `gold:unknown` / out-of-range fineness → reject.

### 5.2 Accepted F8 oracles (preserved; design-level)

| Oracle | Alloy / pure | Movements / journals / events / outbox |
| --- | --- | --- |
| **Display-only** | 100 g @ 740 → pure **74**; displayed equiv @ 750 **`98.666666666667`** | **0 / 0 / 0 / 0**. Must not become dest physical qty |
| **Exact no-loss transformation** | **75** g @ 740 → **74** g @ 750; pure **55.5** both sides | When later authorized: 1 event; source −75; dest +74 |
| **Verified physical loss** | 100 g @ 740 (pure **74**) → 98 g @ 750 (pure **73.5**); pure loss **0.5** | Physical + pure recorded; **financial** treatment not approved |

Distinguish four quantities:

1. **Exact rational conservation** (pure in vs pure out).
2. **Display rounding** (scale-12 equivalent).
3. **Actual alloy-weight change** (weighed input vs weighed output).
4. **Genuine pure-metal loss** (pure_in − pure_out > 0, with evidence).

Never silently classify (2) as (4).

### 5.3 No-loss vs loss classification (proposed)

Given recorded source alloy \(A_s\), source fineness \(F_s\), dest alloy \(A_d\), dest fineness \(F_d\):

\[
P_s = A_s F_s / 1000,\quad P_d = A_d F_d / 1000
\]

| Relation | Classification |
| --- | --- |
| \(P_s = P_d\) exactly | **No-loss transformation** (kind 3) |
| \(P_d < P_s\) **and** verified evidence + approved loss policy | **Verified physical loss** (kind 4) |
| \(P_d < P_s\) **without** evidence or **without** approved policy | **Reject** (unexplained shortage / missing policy) |
| \(P_d > P_s\) | **Reject** (pure-metal gain is not a C4 transform) |
| Dest qty copied from scale-12 display equivalent | **Reject** as physical dest unless independently weighed **and** exact rationals classify as above |

Assay observation that dest/source fineness **differs from declared** does **not** rewrite \(F_s\)/\(F_d\) on posted identity. Unresolved mismatch remains C1/C3 fail-closed (fresh sale COGS blocked on that lot) until an explicit later authorized path.

### 5.4 Nonrepresentable physical quantities (proposed precision policy)

**Proposed fail-closed rule (D9):**

- Store alloy grams as `ZarExactDecimal` strings (no float).
- Compute \(P_s\) and \(P_d\) as exact rationals (integer arithmetic on unscaled values).
- If the **caller-supplied** dest alloy is not equal to the exact no-loss dest \(A_s F_s / F_d\), do **not** auto-round it into a no-loss transform.
- If \(A_s F_s / F_d\) is **not** a terminating decimal at an **owner-approved physical scale** \(S\) (proposal: require exact equality at the stored scale; **S is not yet approved**), **reject** the no-loss path. The operator must supply an independently weighed dest quantity; any pure difference is then either rejected or classified as verified loss **only** under an approved D6 policy.
- Scale-12 display of a non-terminating equivalent (F8 `98.666666666667`) is allowed **only** as labeled display.

Example of non-terminating no-loss dest: **1** g @ **740** → dest @ **750** exact alloy \(740/750 = 74/75\) g, which is a repeating decimal. **Reject** auto dest fill. Do **not** post `0.986666666667` as physical dest and call the residue loss.

---

## 6. Financial policy alternatives (not approved oracles)

All Toman amounts are integer. Carrying allocation uses existing workspace-wide WAC (`ZarMovingWeightedAverage.allocateCogs`): integer division; **full depletion consumes residual carrying** so no silent leftover value.

**Forbidden substitutes for pooled WAC:** market quote, today’s gold price, historical lot acquisition price, per-lot WAC, per-cashbox WAC.

Shared GL: both fineness pools post through system role `inventory_gold`. Subledger identity remains `gold:<F>`. A no-loss transfer must leave **total** `inventory_gold` carrying **unchanged**.

### 6.1 No-loss conversion — proposed DEV alternative (D5)

Transfer allocated source-pool WAC carrying into the destination pool. No artificial revenue, COGS, cash, AP or AR.

**Illustrative deterministic fixture (proposal; not an approved accounting oracle):**

| Item | Value |
| --- | --- |
| Source pool before | 150 g @ 740; carrying **1,500,000,000** Toman; WAC **10,000,000**/g alloy |
| Transform | 75 g @ 740 → 74 g @ 750; pure **55.5** both sides |
| Allocated source carrying | \(1{,}500{,}000{,}000 \times 75 / 150 =\) **750,000,000** |
| Existing destination | 26 g @ 750; carrying **260,000,000** |
| Expected source remaining | **75** g / **750,000,000** |
| Expected destination | **100** g / **1,010,000,000** |
| Destination WAC (derived display) | \(1{,}010{,}000{,}000 / 100 =\) **10,100,000** Toman/g |
| Total carrying | **1,760,000,000** unchanged |
| P&L / cash / AP / AR | **none** |

Proposed journals (when later authorized): balanced `inventory_gold` transfer lines that **net to zero** on the shared GL (Dr dest carrying / Cr source carrying for the same Toman amount), plus two canonical quantity movements and C3 lot deltas. Exact journal line shape is an implementation detail for a future authorized slice; net GL zero is the invariant.

### 6.2 Verified loss — compare alternatives (D6) — POLICY-BLOCKED

Same F8 mass: 100 g @ 740 (pure 74) → 98 g @ 750 (pure 73.5); pure loss **0.5**.  
Illustrative source carrying **740,000,000** Toman (WAC **7,400,000**/g alloy).  
Proportional **pure** allocation: \(740{,}000{,}000 \times 0.5 / 74 =\) **5,000,000** exactly.

| Alternative | Loss recognition | Recovered dest inventory | Notes |
| --- | --- | --- | --- |
| **A. Expense verified loss at allocated source carrying** | Expense **5,000,000**; Cr `inventory_gold` **5,000,000** | **735,000,000** on 98 g | Expense account role **not** chosen here |
| **B. Capitalize allocated cost into recovered inventory** | **0** expense (if policy permits) | **740,000,000** on 98 g | Higher dest WAC; integer carrying preserved; derived WAC \(740{,}000{,}000/98\) is display-only |
| **C. Other explicitly approved treatment** | As approved in writing | As approved | Must name accounts, NRV interaction, and ACC-20 version |

**These A/B numbers are proposal-level alternatives, NOT approved accounting oracles. Do not select or activate a policy automatically.**

If proportional Toman is not integer, proposed DEV rule (not approved): floor like `allocateCogs`; residual stays with recovered inventory unless source pure is fully consumed (then residual follows the chosen A/B/C rule). Requires accountant confirmation.

### 6.3 Normal vs abnormal loss; unexplained shortage; scrap; charges; approval

| Topic | Proposed definition | First-slice stance |
| --- | --- | --- |
| **Verified loss** | Weighed \(P_d < P_s\) + actor + reason + assay/weight evidence + **approved** D6 policy | Required to post kind 4 |
| **Unexplained shortage** | Count/weight difference without transformation evidence | **POLICY-BLOCKED**; do not auto-post as melt loss |
| **Normal / processing loss** | Expected melt shrink within a future approved tolerance | **No auto tolerance**; blocked until owner/accountant define |
| **Abnormal loss** | Theft, accident, unexplained, or beyond tolerance | Separate classification; approval required; **blocked** until defined |
| **Recovered scrap** | Dest child lot for recovered metal at dest fineness | Same dest movement as recovered inventory; scrap **sale** is a later sale, not this event |
| **Processing charges** | Melter/lab fees | **Separate** expense event (kind 5); not silently added to dest carrying |
| **Approval** | Loss and any capitalization require authorized actor + reason + evidence + policy ID/version | Missing any → reject |

No claim of statutory, tax, or accounting-standard compliance without specialist approval (**ACC-20 / ACC-21**).

---

## 7. Canonical engine and lot authority

### 7.1 Engine invariants

- One canonical accounting engine and one inventory/GL. **No** parallel inventory or accounting ledger.
- Workspace-wide WAC pools per `gold:<F>`. **No** per-lot or per-cashbox WAC.
- Source movement, destination movement, and lot remaining must reconcile exactly with pool quantities.
- C1 observational provenance remains **non-authoritative**. C3 movement-bound remaining remains **authoritative**. Do not sum C1 grams into inventory.
- Manufactured `mgold:*` identities are out of this melted transform path.

Conservation (owned, asset K):

`sum(C3 remaining owned on K) + disclosedLegacyUnattributed(K) = owned inventory(K)`.

A C4 event that consumes source lot remaining must decrease C3 remaining by the source alloy grams and create/increase dest child remaining by dest alloy grams. Negative remaining → reject.

### 7.2 Proposed event shape (prospective; no schema change in this phase)

This design phase **does not** change accepted schema or executable interfaces.

When later authorized, a single atomic accept should persist:

- `commandId` / fingerprint; `effectiveAt` / `createdAt` / `actorId`; `reason`.
- `sourceLotId`, `sourceAlloyGrams`, `sourceFineness`, `sourceCashboxId`.
- `destLotId` (child), `destAlloyGrams`, `destFineness`, same cashbox.
- Pure in / pure out / pure loss (exact rational strings or reduced fractions).
- `kind`: `physicalTransformation` \| `verifiedPhysicalLoss` (names prospective).
- `policyId` / `policyVersion` / approval provenance when kind 4 or any POLICY path.
- Evidence refs: weight ticket, assay ids (observational; do not rewrite).
- Source and dest movement ids bound to the same accounting event.

Display-only and assay-only paths **must not** create this event.

### 7.3 Correction / reversal (prospective)

- Authorized reversal is a new correcting event; historical transform/loss rows stay immutable.
- **Reject reversal** when dest remaining is insufficient because downstream consumption (sale delivery, further transform, partial allocation) makes restoration unsafe.
- **Reject reversal** when source lot/pool cannot accept restored grams without breaking conservation or period lock.
- Reversal of no-loss transfer restores source remaining and source carrying by the original allocated Toman; dest remaining/carrying decrease by the original dest grams / transferred Toman. If dest WAC pool has since mixed with later acquisitions, dest carrying restore uses the **original transferred carrying**, not a recomputed market value — if dest remaining < original dest grams, reject.
- Reversal of verified loss follows the **same approved D6 policy version** recorded on the original event. Do not revalue at current quote.

---

## 8. Integrity and safety contract (prospective)

| Control | Prospective requirement |
| --- | --- |
| Industry eligibility | Melted-capable workspace; exact `gold:<F>` identity; E2-A eligibility preserved |
| Actor / reason / evidence | Required on kinds 3–5; assay evidence does not itself post finance |
| Policy provenance | Immutable policy ID/version + approver; ACC-20; no silent historical rewrite |
| Exact decimal / money | No float; integer Toman; exact rationals for pure gold |
| Atomic posting | Event + journals + qty movements + C3 lot deltas + outbox in one durable transaction; reject ⇒ no effects |
| Period lock / replay | Locked period rejects fresh post; identical replay is idempotent **+0** |
| Changed-payload conflict | Same command id, different fingerprint → reject; no partial apply |
| Restart / backup / restore | C1 provenance + C3 remaining + policy provenance reload; fail-closed on stripped C4 evidence once C4 schema exists (schema **not** changed now) |
| Availability / capacity | Source remaining ≥ consume; dest lot identity unused or explicit child create; insufficient source → reject |
| Fail-closed | Missing cost, missing provenance, invalid ownership, unresolved assay mismatch, unresolved D6 policy, custody, multi-source, partial cashbox transfer |
| Pre-transport containment | Until C4 sync is separately authorized: classify C4 events **before** remap and HTTP POST; hold pending/provisional; hold dependent settlements whose durable lineage opens from a held C4 event (same pattern as accepted C3-R4b/R4c). Preserve B5 D/B/H2. **No C5 implementation.** |

Accepted C3 containment remains in force for C3-bound events. C4 design must not weaken it.

---

## 9. Proposed acceptance witnesses (design-level — not executed)

All rows are **design oracles**. They are **not** implementation evidence. POLICY-BLOCKED rows are **not** approved financial oracles.

Common opening unless noted: owned source lot `L740` remaining **150** g `gold:740`; pool 150 g / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000**; cashbox `CB1`; ownership owned.

| ID | Witness | Expected (design) |
| --- | --- | --- |
| W1 | Display-only 100 g @ 740 → equiv @ 750 | Pure **74**; display **`98.666666666667`**; events **0**; journals **0**; movements **0**; outbox **0**; lot remaining unchanged |
| W2 | Exact no-loss 75 g @ 740 → 74 g @ 750 with existing dest pool | Pure **55.5** both; source **75** / **750,000,000**; dest **100** / **1,010,000,000**; total carrying unchanged; cash/AP/AR/P&L **0**; 1 event; outbox **+1** (when impl authorized) |
| W3 | Fractional no-loss 37.5 g @ 740 → **37** g @ 750 | Pure **27.75** both (`37.5×740/1000=27.75`; `37×750/1000=27.75`); allocated carrying \(1{,}500{,}000{,}000 \times 37.5 / 150 =\) **375,000,000**; source rem **112.5** / **1,125,000,000** |
| W4 | Full depletion: transform all **150** g @ 740 → **148** g @ 750 | Pure **111** both; source **0** / **0** (residual carrying fully transferred **1,500,000,000**); dest **174** g / **1,760,000,000** if dest opened at 26 / 260,000,000 |
| W5-A | Verified loss F8 mass; carrying **740,000,000**; alternative A | Pure loss **0.5**; expense **5,000,000**; recovered **735,000,000**. **Not approved** |
| W5-B | Same mass; alternative B | Recovered inventory **740,000,000**; expense **0**. **Not approved** |
| W5-C | Same mass; no D6 policy recorded | **Reject**; events **0**; pools unchanged |
| W6 | Missing policy on verified loss | **Reject**; fail-closed |
| W7 | Denied actor permission | **Reject**; no lot delta |
| W8 | Source allocation 76 g from 75 g lot remaining | **Reject** excessive source |
| W9 | Unknown / incompatible fineness (`gold:unknown`, `740` vs dest `gold:unknown`) | **Reject** |
| W10 | Assay mismatch 750 declared vs 740 confirmed; no transform command | Provenance append-only; **0** movements; fresh sale COGS on that lot **blocked** (accepted C rule); **not** auto loss |
| W11 | Display dest `98.666666666667` used as physical dest for 100 g @ 740 no-loss | **Reject** (display ≠ weighed exact dest; 100 g @ 740 exact no-loss dest @ 750 is \(74\times1000/750\), display-rounded) |
| W12 | Duplicate identical request | Idempotent replay; **+0** events / movements / outbox |
| W13 | Same command id, changed dest grams | Conflict **reject**; original unchanged |
| W14 | Atomic rollback (inject failure after source delta, before dest) | No remaining change; no journal; no outbox |
| W15 | SQLite reopen / backup restore after accepted transform | Same remaining, carrying, lineage; replay **+0** |
| W16 | Sync containment: accepted local C4 event before authorized sync | **Zero** HTTP POST; pending/provisional retained; independent non-C4 posts may proceed (B5 preserved) |
| W17 | Dependent settlement whose durable obligation opens from held C4 event | Held pre-transport (R4c pattern) |
| W18 | Reversal with **no** dest consumption | Restore source remaining/carrying; dest child remaining → 0; total carrying restored |
| W19 | Reversal **after** dest sale consumption | **Reject** unsafe restore |
| W20 | Nonrepresentable auto dest: 1 g @ 740 → dest @ 750 filled from scale-12 | **Reject** |
| W21 | Custody lot transform | **Reject** |
| W22 | Two source lots melted together | **Reject** (deferred multi-source) |
| W23 | Processing fee paid in cash | Separate expense; dest carrying **unchanged** by the fee (proposed); kind 3 carrying still D5 if transform posted separately |
| W24 | Pure-metal gain \(P_d > P_s\) | **Reject** |

---

## 10. Implementation prerequisites (all unmet; implementation unauthorized)

1. Independent design review of this ADR.
2. Owner **and** specialist accountant recorded decision on **D6** (A / B / C) and on D7/D8.
3. Owner-approved physical precision scale **S** (D9), or explicit reject-only rule.
4. Separate **implementation** authorization (this document is not that authorization).
5. Versioned policy object extending ACC-20 (no silent default activation).
6. Prospective schema/event names reviewed; **this phase changes no schema**.
7. Executable witnesses implementing §9 after impl auth — design rows above do not count.
8. Sync authorization separate from local posting; until then D11 containment.
9. C5, GATE-06, RPT-14, E3 remain separately gated.

---

## 11. Requirement traceability

| ID | InitialStatus | This ADR | Product / package claim |
| --- | --- | --- | --- |
| **MLT-03** | PLANNED | Transformation/shortage **policy design proposed** | **Not closed**; still unimplemented |
| **TX-15** | PLANNED | Inventory adjust / melt / shortage **policy design proposed** | **Not closed**; still unimplemented |
| MLT-02 | PARTIAL | Coordination: fineness identity + assay vs transform | Remains **PARTIAL** |
| MLT-04 | PARTIAL | Coordination: WAC preserved; gold-weight profit still open | Remains **PARTIAL** |
| ACC-14 | BASELINE | Display conversion preserved; no silent identity change | Unchanged |
| ACC-15 | BASELINE | Workspace WAC transfer proposal | Lab/DEV only if later implemented |
| ACC-16 | PARTIAL | No new sale COGS path in this design | Unchanged |
| ACC-17 | BASELINE | Integer residual-on-full-depletion coordination | Unchanged |
| ACC-20 | DECISION | Policy version + specialist approval required | **Open** |
| ACC-21 | DECISION | No statutory/FX/NRV claim | **Open** |

---

## 12. Open owner / accountant decisions

1. Select verified-loss treatment **A**, **B**, or written **C**.
2. Define normal vs abnormal loss and any numeric tolerance (or keep blocked).
3. Define unexplained shortage vs TX-15 adjustment (separate from melt).
4. Confirm processing charges stay separate vs later capitalization.
5. Approve physical decimal scale / reject-only rule for nonrepresentable dest grams.
6. Name expense / recovery accounts if A or C is chosen.
7. Approve first-slice bound (owned, one source lot, child dest, same cashbox).
8. Later: independent design acceptance of this ADR; later still: implementation authorization.

---

## 13. Governance

- Docs-only. No Flutter, engine, schema, PocketBase, workflow, or production changes.
- No merge of Draft #210 or the C4 design Draft.
- No recursive CI pin of documentation tips.
- Workflows are **not** modified to manufacture green design CI. Stacked PR base is `feature/e2c3-melted-purchase-sale-lot-binding`, which is **not** on the current Phase A2 / Supply Chain `pull_request.branches` allowlist; actual check status must be reported honestly.
- No self-acceptance.

**STOP: E2-C4 — POLICY DESIGN PROPOSED — NOT ACCEPTED — PENDING INDEPENDENT DESIGN REVIEW AND OWNER/ACCOUNTANT POLICY APPROVAL.**

Implementation remains unauthorized.
