# E2-B1 — Manufactured Gold Identity & Piece Foundation

**Package status:** **NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**Not:** product acceptance, GLD-01/02/03/04 completion, readiness promotion, B2–B5, production.

**Primary Requirement IDs (coordination only):** GLD-01, GLD-02 — **incomplete**; B1 does not claim complete acceptance of either ID.  
**GLD-03 / GLD-04:** remain incomplete / out of B1.

## Design baseline (immutable)

| Role | SHA |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| Numerical-final content | `ee932d5261339bcc377362507e3ccbf4eb228bbf` |
| E2-A accepted DEV | `932c8d3484b6e697179c4a04b01a86a583cdc0e0` (PR #198 preserved) |

## Implementation SHAs

| Role | SHA |
| --- | --- |
| Implementation content | `9c69ad932de62ef2725160865f1a91d611b5ad19` |
| Branch HEAD (CI tip) | `73d83dd7fe9f09051d2dd743f3754e3e001dc810` |
| Branch | `feature/e2b1-manufactured-identity` |
| Draft PR | [#199](https://github.com/sepehrraeisi/ZAR/pull/199) (base `feature/e2a-industry-capabilities`) |

## Scope delivered

1. **Identities:** `mgold:piece:<pieceId>`, `mgold:sku:<skuId>` — strict parse; reject empty/malformed/colon-bearing; no silent coerce to `gold:*`.
2. **Piece/SKU sealed contract:** count, G/S/N, fineness, exact pure-metal `P=N×F/1000`, ownership, cashbox, workspace isolation; unique pieces indivisible (`C=1`).
3. **Eligibility:** melted `gold:` ↔ manufactured `mgold:` isolation; `manufacturedGold` readiness remains **undeveloped**.
4. **Fail-closed financial posting:** purchase/sale/Quick Add/`ZarAssetPostingValidation` reject mgold until later B3/B4 flag authorization (`manufacturedFinancialPostingEnabled=false`).
5. **Persistence:** `zar_acct_mgold_catalog` (DDL schema 5); authorized create/read; SQLite reopen round-trip; duplicate/cross-workspace/unauthorized denial without partial write.

## Explicit non-claims / known limitations

- No B2 pricing / tax invoice settlement.
- No B3 purchase/receive/cost layers.
- No B4 sale/COGS/settlement/returns financial flows.
- No B5 reporting reconciliation package.
- No SKU-WAC; no historical reclassification; no PB shared industry config (E3).
- No `manufacturedGold` readiness promotion.
- GLD-01/02 not complete from B1 alone.

## Local verification

| Suite | Result |
| --- | ---: |
| `test/accounting/zar_e2b1_manufactured_identity_test.dart` | 17 PASS |
| `test/industry/` (E2-A exact replay regressions) | 30 PASS |
| `flutter test` (full) | 834 PASS / 1 SKIP |
| `flutter analyze --no-fatal-infos` | clean |

## Five required CI checks @ branch HEAD `73d83dd…`

| Check name | Conclusion | Job / check-run ID | Workflow run ID |
| --- | --- | ---: | ---: |
| `flutter-checks` | SUCCESS | `151997457747` | Phase A2 `49386099915` |
| `pocketbase-authorization` | SUCCESS | `151997457162` | Phase A2 `49386099915` |
| `secrets-scan` | SUCCESS | `151997454242` | Supply Chain `49386099694` |
| `dependency-sbom` | SUCCESS | `151997454739` | Supply Chain `49386099694` |
| `GitGuardian Security Checks` | SUCCESS | `151997417410` | (app check-run) |

## Governance preserved

InitialStatus ×153 · REQUIREMENTS.csv byte-stable · E2-A/E1 DEV acceptances · one engine · ACC-20/21 OPEN · GATE-05/06 OPEN · P6-I1 OPEN · ECC FALLBACK · PB industry E3 · no merge/force/prod · PR #198 preserved.

**Final disposition for this package tip:** **E2-B1 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
