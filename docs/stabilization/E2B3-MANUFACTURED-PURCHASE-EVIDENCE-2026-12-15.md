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
| Bounded acquisition baseline (pre-R1–R6) | `3da929b3f4381dc1ad200dd3756500dce76c3412` |
| Targeted integrity closure (R1–R6) | `5dfaa00c498ccca083b8d2f78e04d28f838fcd11` |
| Final targeted residuals (F1–F2) | `14bc4cefa6e12eb209500988bfb2ef2ae1458cd4` |
| Reviewed / CI-verified HEAD | `14bc4cefa6e12eb209500988bfb2ef2ae1458cd4` |
| Evidence HEAD | *(docs tip after F1–F2 pin; see git)* |
| Draft PR | [#201](https://github.com/sepehrraeisi/ZAR/pull/201) — Draft/unmerged; base `feature/e2b2-manufactured-pricing` |

## Scope delivered (DEV)

- Narrow flag `manufacturedPurchaseReceiveEnabled` (does **not** unlock sales / returns / Quick Add / transfers).
- Purchase agreement → linked supplier prepayment → complete-piece receipt → payable settlement on the **one** E1 accounting engine.
- **B3-R1:** Authoritative SQLite catalog + B2 pricing snapshot binding (`resolveAuthoritativeManufacturedPurchaseBinding`); caller maps equality-checked only after durable resolve; session via `ZarManufacturedPurchaseAuthority`.
- **B3-R2:** Manufactured receipt with `transferControl=false` rejected (custody out of scope).
- **B3-R3:** Workspace-unique `linkedTradeId`; manufactured-linked prepay/supplier/line guards; excess prepay rejected; customer advance to manufactured purchase denied; closed/cancelled tradeId reuse rejected.
- **B3-R4:** `specific_identification` enforced for `mgold:piece:*`; non-SID `jewelryCostMethod` rejects receipt.
- **B3-R5:** `zar_e2b3_manufactured_purchase_residual_test.dart` — real `zar_acct_mgold_*` SQL equality, full accounting slice, file reopen, `debugFailAt: before_commit` after receipt.
- **B3-R6:** Sales/opening/transfer/returns/Quick Add/SKU buy denied; PB fail-closed; purchase-return gate on genuine received piece (B4 boundary).
- **B3-F1:** Bidirectional `linkedTradeId` reserve at `_tradeAgreement` — any prior obligation with a manufactured asset blocks reuse; new manufactured buy blocked if tradeId exists (legacy or manufactured history).
- **B3-F2:** PB `zarAccountingRejectManufacturedFinancial` inspects `assetType` (`manufactured` / `manufacturedGold` / `mgold`) before gold fallback on `tradeAgreement` + `openingInventory`; `pocketbase_manufactured_failclosed_test.py` uses `/api/zar/accounting/snapshot` durable equality + `zar_accounting_obligations`.
- Fixtures A–D independent literals (7 lifecycle events / 7 pending outbox).
- Original suite integrity regressions preserved.

## B3-R1…R6 residual results (local)

| Residual | Test group | Result |
| --- | --- | --- |
| B3-R1 | authoritative durable binding (9 denial/replay paths) | PASS |
| B3-R2 | custody `transferControl=false` | PASS |
| B3-R3 | tradeId / prepay / cancel reuse / overpay / post-receipt | PASS |
| B3-R4 | non-SID policy + SID layer 12,800,000 | PASS |
| B3-R5 | file reopen + mid-tx rollback after receipt | PASS |
| B3-R6 | scope denials + Quick Add + received-piece purchase-return gate | PASS |
| B3-F1 | legacy↔manufactured tradeId (A–G) + durable SQLite | PASS |
| B3-F2 | PB deny 1–7c + legacy accept 8 (snapshot equality) | PASS |

## Independent fixture A–D (expected = observed)

| Stage | Events (lifecycle) | Pending outbox | Cash | Notes |
| --- | ---: | ---: | ---: | --- |
| A dual agreements | 2 | 2 | 50,000,000 | Journals +0 vs seed; no mgold inv/AP |
| B prepay 5M → L1 | 3 | 3 | 45,000,000 | Advances 5M; AP 0 |
| C receive pA | 4 | 4 | 45,000,000 | Inv+12.8M; AP-A 7.8M; SID layer 12.8M |
| D1 receive pB | 5 | 5 | 45,000,000 | Inv+19.2M; AP total 27M |
| D2 two payablePayments (atomic) | 7 | 7 | 18,000,000 | AP 0; melted layer 200M unchanged; rev/COGS/GP 0 |

Final manufactured inventory **32,000,000** (pA 12.8M + pB 19.2M SID).

## Verification (local + CI on `14bc4ce…`)

| Check | Result |
| --- | --- |
| `zar_e2b3_manufactured_purchase_test.dart` | 5/5 PASS |
| `zar_e2b3_manufactured_purchase_residual_test.dart` | **7/7 PASS** (R1–R6 + F1) |
| B1 + B2 suites | 38/38 PASS |
| Industry / E2-A (`zar_e2a_industry_capabilities_test.dart`) | 15/15 PASS |
| Full Flutter | **867 passed / 1 skipped** (CI snapshot env) |
| `flutter analyze --no-fatal-infos` | SUCCESS, **25** info diagnostics |
| E1-C5 Dart parity | 34/34; RejectionChecks=19 |
| E1-C5 PB parity + sync | 34/34; RejectionChecks=19; sync=PASS |
| `pocketbase_manufactured_failclosed_test.py` | PASS (9 rejects + 2 legacy accepts; snapshot + obligations) |
| Web release build | SUCCESS |
| CI (Draft PR #201, tip `14bc4ce…`) | flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian — **all SUCCESS** |
| CI runs | *(GitHub Actions on commit `14bc4ce…`; five checks green per branch subscription)* |
| `TITAN-GOLD-REQUIREMENTS.csv` | byte-stable (`0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`) |

## Explicit non-claims / deferred

- No B4 sales / COGS / sale returns.
- No purchase returns; no SKU-WAC; no custody inventory acquisition.
- Quick Add manufactured remains denied (broad flag off).
- Manufactured PB financial sync deferred to B5 — unsupported server paths fail-closed; existing C5 parity ≠ manufactured cross-platform parity claim.
- ACC-20/21 OPEN; GATE-05/06 OPEN; P6-I1 OPEN; ECC FALLBACK.
- InitialStatus ×153 unchanged.
- Draft PRs #198/#199/#200 remain Draft/unmerged.

**Final disposition:** **E2-B3 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**