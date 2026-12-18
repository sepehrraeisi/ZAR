# E2-C1 — Melted Gold Lot & Assay Provenance Foundation

**Package status:** **E2-C1 — ACCEPTED — DEV SCOPE ONLY**  
**Independent acceptance review:** `6416591210` (2026-12-18) — final exact-identity residual review **CLOSED**.  
**Frozen engineering HEAD:** **`f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe`** — Draft [#205](https://github.com/sepehrraeisi/ZAR/pull/205) Draft/unmerged.  
**CI-verified documentation SHA:** `7e8dabd538eee994d093e77cd22ab44ca1cbed18` (5/5 SUCCESS). Metadata tip at acceptance recording may advance docs-only; **do not treat tip as engineering freeze**.  
**Not:** product acceptance, accounting-policy approval, production readiness, merge, FeatureRegistry readiness, or C2–C5 authorization.  
**Independent review trail:** `6413478914` → `6414585439` (R2/R5 + I1–I3) → `6415781578` (exact-identity residual) → **`6416591210` (DEV acceptance)**. Do **not** reopen without a concrete integrity defect.

**Primary Requirement ID:** **MLT-02** — **partial** only (InitialStatus unchanged; not marked complete).  
**Coordination (not closure):** MLT-01/03/04, ACC-12…19/22…24, TX-15/16, PRD-04/08/09/10/11, MIX-01.  
**Explicitly outside / deferred:** C2–C5; E2-D…H; E3 shared PB industry config; RPT-14; ACC-20/21; GATE-05/06 product; F16 melted PocketBase cross-device sync (**NOT IMPLEMENTED / DEFERRED**); production.

**ECC:** FALLBACK. No invented agent execution.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted E2-C design HEAD | `2acd182a71ca0fa5a2e110e94428639b17f6e9e8` |
| E2-C documentation acceptance HEAD (branch base) | `9cf66a5eab0b00a38a2c4f803e239d491a6a1344` |
| Frozen E2-B5 engineering | `e7ffd9474bdab27fa5bb3e6eea3b312fe1fd0e6a` |
| Accepted B5 documentation | `af47819cdaf432a40bb8f2c7fdf5e475d7c1e1bb` |
| Authoritative design contract | `docs/stabilization/E2C-MELTED-GOLD-DESIGN-CONTRACT-2026-12-18.md` |
| Implementation branch | `feature/e2c1-melted-lot-assay-foundation` (derived from `9cf66a5…`) |
| Prior reviewed engineering HEAD | `47ed8581ecee2ec9c93eb0c0df016c6ad13ad180` |
| Prior residual engineering (R1…R5; R2/R5 accepted) | **`d057778a40686190e8d2ec970fceaa2f3fef86c2`** |
| **I1–I3 integrity engineering HEAD** | **`3191f708d6b1c05f1506982132d612dfab40aefd`** |
| **Frozen accepted engineering HEAD** | **`f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe`** — review `6416591210`; Phase A2 `50365599407`; Supply `50365594106` |
| **CI-verified documentation SHA** | **`7e8dabd538eee994d093e77cd22ab44ca1cbed18`** — docs pin `f205fea…`; Phase A2 `50366912050`; Supply `50366912019` |
| Draft PR | [#205](https://github.com/sepehrraeisi/ZAR/pull/205) — Draft/unmerged; base `feature/e2c-melted-gold-design`; **DEV acceptance ≠ merge** |

Design-contract R1–R4 remain accepted; not reopened. R2 fingerprint/replay and R5 executable F14/F16/F17 accepted at review `6414585439` — do not reopen.

---

## 2. Architecture invariants preserved

- One accounting engine; one authoritative financial inventory; one established accounting outbox.
- WAC remains workspace-wide by economic asset key (`gold:<fineness>`).
- Physical lot identity ≠ economic asset identity; lots do not create WAC pools.
- Assay observations ≠ accounting events.
- C1 observational grams ≠ authoritative stock remaining; not used for COGS/WAC/capital/sale authorization.
- No second ledger, financial writer, stock authority, or independent accounting outbox.
- No C3 movement-bound remaining quantity initialized from C1 observations.
- No PocketBase melted-lot collection invented (F16 honesty — local SQLite authz only).

---

## 3. Changed files and purpose

| Path | Purpose |
| --- | --- |
| `lib/domain/accounting/zar_melted_canonical_fineness.dart` | R3-compatible new-write canonical melted keys (`gold:001`…`gold:1000`); reject aliases/`mgold:` |
| `lib/domain/accounting/zar_melted_lot.dart` | Observational lot + append-only assay records; current-assay derivation; mismatch detection |
| `lib/domain/accounting/zar_accounting.dart` | Barrel exports |
| `lib/data/local/zar_accounting_ddl.dart` | Additive schema **7**: `zar_acct_melted_lots` / `zar_acct_melted_assays` |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Authorized CRUD/append; backup/restore/hydrate; zero financial mutation |
| `lib/data/local/zar_accounting_sqlite_stub.dart` | Web surface parity (unavailable) |
| `lib/data/local/zar_melted_lot_repository.dart` | Thin authorized repository façade |
| `test/accounting/zar_e2c1_melted_lot_assay_foundation_test.dart` | C1-F01…F17 fixtures |
| `.github/workflows/phase_a2_ci.yml` | PR **base** allowlist: `feature/e2c-melted-gold-design` (trigger only) |
| `.github/workflows/supply_chain.yml` | Same allowlist expansion |
| Project State / coverage / blockers | Resume memory for C1 pending review |

**Untouched (must remain):** E1 financial validators; WAC/COGS engines; Quick Add financial paths; B5 expected oracles; REQUIREMENTS.csv InitialStatus; manufactured PB catalog contracts; production hooks.

---

## 4. Domain / persistence contract

### Lot
Stable opaque `lotId` (workspace-unique); workspace; economic asset key; observational alloy grams (exact decimal string); declared fineness; ownership (`ZarOwnershipKind`); cashbox/location; createdAt; actorId; optional `originalLotId`; `assayMismatchNoted` provenance flag.

### Assay (append-only)
Stable `assayId`; workspace; lot; declared fineness context; optional assayed fineness / code / lab; assayAt; recordedAt; actor; status; optional `supersedesAssayId`; required `contentFingerprint` for idempotent retry.

### State machine (§4.5)
- Initial → `pending`
- `pending` → `confirmed` | `rejected`
- `confirmed` → superseded via **new** linked observation (`supersedesAssayId`); prior payload **immutable**
- Direct insert of `superseded` status rejected
- Current assay derived from history (newest non-superseded)

### Schema
Additive DEV schema 7. Restore accepts schema 5|6|7 backups. Melted blocks in `exportBackup` / `restoreBackup` as non-financial metadata.

---

## 5. Authorization

Trusted `ZarUserPermissionSnapshot` only (same pattern as manufactured catalog):

- Read: membership + `canViewSensitiveFinancial` + workspace match + actor match
- Write: owner + `canPostManualJournal`
- Reject forged workspace/actor; cross-workspace lot/assay; duplicate lot id; non-canonical / `mgold:` economic keys

Client-provided workspace/actor never authorize alone.

---

## 6. Fixture matrix (local)

| Fixture | Result |
| --- | --- |
| C1-F01 | Valid lot create + stable identity |
| C1-F02 | Multiple lots / one `gold:750` — cost layer count unchanged |
| C1-F03 | Pending → confirmed |
| C1-F04 | Pending → rejected |
| C1-F05 | Linked supersession; prior confirmed immutable |
| C1-F06 | Declared 750 / confirmed 740 mismatch; economic key stays `gold:750` |
| C1-F07 | Canonical accept `gold:740/075/001/1000` |
| C1-F08 | Reject `gold:0740/75/000/1001/unknown` + `mgold:` |
| C1-F09 | Unauthorized / wrong workspace rejected; durable unchanged |
| C1-F10 | Identical fingerprint retry idempotent; changed payload conflict |
| C1-F11 | SQLite close/reopen durability |
| C1-F12 | Backup restore/hydration durability |
| C1-F13 | Legacy unattributed inventory qty unchanged vs observational grams |
| C1-F14 | Real mixed melted + manufactured financial baseline; C1 write leaves financial freeze unchanged |
| C1-F15 | Atomic rejection leaves durable state unchanged |
| C1-F16 | Local authz + hydration survive financial snapshot; PB melted cross-device sync **NOT IMPLEMENTED / DEFERRED** (not a PASS claim) |
| C1-F17 | Equal-cardinality comparator negatives (money/qty/economic identity/obligation identity + accounts/periods/policies) |
| C1-I1 | Missing industry config fail-closed; positive workspaces explicitly melted-eligible |
| C1-I2 | Monotonic recordedAt under equal/backward clock; current/mismatch survive reopen |
| C1-I3 | Shared state-machine backup negatives on populated destination; exact SQL identity negatives (padded workspace/lot/assay/lot-ref); cross-workspace raw table freeze; schema-7 roundtrip + legacy omit preserved |

Focused suite (pre-residual): **7 PASS**. R1…R5 residual: **9 PASS**. I1–I3 suite: **11 PASS** (`test/accounting/zar_e2c1_melted_lot_assay_foundation_test.dart`).

---

## 7. Zero financial effect

Populated harness: purchase+delivery `gold:750` (100g) before any C1 write.  
F14 adds manufactured `mgold:piece:…` financial baseline alongside melted observation.  
Comparator: `e1c5DurableCanonical` + event/journal/movement/obligation/cost-layer/outbox cardinality + sorted event ids + accounts/periods/policies in C1 freeze.  
C1 create/assay/supersede/reject paths leave financial snapshot byte-stable. Metadata tables may change and are separately canonicalized.

---

## 8. Local regression (residual C1-R1…R5)

| Suite | Result |
| --- | ---: |
| C1 focused residual | **9 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 info** (pre-existing); 0 warning/error |
| Full Flutter `ZAR_B5_REQUIRE_SYNC=1` (residual, equal-card F17) | **932 PASS / 3 SKIP / 0 FAIL** locally |
| Web release (`flutter build web --release`) | **SUCCESS** (`√ Built build\web`; pre-existing Wasm dry-run warnings only) |
| Schema-7 fixture updates | `test/zar_backup_v11_owner_auth_test.dart` + `test/zar_domain_backup_v11_accounting_test.dart` empty `meltedLots`/`meltedAssays` |

### CI verification (prior engineering HEAD `47ed858…` — review baseline)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50327869615](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869615) |
| pocketbase-authorization | SUCCESS | [50327869615](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869615) |
| secrets-scan | SUCCESS | [50327869577](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869577) |
| dependency-sbom | SUCCESS | [50327869577](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869577) |
| GitGuardian Security Checks | SUCCESS | PR [#205](https://github.com/sepehrraeisi/ZAR/pull/205) |

### CI verification (residual engineering HEAD `d057778…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50336831318](https://github.com/sepehrraeisi/ZAR/actions/runs/50336831318) |
| pocketbase-authorization | SUCCESS | [50336831318](https://github.com/sepehrraeisi/ZAR/actions/runs/50336831318) |
| secrets-scan | SUCCESS | [50336831245](https://github.com/sepehrraeisi/ZAR/actions/runs/50336831245) |
| dependency-sbom | SUCCESS | [50336831245](https://github.com/sepehrraeisi/ZAR/actions/runs/50336831245) |
| GitGuardian Security Checks | SUCCESS | PR [#205](https://github.com/sepehrraeisi/ZAR/pull/205) @ `d057778…` |

Raw Flutter CI log (`ZAR_B5_REQUIRE_SYNC=1`): **934 PASS / 1 SKIP / 0 FAIL** (`🎉 934 tests passed, 1 skipped.`).  
E1-C5 parity line in same job: dartMatched=34; rejectionChecks=19. Web release step: SUCCESS in flutter-checks job.

Baseline E2-C design CI tip: **925 PASS / 1 SKIP**. Prior C1 eng CI (`47ed858…`): **932 PASS / 1 SKIP**. Residual CI **+2 PASS** vs prior eng CI (additive R fixtures; **1** existing SKIP unchanged in CI).

---

## 9. Known limitations / deferred

- **No** C2 quotation, C3 lot allocation / financial mismatch enforcement, C4 melt/loss, C5 reporting completion.
- **No** cross-device melted sync / PB collection (F16 — **NOT IMPLEMENTED / DEFERRED**).
- **No** lot split/merge/transfer; `originalLotId` disallowed until separately authorized.
- **No** claim that observed weight proves ownership/availability/financial recognition.
- MLT-02 remains **incomplete** at product level.
- Residual CI run IDs filled only from real Actions evidence after push (no invented IDs).

---

## 10. Residual corrections C1-R1…R5 (review 6413478914)

| ID | Correction | Evidence |
| --- | --- | --- |
| **C1-R1** | Authoritative cashbox (`acct-cashbox-*`); E2-A industry eligibility when configured; reject forged `assayMismatchNoted` on create; disallow `originalLotId` in C1 | Negative fixtures; durable/financial unchanged on reject |
| **C1-R2** | Internally derived assay fingerprint from canonical identity fields; exact logical replay only; same ID + changed payload rejected even with forged hash | F10/R2 tests |
| **C1-R3** | No parallel pending; supersede only current confirmed; `recordedAt` append clock vs `assayAt` observation; mismatch derived from history | R3 lifecycle tests |
| **C1-R4** | Schema-7 melted blocks required+validated on restore; orphan/fingerprint/mismatch fail closed; `applyServerAccountingSnapshot` preserves local melted when server omits; legacy v5/v6 omit allowed | F11/F12/R4 + F16 hydration |
| **C1-R5** | F14 real melted+manufactured financial baseline; F17 **equal-cardinality** money/qty/economic-id/obligation-id + accounts/periods/policies mutations via actual comparator; F16 removes placeholder — local authz + hydration; PB melted sync **NOT IMPLEMENTED/DEFERRED** | F14/F16/F17 |

Focused residual suite (R1…R5): **9 PASS**.

## 10b. Integrity residuals I1–I3 (review 6414585439)

| ID | Correction | Evidence |
| --- | --- | --- |
| **I1** | New C1 writes fail closed when industry config missing; require melted-eligible authoritative config (do not inherit E2-A financial null legacy) | R1/I1 missing-config + positive configure |
| **I2** | Strictly monotonic durable `recordedAt` vs prior max (independent of assayAt / caller clock) | I2 equal/backward-clock + reopen |
| **I3** | Shared state-machine validator for append + restore; real map+list schema-7 blocks; mismatch for **all** lots; row/payload actor/time/ID equality; transition legality | I3 negatives on populated destination |

R2/R5 remain accepted — not reopened. F16 remains local-only / PB sync DEFERRED.

Focused I1–I3 suite: **11 PASS**.

### Local regression (I1–I3)

| Suite | Result |
| --- | ---: |
| C1 focused I1–I3 | **11 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0**; info-only (incl. pre-existing) |
| Full Flutter `ZAR_B5_REQUIRE_SYNC=1` | **934 PASS / 3 SKIP / 0 FAIL** locally |
| Web release | **SUCCESS** (`√ Built build\web`) |

### CI verification (I1–I3 engineering HEAD `3191f70…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50348036336](https://github.com/sepehrraeisi/ZAR/actions/runs/50348036336) |
| pocketbase-authorization | SUCCESS | [50348036336](https://github.com/sepehrraeisi/ZAR/actions/runs/50348036336) |
| secrets-scan | SUCCESS | [50348036230](https://github.com/sepehrraeisi/ZAR/actions/runs/50348036230) |
| dependency-sbom | SUCCESS | [50348036230](https://github.com/sepehrraeisi/ZAR/actions/runs/50348036230) |
| GitGuardian Security Checks | SUCCESS | PR [#205](https://github.com/sepehrraeisi/ZAR/pull/205) @ `3191f70…` |

Raw Flutter CI (`ZAR_B5_REQUIRE_SYNC=1`): **936 PASS / 1 SKIP / 0 FAIL** (`🎉 936 tests passed, 1 skipped.`).  
E1-C5: dartMatched=34; rejectionChecks=19. Web release SUCCESS in flutter-checks. Prior residual CI (`d057778…`): **934 PASS / 1 SKIP**; I1–I3 delta **+2 PASS** (I2/I3 fixtures); **0** new SKIP.

## 10c. Exact-identity restore residual (review 6415781578)

| Correction | Evidence |
| --- | --- |
| `_validateMeltedBackupBlocks` enforces **exact** typed SQL `workspace_id` / `lot_id` / `assay_id` / `lot_id` ref / `actor_id` / timestamps / fingerprint vs payload — **no trim-normalize-then-insert-raw** | Padded `ws-a ` / `lotGood ` / `g-p ` negatives on populated destination; financial + per-workspace canonical + all-workspace raw tables unchanged on reject |
| C1 write paths use same canonical boundary (`boundWorkspaceId == ws`, record/workspace/actor exact) so legitimate exports remain restorable | Existing schema-7 roundtrip + authorized create/append paths unchanged semantically |

I1/I2 accepted; R2/R5 accepted; I3 state-machine semantics accepted — **not reopened**.

Focused C1 suite (post exact-identity): **11 PASS** (same count; four additive negatives inside C1-I3). Full Flutter locally: **934 PASS / 3 SKIP / 0 FAIL**; `dartMatched=34`. Web release: **SUCCESS**.

### CI verification (exact-identity engineering HEAD `f1e02ec…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50365599407](https://github.com/sepehrraeisi/ZAR/actions/runs/50365599407) |
| pocketbase-authorization | SUCCESS | [50365599407](https://github.com/sepehrraeisi/ZAR/actions/runs/50365599407) |
| secrets-scan | SUCCESS | [50365594106](https://github.com/sepehrraeisi/ZAR/actions/runs/50365594106) |
| dependency-sbom | SUCCESS | [50365594106](https://github.com/sepehrraeisi/ZAR/actions/runs/50365594106) |
| GitGuardian Security Checks | SUCCESS | PR [#205](https://github.com/sepehrraeisi/ZAR/pull/205) @ `f1e02ec…` |

Raw Flutter CI (`ZAR_B5_REQUIRE_SYNC=1`): **936 PASS / 1 SKIP / 0 FAIL**. E1-C5: dartMatched=34; rejectionChecks=19; pbMatched=34. Web release SUCCESS in flutter-checks. **0** new SKIP vs I1–I3 CI.

### CI verification (final documentation tip `7e8dabd…` — post-engineering diff docs-only)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50366912050](https://github.com/sepehrraeisi/ZAR/actions/runs/50366912050) |
| pocketbase-authorization | SUCCESS | [50366912050](https://github.com/sepehrraeisi/ZAR/actions/runs/50366912050) |
| secrets-scan | SUCCESS | [50366912019](https://github.com/sepehrraeisi/ZAR/actions/runs/50366912019) |
| dependency-sbom | SUCCESS | [50366912019](https://github.com/sepehrraeisi/ZAR/actions/runs/50366912019) |
| GitGuardian Security Checks | SUCCESS | PR [#205](https://github.com/sepehrraeisi/ZAR/pull/205) @ `7e8dabd…` |

Requirements blob unchanged vs engineering `f1e02ec…`.

## 11. Independent acceptance (review 6416591210)

**E2-C1 — ACCEPTED — DEV SCOPE ONLY**

Exact-identity restore residual **CLOSED**. Engineering freeze: `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe`.  
Engineering CI: 5/5 SUCCESS (A2 [50365599407](https://github.com/sepehrraeisi/ZAR/actions/runs/50365599407), Supply [50365594106](https://github.com/sepehrraeisi/ZAR/actions/runs/50365594106)); Flutter **936 PASS / 1 SKIP**; E1-C5 **34/34**; web release SUCCESS.  
Docs CI @ `7e8dabd…`: 5/5 SUCCESS (A2 [50366912050](https://github.com/sepehrraeisi/ZAR/actions/runs/50366912050), Supply [50366912019](https://github.com/sepehrraeisi/ZAR/actions/runs/50366912019)); post-engineering diff docs-only. No recursive CI pin chain.

**Scope accepted (DEV):** local observational lot/assay provenance; authorization; exact canonical identities; append-only lifecycle/replay; SQLite/current backup restoration; financial snapshot hydration preservation; zero-financial-effect evidence.  
**MLT-02** remains **PARTIAL**. **F16** melted PB cross-device sync remains **NOT IMPLEMENTED / DEFERRED**. 153 Requirement IDs / InitialStatus unchanged.

## 12. Disposition

**E2-C1 — ACCEPTED — DEV SCOPE ONLY.**  
**E2-C2 — WAITING FOR SEPARATE OWNER AUTHORIZATION.**

No merge / force-push / production. Do not start C2–C5 / E2-D…H / E3 without a separate explicit owner task.
