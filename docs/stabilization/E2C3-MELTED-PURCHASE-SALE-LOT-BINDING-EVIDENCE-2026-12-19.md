# E2-C3 — Melted Gold Purchase, Sale, Settlement & Authoritative Lot Binding

**Package status:** **E2-C3 — ACCEPTED — DEV SCOPE ONLY**  
**Owner authorization:** DEV SCOPE ONLY (2026-12-19 task package §1); covers C3 only — not C4, C5, production, merge, or product acceptance.  
**Accepted / frozen engineering HEAD:** **`215943626209c6d624f2ee98d7c9bf4a1225faf1`** — full C3 package including C3-R4c dependent-settlement containment; independent acceptance review **`6429365878`** (after review `6429081104` C3-R4c scope); direct R4b accepted on `0edc5fc2a46234ddf78ee096de8e95a4a26b1bca`; R3a/R5a accepted at `88a482fb4fc8810fed6f3838616f5ccba51d03ef`. Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) Draft/unmerged.  
**CI-verified documentation SHA (engineering boundary):** **`9ef83621d3ef023b005033e50948c963b5ac8088`** — Phase A2 `50604563514` / Supply `50604563505`; docs-only vs frozen engineering; **do not recursively pin**.  
**Prior residual engineering HEAD (review `6425977156`):** **`f0b1eff49a193ae8c83bb4be13134ac9d9043a2c`** (Phase A2 `50527719079` / Supply `50527719089`; Flutter **1000 PASS / 1 SKIP**).  
**Prior residual engineering HEAD:** **`8f777813108a73be098d8de4a4ffc57c77ea4df9`** (Phase A2 `50524221418` / Supply `50524221424`; Flutter **992 PASS / 1 SKIP**).  
**Prior engineering HEAD (review `6425360079`):** **`764918182fcf02d828fbf3e467d526d6c464fd90`**.  
**Prior documentation SHA:** **`5969d3ceb26729cb238fdbfa444450c0e1a58840`** — docs-only after engineering `f0b1eff…`. Docs CI `50529765445` / `50529765464` ran on **`5969d3c…`**. Pointer `ab7861f6865a8a08971ea62e5ac974b5019e4455`.  
**Prior boundary documentation SHA (R3a/R4a/R5a):** `144d53cbad7563a3a302867c51436baf70740772` — docs-only after engineering `88a482f…`. Docs CI `50537829582` / `50537829581`.  
**Prior boundary documentation SHA (incomplete R4b):** `dd10c4333505a8bdf90d28ea0d1f37a48e73d358` — docs-only after engineering `6dfb7a9…`. Docs CI `50541862828` / `50541862870`. **Do not treat documentation tip as engineering freeze** and **do not recursively pin**.  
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
| Prior E2-C3 residual engineering HEAD (review `6425977156`) | `f0b1eff49a193ae8c83bb4be13134ac9d9043a2c` |
| Prior E2-C3 residual engineering HEAD (R3a/R4a/R5a) | `88a482fb4fc8810fed6f3838616f5ccba51d03ef` |
| Prior E2-C3 sync-containment engineering HEAD (incomplete R4b) | `6dfb7a9645d032a464897010dd106a88776dd0af` |
| Prior E2-C3 residual engineering HEAD (accepted R4b) | `0edc5fc2a46234ddf78ee096de8e95a4a26b1bca` |
| **E2-C3 accepted / frozen engineering HEAD** | **`215943626209c6d624f2ee98d7c9bf4a1225faf1`** |
| C3 acceptance review | `6429365878` |
| CI-verified documentation SHA (engineering boundary) | `9ef83621d3ef023b005033e50948c963b5ac8088` |
| Draft PR | [#210](https://github.com/sepehrraeisi/ZAR/pull/210) — Draft/unmerged; **ACCEPTED — DEV SCOPE ONLY** at frozen engineering SHA |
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
| `lib/domain/accounting/zar_melted_lot_binding.dart` | C3 binding kinds, derived remaining math, quotation gate, pre/post bind; exact type-direction-kind, explicit delivery intent, return lineage, prefix capacity |
| `lib/domain/accounting/zar_accounting.dart` | Export binding module |
| `lib/application/accounting/zar_financial_commands.dart` | `acceptedQuotation`, `meltedLotId` on delivery/returns; `postCustomerAdvance`; fresh lot-bound delivery requires enabled asset |
| `lib/domain/accounting/zar_canonical_live_writer.dart` | `meltedQuotationBind`, `meltedLotId` on writer payloads |
| `lib/data/local/zar_accounting_ddl.dart` | Additive schema **8**: `zar_acct_melted_lot_bindings` |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Backup/restore/hydrate bindings; schema-independent C3 strip reject; restore-txn graph validation; insert requires actual open txn |
| `lib/data/local/zar_persistent_accounting_repository.dart` | C3 validate + bind after post; persisted industry eligibility at durable post boundary |
| `lib/data/pocketbase/zar_cloud_offline_repository.dart` | C3-bound drain: classify before remap/POST, including dependent AP/AR settlements via durable fulfilment lineage; pending payload/binding retained; C3 rows excluded from B5 obligation remap; unrelated legacy/B5 traffic unchanged |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Durable obligation opening-event and settlement-fulfilment lineage reads used by C3-R4c classification |
| `test/accounting/zar_e2c3_melted_purchase_sale_lot_binding_test.dart` | T02/T04, F1–F7, Q7, negatives, durability, residual adversarial witnesses (**41** tests) |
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
- Schema-6 strip of meltedLots/Assays/Bindings after schemaVersion rewrite rejected before destructive restore; same-sign kind substitutions and forged bindings on unbound legacy deliveries fail-closed; public insert with `alreadyInTransaction: true` outside a validated posting is denied.
- C3-bound drain classifies lot-bound commands, durable bindings, and implicit returns **before** remap and `_remote.syncAccountingPost` — **zero HTTP POST** for blocked C3 rows including dependent/implicit return; pending payload, provisional status and bindings retained with explicit blocker across repeated drain and SQLite re-open; unrelated non-C3 traffic may POST/ack normally; unrelated 4xx still rejects eligible traffic; remapped-snapshot negative preserved.
- C3-R4c: `payablePayment` / `collection` whose durable fulfilment lineage (explicit `obligationId` or fulfilment rows for omitted ID) opens a recognized AP/AR from a held C3 delivery are held with the same pre-transport guard. Implicit obligation selection is not re-resolved from current open-person balance. Missing/ambiguous lineage stays pending. Independent non-C3 settlements and contribution continue to POST.
- Direct writer/repo complete-quote and fresh lot-bind posts consult persisted industry config (absent, malformed, melted-disabled, `gold:750` disabled).
- Rejected operations leave financial state, lot/assay state, bindings, and outbox unchanged (witnessed in focused suite).

---

## 6. Local verification (residual engineering SHA `2159436…`)

| Suite | Result |
| --- | ---: |
| Focused C3 | **41 PASS** |
| C1 + C2 + E1-C5 Dart | C1/C2 regression PASS; dartMatched=**34**; rejectionChecks=19 |
| `flutter analyze --no-fatal-infos` | exit **0** (26 infos, `--no-fatal-infos`) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19 |
| E1-C5 PB + corruption | pbMatched=**34**; rejectionChecks=19; sync=PASS; corruption **13/13** |
| B5 sync lab + semantic negatives + PB parity/support | PASS (H2 checkpoints; matched=13) |
| Hydration (E1-C5 + B5 snapshots) | exactHydrationSemanticMatches=34 |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1004 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

---

## 7. CI verification (residual engineering HEAD `2159436…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50603088064](https://github.com/sepehrraeisi/ZAR/actions/runs/50603088064) job `156142220576` |
| pocketbase-authorization | SUCCESS | [50603088064](https://github.com/sepehrraeisi/ZAR/actions/runs/50603088064) job `156142220336` |
| secrets-scan | SUCCESS | [50603088075](https://github.com/sepehrraeisi/ZAR/actions/runs/50603088075) job `156142219805` |
| dependency-sbom | SUCCESS | [50603088075](https://github.com/sepehrraeisi/ZAR/actions/runs/50603088075) job `156142220217` |
| GitGuardian Security Checks | SUCCESS | Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) @ `2159436…` |

### Prior CI (accepted R4b engineering `0edc5fc…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50545117842](https://github.com/sepehrraeisi/ZAR/actions/runs/50545117842) job `155961462248` |
| pocketbase-authorization | SUCCESS | [50545117842](https://github.com/sepehrraeisi/ZAR/actions/runs/50545117842) job `155961462632` |
| secrets-scan | SUCCESS | [50545117863](https://github.com/sepehrraeisi/ZAR/actions/runs/50545117863) job `155961462599` |
| dependency-sbom | SUCCESS | [50545117863](https://github.com/sepehrraeisi/ZAR/actions/runs/50545117863) job `155961462875` |
| GitGuardian Security Checks | SUCCESS | Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) @ `0edc5fc…` |

### Prior CI (incomplete R4b engineering `6dfb7a9…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50540385566](https://github.com/sepehrraeisi/ZAR/actions/runs/50540385566) job `155946663803` |
| pocketbase-authorization | SUCCESS | [50540385566](https://github.com/sepehrraeisi/ZAR/actions/runs/50540385566) job `155946663510` |
| secrets-scan / dependency-sbom | SUCCESS | [50540385559](https://github.com/sepehrraeisi/ZAR/actions/runs/50540385559) |
| GitGuardian Security Checks | SUCCESS | Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) @ `6dfb7a9…` |

### Prior CI (R3a/R4a/R5a engineering `88a482f…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS (failed once on `ac1e4a9…` analyze warning; corrected in `6dfb7a9…`) | [50536855469](https://github.com/sepehrraeisi/ZAR/actions/runs/50536855469) job `155935583659` |
| pocketbase-authorization | SUCCESS | [50536855469](https://github.com/sepehrraeisi/ZAR/actions/runs/50536855469) job `155935583421` |
| secrets-scan / dependency-sbom | SUCCESS | [50536855510](https://github.com/sepehrraeisi/ZAR/actions/runs/50536855510) |
| GitGuardian Security Checks | SUCCESS | Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) @ `88a482f…` |

CI job witnesses (flutter-checks log on `2159436…`): E1-C5 dartMatched=**34**; pbMatched=**34**; sync=PASS; exactHydrationSemanticMatches=**34**; web `Built build/web`. Full-suite raw count **1004 PASS / 1 SKIP**. **No new CI SKIP** vs C2 baseline.

### Prior CI (historical; not residual freeze)

Prior residual `f0b1eff…`: Phase A2 `50527719079` / Supply `50527719089`; Flutter **1000 PASS / 1 SKIP**.  
Prior residual `8f77781…`: Phase A2 `50524221418` / Supply `50524221424`; Flutter **992 PASS / 1 SKIP**.  
Prior engineering `7649181…`: Phase A2 `50477690168` / Supply `50477690149`; Flutter **984 PASS / 1 SKIP**.  
Prior docs CI `50478398473` / `50478398474` belongs to **`c4019626f237fc759c1eed3756492b4e6dcc8681`**, not `117f2ef…`.  
Residual docs CI `50529765445` / `50529765464` belongs to **`5969d3ceb26729cb238fdbfa444450c0e1a58840`**. Flutter **1000 PASS / 1 SKIP** on that docs SHA.  
Boundary docs CI `50537829582` / `50537829581` belongs to **`144d53cbad7563a3a302867c51436baf70740772`**. R4b boundary docs CI `50541862828` / `50541862870` belongs to **`dd10c4333505a8bdf90d28ea0d1f37a48e73d358`**. Flutter **1003 PASS / 1 SKIP** on that docs SHA. A later pointer-only commit, if present, is not the CI SHA.

---

## 8. Known limitations / deferred

- **C4** transformation, shortage, loss policy — excluded.
- **C5** melted UI/reporting, cross-device PB persistence of C3 bindings, event-id remap after sync — **not claimed**. Residual C3-R4b blocks C3-bound accounting POST entirely until C5 rather than remote-commit-then-local-reject. F9 not executed.
- **F9** executable cross-device recovery — design oracle only.
- **MLT-01** dashboard / five market paths UI — incomplete.
- **MLT-02** — remains **PARTIAL** (C1+C2+C3 lab paths; not product-complete).
- **MLT-04** trade-profit charts / capital UI — incomplete.
- Partial cashbox transfers — deferred per design.
- Unapproved Iranian market quotation conventions — not adopted.
- GATE-06, RPT-14, E3 shared industry config, ACC-20/21 — open.

---

## 9. Residual integrity packages

C3-R1…R6 implemented as one bounded package on **`f0b1eff49a193ae8c83bb4be13134ac9d9043a2c`** after review `6425360079`. T02/T04 and F1–F7 literals preserved. Schema 7 C1-only restore still works; C3 binding evidence cannot be stripped under the prior schema-8 checks. `bound_at` must match the canonical event `created_at`.

C3-R3a/R4a/R5a implemented as one bounded package on **`88a482fb4fc8810fed6f3838616f5ccba51d03ef`** after review `6425977156`. Restore rejects schema-6 C3-intent stripping independent of claimed schema and validates the durable graph inside the restore transaction. Binding kind must match canonical type and direction; bound delivery requires explicit `meltedLotId`; prefix remaining/capacity is walked; insert cannot mint authority from a caller flag outside an actual open validated transaction. R3a/R5a accepted at review `6426338295`. Prior R4a post-response containment was **not** sufficient (remote commit before local C3 guard).

C3-R4b on **`0edc5fc2a46234ddf78ee096de8e95a4a26b1bca`** after review `6426338295`. Prior `ac1e4a9…`/`6dfb7a9…` moved the guard before POST but still remapped C3 delivery payloads and lacked the required implicit-return / re-open witness. Direct R4b freeze classifies C3 binding-dependent rows, including implicit returns, **before** remap mutations and **before** any accounting POST. Independent review `6429081104` accepted that direct bound-event guard and left only dependent-settlement classification outstanding.

C3-R4c on **`215943626209c6d624f2ee98d7c9bf4a1225faf1`** after review `6429081104`; **accepted** at package level in independent review **`6429365878`**. `payablePayment` and `collection` are classified from durable settlement-to-obligation lineage: explicit `obligationId` when present, plus fulfilment rows recorded for the settlement event when the ID was omitted. Recognized AP/AR whose opening event is a held C3 delivery stay pending; payloads, provisional status and bindings are retained across repeated drain and SQLite re-open; **zero** HTTP POST for those settlement children. Independent non-C3 settlement and contribution continue to POST. Direct R4b, R3a and R5a paths are preserved.

## 10. Disposition

**E2-C3 — ACCEPTED — DEV SCOPE ONLY**

Independent acceptance review **`6429365878`** on exact frozen engineering **`215943626209c6d624f2ee98d7c9bf4a1225faf1`**. Five-check CI SUCCESS on frozen engineering (Phase A2 `50603088064` / Supply `50603088075`; flutter-checks job `156142220576`: **1004 PASS / 1 SKIP**). CI-verified documentation boundary **`9ef83621d3ef023b005033e50948c963b5ac8088`** (Phase A2 `50604563514` / Supply `50604563505`). Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210) remains Draft/unmerged. **MLT-01 / MLT-02 / MLT-04** remain **PARTIAL**; ACC-15/16/17 contributed lab support only; ≠ product / merge / production. F9 not claimed; PB C3 binding persistence/remap, C5, GATE-06, RPT-14, E3, ACC-20/21 open. No merge / force-push / production.

**STOP: E2-C4 — RESEARCH-BASED DEV POLICY GOVERNANCE ACCEPTED — DEV/LAB SCOPE ONLY — WAITING FOR SEPARATE OWNER IMPLEMENTATION AUTHORIZATION.** Implementation unauthorized. C3 accepted baseline unchanged.
