# E2-C4 — No-loss transformation accountant policy decision package

**Document type:** Bounded **policy decision record** for specialist accountant review.  
**Package status:** **E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** (later independent review `6446699074`; this file remains the specialist-decision record, not authenticated approval).  
**Date:** 2026-12-20 (package); partial feedback recorded 2026-12-21  
**Primary Requirement IDs:** **MLT-03**, **TX-15** (remain **PLANNED / unimplemented**).  
**Coordination only (do not close):** **MLT-02**, **MLT-04**, **ACC-14**, **ACC-15**, **ACC-16**, **ACC-17**, **ACC-20**, **ACC-21**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).  
**ECC:** FALLBACK.

**This document does not:** independently authenticate specialist approval; activate D5 or D9; select D6/D7/D8; authorize implementation; change Flutter, engine, schema, PocketBase, workflows, merge, C5, or production. Partial owner-transmitted feedback is recorded separately and does **not** fill the §5 approval block.

---

## 1. What is recorded vs what is not

| Item | Disposition |
| --- | --- |
| Independent C4 design acceptance | Recorded. Review `6429515607` on reviewed design HEAD `7dd34ffec12a55cc35df0e3166b552babdb9e700`. Design acceptance ≠ policy approval. |
| C4 design-acceptance docs tip | `33a96db34468a0a7d820ffab1b7299543abe76ee`. **Not** the reviewed design HEAD. Do not recursively pin documentation CI. |
| Owner candidate **scope** confirmation | Recorded from Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7884664291`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7884664291) (`sepehrraeisi`, `author_association: OWNER`, 2026-12-20T10:02:39Z). Owner replied «بله، موافقم و تأیید می‌کنم.» to confirming ADR §10.1 **for further accountant review and final policy approval**. |
| Owner confirmation meaning | Confirms the **bounded no-loss-only candidate scope** as the next policy decision. **Not** accountant sign-off. **Not** D5/D9 activation. **Not** implementation authorization. |
| Partial owner-transmitted accountant feedback | Recorded from Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895483482`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895483482). Verbatim Persian text and reconciliation: `docs/stabilization/E2C4-ACCOUNTANT-FEEDBACK-AND-RESEARCH-RECONCILIATION-2026-12-21.md`. Supports 750-equivalent normalization and unchanged aggregate amount in the stated 75 g → 74 g example. **Not** independently authenticated specialist approval. |
| Specialist accountant approval of D5/D9 package | **Not recorded. Do not fabricate.** §5 remains pending. |
| Owner research-based DEV policy path | Recorded from comment [`7895609274`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895609274). Amendment: `docs/stabilization/E2C4-RESEARCH-BASED-DEV-POLICY-GOVERNANCE-AMENDMENT-2026-12-21.md`. Reviewed `C4-NOLOSS-DEV-GOV-v0.1` @ `8f1eee10f591cab8eb247d02b1a10df9d30f5825` was **NOT ACCEPTED** by review [`6432855199`](https://github.com/sepehrraeisi/ZAR/pull/211#pullrequestreview-6432855199). `C4-NOLOSS-DEV-GOV-v0.2` is independently accepted at **DEV/LAB policy-governance** scope by review [`6432882886`](https://github.com/sepehrraeisi/ZAR/pull/211#pullrequestreview-6432882886) on exact HEAD `e4a3ba9a67517baaedab6fce6bf9daeb8d95772b`. **Not** authenticated specialist approval. **Not** commercial compliance. **Not** activated. |
| Toman storage | Integer Toman preserved. Toman-to-Rial migration **permanently rejected**. |
| D6 verified-loss A/B/C | **POLICY-BLOCKED — not selected** |
| D7 normal/abnormal/unexplained shortage | **Blocked** |
| D8 processing-fee posting | **Blocked** |
| Implementation / C5 / merge / production | **Unauthorized** |

Authoritative design: `docs/stabilization/E2C4-MELTING-TRANSFORMATION-LOSS-POLICY-ADR-2026-12-20.md` (C4-D-R1…R4 closed at design-contract level only).

Accepted baselines preserved (do not reopen): E2-B5 engineering `e7ffd94…`; E2-C1 `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe`; E2-C2 `0d054fba7e4deb76fecb0a13e4b45ba61c02d638`; E2-C3 `215943626209c6d624f2ee98d7c9bf4a1225faf1`. C3-R4b/R4c and B5 containment remain in force.

---

## 2. Candidate bound submitted for accountant decision

**In (kind 3 no-loss physical transformation only):**

- Display-only conversion remains **non-posting** (F8 / ACC-14).
- Assay observation remains **provenance-only**.
- Exact pure-gold identity: \(P = A \times F / 1000\), compared as exact rationals. No binary float.
- No-loss classification: \(P_s = P_d\) exactly, with strictly positive source/dest alloy and pure quantities.

**Out / remain fail-closed:**

- Kind 4 verified loss (D6).
- Kind 5 processing fees (D8).
- D7 shortage classification / unexplained shortage / TX-15 inventory adjust.
- Zero recovery; same-key recast; multi-source melt; custody/consignment; manufactured ↔ melted reclass.
- PB C4 sync; C5 UI/reporting; F9 executable recovery.

Market labels (research only; not new IDs): ذوب، تبدیل عیار، کسری.

---

## 3. Decision items for specialist accountant

Each row is a **proposal**. Accountant must **approve**, **reject**, or **revise in writing**. Silence is not approval. This package does not self-approve.

### 3.1 D5 — workspace-wide pooled WAC carrying transfer

**Proposed policy (unapproved):**

- Cost comes from the existing workspace-wide WAC pool keyed by `(workspaceId, gold:<Fs>)`.
- Transfer the allocated source-pool carrying into the destination pool `gold:<Fd>`.
- Total owned carrying across source + dest pools is **unchanged**.
- No artificial revenue, COGS, cash, AP, or AR.
- **Forbidden** cost sources: market quote, today’s gold price, historical lot acquisition price, per-lot WAC, per-cashbox WAC.

**Illustrative fixture (design oracle; not an approved accounting oracle until accountant records approval):**

| Item | Value |
| --- | --- |
| Source pool before | 150 g @ 740; carrying **1,500,000,000**; WAC **10,000,000**/g alloy |
| Transform | 75 g @ 740 → 74 g @ 750; pure **55.5** both sides |
| Allocated source carrying | \(1{,}500{,}000{,}000 \times 75 / 150 =\) **750,000,000** |
| Existing destination | 26 g @ 750; carrying **260,000,000** |
| Source remaining | **75** g / **750,000,000** |
| Destination after | **100** g / **1,010,000,000** |
| Dest WAC (derived display) | **10,100,000**/g |
| Total carrying | **1,760,000,000** unchanged |
| P&L / cash / AP / AR | **none** |

**Accountant decision requested:** confirm or reject this pooled-WAC transfer as the no-loss cost treatment.

### 3.2 Exact integer Toman allocation and full-depletion residual

**Proposed rule (unapproved; same integer engine as accepted `allocateCogs`):**

For a partial take of quantity \(q\) from pool remaining quantity \(Q\) and carrying \(C\):

\[
\mathrm{allocated} = \lfloor C \times q / Q \rfloor
\]

using non-negative integer division at a common decimal scale. Residual \(C - \mathrm{allocated}\) stays on the source pool.

When the take **fully depletes** source quantity, allocated = **entire** remaining carrying. After that post: source quantity **0** and source carrying **0**. No leftover source value, no double-count, no negative carrying.

Destination carrying increases by exactly the allocated (or residual-on-full-depletion) Toman.

**W4-R nonzero residual witness (proposal):**

| Step | Result |
| --- | --- |
| Source **150** g / carrying **11**; dest **26** / **260**; transform **75** → **74** | allocated \(\lfloor 11 \times 75 / 150 \rfloor =\) **5**; source rem **75** / **6**; dest **100** / **265**; total **271** |
| Then full depletion of remaining **75** → **74** | residual **6** transferred; source **0** / **0**; dest **174** / **271** |

**Accountant decision requested:** confirm or reject this integer floor + residual-on-full-depletion rule.

### 3.3 Source/destination inventory account roles and subledger reconciliation

**Existing chart (accepted engine; not changed here):**

| Surface | Identity |
| --- | --- |
| Shared GL control | system role `inventory_gold` = default account `acct-1400` / code `1400` / name **موجودی طلا** |
| Melted subledger | economic key `gold:<F>` (workspace-wide WAC pool) |
| Manufactured subledger | `mgold:*` (out of this melted transform path) |
| Shared GL reconciliation | `inventory_gold` = owned melted carrying **+** owned manufactured carrying (B5 preserved) |

**Proposed no-loss journal (shape is the design invariant; account mapping is unapproved until recorded):**

| Leg | Role (proposed) | Amount on W2 |
| --- | --- | ---: |
| Dr | dest subledger `gold:750` posting through `inventory_gold` / `acct-1400` | **750,000,000** |
| Cr | source subledger `gold:740` posting through `inventory_gold` / `acct-1400` | **750,000,000** |

Net shared `inventory_gold` GL: **0**.

**Required reconciliation after an accepted no-loss event (when later authorized):**

1. Source pool qty decreases by source alloy grams; dest pool qty increases by dest alloy grams.
2. Source pool carrying decreases by allocated Toman; dest pool carrying increases by the **same** Toman.
3. C3 lot remaining: source lot − source grams; dest **child** lot + dest grams.
4. Conservation: `sum(C3 remaining owned on K) + disclosedLegacyUnattributed(K) = owned inventory(K)`.
5. Shared `inventory_gold` balance equals melted owned carrying + manufactured owned carrying.
6. Zero quantity with nonzero carrying → reject. Negative carrying or negative quantity → reject.

**Accountant decision requested:** confirm that both legs post through existing `inventory_gold` / `acct-1400` with `gold:<F>` subledger identity, **or** name a different mapping in writing. Do not invent new account codes in this package.

### 3.4 D9 — exact physical precision and fail-closed validation

**Proposed fail-closed rule (unapproved; GOV-R3 residual; no named scale \(S\)):**

Authoritative residual contract: amendment `C4-NOLOSS-DEV-GOV-v0.2` §4.5.

- Use the accepted **variable-scale** `ZarExactDecimal` domain. No new arbitrary scale cap. No named scale \(S\).
- Representable physical grams are finite native decimals that parse and survive canonical round-trip.
- Compute \(P_s\) and \(P_d\) as exact rationals and compare by aligned integer arithmetic. Display rounding (`decimalPlaces: 12`) is **not** an equality oracle.
- Caller-supplied dest alloy must equal the exact no-loss dest \(A_s F_s / F_d\). Do **not** auto-round dest qty into a no-loss transform.
- If \(A_s F_s / F_d\) is **not** a finite native decimal, **reject** the no-loss path before mutation. Operator-supplied independently weighed dest that differs is **rejected** while D6 remains blocked.
- Scale-12 display of a non-terminating equivalent is allowed **only** as labeled display. F8: 100 g @ 740 → pure **74**; displayed equiv @ 750 **`98.666666666667`**. That display string is **not** a physical dest quantity.
- Never classify display/rounding residue as physical loss.

**Positive fractional witness GOV-R3-P:** 15 g @ 740 → **14.8** g @ 750; pure **11.1** both; canonical `14.8` round-trip succeeds.

**Nonrepresentable example GOV-R3-N / W20 / W11:** 1 g @ 740 → dest @ 750 exact alloy \(740/750 = 74/75\) g (repeating). Auto-fill dest **`0.986666666667`** and call the residue loss → **reject**. Unsupported `74/75` also rejects.

**Accountant decision requested (commercial / production gate, preserved):** approve this reject-only D9 contract, **or** revise it in writing. The research-based DEV lab path does **not** fill this commercial gate. Until then, reject-only remains the **proposal**, not an activated policy.

### 3.5 First-slice operational bounds

**Proposed bound (owner-scope-confirmed candidate; still unapproved as activated policy):**

| Bound | Rule |
| --- | --- |
| Ownership | `owned` only |
| Source | one explicit `sourceLotId` with C3 authoritative remaining ≥ consume |
| Destination | **child** lot (`derivedFromLotId` / `originalLotId`) at dest `gold:<Fd>` |
| Cashbox | same `cashboxId`; no partial cashbox transfer of a transforming lot |
| Identity | distinct keys: `gold:<Fs>` ≠ `gold:<Fd>` |
| Quantity | \(A_s > 0\), \(A_d > 0\), \(P_s > 0\), \(P_d > 0\) |
| Workspace | one workspace; melted-capable eligibility preserved |

**Accountant / owner confirmation requested** on these bounds before any later implementation authorization.

### 3.6 Reversal safety and pre-transport sync containment

**Reversal (C4-D-R1; design-closed; still prospective):**

Authorized reversal is a new correcting event. Historical C4 rows stay immutable. Retroactive rewrite of later pooled COGS is forbidden in the first slice.

First-slice reversal is eligible only if **all** hold:

1. Dest **child** remaining equals original dest grams.
2. **No** subsequent cost-consuming effect on **either** affected pool (`gold:Fs` and `gold:Fd`), including unbound / legacy-unattributed sales.
3. Current dest carrying ≥ original transferred carrying; source restore is exact.
4. After restore: no zero quantity with nonzero carrying, no negative carrying, no negative quantity.
5. Period unlocked; original event not already reversed.
6. Reversal uses the **original** `policyId` / `policyVersion` (D12). No quote revaluation.

**W19-P negative:** after W2, dest **100** / **1,010,000,000**. Sell all **26** g independent legacy `gold:750`: COGS **262,600,000**. Dest becomes **74** / **747,400,000**. Child still **74** g. Subtracting original **750,000,000** would leave **0** g / **−2,600,000**. **Reject** reversal. Do not rewrite the 26 g sale COGS.

**Safe W18 reversal (no later pool consumption):** dest child **0**; pools restored; reversal journal Dr source **750,000,000** / Cr dest **750,000,000**; outbox **+1**.

**Pre-transport containment (C4-D-R2; until C4 sync separately authorized):**

Classify **before** remap and HTTP POST:

1. Hold C4 events themselves — **zero** POST.
2. Affected pools = source `gold:Fs` and dest `gold:Fd` of any held C4 event.
3. Hold later cost-dependent posts on those pools, **including** unbound dest sales without `lotId`.
4. Hold durable descendants of those held posts.
5. Independently eligible unrelated traffic (other pools, cash contribution, manufactured B5, C3-unrelated settlements) still POSTs.

**W16-U:** after local W2 held, sell **1** g legacy `gold:750` with no `lotId`. Local COGS would be **10,100,000**. Server without C4 still sees **26** / **260,000,000** and would allocate **10,000,000**. Required: **zero** POST (hold) or deterministic local rejection.

**Accountant decision requested:** confirm these integrity rules as conditions of any later activated no-loss path. They are not executable evidence.

### 3.7 Deterministic positive and negative accounting witnesses

All rows below are **design oracles**. They are **not** executed implementation evidence. POLICY-BLOCKED rows are **not** approved financial oracles.

**Negative-row invariant:** every Reject / fail-closed witness asserts **no** new accounting event, **no** movement, **no** journal, **no** outbox delta, **no** lot-remaining delta, and **no** policy-provenance write.

Common opening unless noted: owned source lot `L740` remaining **150** g `gold:740`; pool 150 g / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000**; cashbox `CB1`.

#### Positive witnesses (no-loss candidate; still unapproved)

| ID | Witness | Expected |
| --- | --- | --- |
| W1 | Display-only 100 g @ 740 → equiv @ 750 | Pure **74**; display **`98.666666666667`**; events/journals/movements/outbox **0** |
| W2 | Exact no-loss 75 g @ 740 → 74 g @ 750 | Pure **55.5** both; source **75** / **750,000,000**; dest **100** / **1,010,000,000**; total **1,760,000,000**; journal Dr dest / Cr source **750,000,000**; GL net **0**; 1 event; outbox **+1**; child **74** g |
| W3 | Fractional no-loss 37.5 g @ 740 → **37** g @ 750 | Pure **27.75** both; allocated **375,000,000**; source rem **112.5** / **1,125,000,000**; dest **63** / **635,000,000**; total **1,760,000,000**; journal Dr/Cr **375,000,000** |
| W4 | Full depletion: all **150** g @ 740 → **148** g @ 750 | Pure **111** both; source **0** / **0**; dest **174** / **1,760,000,000**; journal Dr/Cr **1,500,000,000** |
| W4-R | Nonzero residual split then full depletion | See §3.2; totals **271** |
| W18 | Reversal with no later pool consumption | Pools restored; reversal journal Dr source / Cr dest original Toman; outbox **+1** |

#### Negative / fail-closed witnesses (candidate)

| ID | Witness | Expected |
| --- | --- | --- |
| W5-C | F8 verified-loss mass; **no D6 policy** | **Reject**; negative-row invariant. D6 remains blocked |
| W5-Z | Dest recovered **0** g | **Reject**; carrying not parked on zero qty |
| W7 | Denied actor permission | **Reject**; negative-row invariant |
| W8 | Consume 76 g from 75 g lot remaining | **Reject** |
| W9 | Unknown / incompatible fineness | **Reject** |
| W10 | Assay mismatch; no transform command | Provenance only; **0** movements/journals/outbox; **not** auto loss |
| W11 | Display dest `98.666666666667` used as physical dest | **Reject** |
| W12 | Duplicate identical request | Idempotent replay **+0** |
| W13 | Same command id, changed dest grams | Conflict **reject**; original unchanged |
| W14 | Atomic rollback after source delta, before dest | No remaining/journal/outbox change |
| W16 | Local C4 event before authorized sync | **Zero** HTTP POST; pending retained |
| W16-U | Held W2 + unbound dest sale 1 g | **Zero** POST (or local reject); COGS mismatch **10,100,000** vs **10,000,000** |
| W16-I | Unrelated cash contribution while W2/W16-U held | Still **POSTs**; B5 preserved |
| W17 | Dependent settlement of held W16-U sale | Held pre-transport |
| W19 | Reversal after dest **child** sale consumption | **Reject** |
| W19-P | Reversal after independent dest-pool sale; pooled carrying deficit | **Reject**; later COGS unchanged |
| W20 | Nonrepresentable auto dest 1 g @ 740 → dest @ 750 from scale-12 | **Reject** |
| W21 | Custody lot transform | **Reject** |
| W22 | Two source lots melted together | **Reject** |
| W24 | Pure-metal gain \(P_d > P_s\) | **Reject** |
| W25 | Same-key recast `gold:750` → `gold:750` | **Reject** |

W5-A / W5-B / W23-C / W23-A / W23-S remain **out of this candidate** because D6 and D8 stay blocked.

---

## 4. Explicit blocks (unchanged)

| ID | Status |
| --- | --- |
| **D6** | Verified-loss A/B/C **not selected**. Loss path cannot post. |
| **D7** | Normal vs abnormal vs unexplained shortage **blocked**. No auto tolerance. |
| **D8** | Processing-fee recognition and capitalization **blocked**. |
| **D12 / ACC-20** | Versioned `policyId` + approver provenance still required **before** any later activation. |
| **ACC-21** | No statutory / tax / FX / NRV compliance claim. |

A pure decrease \(0 < P_d < P_s\) under this candidate is **Reject**, not silent no-loss and not auto loss.

---

## 5. Accountant recording block (D5/D9 approval still blank — do not pre-fill)

Partial owner-transmitted feedback (`7895483482`) is **not** entered as D5/D9 approval. The fields below remain pending.

| Field | Value |
| --- | --- |
| Specialist accountant name | _pending_ |
| Date | _pending_ |
| D5 pooled WAC transfer | _pending approve / reject / revise_ |
| Integer residual / full-depletion rule | _pending_ |
| `inventory_gold` / `acct-1400` + `gold:<F>` mapping | _pending_ |
| D9 reject-only on accepted variable-scale `ZarExactDecimal` (no named \(S\)) | _pending_ |
| First-slice bounds (§3.5) | _pending_ |
| Reversal + pre-transport containment | _pending_ |
| Witness matrix as design oracle | _pending_ |
| D6 / D7 / D8 | Remain **blocked** unless a later separate decision |
| Policy ID / version if approved | _pending_ |
| Implementation authorization | **Separate**; this approval, if later recorded, still does **not** authorize code |

---

## 6. Requirement traceability

| ID | InitialStatus | This package | Product / package claim |
| --- | --- | --- | --- |
| **MLT-03** | PLANNED | No-loss candidate submitted for accountant review | **Not closed**; unimplemented |
| **TX-15** | PLANNED | Inventory adjust / melt / shortage still unimplemented; loss path blocked | **Not closed**; unimplemented |
| MLT-02 | PARTIAL | Coordination only | Remains **PARTIAL** |
| MLT-04 | PARTIAL | Coordination only | Remains **PARTIAL** |
| ACC-14 | BASELINE | Display conversion preserved | Unchanged |
| ACC-15 | BASELINE | Pooled WAC transfer proposed | Unchanged |
| ACC-16 | PARTIAL | No new sale COGS path | Unchanged |
| ACC-17 | BASELINE | Residual-on-full-depletion coordination | Unchanged |
| ACC-20 | DECISION | Specialist approval still required | **Open** |
| ACC-21 | DECISION | No statutory claim | **Open** |

---

## 7. Governance

- Docs-only. No Flutter, engine, schema, PocketBase, workflow, or production changes.
- No merge of Draft #210 or Draft #211.
- Reviewed C4 design HEAD remains `7dd34ffec12a55cc35df0e3166b552babdb9e700`.
- Actual CI on stacked Draft #211: GitGuardian **SUCCESS**; Phase A2 / Supply / secrets-scan / dependency-sbom **not triggered**. Workflows not modified. Not a five-check pass.
- Do not recursively pin documentation CI.
- Do not treat this package as independently authenticated specialist approval or policy activation.
- Partial owner-transmitted feedback `7895483482` is recorded. Owner research-based DEV policy path `7895609274` is recorded. Reviewed amendment `v0.1` @ `8f1eee1…` is **NOT ACCEPTED** (`6432855199`). `C4-NOLOSS-DEV-GOV-v0.2` is independently accepted at DEV/LAB policy-governance scope (`6432882886` @ `e4a3ba9…`). Integer Toman storage is preserved. §5 remains pending as authenticated specialist approval. Commercial/production still requires that specialist gate. The lab-only exception (ADR §10.2) is not effective until separate owner implementation authorization and does not fill §5.

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**

This file remains the specialist-decision record. Isolated DEV/LAB package acceptance does not fill §5 or commercially activate D5/D9. C5 implementation remains unauthorized.
