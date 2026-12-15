# E2-B3 — Manufactured Gold Purchase, Receiving & Specific Identification Cost Layers

**Package status:** **NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**Not:** product acceptance, GLD-01/02/04/TX-14 completion, sales/B4, purchase returns, SKU-WAC, tax liability posting, readiness promotion, production.

**Primary Requirement IDs (coordination only):** GLD-01, GLD-02, GLD-04 (acquisition cost foundation only), ACC-14…18 where applicable, TX-01/02/05/14 — **incomplete**.  
**ACC-20 / ACC-21:** remain **OPEN**.

## Design / prior acceptance baselines

| Role | SHA / note |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| E2-B numerical-final content | `ee932d5261339bcc377362507e3ccbf4eb228bbf` |
| E2-B1 ACCEPTED — DEV SCOPE ONLY | impl `deb39f9…` / CI `c6c5c27…` / evidence `f9ac61f…` |
| E2-B2 ACCEPTED — DEV SCOPE ONLY | impl `91a5b19…` / CI `9366ef7…` / evidence `e676c85…` |
| Implementation HEAD | `3da929b3f4381dc1ad200dd3756500dce76c3412` |
| Reviewed / CI-verified HEAD | `45a7bf17c6d2258dc1d9278b231911fc064b0636` |
| Evidence HEAD | *(this docs tip; no further self-referential SHA churn)* |
| Draft PR | [#201](https://github.com/sepehrraeisi/ZAR/pull/201) — Draft/unmerged; base `feature/e2b2-manufactured-pricing` |

## Scope delivered (DEV)

- Narrow flag `manufacturedPurchaseReceiveEnabled` (does **not** unlock sales / returns / Quick Add / transfers).
- Purchase agreement → linked supplier prepayment → complete-piece receipt → payable settlement on the **one** E1 accounting engine.
- Binding: sealed catalog piece + immutable B2 pricing snapshot + explicit acquisition consideration.
- Specific-identification cost layers per `mgold:piece:*` (`jewelryCostMethod`); inventory_gold GL share without losing piece identity.
- Executory-only cancel when no prior prepay/receipt; E1 cancel blocked after prepay/receipt.
- Fixtures A–D independent literals (7 lifecycle events / 7 pending outbox).
- Integrity regressions: missing catalog/snapshot, tax-inclusive reject, duplicate/fractional receipt, bad location, sale denied, multi-AP, replay, rollback, SQLite reopen.

## Independent fixture A–D (expected = observed)

| Stage | Events (lifecycle) | Pending outbox | Cash | Notes |
| --- | ---: | ---: | ---: | --- |
| A dual agreements | 2 | 2 | 50,000,000 | Journals +0 vs seed; no mgold inv/AP |
| B prepay 5M → L1 | 3 | 3 | 45,000,000 | Advances 5M; AP 0 |
| C receive pA | 4 | 4 | 45,000,000 | Inv+12.8M; AP-A 7.8M; SID layer 12.8M |
| D1 receive pB | 5 | 5 | 45,000,000 | Inv+19.2M; AP total 27M |
| D2 two payablePayments (atomic) | 7 | 7 | 18,000,000 | AP 0; melted layer 200M unchanged; rev/COGS/GP 0 |

## Local verification (pre-CI)

| Check | Result |
| --- | --- |
| `zar_e2b3_manufactured_purchase_test.dart` | 5/5 PASS |
| B1 + B2 suites | PASS |
| Industry / E2-A suite | PASS (30) |
| Full Flutter | **860 passed / 1 skipped** |
| `flutter analyze --no-fatal-infos` | SUCCESS, **25** info diagnostics |
| E1-C5 Dart parity | 34/34; RejectionChecks=19 |
| E1-C5 PB parity + sync | 34/34; RejectionChecks=19; sync=PASS |
| Web release build | SUCCESS |
| CI (Draft PR #201) | flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian — all SUCCESS |
| CI runs | Phase A2 `49514375043`; Supply Chain `49514374760` |

## Explicit non-claims / deferred

- No B4 sales / COGS / sale returns.
- No purchase returns; no SKU-WAC; no custody inventory acquisition.
- Quick Add manufactured remains denied (broad flag off).
- Manufactured PB financial sync deferred to B5 — unsupported server paths remain fail-closed; existing C5 parity ≠ manufactured cross-platform parity claim.
- ACC-20/21 OPEN; GATE-05/06 OPEN; P6-I1 OPEN; ECC FALLBACK.
- InitialStatus ×153 unchanged; `TITAN-GOLD-REQUIREMENTS.csv` byte-stable.
- Draft PRs #198/#199/#200 remain Draft/unmerged.

**Final disposition:** **E2-B3 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
