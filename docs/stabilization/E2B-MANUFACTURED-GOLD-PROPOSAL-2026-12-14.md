# E2-B — Manufactured gold specialization (PROPOSAL ONLY)

**Status:** PROPOSAL POINTER — superseded for design review by  
`docs/stabilization/E2B-MANUFACTURED-GOLD-DESIGN-CONTRACT-2026-12-14.md`  
(**E2-B — DESIGN REVIEW — IMPLEMENTATION NOT AUTHORIZED**).  
**Depends on:** E2-A **ACCEPTED — DEV SCOPE ONLY** (reviewed HEAD `932c8d3484b6e697179c4a04b01a86a583cdc0e0`); E1-A…E1-C5 DEV accepted.  
**Umbrella:** `docs/stabilization/E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md`.  
Do **not** implement from this sketch or from the design contract without a separate implementation authorization.

---

## Goal

Deliver bounded, testable **manufactured-gold (مصنوعات)** five-path operational specialization on the **single** canonical accounting engine — real buy/sell/inventory/reporting behavior for piece/product identity, not label-only adaptive copy.

Preserve all six industries and mixed workspaces; E2-B does **not** claim completion of MLT/FX/COIN/SLV/JWL/MIX specialization.

---

## Scope (proposed)

### In scope (if authorized)

1. Manufactured-gold activity readiness distinct from melted gold (GLD-01).
2. Product/piece identity: gross/net weight, fineness, stone/component weight separation where required (GLD-02).
3. Labour/fee (اجرت) models: weight-based / toman / percent with explicit cost vs price vs tax bases (GLD-03) — fixtures before any enablement.
4. Manufactured-specific inventory carrying and sales reporting (GLD-04) without silently reusing melted-gold WAC pools.
5. Application-command gates: purchase/sale/Quick Add for manufactured identities honor E2-A enabled-asset / capability authority.
6. Exact numerical fixtures for at least: purchase agreement → partial delivery → settlement; sale with labour line; inventory valuation after multi-piece receipts; reject cross-merge into melted `gold:<fineness>` identity without explicit conversion policy.

### Out of scope

- Melted-gold purity conversion / melt ops (E2-C / TX-15).
- FX formal policy (FX-04 remains DECISION).
- Jewelry Specific Identification catalog (E2-G / JWL-*).
- Shared PocketBase industry configuration (E3).
- Final UI / GATE-06 closure / production enablement.
- Second accounting engine or ledger fork.
- Automatic transition from E2-A acceptance.

---

## Primary Requirement IDs

| ID | Role in E2-B |
| --- | --- |
| **GLD-01** | Independent manufactured shop paths vs melted |
| **GLD-02** | Piece/product identity, gross/net, stone weight |
| **GLD-03** | Labour/fee/discount pricing bases + fixtures |
| **GLD-04** | Manufactured inventory/sales reporting |

Related (coordinate, not claimed closed by E2-B alone): TX-14 (discount/labour ops), ACC cost/obligation IDs from E1-C*, PRD-04/08/10 readiness surfaces already bounded by E2-A DEV.

---

## Accounting / policy dependencies

| Topic | Dependency | Disposition |
| --- | --- | --- |
| Cost layers / COGS | E1-C2 / E1-C5 DEV | Reuse; no second engine |
| Obligations / delivery / settlement | E1-C1 / C5 | Reuse |
| Historical WAC / zero-COGS return | Policy open | Do not close via E2-B |
| ACC-20 / ACC-21 | OPEN | Remain open |
| FX-04 | DECISION | Untouched |
| Labour capitalized vs expense | May need owner/accountant note | Capture as DECISION if fixture requires |
| GATE-05 product | OPEN | E2-B ≠ product GATE-05 |
| GATE-06 / P6-I1 | OPEN | No visual acceptance claim |

---

## Dependencies (engineering)

1. E2-A DEV accepted — enabled assets, industry authority, Quick Add compound identity.
2. E1-C5 parity counts must not regress for overlapping commands.
3. Asset identity keys for manufactured pieces must be explicit (no silent default to `gold:<fineness>` melted identity).
4. Feature registry: manufactured readiness must not advertise undeveloped paths as finished (PRD-11).

---

## Numerical fixtures (directional — finalize in authorized package)

Exact literals are **set in the authorized implementation task**, not invented here. Minimum fixture families:

| Fixture | Intent |
| --- | --- |
| A — Purchase + partial receive | Piece qty/weight nets; carrying cost exact; open AP remainder |
| B — Sale with labour line | Revenue vs labour/fee components separated; COGS from manufactured layers only |
| C — Multi-piece inventory valuation | Sum of piece carrying equals report row; no melted-pool bleed |
| D — Rejected cross-identity | Attempted post using melted identity under manufactured-only capability → deny; durable unchanged |
| E — Disable manufactured asset | New trade denied; explicit delivery of existing obligation allowed (E2-A semantics) |

All rejection/identical-replay cases must assert: no new AccountingEvent/JournalEntry/movement/obligation mutation; durable canonical equality; opsWriter skipped when appropriate.

---

## Acceptance criteria (package DEV — still ≠ product)

1. GLD-01…04 have bounded DEV evidence with named fixtures, tests, and SHA — InitialStatus unchanged.
2. No second financial engine; E1-C5 Dart/PB parity counts preserved for overlapping commands.
3. Manufactured identity never silently collapses to melted gold.
4. E2-A industry authority honored on buy/sale/Quick Add for manufactured assets.
5. Coverage matrix + blockers + Project State updated; Draft PR remains unmerged until owner process says otherwise.
6. No claim of product readiness, production activation, GATE-06, or shared PB industry config.
7. Separate authorization task required before coding; ECC FALLBACK honesty if agents used.

---

## Explicit non-authorization

This proposal does **not** authorize implementation, merge, force-push, production deploy, or E2-C…H work.
