# E2-B2 — Manufactured Gold Commercial Pricing & Versioned Policy Snapshots

**Package status:** **ACCEPTED — DEV SCOPE ONLY** (independent review 2026-12-15)  
**Not:** product acceptance, GLD-03/TX-14 completion, tax liability posting, financial sale posting, B3–B5, readiness promotion, production.

**Primary Requirement IDs (coordination only):** GLD-03, TX-14 — **incomplete**.  
**ACC-21 / ACC-20:** remain **OPEN**.

## Design / prior acceptance baselines

| Role | SHA / note |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| E2-B1 ACCEPTED — DEV SCOPE ONLY | impl `deb39f9…` / CI `c6c5c27…` / evidence `f9ac61f…` |
| Final F1–F3 implementation | `91a5b1967cf8c4daf51546b5238a8d2235cdbc8a` |
| Reviewed / CI-verified HEAD | `9366ef76e4c3e43c645b8b566e6fe49729504c8c` |
| Evidence HEAD | `e676c8540021ce3224b20fdac02b4ba56f59f653` |
| Draft PR | [#200](https://github.com/sepehrraeisi/ZAR/pull/200) — Draft/unmerged |

## Acceptance summary

Independent review confirmed B2-R1…R5 and F1…F3 closed within bounded DEV scope:

- Authoritative sealed catalog binding.
- Complete pricing policy persistence.
- Exact BigInt monetary calculations.
- Policy substitution prevention.
- Shared durable-row validator.
- Complete canonical pricing recomputation.
- Mathematically justified rounding residual.
- Five CI checks SUCCESS; Flutter 855/1; analyze 25 info; Dart/PB 34/34; RejectionChecks=19; sync PASS; web SUCCESS.
- Requirements and coverage CSVs InitialStatus unchanged; REQUIREMENTS.csv byte-stable.

Do **not** reopen B2 without a concrete integrity defect.

## Scope delivered (DEV)

- Deterministic commercial pricing calculator (ExactDecimal / integer-scaled).
- Labour / markup / discount / hypothetical tax-preview modes.
- Immutable versioned pricing snapshots with authorized SQLite persistence.
- Zero financial side effects from pricing/snapshot persistence.

## Explicit non-claims

Does **not** complete GLD-03 or TX-14. ACC-20/21 OPEN. No tax liability posting. No financial sale posting. ≠ product acceptance. B3+ requires separate authorization.

**Final disposition:** **E2-B2 — ACCEPTED — DEV SCOPE ONLY**
