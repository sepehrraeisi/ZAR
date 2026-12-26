# E2-C4 — Melting, Fineness Transformation & Verified Loss

**Document type:** Accounting **Policy ADR** + technical design contract.  
**Package status:** **E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** (later independent review `6446699074`; this ADR remains the design record).  
**Design-record note:** this ADR remains the accepted design contract. Isolated implementation acceptance is recorded separately and does not rewrite this ADR.  
**Owner authorization (2026-12-20):** **POLICY DESIGN ONLY**. Implementation is **NOT AUTHORIZED**.  
**Independent design acceptance review:** **`6429515607`** on exact reviewed design HEAD **`7dd34ffec12a55cc35df0e3166b552babdb9e700`**. Prior residual review `6429478791`. **C4-D-R1…R4 CLOSED at design-contract level only.**  
**Owner candidate scope confirmation:** Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7884664291`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7884664291). Confirms ADR §10.1 **for accountant review only**. **Not** D5/D9 activation.  
**Partial accountant feedback:** Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895483482`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895483482). Owner-transmitted verbatim Persian text is recorded in `docs/stabilization/E2C4-ACCOUNTANT-FEEDBACK-AND-RESEARCH-RECONCILIATION-2026-12-21.md`. **Not** independently authenticated specialist approval.  
**Owner research-based DEV policy path:** Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895609274`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895609274).  
**Independent review of proposed amendment `v0.1`:** review [`6432855199`](https://github.com/sepehrraeisi/ZAR/pull/211#pullrequestreview-6432855199) on exact reviewed amendment HEAD `8f1eee10f591cab8eb247d02b1a10df9d30f5825`. **NOT ACCEPTED.**  
**Independent residual review of `v0.2`:** review [`6432882886`](https://github.com/sepehrraeisi/ZAR/pull/211#pullrequestreview-6432882886) on exact reviewed amendment HEAD `e4a3ba9a67517baaedab6fce6bf9daeb8d95772b`. **ACCEPTED — DEV/LAB POLICY GOVERNANCE ONLY.** GOV-R1–R3 **CLOSED** at policy-governance design level only. Amendment: `docs/stabilization/E2C4-RESEARCH-BASED-DEV-POLICY-GOVERNANCE-AMENDMENT-2026-12-21.md`. **Not activated.**  
**No** D5/D9 activation is claimed. **D5 and D9 remain unactivated.** **D6/D7/D8 remain blocked.** Design acceptance ≠ owner candidate-scope confirmation ≠ owner-transmitted partial feedback ≠ owner-authorized research-based DEV policy path ≠ independent governance acceptance ≠ independently authenticated specialist approval ≠ commercial compliance ≠ implementation authorization. Legacy accountant prerequisites in D5, the paragraph after D12, and §10(2) remain the default and commercial/production rule. Any lab-only exception is the explicit conditional path in §10.2. Independent review is fulfilled; separate owner implementation authorization is still waiting, so §10.2 is **not effective** now.  
**Toman storage:** integer Toman preserved. Toman-to-Rial migration **permanently rejected**.  
**Accountant decision package:** `docs/stabilization/E2C4-NO-LOSS-TRANSFORMATION-ACCOUNTANT-POLICY-DECISION-2026-12-20.md`  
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
| Prior C4 proposal HEAD (review `6429478791`) | `4fa4ae21c737a136a3ff3539a20348dadeb9fb45` |
| Prior C4 docs pointer | `43c2aa2ff4893bd09ee8330a4792e4f650f55719` |
| **C4 accepted design HEAD (exact)** | **`7dd34ffec12a55cc35df0e3166b552babdb9e700`** |
| C4 design acceptance review | `6429515607` |
| Observed CI on reviewed design HEAD | GitGuardian **SUCCESS**; Phase A2 / Supply / secrets-scan / dependency-sbom **not triggered** (base allowlist; workflows **not** modified; **not** a five-check pass) |

Do **not** reopen accepted C1 / C2 / C3 packages, accepted E1 engines, T02/T04, or F8 mass oracles. Do **not** treat C3 docs tip `bfecdd7…` as the C3 engineering freeze. Accepted **C3-R4b / C3-R4c** containment is preserved and **not** rewritten.

---

## 1.1 Design residual closure (review `6429515607`)

| Residual | Design-level disposition |
| --- | --- |
| **C4-D-R1** | **CLOSED** at design-contract level. §7.3 pooled reversal eligibility; W18/W19/W19-P |
| **C4-D-R2** | **CLOSED** at design-contract level. §8.1 affected-pool containment; W16-U / W16-I / W17 |
| **C4-D-R3** | **CLOSED** at design-contract level. Positive distinct keys; zero-recovery exclusion; A/B journals; W4-R; W23-C/A/S |
| **C4-D-R4** | **CLOSED** at design-contract level. D5–D9 remain proposed/blocked; W3 63 g / 635,000,000; negative-row invariant |

These closures are **design only**. They are not executable evidence and do not activate D5–D9.

---

## 2. Decision matrix (proposal — nothing selected)

| ID | Decision | Proposed stance | Who must decide | Status |
| --- | --- | --- | --- | --- |
| D1 | Five operation kinds remain distinct | Display-only / assay / physical transform / verified loss / processing expense are **separate** types | Owner + independent design review | **Proposed** |
| D2 | Display-only never posts | Zero events, journals, movements, outbox | Design (preserve ACC-14 / F8) | **Proposed invariant** |
| D3 | Assay mismatch ≠ physical loss | Unresolved mismatch stays provenance; no auto transform / loss / COGS release | Owner + design review | **Proposed** |
| D4 | Pure-gold conservation identity | `pureGrams = alloyGrams × fineness / 1000` exact rational | Preserve accepted math | **Proposed invariant** |
| D5 | No-loss cost transfer | Transfer **allocated source-pool WAC carrying** to destination pool; total carrying unchanged | **Default / commercial / production:** owner **and** specialist accountant confirmation required before any impl of a no-loss path. **Lab-only exception:** §10.2 only; independent review fulfilled; **not effective** until separate owner implementation authorization | **Governance accepted DEV/LAB; not activated** |
| D6 | Verified-loss financial treatment | Alternatives **A expense**, **B capitalize**, **C other approved** | **Owner + specialist accountant** | **POLICY-BLOCKED — not selected** |
| D7 | Normal vs abnormal loss; unexplained shortage | Explicit classification + approval; unsupported remains blocked | Owner/accountant | **Open / blocked** |
| D8 | Processing charges | Separate recognition; settlement of recognized AP is **not** a second expense; do **not** silently capitalize into dest carrying | Owner/accountant | **Proposed default: separate; capitalization POLICY-BLOCKED** |
| D9 | Physical precision | Use accepted variable-scale `ZarExactDecimal` finite canonical native decimals; compare exact rationals by aligned integer arithmetic; never apply display rounding; reject unsupported or nonrepresentable quantities before mutation; never classify rounding residue as loss | Owner + design review; GOV-R3 closed at design level | **Accepted fail-closed DEV/LAB — no named \(S\); unactivated** |
| D10 | First impl bound (when later authorized) | Owned stock; one explicit source lot; destination **child** lot; same cashbox; **distinct** source/dest `gold:<F>` keys; strictly positive recovered qty | Owner impl auth (separate) | **Proposed bound** |
| D11 | Unsupported C4 sync | Hold C4 events **and** affected-pool cost-dependent posts/descendants **pre-transport** until separately authorized C4 sync | Preserve C3-R4b/R4c + B5 | **Proposed** |
| D12 | Policy ID/version | Immutable `policyId` + version + approver provenance on every activated financial path | ACC-20 | **Proposed** |

**This ADR does not activate D5–D9.** Owner comment `7884664291` confirms the §10.1 candidate **scope** for accountant review. D5, residual rounding, account roles, D9, reversal and containment still require **recorded specialist accountant approval** for commercial / production use, and remain the default rule before any financial implementation. The only exception is the explicit lab-only conditional path in §10.2. Independent governance acceptance `6432882886` is recorded; separate owner implementation authorization is still waiting, so §10.2 is **not effective** now and does not silently override this paragraph. D6/D7/D8 remain blocked. Design acceptance ≠ candidate-scope confirmation ≠ policy approval. Choosing D6 is **not** required for this no-loss candidate.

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
- **Distinct** source and destination economic keys (`gold:<Fs>` ≠ `gold:<Fd>`).
- Strictly positive source alloy, dest alloy, source pure and dest pure.
- One workspace; existing homogeneous WAC pools keyed by `(workspaceId, gold:<F>)`.

### 3.3 Deferred / blocked (must remain fail-closed)

- Unresolved assay mismatch used as if it were a completed identity change.
- Custody / consignment transformation.
- Multi-source melt (several lots into one dest) without a later authorized allocation rule.
- Partial cashbox transfer of a transforming lot.
- Same-key recasting (`gold:750` → `gold:750`) in this bounded slice.
- Total loss / **zero recovered** destination quantity (never capitalize positive carrying into zero quantity).
- Standalone unexplained shortage (not a melt).
- Scrap **byproducts** distinct from the single recovered dest child.
- Manufactured ↔ melted reclass.
- Formal FX / inflation / NRV (**ACC-21**).
- Display-only conversion posted as physical movement.
- Automatic loss from scale-12 display residue.
- Retroactive rewrite of later pooled COGS to “make reversal possible”.
- C5 UI/reporting, PB C3/C4 binding persistence, F9 executable recovery.
- RPT-14, GATE-06, E3 shared industry config.

---

## 4. Mandatory operation distinctions

| Kind | What it is | Physical movement | Financial / WAC | Assay / provenance | Outbox |
| --- | --- | ---: | --- | --- | --- |
| **1. Display-only normalization** | Show equivalent grams at a reference fineness (750 or other) | **0** | **0** | Unchanged | **0** |
| **2. Assay observation or correction** | Record pending/confirmed/rejected/superseded assay | **0** | **0**; historical posts unchanged | Append-only | **0** for assay-only |
| **3. Actual physical transformation** | Melt / refine / recast that changes economic identity and recorded alloy | Source − / dest + | No-loss: cost **transfer** (D5 proposal) | New dest assay may be recorded; does not rewrite source history | **+1** per accepted event (when impl authorized) |
| **4. Verified physical loss** | Weighed pure-metal decrease with evidence; recovered dest qty **> 0** | Source consumed; dest recorded; loss grams recorded | **POLICY-BLOCKED** A/B/C | Evidence refs required | **+1** if accepted |
| **5. Processing expenses** | Melter / lab / transport fee | **0** inventory qty | **Recognition** of expense (cash **or** AP). Later **settlement** of that AP is a separate payment: **no second expense**, **no** dest capitalization | Optional evidence | **+1** per accepted recognition or settlement event |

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

**Quantity gates (first slice):** \(A_s > 0\), \(A_d > 0\), \(P_s > 0\), \(P_d > 0\), and \(F_s \neq F_d\). Zero dest / zero recovered pure → **reject** (do not capitalize carrying into zero quantity). Same-key recast → **reject** (deferred).

| Relation | Classification |
| --- | --- |
| \(P_s = P_d\) exactly | **No-loss transformation** (kind 3) |
| \(0 < P_d < P_s\) **and** verified evidence + approved loss policy | **Verified physical loss** (kind 4) |
| \(P_d < P_s\) **without** evidence or **without** approved policy | **Reject** (unexplained shortage / missing policy) |
| \(P_d = 0\) or \(A_d = 0\) | **Reject** (zero-recovery excluded) |
| \(P_d > P_s\) | **Reject** (pure-metal gain is not a C4 transform) |
| Dest qty copied from scale-12 display equivalent | **Reject** as physical dest unless independently weighed **and** exact rationals classify as above |

Assay observation that dest/source fineness **differs from declared** does **not** rewrite \(F_s\)/\(F_d\) on posted identity. Unresolved mismatch remains C1/C3 fail-closed (fresh sale COGS blocked on that lot) until an explicit later authorized path.

### 5.4 Nonrepresentable physical quantities (proposed precision policy; GOV-R3)

**Proposed fail-closed rule (D9):** full residual contract is in amendment §4.5. Summary:

- Use the accepted **variable-scale** `ZarExactDecimal` domain. No new arbitrary scale cap. No named scale \(S\).
- A physical quantity is representable **iff** it is a finite native decimal: `normalizeDecimal` / `ZarExactDecimal.parse` succeed, and canonical persist/reload recovers the same `{unscaled, scale}` and canonical `toString()`.
- Compare \(P_s = P_d\) and dest equality \(A_d F_d = A_s F_s\) by aligned integer arithmetic on unscaled values. Never use `divide(..., decimalPlaces: 12)` or display helpers for posting equality.
- If the **caller-supplied** dest alloy is not equal to the exact no-loss dest \(A_s F_s / F_d\), do **not** auto-round it into a no-loss transform.
- If \(A_s F_s / F_d\) is **not** a finite native decimal, **reject** the no-loss path before mutation. Unsupported strings also reject before mutation.
- Independently weighed dest that differs from exact no-loss dest is **Reject** while D6 remains blocked.
- Scale-12 display of a non-terminating equivalent (F8 `98.666666666667`) is allowed **only** as labeled display.

Positive fractional witness **GOV-R3-P:** **15** g @ **740** → **14.8** g @ **750**; pure **11.1** both; integer identity \(148 \times 750 = 15 \times 740 \times 10\). Canonical round-trip of `14.8` succeeds.

Negative witness **GOV-R3-N** / **W20** / **W11:** **1** g @ **740** → dest @ **750** exact alloy \(740/750 = 74/75\) g, which is a repeating decimal. **Reject** auto dest fill and reject `0.986666666667` as physical dest (\(986666666667 \times 75 \neq 74 \times 10^{12}\)). Do **not** call the residue loss.

---

## 6. Financial policy alternatives (not approved oracles)

All Toman amounts are integer. Carrying allocation uses existing workspace-wide WAC (`ZarMovingWeightedAverage.allocateCogs`): integer division; **full depletion consumes residual carrying** so no silent leftover value.

**Forbidden substitutes for pooled WAC:** market quote, today’s gold price, historical lot acquisition price, per-lot WAC, per-cashbox WAC.

Shared GL: both fineness pools post through system role `inventory_gold`. Subledger identity remains `gold:<F>`. A no-loss transfer must leave **total** `inventory_gold` carrying **unchanged**.

### 6.0 Proposed carrying-split residual rule (D5/D6 rounding — not approved)

For a partial take from a pool with remaining quantity \(Q\) and carrying \(C\):

\[
\mathrm{allocated} = \lfloor C \times q / Q \rfloor
\]

using the same integer division as `allocateCogs`. Residual \(C - \mathrm{allocated}\) stays on the source pool. When the take **fully depletes** source quantity, allocated = **entire** remaining carrying (no leftover source carrying, no double-count, no negative carrying). Destination carrying increases by exactly the allocated (or residual-on-full-depletion) amount.

This residual rule is a **proposal**. It is not an approved accounting oracle until owner/accountant confirm it with D5 (and D6 if a loss path is later activated).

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

**Complete proposed journal (when later authorized; account mapping still unapproved as a *policy*, shape is the design invariant):**

| Leg | Role (proposed) | Amount |
| --- | --- | ---: |
| Dr | dest subledger / `inventory_gold` (dest `gold:750`) | **750,000,000** |
| Cr | source subledger / `inventory_gold` (source `gold:740`) | **750,000,000** |

Net shared `inventory_gold` GL: **0**. Plus two canonical quantity movements and C3 lot deltas. One accounting event; outbox **+1**.

### 6.2 Verified loss — compare alternatives (D6) — POLICY-BLOCKED

Same F8 mass: 100 g @ 740 (pure 74) → 98 g @ 750 (pure 73.5); pure loss **0.5**. Recovered dest qty **98 > 0**.  
Illustrative source carrying **740,000,000** Toman (WAC **7,400,000**/g alloy).  
Proportional **pure** allocation: \(740{,}000{,}000 \times 0.5 / 74 =\) **5,000,000** exactly. Recovered carrying A: **735,000,000**.

**These A/B journals are proposal-level alternatives, NOT approved accounting oracles. Account roles are unnamed. Do not select or activate a policy automatically.**

#### Alternative A — expense verified loss (proposal)

| Leg | Role (proposed; **unapproved**) | Amount |
| --- | --- | ---: |
| Dr | dest inventory (`gold:750` / `inventory_gold`) | **735,000,000** |
| Dr | proposed loss / shortage expense (role **not chosen**) | **5,000,000** |
| Cr | source inventory (`gold:740` / `inventory_gold`) | **740,000,000** |

Net `inventory_gold`: **−5,000,000**. Expense **+5,000,000**. Recovered dest carrying **735,000,000** on **98** g.

#### Alternative B — capitalize into recovered inventory (proposal)

| Leg | Role (proposed; **unapproved**) | Amount |
| --- | --- | ---: |
| Dr | dest inventory (`gold:750` / `inventory_gold`) | **740,000,000** |
| Cr | source inventory (`gold:740` / `inventory_gold`) | **740,000,000** |

No expense. Recovered dest carrying **740,000,000** on **98** g. Derived WAC \(740{,}000{,}000 / 98\) is display-only. Requires dest qty **> 0**.

#### Alternative C — other explicitly approved treatment

Must name accounts, residual rule, NRV interaction and ACC-20 version in writing.

If proportional Toman is not integer, apply §6.0: floor the loss (or transfer) allocation; residual stays with recovered inventory unless source is fully consumed (then residual follows the chosen A/B/C rule). Requires accountant confirmation before activation.

### 6.3 Normal vs abnormal loss; unexplained shortage; scrap; charges; approval

| Topic | Proposed definition | First-slice stance |
| --- | --- | --- |
| **Verified loss** | Weighed \(0 < P_d < P_s\) + actor + reason + assay/weight evidence + **approved** D6 policy | Required to post kind 4 |
| **Unexplained shortage** | Count/weight difference without transformation evidence | **POLICY-BLOCKED**; do not auto-post as melt loss |
| **Normal / processing loss** | Expected melt shrink within a future approved tolerance | **No auto tolerance**; blocked until owner/accountant define |
| **Abnormal loss** | Theft, accident, unexplained, or beyond tolerance | Separate classification; approval required; **blocked** until defined |
| **Zero recovery** | Dest alloy or dest pure = 0 | **Reject**; never park positive carrying on zero quantity |
| **Recovered scrap** | Single dest child lot for recovered metal at dest fineness | Same dest movement as recovered inventory; scrap **sale** is a later sale. Distinct byproduct lots **deferred** |
| **Processing-fee recognition** | Kind 5: Dr expense / Cr cash **or** Cr AP | Separate from transform carrying |
| **Processing-fee settlement** | Later `payablePayment` of an **already recognized** fee AP | Dr AP / Cr cash; **no** second expense; **no** dest capitalization; replay **+0** |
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

A C4 event that consumes source lot remaining must decrease C3 remaining by the source alloy grams and create/increase dest child remaining by dest alloy grams. Negative remaining → reject. Zero dest quantity with nonzero dest carrying → reject.

### 7.2 Proposed event shape (prospective; no schema change in this phase)

This design phase **does not** change accepted schema or executable interfaces.

When later authorized, a single atomic accept should persist:

- `commandId` / fingerprint; `effectiveAt` / `createdAt` / `actorId`; `reason`.
- `sourceLotId`, `sourceAlloyGrams`, `sourceFineness`, `sourceCashboxId`.
- `destLotId` (child), `destAlloyGrams`, `destFineness`, same cashbox.
- Pure in / pure out / pure loss (exact rational strings or reduced fractions).
- `kind`: `physicalTransformation` \| `verifiedPhysicalLoss` (names prospective).
- `policyId` / `policyVersion` / approval provenance when a financial path is activated.
- Evidence refs: weight ticket, assay ids (observational; do not rewrite).
- Source and dest movement ids bound to the same accounting event.

Display-only and assay-only paths **must not** create this event.

### 7.3 Correction / reversal (prospective) — C4-D-R1

Authorized reversal is a new correcting event; historical transform/loss rows stay immutable. Retroactive rewrite of later pooled COGS or market reprice is **deferred** and **forbidden** in the first slice.

**Conservative first-slice eligibility (all must hold):**

1. Destination **child** remaining equals the original dest grams (child not consumed, not further transformed).
2. **No** subsequent cost-consuming effect on **either** affected pool after the original C4 event (`gold:Fs` source pool **and** `gold:Fd` dest pool), including unbound / legacy-unattributed sales that allocate pooled WAC.
3. Current dest pool carrying **≥** original transferred (or recovered) carrying; current source carrying + original allocated carrying is exactly restorable.
4. After the proposed restore: no pool has **zero quantity with nonzero carrying**, **negative carrying**, or **negative quantity**.
5. Period is unlocked; original event is not already reversed.
6. Reversal uses the **original** `policyId` / `policyVersion` recorded on the event (D12). Do not revalue at current quote.

If any check fails → **reject** reversal. Do **not** silently adjust later sales’ COGS.

**Safe no-loss reversal postconditions (W18; no later pool consumption):**

| Surface | After reversal |
| --- | --- |
| Source lot remaining | Restored by original source grams |
| Dest child remaining | **0** |
| Source pool qty / carrying | Original pre-transform values |
| Dest pool qty / carrying | Original pre-transform values |
| Shared `inventory_gold` | Unchanged vs pre-transform total |
| Journals | Reverse of the original balanced transfer (Dr source / Cr dest for the original Toman) |
| Outbox | **+1** for the fresh reversal event |
| Original C4 event | Remains immutable; marked reversed via correcting event |

**C4-D-R1 negative (quantity looks reversible; pooled cost is not):** After W2, dest pool is **100** g / **1,010,000,000** (WAC **10,100,000**/g). Sell **all 26** g independent legacy `gold:750` at pooled WAC: COGS \(26 \times 10{,}100{,}000 =\) **262,600,000**. Dest pool becomes **74** g / **747,400,000**. Child remaining is still **74** g, but subtracting the original **750,000,000** would leave **0** g / **−2,600,000**. **Reject** reversal. Do not rewrite the 26 g sale COGS.

Verified-loss reversal, if ever authorized, follows the **same** D6 policy version recorded on the original event and the same pooled-cost eligibility checks.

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
| Fail-closed | Missing cost, missing provenance, invalid ownership, unresolved assay mismatch, unresolved activated policy, custody, multi-source, partial cashbox transfer, zero recovery, same-key recast |
| Pre-transport containment (**C4-D-R2**) | See §8.1. Preserve accepted C3-R4b/R4c and B5 D/B/H2. **No C5 implementation.** **No** PB C4 persistence. **No** F9. **No** global sync rewrite. |

Accepted C3 containment remains in force for C3-bound events. C4 design must not weaken it.

### 8.1 Affected-pool cost-dependency containment (C4-D-R2)

A C4 transform has **no** AR/AP by design. Obligation-lineage containment alone is therefore **insufficient**.

Until C4 synchronization is separately authorized, drain classifies **before** remap and HTTP POST:

1. **C4 events themselves** — hold pending/provisional; **zero** POST (same pre-transport pattern as C3-R4b).
2. **Affected pools** — the source `gold:Fs` and dest `gold:Fd` workspace WAC pools of any **held** C4 event.
3. **Cost-dependent posts** — any later local post whose COGS, carrying allocation, or inventory GL amount is computed from an affected pool, **including** a sale/delivery **without** `lotId` that consumes legacy-unattributed qty on that pool. Hold those posts pre-transport even if the payload contains no C4 event id and no recognized obligation id.
4. **Descendants** — settlements / returns / further WAC operations whose durable lineage opens from a held cost-dependent post are also held (R4c *pattern*, without altering accepted C3-R4b/R4c rules).
5. **Independently eligible traffic** — unrelated `gold:<other>` pools, unrelated cash contribution, manufactured B5 paths, and C3-unrelated settlements continue to POST.

**Exact W2 mismatch if an unbound dest sale were POSTed while C4 is held:** after local W2, dest is **100** g / **1,010,000,000**. Sell **1** g legacy `gold:750` with **no** `lotId`: local COGS **10,100,000**. Server, where C4 has not posted, still sees **26** g / **260,000,000** and would allocate **10,000,000**. That POST is **unsafe**. Required design outcome: **zero** HTTP POST for that sale (hold) **or** deterministic local rejection before accept. This revision proposes **hold pre-transport** for cost-dependent posts; independent unrelated traffic still POSTs.

---

## 9. Proposed acceptance witnesses (design-level — not executed)

All rows are **design oracles**. They are **not** implementation evidence. POLICY-BLOCKED rows are **not** approved financial oracles.

**Negative-row invariant:** every **Reject** / fail-closed witness asserts **no** new accounting event, **no** movement, **no** journal, **no** outbox delta, **no** lot-remaining delta, and **no** policy-provenance write — not merely a denial label.

Common opening unless noted: owned source lot `L740` remaining **150** g `gold:740`; pool 150 g / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000**; cashbox `CB1`; ownership owned.

| ID | Witness | Expected (design) |
| --- | --- | --- |
| W1 | Display-only 100 g @ 740 → equiv @ 750 | Pure **74**; display **`98.666666666667`**; events **0**; journals **0**; movements **0**; outbox **0**; lot remaining unchanged |
| W2 | Exact no-loss 75 g @ 740 → 74 g @ 750 with existing dest pool | Pure **55.5** both; source **75** / **750,000,000**; dest **100** / **1,010,000,000**; total carrying **1,760,000,000**; cash/AP/AR/P&L **0**; journal Dr dest **750,000,000** / Cr source **750,000,000** (GL net **0**); **1** event; outbox **+1**; child lot **74** g |
| W3 | Fractional no-loss 37.5 g @ 740 → **37** g @ 750 | Pure **27.75** both; allocated **375,000,000**; source rem **112.5** / **1,125,000,000**; dest **63** g / **635,000,000**; total carrying **1,760,000,000**; journal Dr dest **375,000,000** / Cr source **375,000,000** (GL net **0**); **1** event; outbox **+1** |
| W4 | Full depletion: transform all **150** g @ 740 → **148** g @ 750 | Pure **111** both; source **0** / **0** (residual carrying fully transferred **1,500,000,000**); dest **174** g / **1,760,000,000**; journal Dr dest **1,500,000,000** / Cr source **1,500,000,000**; **1** event; outbox **+1** |
| W4-R | Nonzero residual split: source **150** g / carrying **11**; dest **26** / **260**; transform **75** → **74** | allocated \(\lfloor 11 \times 75 / 150 \rfloor =\) **5**; source rem **75** / **6**; dest **100** / **265**; total **271**; then full depletion of remaining **75** → **74**: residual **6** transferred; source **0** / **0**; dest **174** / **271**. **Proposal rounding only** |
| W5-A | Verified loss F8 mass; carrying **740,000,000**; alternative A | Pure loss **0.5**; recovered **98** g / **735,000,000**; journal Dr dest **735,000,000** + Dr proposed loss **5,000,000** / Cr source **740,000,000**; net inventory **−5,000,000**. **Not approved** |
| W5-B | Same mass; alternative B | Recovered **98** g / **740,000,000**; journal Dr dest **740,000,000** / Cr source **740,000,000**; expense **0**. **Not approved** |
| W5-C | Same mass; no D6 policy recorded | **Reject**; negative-row invariant |
| W5-Z | F8 input 100 g @ 740; dest recovered **0** g | **Reject** zero-recovery; negative-row invariant; carrying not parked on zero qty |
| W6 | Missing policy on verified loss | **Reject**; negative-row invariant |
| W7 | Denied actor permission | **Reject**; negative-row invariant |
| W8 | Source allocation 76 g from 75 g lot remaining | **Reject** excessive source; negative-row invariant |
| W9 | Unknown / incompatible fineness | **Reject**; negative-row invariant |
| W10 | Assay mismatch 750 declared vs 740 confirmed; no transform command | Provenance append-only; **0** movements / journals / outbox; fresh sale COGS on that lot **blocked**; **not** auto loss |
| W11 | Display dest `98.666666666667` used as physical dest for 100 g @ 740 no-loss | **Reject**; negative-row invariant |
| W12 | Duplicate identical request | Idempotent replay; **+0** events / movements / journals / outbox |
| W13 | Same command id, changed dest grams | Conflict **reject**; original unchanged |
| W14 | Atomic rollback (inject failure after source delta, before dest) | No remaining change; no journal; no outbox |
| W15 | SQLite reopen / backup restore after accepted transform | Same remaining, carrying, lineage; replay **+0** |
| W16 | Sync containment: accepted local C4 event before authorized sync | **Zero** HTTP POST for the C4 event; pending/provisional retained |
| W16-U | After local W2 held: unbound dest-pool sale **1** g `gold:750`, **no** `lotId` | Local COGS would be **10,100,000**; server-without-C4 would allocate **10,000,000**. Drain: **zero** POST for that sale (or local reject). **C4-D-R2** |
| W16-I | Independent unrelated traffic while W2/W16-U held: cash **contribution** (or other non-affected pool / B5 path) | Still **POSTs**; B5 preserved |
| W17 | Dependent settlement whose durable obligation opens from a **held cost-dependent** dest sale (W16-U), if that sale was locally accepted | Held pre-transport |
| W18 | Reversal with **no** subsequent source/dest pool consumption | §7.3 postconditions; dest child **0**; pools restored; reversal journal Dr source **750,000,000** / Cr dest **750,000,000**; outbox **+1** |
| W19 | Reversal **after** dest **child** sale consumption | **Reject** unsafe restore; negative-row invariant vs current state |
| W19-P | After W2, sell all **26** g independent legacy dest stock at WAC **10,100,000**; child still **74** g; dest pool **74** / **747,400,000** | Reversal **Reject** (would yield **0** / **−2,600,000**); later sale COGS **unchanged**; **C4-D-R1** |
| W20 | Nonrepresentable auto dest: 1 g @ 740 → dest @ 750 filled from scale-12 | **Reject**; negative-row invariant |
| W21 | Custody lot transform | **Reject**; negative-row invariant |
| W22 | Two source lots melted together | **Reject** (deferred multi-source); negative-row invariant |
| W23-C | Processing fee **1,000,000** recognized as **direct cash** expense | Journal Dr expense **1,000,000** / Cr cash **1,000,000**; dest carrying **unchanged**; **1** event; outbox **+1**. **Proposed; D8 unapproved** |
| W23-A | Same fee recognized as **AP** (no cash yet) | Dr expense **1,000,000** / Cr AP **1,000,000**; dest carrying **unchanged**; **1** event; outbox **+1**. **Proposed** |
| W23-S | Later `payablePayment` **1,000,000** of the W23-A AP | Dr AP **1,000,000** / Cr cash **1,000,000**; **no** second expense; dest carrying **unchanged**; replay **+0**. **Proposed** |
| W24 | Pure-metal gain \(P_d > P_s\) | **Reject**; negative-row invariant |
| W25 | Same-key recast `gold:750` → `gold:750` | **Reject**; negative-row invariant |

---

## 10. Implementation prerequisites (all unmet; implementation unauthorized)

1. Independent design acceptance of this ADR is recorded (`6429515607` @ `7dd34ff…`). Design acceptance ≠ policy approval.
2. **Before any implementation** of a financial path: recorded owner **and** specialist accountant confirmation of **D5** if a no-loss path is in that slice; exact approval of **every** activated financial path, including residual rounding (§6.0), account roles, and D9 reject-only / accepted `ZarExactDecimal` representability; **or** an explicit blocked/deferred decision for paths not activated. This remains the **default and commercial/production rule**. The only proposed exception is §10.2, which is **not effective** now.
3. **D6** A/B/C is required **only** before activating a **verified-loss** path. D6 selection is **not** required for this design acceptance, and is **not** required to propose the no-loss-only candidate below.
4. D7 / D8 recorded confirmation or explicit block before activating loss classification or processing-fee posting.
5. Separate **implementation** authorization (this document is not that authorization).
6. Versioned policy object extending ACC-20 (no silent default activation).
7. Prospective schema/event names reviewed; **this phase changes no schema**.
8. Executable witnesses implementing §9 after impl auth — design rows above do not count.
9. Sync authorization separate from local posting; until then D11 / §8.1 containment.
10. C5, GATE-06, RPT-14, E3 remain separately gated.

### 10.1 Bounded no-loss-only candidate — owner scope confirmed; accountant approval pending

Owner comment `7884664291` confirmed this candidate **scope** for specialist accountant review. This is **not** activation and **not** accountant approval. Decision package: `E2C4-NO-LOSS-TRANSFORMATION-ACCOUNTANT-POLICY-DECISION-2026-12-20.md`.

| Item | Candidate bound |
| --- | --- |
| In | Display-only remains non-posting; assay remains provenance-only; **kind 3 no-loss** physical transformation only |
| Cost | Proposed **D5** pooled WAC transfer + §6.0 residual rule — **requires recorded approval** |
| Journals | Proposed Dr dest / Cr source same Toman; GL net 0 — **account roles require recorded approval** |
| Precision | **D9** reject-only on accepted variable-scale `ZarExactDecimal` (amendment §4.5) — **requires recorded approval** for commercial/production; lab-only path remains §10.2 and is not effective now |
| First-slice bounds | Owned; one source lot; dest child; same cashbox; distinct keys; positive recovered qty |
| Integrity | §7.3 reversal; §8.1 pre-transport containment; C3-R4b/R4c + B5 preserved |
| Out / remain blocked | **D6** verified-loss A/B/C; **D7** normal/abnormal/unexplained shortage; **D8** processing-fee posting; zero recovery; same-key recast; multi-source; custody; C5; PB C4 sync |

Do **not** treat this candidate, or the owner scope confirmation, as accountant approval or implementation authorization.

### 10.2 Lab-only conditional precedence (GOV-R1 CLOSED at policy-governance design level; not effective now)

Review `6432855199` found that D5, the paragraph after D12, and §10(2) still require owner **and** specialist accountant approval before any financial implementation, while the research-based DEV proposal described specialist sign-off only before commercial/production. Review `6432882886` closed that contradiction at policy-governance design level. There is **no silent override**.

The legacy clauses remain in force now. A narrow lab-only exception may apply **only after all** of the following:

1. Independent acceptance of amendment `C4-NOLOSS-DEV-GOV-v0.2` (GOV-R1–R3). **Fulfilled** by review `6432882886` on exact HEAD `e4a3ba9a67517baaedab6fce6bf9daeb8d95772b`.
2. A **separate** owner implementation authorization naming that accepted policy/version and isolated lab-only scope. **Not recorded. Waiting.**

**If and only if both events occur**, implementation of **this** no-loss lab policy/version may proceed in an authorized isolated disposable lab/fixture workspace under amendment §4.10, without authenticated specialist sign-off.

The exception does **not** extend to commercial use, production, any other policy/version, D6–D8, C5, PocketBase C4 sync, merge, or production.

**Preserved commercial gate:** independently authenticated specialist accountant approval remains required before commercial or production use. Accountant decision-package §5 remains blank. Governance acceptance does not activate D5/D9 or authorize implementation.

Lab isolation for any later authorized path is fail-closed at the authoritative repository/writer boundary (amendment §4.10), not a UI-only switch. D9 for any later authorized path uses amendment §4.5 / ADR §5.4.

---

## 11. Requirement traceability

| ID | InitialStatus | This ADR | Product / package claim |
| --- | --- | --- | --- |
| **MLT-03** | PLANNED | Transformation/shortage **design accepted DEV**; policy still gated | **Not closed**; still unimplemented |
| **TX-15** | PLANNED | Inventory adjust / melt / shortage **design accepted DEV**; policy still gated | **Not closed**; still unimplemented |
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

1. Confirm or reject proposed **D5** no-loss WAC transfer, including §6.0 residual rounding and proposed inventory journal shape.
2. Select verified-loss treatment **A**, **B**, or written **C** — **only** if/when a loss path is to be activated; not required to accept this design.
3. Define normal vs abnormal loss and any numeric tolerance (or keep blocked) — **D7**.
4. Define unexplained shortage vs TX-15 adjustment (separate from melt).
5. Confirm processing charges stay separate; approve recognition vs settlement rules — **D8**.
6. Approve D9 reject-only representability on the accepted variable-scale `ZarExactDecimal` domain — **D9**. Named scale \(S\) is **not** proposed as a rounding substitute.
7. Name expense / recovery accounts if A or C is chosen.
8. Approve first-slice bound (owned, one source lot, child dest, same cashbox, distinct keys, positive recovery).
9. Independent design acceptance is recorded (`6429515607`). Owner candidate scope is confirmed (`7884664291`). Partial owner-transmitted accountant feedback is recorded (`7895483482`). Owner confirmed the research-based DEV policy path (`7895609274`). Proposed amendment `C4-NOLOSS-DEV-GOV-v0.1` was independently reviewed as **NOT ACCEPTED** (`6432855199` @ `8f1eee1…`). Residual-corrected `C4-NOLOSS-DEV-GOV-v0.2` is independently accepted at **DEV/LAB policy-governance** scope (`6432882886` @ `e4a3ba9…`). GOV-R1–R3 closed at design level only. Later still: authenticated specialist approval before commercial / production use, and **separate** implementation authorization. D6/D7/D8 stay blocked.

---

## 13. Governance

- Docs-only. No Flutter, engine, schema, PocketBase, workflow, or production changes.
- No merge of Draft #210 or Draft #211.
- No recursive CI pin of documentation tips.
- Workflows are **not** modified to manufacture green design CI. Stacked PR base is `feature/e2c3-melted-purchase-sale-lot-binding`, which is **not** on the current Phase A2 / Supply Chain `pull_request.branches` allowlist; actual check status must be reported honestly.
- Independent design acceptance review `6429515607` on exact HEAD `7dd34ffec12a55cc35df0e3166b552babdb9e700`. Do **not** treat a later docs-only tip as the reviewed design HEAD. **Do not recursively pin** documentation CI.
- Owner candidate scope confirmation `7884664291` is recorded. Partial owner-transmitted accountant feedback `7895483482` is recorded. Owner research-based DEV policy path `7895609274` is recorded. Independently authenticated specialist approval is **not** claimed. Reviewed amendment `v0.1` @ `8f1eee1…` is **NOT ACCEPTED** (`6432855199`). Accepted `v0.2` amendment HEAD is `e4a3ba9a67517baaedab6fce6bf9daeb8d95772b` (review `6432882886`, DEV/LAB policy-governance only) and is **not activated**. D5/D9 remain unactivated. D6/D7/D8 remain blocked. Legacy accountant prerequisites remain the default/commercial rule; §10.2 is not effective until separate owner implementation authorization. Do **not** treat a later acceptance-recording docs tip as the reviewed amendment HEAD.
- Integer Toman storage is preserved. Toman-to-Rial migration is permanently rejected.
- C4-D-R1…R4 closed at design-contract level only.

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**

This ADR remains the design record. Isolated DEV/LAB implementation is **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** on `feature/e2c4-noloss-transformation-lab-impl` @ accepted engineering `17109cfc26455b442d6649b754c5392a99a721d9` (review `6446699074`; reviewed docs `db5c0d2560d499ccf7ee64f7f4679e8e7781b10c`). Draft #211 remains unchanged. C5 implementation remains unauthorized.
