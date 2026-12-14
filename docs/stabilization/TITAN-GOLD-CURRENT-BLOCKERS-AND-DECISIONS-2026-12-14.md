# TITAN GOLD — Current blockers and decision register (2026-12-14)

**Authority:** Current consolidated blocker / open-decision register for the documentation gate.  
**Preserves:** `E0-CORRECTED-BLOCKERS-2026-12-10.md` as historical planning snapshot (not deleted).  
**Not:** authorization to implement follow-ups listed here.

Severity: **P0** production/integrity stop · **P1** blocks next package quality · **P2** product completeness · **P3** polish/commercial.

| Item | Requirement IDs | Severity | Evidence / note | Dependency | Intended package | Owner/accountant decision? |
| --- | --- | --- | --- | --- | --- | --- |
| Historical WAC reconstruction | ACC-15, ACC-16, ACC-18 | P1 | Policy-blocked in C5 suite; C2/C3 leave historical reconstruction open | Accountant policy | E1 residual / POLICY then E3 | **Yes** |
| Backdated correction policies | ACC-18, ACC-19 | P1 | C3 rejects unsafe backdating; full historical correction policy open | Historical WAC | POLICY / E3 | **Yes** |
| Mixed-cost purchase returns | ACC-09, ACC-16 | P1 | Policy-blocked scenario in C5 | Cost policy | POLICY | **Yes** |
| Zero-COGS return policy | ACC-09, ACC-16 | P1 | Policy-blocked; explicit zero carrying is a different accepted control | Cost policy | POLICY | **Yes** |
| Formal FX / accounting policy | FX-04, ACC-20 domain overlap | P1 | Policy-blocked; managerial FX ≠ formal books | Specialist | POLICY / R | **Yes** |
| Inflation / NRV | ACC-21 area, CAP valuation | P1 | Policy-blocked; RPT/CAP honesty incomplete without policy | Specialist | POLICY / R | **Yes** |
| ACC-20 open | ACC-20 | P0/P1 | Register DECISION; unchanged InitialStatus | Legal/accountant | POLICY / R | **Yes** |
| ACC-21 open | ACC-21 | P0/P1 | Register DECISION; unchanged InitialStatus | Legal/accountant | POLICY / R | **Yes** |
| RPT-14 professional report pages | RPT-14 | P2 | Remains **DESIGN** | GATE-06 / design | D then E4 | Design + owner |
| Live backup v11 lab SKIP | SYS-07, SYS-12 | P2 | Flutter 1 SKIP without lab credentials — **not PASS** | Lab credentials | E3 | Ops owner for lab |
| Biometric / workspace auth blockers | UX-16, SYS-16, SYS-13 | P1 | E0 blockers: unit/widget only; workspace resolve 404 history | Auth design | E3 | Owner for auth modes |
| Full device + Windows acceptance | UX-*, GATE-*, SYS-* | P2 | P6-I1 OPEN; Windows design blocked/incomplete | GATE-06 | D / E3 / E5 | Owner |
| Security, upgrade, migration, cutover, rollback | SYS-14, SYS-15, GATE-02… | P0 | Lineage tests ≠ full product cutover proof | Ops | E3 / E5 | Owner before prod |
| Six-industry specialization | PRD-04, GLD/MLT/FX/COIN/SLV/JWL/MIX | P1 | Lab defaults ≠ five paths each | E1 core accepted | **E2 (proposed)** | Owner for UAT |
| Remaining design acceptance | UX-01, GATE-06 | P1 | P6.2 REJECTED; GATE-06 open | Design process | D | **Yes** |
| ECC FALLBACK / independent review limits | GATE-04 process | P2 | ECC FALLBACK; no invented agent execution | ECC pilot | Process | Review when changing |
| **C5 integrity follow-up: fulfilment `at` vs event `effectiveAt`** | ACC-07, ACC-18, GATE-05 integrity, SYS-05/06 | P1 | Synthetic corrupted fulfilment may keep a **valid same-workspace** `eventId` while `at` ≠ authoritative event `effectiveAt`. Normal posting uses authoritative effective dates. Current guards check event existence, workspace, and temporal bounds vs obligation/cutoff — **complete corruption-case timestamp equality coverage is not established**. Do **not** claim arbitrary corrupted historical evidence is fully covered. | C5 accepted; needs focused verification design | **E3/E5 integrity** (not authorized by docs gate) | Possibly accountant if policy expands |

## Explicit non-claims

- Policy-blocked and SKIP tests are **not** PASS.
- E1-C5 DEV acceptance does **not** close GATE-05 product acceptance.
- Development-branch evidence ≠ production status.

## Pointers

- Project state: `docs/product/TITAN-GOLD-PROJECT-STATE.md`
- Current coverage matrix: `docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.*`
- E0 historical blockers: `docs/stabilization/E0-CORRECTED-BLOCKERS-2026-12-10.md`
