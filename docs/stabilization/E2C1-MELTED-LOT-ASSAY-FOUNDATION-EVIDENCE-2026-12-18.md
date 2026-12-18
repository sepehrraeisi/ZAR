# E2-C1 — Melted Gold Lot & Assay Provenance Foundation

**Package status:** **E2-C1 — NOT ACCEPTED — PENDING INDEPENDENT IMPLEMENTATION REVIEW**  
**Owner authorization:** implementation authorized (DEV scope only) — **not** implementation acceptance, product acceptance, accounting-policy approval, production readiness, or merge.

**Primary Requirement ID:** **MLT-02** — **partial implementation evidence only** (InitialStatus unchanged; not marked complete).  
**Coordination (not closure):** MLT-01/03/04, ACC-12…19/22…24, TX-15/16, PRD-04/08/09/10/11, MIX-01.  
**Explicitly outside:** C2–C5; E2-D…H; E3 shared PB industry config; RPT-14; ACC-20/21; GATE-05/06 product; FeatureRegistry readiness promotion; production.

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
| **Implementation engineering HEAD** | **`47ed8581ecee2ec9c93eb0c0df016c6ad13ad180`** |
| **Documentation / evidence tip HEAD** | **`071885817c5a7f18aafe756fabe8517ed7f21fdb`** — CI pin only; engineering acceptance remains `47ed858…` |
| Draft PR | [#205](https://github.com/sepehrraeisi/ZAR/pull/205) — Draft/unmerged; base `feature/e2c-melted-gold-design` |

R1–R4 remain accepted at design-contract level; not reopened.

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
| C1-F14 | Mixed economic keys / no financial effect |
| C1-F15 | Atomic rejection leaves durable state unchanged |
| C1-F16 | **Honest local-only** — no PB melted collection; authz at SQLite boundary |
| C1-F17 | Financial comparator negative control (post purchase changes durable fingerprint) |

Focused suite: **7 PASS** (`test/accounting/zar_e2c1_melted_lot_assay_foundation_test.dart`).

---

## 7. Zero financial effect

Populated harness: purchase+delivery `gold:750` (100g) before any C1 write.  
Comparator: `e1c5DurableCanonical` + event/journal/movement/obligation/cost-layer/outbox cardinality + sorted event ids.  
C1 create/assay/supersede/reject paths leave financial snapshot byte-stable. Metadata tables may change and are separately canonicalized.

---

## 8. Local regression (pre-CI)

| Suite | Result |
| --- | ---: |
| C1 focused | **7 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 info** (pre-existing); 0 warning/error |
| E1-C5 cross-engine + semantic + B5 hydration + shared parity slice | **14 PASS**; dartMatched=34; rejectionChecks=19 |
| E1-C5 server hydration + B5 remap + manufactured sync roundtrip | **7 PASS**; hydratedSnapshots=34 |
| Full Flutter `ZAR_B5_REQUIRE_SYNC=1` | **930 PASS / 3 SKIP / 0 FAIL** |
| Web release (`flutter build web --release`) | **SUCCESS** (`√ Built build\web`; pre-existing Wasm dry-run warnings only) |
| Five required CI checks @ `47ed858…` | **ALL SUCCESS** (see table below) |

### CI verification (engineering HEAD `47ed858…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50327869615](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869615) |
| pocketbase-authorization | SUCCESS | [50327869615](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869615) |
| secrets-scan | SUCCESS | [50327869577](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869577) |
| dependency-sbom | SUCCESS | [50327869577](https://github.com/sepehrraeisi/ZAR/actions/runs/50327869577) |
| GitGuardian Security Checks | SUCCESS | PR [#205](https://github.com/sepehrraeisi/ZAR/pull/205) |

Raw Flutter CI log (`ZAR_B5_REQUIRE_SYNC=1`): **932 PASS / 1 SKIP / 0 FAIL** (`🎉 932 tests passed, 1 skipped.`).  
E1-C5 parity line in same job: dartMatched=34; rejectionChecks=19. Web release step: SUCCESS in flutter-checks job.

### CI verification (documentation tip `0718858…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50329128699](https://github.com/sepehrraeisi/ZAR/actions/runs/50329128699) |
| pocketbase-authorization | SUCCESS | [50329128699](https://github.com/sepehrraeisi/ZAR/actions/runs/50329128699) |
| secrets-scan | SUCCESS | [50329128692](https://github.com/sepehrraeisi/ZAR/actions/runs/50329128692) |
| dependency-sbom | SUCCESS | [50329128692](https://github.com/sepehrraeisi/ZAR/actions/runs/50329128692) |
| GitGuardian Security Checks | SUCCESS | PR [#205](https://github.com/sepehrraeisi/ZAR/pull/205) @ `0718858…` |

Docs-only delta vs `47ed858…`; five required checks SUCCESS on evidence tip (no recursive CI-pin chain beyond this row).

Baseline E2-C design CI tip: **925 PASS / 1 SKIP**. Delta vs design baseline: **+7 PASS** (additive C1 suite; **0** new SKIP in CI).

---

## 9. Known limitations / deferred

- **No** C2 quotation, C3 lot allocation / financial mismatch enforcement, C4 melt/loss, C5 reporting completion.
- **No** cross-device melted sync / PB collection (F16).
- **No** lot split/merge/transfer.
- **No** claim that observed weight proves ownership/availability/financial recognition.
- MLT-02 remains **incomplete** at product level.
- CI run IDs filled only from real Actions evidence after push.

---

## 10. Disposition

**E2-C1 — NOT ACCEPTED — PENDING INDEPENDENT IMPLEMENTATION REVIEW**

Do not commence C2. No merge / force-push / production.
