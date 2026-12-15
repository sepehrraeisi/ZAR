# E2-B3 — Manufactured Gold Purchase, Receiving & Specific Identification Cost Layers

**Package status:** **ACCEPTED — DEV SCOPE ONLY**  
**Not:** product acceptance, GLD-01/02/04/TX-14 completion, sales/B4, purchase returns, SKU-WAC, tax liability posting, readiness promotion, production.

**Primary Requirement IDs (coordination only):** GLD-01, GLD-02, GLD-04 (acquisition cost foundation only), ACC-14…18 where applicable, TX-01/02/05/14 — **incomplete**.  
**ACC-20 / ACC-21:** remain **OPEN**.

## Independent acceptance (immutable)

| Role | Exact SHA |
| --- | --- |
| Accepted reviewed HEAD (docs tip + five CI green) | `f4fbbedee81d4672575351a70fd2ec72cf67e0be` |
| Accepted F1–F2 implementation | `14bc4cefa6e12eb209500988bfb2ef2ae1458cd4` |
| Prior R1–R6 integrity implementation | `5dfaa00c498ccca083b8d2f78e04d28f838fcd11` |
| Bounded acquisition baseline | `3da929b3f4381dc1ad200dd3756500dce76c3412` |
| Final Phase A2 CI run | `49534605060` |
| Final Supply Chain CI run | `49534605058` |
| Draft PR | [#201](https://github.com/sepehrraeisi/ZAR/pull/201) — Draft/unmerged; base `feature/e2b2-manufactured-pricing` |

Do **not** reopen this accepted package for unrelated work. Later docs commits must not rewrite the reviewed SHA above.

## Design / prior acceptance baselines

| Role | SHA / note |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| E2-B numerical-final content | `ee932d5261339bcc377362507e3ccbf4eb228bbf` |
| E2-B1 ACCEPTED — DEV SCOPE ONLY | impl `deb39f9…` / CI `c6c5c27…` / evidence `f9ac61f…` |
| E2-B2 ACCEPTED — DEV SCOPE ONLY | impl `91a5b19…` / CI `9366ef7…` / evidence `e676c85…` |

## Scope delivered (DEV)

- Narrow flag `manufacturedPurchaseReceiveEnabled` (does **not** unlock sales / returns / Quick Add / transfers).
- Purchase agreement → linked supplier prepayment → complete-piece receipt → payable settlement on the **one** E1 accounting engine.
- **B3-R1:** Authoritative SQLite catalog + B2 pricing snapshot binding.
- **B3-R2:** Manufactured custody receipt (`transferControl=false`) rejected.
- **B3-R3:** Workspace-unique `linkedTradeId`; manufactured-linked prepay/supplier/line guards.
- **B3-R4:** `specific_identification` for `mgold:piece:*`.
- **B3-R5:** Real SQLite durable equality, reopen, mid-tx rollback after receipt.
- **B3-R6:** Scope denials + purchase-return gate on genuine received piece.
- **B3-F1:** Bidirectional manufactured tradeId reserve at `_tradeAgreement`.
- **B3-F2:** PB `assetType` manufactured fail-closed before gold fallback.
- Fixtures A–D independent literals (7 lifecycle events / 7 pending outbox).

## Residual results (accepted)

| Residual | Result |
| --- | --- |
| B3-R1…R6 + B3-F1 | 7/7 PASS |
| A–D main suite | 5/5 PASS |
| Flutter | **867 PASS / 1 SKIP** |
| Analyze | exit 0 / 25 infos |
| E1-C5 Dart/PB aggregate+semantic | 34/34 |
| Exact hydration | 34/34 |
| Durable rejection | 19 |
| Server corruption | 13/13 |
| Live outbox sync | PASS |
| PB manufactured fail-closed | 9 HTTP 400 + 2 legacy accepts |
| Web release | SUCCESS |

## Independent fixture A–D (expected = observed)

| Stage | Events (lifecycle) | Pending outbox | Cash | Notes |
| --- | ---: | ---: | ---: | --- |
| A dual agreements | 2 | 2 | 50,000,000 | Journals +0 vs seed; no mgold inv/AP |
| B prepay 5M → L1 | 3 | 3 | 45,000,000 | Advances 5M; AP 0 |
| C receive pA | 4 | 4 | 45,000,000 | Inv+12.8M; AP-A 7.8M; SID layer 12.8M |
| D1 receive pB | 5 | 5 | 45,000,000 | Inv+19.2M; AP total 27M |
| D2 two payablePayments (atomic) | 7 | 7 | 18,000,000 | AP 0; melted layer 200M unchanged; rev/COGS/GP 0 |

Final manufactured inventory **32,000,000** (pA 12.8M + pB 19.2M SID).

## Explicit non-claims / deferred

- No B4 sales / COGS / sale returns (authorized separately after this acceptance).
- No purchase returns activation in B3; gate only.
- No SKU-WAC; no custody inventory acquisition.
- Quick Add manufactured remains denied (broad flag off).
- Manufactured PB financial sync deferred to B5.
- ACC-20/21 OPEN; GATE-05/06 OPEN; P6-I1 OPEN; ECC FALLBACK.
- InitialStatus ×153 unchanged; `TITAN-GOLD-REQUIREMENTS.csv` byte-stable.
- Draft PRs #198/#199/#200 remain Draft/unmerged.

**Final disposition:** **E2-B3 — ACCEPTED — DEV SCOPE ONLY**
