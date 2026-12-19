# E2-C3 — Melted Gold Purchase, Sale, Settlement & Authoritative Lot Binding

**Package status:** **E2-C3 — NOT ACCEPTED — PENDING INDEPENDENT RESIDUAL REVIEW**  
**Owner authorization:** DEV SCOPE ONLY (2026-12-19 task package §1); covers C3 only — not C4, C5, production, merge, or product acceptance.  
**Residual engineering HEAD:** **`f0b1eff49a193ae8c83bb4be13134ac9d9043a2c`** — C3-R1…R6 integrity package after independent review `6425360079`; Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) Draft/unmerged.  
**Prior residual engineering HEAD:** **`8f777813108a73be098d8de4a4ffc57c77ea4df9`** (Phase A2 `50524221418` / Supply `50524221424`; Flutter **992 PASS / 1 SKIP**).  
**Prior engineering HEAD (review `6425360079`):** **`764918182fcf02d828fbf3e467d526d6c464fd90`**.  
**Prior documentation SHA:** **`117f2ef7c803b43a5aa4f2f030b464339822f4be`**. Docs CI `50478398473` / `50478398474` ran on **`c4019626f237fc759c1eed3756492b4e6dcc8681`**, not on `117f2ef…`.  
**Residual documentation SHA:** **`5969d3ceb26729cb238fdbfa444450c0e1a58840`** — docs-only after engineering `f0b1eff…`. Docs CI `50529765445` / `50529765464` ran on **`5969d3c…`**. **Do not treat documentation tip as engineering freeze** and **do not recursively pin**.  
**Not:** product acceptance, accounting-policy approval, production readiness, merge, FeatureRegistry readiness, GATE-06, RPT-14, or C4/C5 authorization.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **MLT-01**, **MLT-04**, **ACC-15**, **ACC-16**, **ACC-17**.  
**Coordination / preservation only:** **MLT-02**, **ACC-14** (accepted C2 envelope + agreedConsiderationToman at trade boundary).  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted E2-C design | `2acd182a71ca0fa5a2e110e94428639b17f6e9e8` |
| Frozen E2-B5 engineering | `e7ffd9474bdab27fa5bb3e6eea3b312fe1fd0e6a` |
| Frozen E2-C1 engineering | `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe` |
| Frozen E2-C2 engineering | `0d054fba7e4deb76fecb0a13e4b45ba61c02d638` |
| C2 acceptance review | `6422767391` |
| C2 acceptance documentation HEAD (branch base) | `52c4c7150b5f2308bcd98bfca9bf4aa8bc14473b` |
| Authoritative design contract | `docs/stabilization/E2C-MELTED-GOLD-DESIGN-CONTRACT-2026-12-18.md` (§§4.3–4.9, 6–8, 11–14; F1–F10) |
| Implementation branch | `feature/e2c3-melted-purchase-sale-lot-binding` (from C2 docs HEAD `52c4c71…`) |
| Draft PR base | `feature/e2c2-exact-weight-quotation` |
| Prior E2-C3 engineering HEAD (review `6425360079`) | `764918182fcf02d828fbf3e467d526d6c464fd90` |
| Prior E2-C3 residual engineering HEAD | `8f777813108a73be098d8de4a4ffc57c77ea4df9` |
| **E2-C3 residual engineering HEAD** | **`f0b1eff49a193ae8c83bb4be13134ac9d9043a2c`** |
| Draft PR | [#210](https://github.com/sepehrraeisi/ZAR/pull/210) — Draft/unmerged; **DEV implementation ≠ acceptance** |
| C2 CI baseline (immutable) | Flutter **963 PASS / 1 SKIP**; E1-C5 **34/34** |

---

## 2. Architecture invariants preserved

- One canonical accounting engine and `ZarFinancialCommands` / `ZarCanonicalLiveWriter` — no parallel accounting framework.
- Workspace-wide homogeneous WAC pools keyed by `gold:<fineness>` — no per-lot or per-cashbox WAC.
- C1 observational lot/assay provenance **separate** from C3 movement-bound remaining (`zar_acct_melted_lot_bindings` deltas only).
- Conservation: **C3 owned lot remaining + disclosed legacy unattributed quantity = authoritative owned inventory**; C1 observational grams excluded.
- Payment does not imply delivery; delivery does not imply payment; no silent cross-fineness settlement.
- Optional accepted C2 quotation at purchase/sale boundary: **agreedConsiderationToman** authoritative; fingerprint + identity bound into idempotency payload.
- Lot binding commits in same `runAtomic` transaction as accounting + outbox (or rolls back on `debugFailAt` injection).
- PocketBase does **not** persist C3 lot remaining; existing B5 H2/sync preserved — **F9 not newly claimed** (C5 event-id remap risk documented as limitation).

---

## 3. Changed files and purpose

| Path | Purpose |
| --- | --- |
| `lib/domain/accounting/zar_melted_lot_binding.dart` | C3 binding kinds, derived remaining math, quotation gate, pre/post bind |
| `lib/domain/accounting/zar_accounting.dart` | Export binding module |
| `lib/application/accounting/zar_financial_commands.dart` | `acceptedQuotation`, `meltedLotId` on delivery/returns; `postCustomerAdvance` |
| `lib/domain/accounting/zar_canonical_live_writer.dart` | `meltedQuotationBind`, `meltedLotId` on writer payloads |
| `lib/data/local/zar_accounting_ddl.dart` | Additive schema **8**: `zar_acct_melted_lot_bindings` |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Backup/restore/hydrate bindings; schema-7/8 validation |
| `lib/data/local/zar_persistent_accounting_repository.dart` | C3 validate + bind after post; atomic failure hook |
| `test/accounting/zar_e2c3_melted_purchase_sale_lot_binding_test.dart` | T02/T04, F1–F7, Q7, negatives, durability, residual adversarial witnesses (**37** tests) |
| `test/zar_backup_v11_*` | Empty `meltedLotBindings` in schema-current v11 fixtures |
| `.github/workflows/phase_a2_ci.yml` / `supply_chain.yml` | Stacked PR base allowlist: `feature/e2c2-exact-weight-quotation` |
| Project State / coverage / blockers / this evidence | Resume memory |

**Untouched:** REQUIREMENTS.csv InitialStatus; E1-C2/C5 accepted package scopes; manufactured engines; C4 transformation; C5 UI/reporting.

---

## 4. Mandatory numeric oracles (executed)

| Fixture | Required | Witness |
| --- | --- | --- |
| **T02** | Partial 40g/300M then complete 100g/1B; owned/AP/executory/cash oracles | PASS |
| **T04** | COGS 320M; GP 70M; 120g / 1,280M carrying | PASS |
| **F1** | Pooled WAC COGS **300M** (not 270M); GP 90M; lot/pool remaining; AR 390M; **8 events / 8 pending outbox** | PASS |
| **F2** | Distinct 740/750 pools; reject cross-fineness settlement | PASS |
| **F3** | Assay append without financial effect; mismatch blocks fresh COGS | PASS |
| **F4** | Partial sale delivery/collection oracles (owned, carrying, obligations, AR, cash, revenue, COGS, GP) | PASS |
| **F5** | Native gold obligation identity; reject wrong fineness | PASS |
| **F6** | Original-cost return 320M; full WAC depletion to zero qty/carrying | PASS |
| **F7** | Display-only — no events/journals/movements/outbox/lot changes | PASS |
| **Q7** | Preview 296M; agreed/durable **295M**; quote-bound receipt through delivery/AP 295M + reopen | PASS |

**F8:** excluded except display-only preservation (F7). **F9:** not executed — preserve B5 H2/sync; PB remaining/remap deferred to C5.

---

## 5. Negative and durability controls (summary)

- Wrong workspace/person/cashbox/lot/asset/actor/permission; disabled melted industry; duplicate/excessive allocation; over-delivery/payment/collection; missing cost; custody COGS; unresolved assay; wrong quotation identity/amount/fineness; changed-payload replay; period-lock; `debugFailAt=after_accounting_before_lot`; malformed restore; SQLite reopen + backup/restore; schema-7 restore vs schema-8 missing bindings fail-closed.
- Rejected operations leave financial state, lot/assay state, bindings, and outbox unchanged (witnessed in focused suite).

---

## 6. Local verification (residual engineering SHA `f0b1eff…`)

| Suite | Result |
| --- | ---: |
| Focused C3 | **37 PASS** |
| C1 + C2 + E1-C5 Dart | C1/C2 regression PASS; dartMatched=**34**; rejectionChecks=19 |
| `flutter analyze --no-fatal-infos` | exit **0** (26 infos, `--no-fatal-infos`) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19 |
| E1-C5 PB + corruption | pbMatched=**34**; rejectionChecks=19; sync=PASS; corruption **13/13** |
| B5 sync lab + semantic negatives + PB parity/support | PASS (H2 checkpoints; matched=13) |
| Hydration (E1-C5 + B5 snapshots) | exactHydrationSemanticMatches=34 |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1000 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

---

## 7. CI verification (residual engineering HEAD `f0b1eff…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50527719079](https://github.com/sepehrraeisi/ZAR/actions/runs/50527719079) job `155907010212` |
| pocketbase-authorization | SUCCESS | [50527719079](https://github.com/sepehrraeisi/ZAR/actions/runs/50527719079) job `155907010048` |
| secrets-scan | SUCCESS | [50527719089](https://github.com/sepehrraeisi/ZAR/actions/runs/50527719089) job `155907009974` |
| dependency-sbom | SUCCESS | [50527719089](https://github.com/sepehrraeisi/ZAR/actions/runs/50527719089) job `155907010211` |
| GitGuardian Security Checks | SUCCESS | Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) @ `f0b1eff…` |

CI job witnesses (flutter-checks log): E1-C5 dartMatched=**34**; pbMatched=**34**; sync=PASS; exactHydrationSemanticMatches=**34**; web `Built build/web`. Full-suite raw count **1000 PASS / 1 SKIP**. **No new CI SKIP** vs C2 baseline.

### Prior CI (historical; not residual freeze)

Prior residual `8f77781…`: Phase A2 `50524221418` / Supply `50524221424`; Flutter **992 PASS / 1 SKIP**.  
Prior engineering `7649181…`: Phase A2 `50477690168` / Supply `50477690149`; Flutter **984 PASS / 1 SKIP**.  
Prior docs CI `50478398473` / `50478398474` belongs to **`c4019626f237fc759c1eed3756492b4e6dcc8681`**, not `117f2ef…`.  
Residual docs CI `50529765445` / `50529765464` belongs to **`5969d3ceb26729cb238fdbfa444450c0e1a58840`**. Flutter **1000 PASS / 1 SKIP** on that docs SHA. A later pointer-only commit, if present, is not the CI SHA.

---

## 8. Known limitations / deferred

- **C4** transformation, shortage, loss policy — excluded.
- **C5** melted UI/reporting, cross-device PB persistence of C3 bindings, event-id remap after sync — **not claimed**. Residual C3-R4 **blocks** unsafe remap/orphan instead of discarding bindings or inventing a local→server map. F9 not executed.
- **F9** executable cross-device recovery — design oracle only.
- **MLT-01** dashboard / five market paths UI — incomplete.
- **MLT-02** — remains **PARTIAL** (C1+C2+C3 lab paths; not product-complete).
- **MLT-04** trade-profit charts / capital UI — incomplete.
- Partial cashbox transfers — deferred per design.
- Unapproved Iranian market quotation conventions — not adopted.
- GATE-06, RPT-14, E3 shared industry config, ACC-20/21 — open.

---

## 9. Residual integrity package (review `6425360079`)

C3-R1…R6 implemented as one bounded package. Residual engineering freeze **`f0b1eff49a193ae8c83bb4be13134ac9d9043a2c`** closes remaining restore timestamp/actor-link validation and non-vacuous durable witnesses after `8f777813108a73be098d8de4a4ffc57c77ea4df9`. No engine rewrite. T02/T04 and F1–F7 literals preserved. Schema 7 C1-only restore still works; C3 binding evidence cannot be stripped. Sync remap fail-closes without discarding bindings. `bound_at` must match the canonical event `created_at`.

## 10. Disposition

**E2-C3 — NOT ACCEPTED — PENDING INDEPENDENT RESIDUAL REVIEW**

Owner-authorized DEV residual engineering at **`f0b1eff49a193ae8c83bb4be13134ac9d9043a2c`**. Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) remains Draft/unmerged. Five-check CI SUCCESS on residual engineering SHA. No self-acceptance. No merge / force-push / production.

**STOP: E2-C3 — NOT ACCEPTED — PENDING INDEPENDENT RESIDUAL REVIEW.**