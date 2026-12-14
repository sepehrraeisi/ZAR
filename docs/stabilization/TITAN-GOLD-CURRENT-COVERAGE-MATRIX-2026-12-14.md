# TITAN GOLD — Current Requirement Coverage Matrix (2026-12-14)

**Authority:** Current documentation-gate coverage matrix. Preserves E0 corrected matrix as historical audit snapshot.
**Not:** product acceptance, production readiness, or InitialStatus mutation.

- Register IDs: **153** (exact).
- InitialStatus values: preserved from `docs/product/TITAN-GOLD-REQUIREMENTS.csv`.
- E1-C5 accepted reviewed HEAD: `7e68311653c24545f5bea643696b6a63f45f71e7`.
- E1-C5 implementation: `08281918b17bcd344ccaf3ea487cee3a73ca1fd7` (Draft PR #196).
- Historical E0 matrix: `docs/stabilization/E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv` (do not rewrite).

## Coverage bucket counts

| Bucket | Count |
| --- | ---: |
| ACCEPTED_BOUNDED_DEV_PACKAGE | 53 |
| BLOCKED_POLICY | 7 |
| DESIGN_ONLY | 31 |
| NOT_IMPLEMENTED | 20 |
| PARTIAL_IMPLEMENTATION | 42 |

## Machine-readable matrix

Full ID-by-ID rows: [`TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv`](./TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv).

## Category meanings (do not conflate)

- `NOT_IMPLEMENTED` — no meaningful implementation evidence.
- `DESIGN_ONLY` — design/open visual or report design (e.g. RPT-14, GATE-06).
- `PARTIAL_IMPLEMENTATION` — code/tests exist but incomplete vs acceptance criteria.
- `VERIFIED_DEV_EVIDENCE` — verified tests without a bounded package acceptance.
- `ACCEPTED_BOUNDED_DEV_PACKAGE` — engineering package accepted **DEV SCOPE ONLY**; OwnerProductAcceptanceStatus remains NOT_ACCEPTED.
- `BLOCKED_POLICY` — accountant/owner policy decision required (ACC-20/21, etc.).
- Owner product acceptance and production readiness are **separate columns** and remain NOT_ACCEPTED / NOT_READY for all 153 IDs in this gate.

## Notable open IDs

- ACC-20, ACC-21 — BLOCKED_POLICY.
- RPT-14 — DESIGN_ONLY.
- GATE-05 — ACCEPTED_BOUNDED_DEV_PACKAGE via E1-C5 (parity evidence); **not** product GATE acceptance.
- GATE-06 — still open / DESIGN_ONLY.

