# E2 — Six-industry specialization (PROPOSAL ONLY)

**Status:** Proposal for separate review and authorization.  
**Not authorized** by the Documentation & Project Memory Synchronization Gate.  
**Do not implement** from this document alone.

**Depends on:** Accepted E1-A…E1-C5 DEV SCOPE ONLY; E0 planning baseline; open GATE-06 for visual specialization (functional industry engines may proceed under engineering-first ADR only if separately authorized).

---

## Goal

Deliver bounded, testable specialization for **all six industries** plus **mixed-industry workspaces**, without a second accounting engine and without claiming product acceptance from green CI.

Industries (preserve all):

1. Manufactured gold (GLD-*)
2. Melted gold (MLT-*)
3. FX (FX-*)
4. Coins and bars (COIN-*)
5. Silver (SLV-*)
6. Jewelry (JWL-*)
7. Mixed workspaces (MIX-*, PRD-04)

Also related ops IDs often packed with E2: TX-14…TX-18 (discount/melt/conversion/bank/check) — may split if policy-blocked.

---

## Proposed subpackages

| Subpackage | Focus | Primary Requirement IDs | Dependencies |
| --- | --- | --- | --- |
| **E2-A** | Industry profile registry, enable/disable assets, mixed workspace selection without ledger fork | PRD-04, PRD-08…PRD-11 (as applicable), MIX-* | E1-A authority; no foundation prod enable |
| **E2-B** | Manufactured gold five-path workflows + fixtures | GLD-* | E2-A; ACC cost/obligation from E1-C* |
| **E2-C** | Melted gold identity, purity provenance, weight quotes | MLT-* | E2-A; ACC-13/14 |
| **E2-D** | FX multi-currency catalogs, separate cost pools, reject missing currency | FX-01…FX-03 (FX-04 POLICY remains open) | E1-C2; ACC-20/FX-04 **not** closed by E2-D |
| **E2-E** | Coins/bars counts, types, no silent gold default | COIN-* | E2-A |
| **E2-F** | Silver ≠ gold, independent cost pool | SLV-* | E1-C2 |
| **E2-G** | Jewelry piece catalog, stone/metal split, no fabricated average | JWL-* | E2-A; ACC cost rules |
| **E2-H** (optional later) | Bank/POS/check instruments | TX-17, TX-18 | Design + policy; may defer |

Each subpackage requires its own TDD fixtures, Draft PR, ECC FALLBACK honesty, and independent review. Do not reopen E1-C* for unrelated industry UI.

---

## Independent numerical fixtures (examples — to be finalized per subpackage)

| Industry | Fixture sketch | Expected |
| --- | --- | --- |
| Manufactured gold | Buy 100g @ known cost; sell 40g; remainder carrying exact | COGS/residual match E1-C2 rules; industry UI labels only |
| Melted | 100g @ 740 → pure/equivalent750 exact strings | No silent identity change |
| FX | USD 100.25 buy; separate EUR pool; missing code rejected | Pools isolated; no raw float |
| Coin | 10× type A ≠ weight-gold path | Count exact; type identity preserved |
| Silver | Silver qty/cost never merges into gold:750 layer | Fail closed on cross-asset |
| Jewelry | Piece cost trace on sale/return | No invented moving average across pieces |
| Mixed | Melted + USD + coin workspace | Dashboard/quick-add composition changes; **ledger engine unchanged** |

Exact expected values must be written **before** implementation in each package’s evidence plan.

---

## Acceptance criteria (package-level, still ≠ product acceptance)

1. All six industries selectable independently and in combination (PRD-04 semantics).
2. No second financial engine; canonical writer remains sole authority when foundation path is used in lab.
3. Shared Dart ↔ PocketBase parity preserved for overlapping accounting commands (do not regress E1-C5 counts).
4. Requirement Coverage Matrix updated per ID with SHA/tests/runtime — InitialStatus unchanged.
5. Policy IDs (ACC-20/21, FX-04, etc.) remain open unless owner ADR says otherwise.
6. GATE-06 / UX-01 not claimed closed by industry functional work.
7. Separate authorization task before coding; documentation gate does not start E2.

---

## Why not E3 first?

E3 (auth, sync lab SKIP, cutover, fulfilment `at`↔`effectiveAt` integrity follow-up) remains important. Unless a verified security/infra dependency blocks E2 lab work, **E2 is the expected next engineering package**. If biometric/workspace or integrity follow-up becomes a hard blocker for industry UAT, a **narrow E3 slice** may be authorized earlier — only via a separate decision record.
