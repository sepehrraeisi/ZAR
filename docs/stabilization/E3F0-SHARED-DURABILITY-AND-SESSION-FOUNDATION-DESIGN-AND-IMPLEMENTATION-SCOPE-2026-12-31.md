# E3-F0 — Shared Durability and Session Foundation Proposed Design and Implementation Scope

**Package status:** **E3-F0 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**Engineering status:** **E3-F0 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**Date:** 2026-12-31  
**Owner selection:** Proposal A (narrow E3-F0 shared durability and session foundation) is **OWNER SELECTED**. This selection is **not** implementation authorization and is **not** approval of session, permission, offline, disposal, or authentication policies.  
**Umbrella E3 design/scope:** **ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.** Independent acceptance [`6576447458`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6576447458) on reviewed docs tip `615e6a578f40991bcf5d932826ade507800b8e0a` / accepted umbrella scope blob `3b095afe525ce3e7b66374161ed3d99144e1e088`.  
**Historical reviews preserved:** [`6575732042`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575732042) remains **NOT ACCEPTED YET** for original docs tip `defba49312b2a26cdc8ef7b29a94ee3f479f1e2a`. [`6575994578`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575994578) remains **NOT ACCEPTED YET** for corrected docs tip `70948ee6466c9e26cd76a5330c161e7405eca383`.  
**Accepted engineering baseline:** E2-TX-16 `3044125bd6c31baec608a4ec5b8c9a42fff205f6` / tree `a566f99d4a9c7fc96844a2b8c6ebf1045f200181`. Independent engineering acceptance [`6575372436`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575372436).  
**Requirements registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**Owner-decision package (proposals only; not approved):** `docs/stabilization/E3F0-OWNER-DECISION-PACKAGE-2026-12-31.md`.  
**Umbrella E3 decisions (still unapproved except Proposal A path selection):** `docs/stabilization/E3-OWNER-DECISION-PACKAGE-2026-12-31.md`.  
**ECC:** FALLBACK.

This document is a proposed exact F0 boundary for independent scope review. It does **not** accept F0 scope, approve owner policies, authorize F0 engineering, authorize E3-A through E3-E, accept F0 implementation, or promote product/production readiness.

---

## 1. Classification legend

| Class | Meaning |
| --- | --- |
| **A** | Established product requirement from the registry |
| **B** | Accepted bounded DEV contract (E1/E2 or umbrella E3 design) |
| **C** | Actual current source behavior inspected for this mission |
| **D** | Verified implementation gap |
| **E** | Proposed F0 design (not implemented; not accepted) |
| **F** | Owner decision not yet made |
| **G** | Evidence not executed |

---

## 2. Primary and dependency requirement IDs

**Primary existing IDs (F0):** SYS-04, SYS-07, SYS-08, SYS-09, SYS-13 (workspace identity binding only), SYS-16 (session validity sufficient for authorized offline operations and drain only), UX-18.

**Genuine dependency IDs from the existing registry (not invented):** SYS-01, SYS-02, SYS-03, SYS-05, SYS-06, SYS-12 (restore remains out of F0; owner-password contract preserved), SYS-14, GATE-03, PRD-02, PRD-03, UX-16 (session/unlock distinction only; not full login redesign).

**Preserved, not closed by F0:** SYS-10, SYS-11, SYS-12 full live restore, SYS-15, SYS-17 (DECISION), UX-17, GATE-06 (OPEN), TX-14/15/16/17/18 (PLANNED), FX-04, ACC-20/21, C4-D6/D7/D8.

F0 must not invent a second ledger, writer, financial outbox, or synchronization engine. Canonical accounting remains `ZarCanonicalLiveWriter` / `ZarPersistentAccountingRepository` with one ledger.

---

## 3. Mandatory source examination (current HEAD)

Inspected implementation, not summaries only.

### 3.1 Session restoration and expiration

**C.** `lib/features/auth/zar_pocketbase_auth_service.dart` `restoreSession` 41–69 validates a persisted PocketBase token via `getRecord('users', id)`. Status 401/403 calls `_clear()`. Non-401/403 and transport failures keep the Keystore token and hydrate a cached user. No Titan-owned session TTL is implemented. `_clear` 309–315 deletes token, user id, email, and workspace pin.

**A/B.** SYS-16 / AUTH modes require session vs offline vs biometric separation. Umbrella E3-S1 is accepted at design level only.

**D.** Session validity is not bound to pending-operation ownership. Expiry/401 currently does not drain or tag retained operations because switch-time deletion already destroys them.

### 3.2 Logout

**C.** `ZarCloudShell` sign-out 182–188 invalidates the biometric lease, then `auth.signOut()`. `signOut` / `_clear` remove session and pin. They do **not** call `ZarSyncOutbox.clearAll()`. After logout the UI unmounts; retained outbox rows, if any survive a prior switch, would still be unscoped.

**A.** AUTH/P6: lock and logout must not wipe the outbox without authorization.

### 3.3 Biometric local unlock

**C.** `lib/features/auth/zar_biometric_unlock.dart`: OS unlock is not a network credential. Lease is workspace-bound, 15 minutes in source, cleared on logout/revoke. P6 gate records that local unlock is not server authorization.

**D.** F0 must not treat biometric success as drain authority. Full biometric E2E remains E3-A.

### 3.4 Workspace switching and pinning

**C.** `lib/features/auth/zar_cloud_shell.dart` `_remountActiveWorkspace` 63–75 writes the new pin and calls `ZarSyncOutbox(widget.localDatabase).clearAll()`. Comment 67–68: the shared Drift outbox is not workspace-tagged. Pin store: `lib/features/auth/zar_workspace_pin_store.dart`. Cold-start may mount `fromPin` offline (`resolveFor` 327–340).

**D.** Switch currently destroys pending and parked operations. This is the material F0 durability defect (umbrella E3-S3 / oracles A–E).

### 3.5 Membership refresh and revocation

**C.** `ZarPocketBaseWorkspaceBootstrapper.resolveFor` 297–326: if `users.workspace` is empty after revoke, the pin is cleared and a new personal workspace is bootstrapped. `repository_phase_a2_app_v2.dart` `_mayAuthorizeFinancialPosting` 388–395 currently grants cloud posting only when `_actorIsOwner`. Membership client: `lib/data/pocketbase/zar_workspace_membership.dart`. Server authz suite: `server/tests/pocketbase_authz_test.py`.

**D.** After reconnect, authorized drain is not yet gated on a successful current membership validation bound to the original operation owner. Full role matrix remains E3-B / SYS-17 DECISION. F0 needs only membership validity sufficient to reject unauthorized drain.

### 3.6 SQLite and Drift persistence

**C.** Drift file `zar_plus_local` (`zar_local_database.dart` 249). Tables include people/deals/settlements/catalogs/cash and `ZarSyncOutboxEntries` 211–226. Those Drift ops tables have **no** `workspace_id` column. Accounting events in `zar_acct_events` **are** workspace-scoped (`workspace_id` queries throughout `zar_accounting_sqlite_io.dart`). Encryption ADR Option A is accepted for Android release.

**D.** Shared unscoped Drift ops mirror plus `replaceCompleteSnapshot` (below) can replace another workspace’s local ops view after remount.

### 3.7 Pending and parked outbox operations

**C.** One physical queue: `zar_sync_outbox_entries`. `ZarSyncOutbox` statuses `pending` / `parked`. `pending()` 46–51 returns **all** pending rows with no account/workspace filter. `clearAll` 85–88 deletes every pending and parked row. Accounting rows are the same table via `ZarAccountingOutbox` (`entityType = accounting_event`). Stocktake observations use `entityType = stocktake_observation`. Domain upserts, cash append/transfer, and allocation replace also enqueue into this table.

**Inventory of materially relevant pending/provisional/parked/remap paths (not a second engine):**

| Path | Persistence | Current scoping |
| --- | --- | --- |
| Domain ops upsert / cash / allocation | `ZarSyncOutbox` rows | Unscoped; destroyed on switch |
| Accounting events | Same table; command envelope contains `workspaceId`, `idempotencyKey`, `actorId`, payload | Envelope workspace is checked only in some already-acked agreement validation; listing/drain is unscoped |
| Stocktake observation | Same table; R4 recovery after reopen | Unscoped; R4 requires outbox survival |
| Parked / conflict / rejected | Same table `status=parked` plus payload `status` | Unscoped; destroyed on switch |
| Remap correlation | Envelope `remapCorrelation`; accepted E1-C5/E2 remap | Must be preserved; F0 must not rewrite historical financial payload for tagging convenience |
| Provisional accounting events | SQLite `sync_status` pending | Workspace-scoped events; outbox row still unscoped |
| Revision map | Drift metadata `cloud_revisions_json` | Shared metadata, not per-workspace |
| Local ops snapshot | Drift people/deals/settlements/cash | Unscoped; `replaceCompleteSnapshot` deletes all ops tables |

There is no second financial outbox. F0 adapts the existing canonical queue and snapshot paths.

### 3.8 Canonical financial enqueue

**B/C.** `ZarPersistentAccountingRepository` comment 15–16: durable posting enqueues an accounting outbox command **inside the same SQLite transaction**. `_enqueueOutboxRaw` 691–748 uses `command.idempotencyKey` as the outbox row id. SYS-07 same-commit requirement is an accepted DEV contract for this accounting path. Domain ops enqueue uses `ZarSyncOutbox.enqueue` 17–44 with `insertOnConflictUpdate` on the same key.

**D.** Enqueue does not persist original account identity as a durable ownership column. Current user/workspace/token/screen are mutable and are not sufficient original-ownership proof.

### 3.9 Queue drain, idempotency, fingerprints, in-flight HTTP, ACK

**C.** `ZarCloudOfflineRepository.drainOutbox` 441–499 reads `pending()` and sorts by economic type. Drain POSTs through `_remote.syncAccountingPost` bound to the **currently mounted** `_remote.workspaceId`. Accounting post ACK validation `_acceptAccountingPostResponse`; lost/interrupted ACK leaves the outbox row pending for exact replay (debug interrupt hooks 98–104). Same key + different payload → 409 / `ZarAccountingOutboxConflict`. Transport timeout leaves pending (`ZarAccountingOutbox.drainOne` 157–164). Agreement ACK retains the outbox row until dependent delivery remap completes (882–918). `_validateAlreadyAcknowledgedAgreement` 2566–2597 checks command workspace vs `_remote.workspaceId` and stored fingerprint.

**D.** Drain does not require original account/workspace columns because those columns do not exist. If `clearAll` were removed without ownership filtering, B could drain A’s rows into B’s mounted remote workspace. That is a posting-to-wrong-workspace defect.

### 3.10 Snapshot hydration, remap, H2, lost ACK, restart

**C.** `loadCompleteSnapshot` 238–277 drains, then if online replaces the entire local ops mirror with the remote snapshot, then `_pullAuthoritativeAccounting`. Accounting snapshot apply 2393–2397 rejects truncated snapshots and workspace mismatch against `_remote.workspaceId`. Ops `replaceCompleteSnapshot` 225–258 does not take an originating-request workspace token; it replaces whatever is currently mounted. Remap of delivery `obligationId` is an accepted bounded rewrite (`ZarAccountingOutbox.rewritePendingDeliveryObligationId` 80–122) that preserves outbox id / idempotency key. H2 / remint / lost-ACK / structured lineage remain accepted E1-C5/E2 contracts and must be preserved.

**D.** An in-flight snapshot or ACK started under workspace A can complete after remount to B. Accounting snapshot apply checks `_remote.workspaceId` of the **current** repository instance; remount constructs a new repository. Late callbacks on a disposed/old instance, and ops snapshot replace, remain a F0 isolation gap. Restart currently reopens the shared unscoped store.

### 3.11 Existing authorization tests

**C.** `server/tests/pocketbase_authz_test.py` covers workspace-scoped authorization. Flutter `test/zar_sync_outbox_test.dart` covers FIFO enqueue/park/remove and does **not** cover switch durability. Cloud offline repository tests cover drain/remap/H2/lost-ACK in accepted E1/E2 labs. Live v11 drain SKIP without lab credentials is not PASS. These tests do not close F0.

---

## 4. Exact F0 inclusion and exclusion

### 4.1 Proposed inclusion (E)

- Durable original account/principal identity and original workspace identity on every pending and parked operation.
- Isolation of pending and parked operations from every other account/workspace context.
- Preservation of immutable financial intent, payload, and fingerprint, except accepted remap lineage already contracted.
- Safe handling of session/context transitions listed in §6.
- End of destructive `clearAll` on switch.
- Rejection of unauthorized or stale drain.
- Minimal session/workspace validity binding sufficient for authorized offline operations and drain.
- Safe handling of late ACK and late snapshot responses.
- Restart and rehydration durability in the original authorized context.
- Fail-closed handling of legacy ambiguous rows.
- Preservation of accepted replay, remap, H2, remint, lost-ACK, and structured-lineage contracts.

### 4.2 Explicit exclusion

- Full phone/email identity linking; full OTP redesign; production SMS/provider work.
- Full biometric E2E.
- Complete membership or role/capability redesign; SYS-17 policy selection.
- Shared industry-profile implementation.
- Full E3-C reconnect/product synchronization matrix.
- Backup restore redesign or E3-D acceptance; SYS-12 live 0→1→1 remains an E3-D gate.
- Actual Android/Windows parity or E3-E / SYS-10 acceptance.
- New financial policy; commercial activation; GATE-06 visual design; production deployment.

F0 must not become a hidden implementation of E3-A, E3-B, or E3-C.

---

## 5. Durable pending ownership contract (proposed)

Do **not** treat mutable active account, active workspace, cashbox, current user, current token, or current screen as original ownership.

### 5.1 Required durable fields (E)

Every pending/parked/acknowledged-retained outbox row must durably carry:

| Field | Source of truth | Rule |
| --- | --- | --- |
| Original account/principal identity | Authenticated `users.id` at enqueue | Immutable after enqueue |
| Original workspace identity | Workspace of the posting command / mounted authorized workspace at enqueue | Immutable after enqueue; accounting envelope `workspaceId` may corroborate but is not a substitute if missing |
| Operation identity | Existing outbox row `id` | Preserved |
| Idempotency key | Existing key; accounting uses the same value as row id | Preserved |
| Original immutable command/payload | Existing `payloadJson` | Preserved except accepted remap lineage |
| Payload fingerprint | Existing accounting `payload_fingerprint` / canonical fingerprint | Preserved |
| Local/server correlation and remap lineage | Existing `entityId`, `localEventId`, `remapCorrelation` | Preserved |
| Lifecycle | pending / parked / acknowledged-retained-until-remap / removed only after durable ACK | Preserved |
| Authorization context used at dispatch | Recorded at drain time; must match original owner + current valid session/membership | Drain binding, not ownership rewrite |
| Context-transition protection | Switch/logout/expiry/revoke/late response | No delete, reassign, or cross-context apply |

### 5.2 Architecture alternatives (E; no schema chosen as authorized)

| Option | Description | Consequence |
| --- | --- | --- |
| **F0-ARCH-1 (recommended)** | Keep the single canonical outbox table. Add durable original-account and original-workspace ownership on each row. Filter list/drain/ACK/snapshot by original owner. Scope or isolate the unscoped Drift ops mirror so B cannot see A’s pending local effects. | Smallest change to the existing engine. Requires a later authorized persistence adaptation. |
| **F0-ARCH-2** | Per-account/workspace outbox tables or files. | Stronger isolation; higher migration and remap risk; still one ledger required. |
| **F0-ARCH-3** | Infer ownership from currently mounted workspace or current user. | **Rejected.** Violates the mission rule and fails after switch/logout. |
| **F0-ARCH-4** | Rely only on accounting envelope `workspaceId`. | **Insufficient.** Ops, cash, allocation, and stocktake rows may lack a durable account tag; actorId is not session proof. |

Recommended architecture for independent review: **F0-ARCH-1**. This mission does **not** select a database implementation, schema version, or migration strategy by implication. No migration is written here.

### 5.3 Canonical path adaptations (E; proposed only)

| Current path | Proposed F0 responsibility |
| --- | --- |
| `ZarSyncOutbox.enqueue` / `_enqueueOutboxRaw` | Stamp original account + workspace at enqueue inside the existing same-commit accounting transaction and equivalent ops enqueue |
| `pending()` / `drainOutbox` | Return and drain only rows whose original owner matches the currently authorized account+workspace **and** whose session/membership is valid |
| `clearAll` on switch | Must not run. Switch remounts without deleting retained rows |
| `replaceCompleteSnapshot` | Apply only to the originating authorized workspace context; never replace another workspace’s persisted data |
| ACK / remap / H2 | Apply only through the original authorized context; preserve accepted remap/H2/lost-ACK semantics |
| Logout / expiry / revoke | Deny unauthorized drain; retain original rows; do not reassign |

Historical financial payloads must not be rewritten to make workspace tagging convenient. Accepted remap of local obligation/event ids remains the only authorized payload adaptation already contracted in E1/E2.

---

## 6. Context-transition matrix (proposed)

Hard prohibitions for every scenario: no silent delete of pending/parked operations; no reassignment of original ownership; no exposure of another account/workspace’s financial data; no post to a different workspace; no ACK applied to the wrong workspace; no replacement of a different workspace’s local snapshot; no rewrite of a financial event or fingerprint. Preserving a row without enforcing access is insufficient. Denying access while destroying the row is insufficient.

| # | Scenario | Starting authorized context | Original operation identity | Trigger | Expected authorization | Expected visible local state | Expected durable queue | Expected server | Allowed | Prohibited | Restart/recovery | Positive oracle | Negative oracle | Failure consequence | Owner decision |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Normal restart | U1 / A, K pending | K/P/F, owner U1+A | Process restart | Session restore rules unchanged | A books if session valid | K/P/F retained | Unchanged until authorized drain | Resume A recovery | Drain as another user | Reopen original store | F0-T01/T09 | Extra effect after restart | F0 cannot close | E3-D1 if expiry claimed |
| 2 | Force-stop and reopen | U1 / A, K pending | K/P/F | Force-stop | Same as 1 | Same as 1 | Same as 1 | Same as 1 | Same as 1 | Silent loss | Same as 1 | F0-T09 | Missing K after reopen | F0 cannot close | E3-D1 |
| 3 | Workspace A → B | U1 member of A and B; K owned by A | K/P/F owner A | Switch | B authorized only for B | B books only | K retained under A; B cannot list/drain K | B remote has zero effect from K | Show B | Drain K into B; clearAll | Return to A recovers K | F0-T02 | B sees or posts K | Wrong-workspace post or data loss | E3-D7 |
| 4 | B → A | Same; K still owned by A | K/P/F | Switch back | A valid membership | A books including pending K | K/P/F unchanged | Unchanged until A drain | Authorized A drain | Treat B drain as A ACK | Restart in A | F0-T02 | K missing or rewritten | Lost intent | E3-D7 |
| 5 | Logout with pending | U1 / A, K pending | K/P/F | Logout | Signed out | Login screen; no books exposed | K retained | Unchanged | Later U1 login | Delete or reassign K | Restart signed out | F0-T03 | K deleted on logout | Lost intent | E3-D7 |
| 6 | Login as different account | After 5 | K owned by U1+A | U2 login | U2 session | U2 books only | K retained, hidden from U2 | Unchanged | U2 own work | U2 read/drain/ACK K | Restart as U2 | F0-T03 | U2 can see K | Cross-account exposure | E3-D7 |
| 7 | Login again as original account | After 6 | K owned by U1+A | U1 login | U1 valid | A recovery | K/P/F unchanged | Authorized replay once | U1 drain if membership valid | Duplicate post | Restart as U1 | F0-T03/T05 | Extra journal | Duplicate finance | E3-D2/D9 |
| 8 | Session expiry | U1 / A, K pending | K/P/F | Token/session no longer valid | Drain/hydrate denied | No unauthorized books | K retained | Unchanged | Reauth then recover | Biometric grants drain | Restart expired | F0-T04 | Drain after expiry | Unauthorized post | E3-D1/D2 |
| 9 | Explicit server session invalidation | Same | K/P/F | 401/403 | Session cleared | Login required | K retained | Unchanged | Later valid login | Wipe outbox | Restart | F0-T04 | 401 treated as transport success | Unauthorized continue or data loss | E3-D1 |
| 10 | Remote membership revocation | U1 / A, K pending | K/P/F | Revoke A membership | After reconnect, drain denied | A pending not drainable | K retained | No new effect from K | Honest revoked state | Drain because row still local | Reconnect | F0-T04 | Revoked drain succeeds | Unauthorized post | E3-D2/D7 |
| 11 | Network outage | Previously authenticated U1/A | K may be created offline | Transport fail | Cached session kept per current restoreSession; offline writes only if later owner-selected D2 | Local A state | New K enqueued with original owner | No remote effect yet | Local authorized write if D2 later allows | Fabricate cloud login | Offline restart | F0-T01 | Treat outage as logout wipe | Lost intent | E3-D2 |
| 12 | Reconnect after outage | Same | K pending | Network returns | Membership validation **before** authorized drain | A books after successful hydrate | K drained once if authorized | Effect 0→1 | Authorized drain | Drain before membership check | Restart after drain | F0-T05 | Drain while revoked | Unauthorized post | E3-D2/D9 |
| 13 | Workspace resolve 404 | Session valid | Existing K | Workspace 404 | Fail closed | No fabricated workspace books | K retained under original owner | Unchanged | Retry/support path | Bootstrap over pending A data silently | Restart | Isolation | 404 ignored | Wrong books | E3-D7 |
| 14 | Unauthorized hydrate | U1 or U2 | K | Hydrate without membership | Denied | No foreign snapshot | K retained | Unchanged | Error visible | Apply foreign snapshot | Restart | F0-T07 | Snapshot applied | Cross-workspace replace | E3-D7 |
| 15 | Pending request dispatched before switch | U1/A dispatched K | K in flight | Switch to B before response | B mounted | B books | K still A-owned | Server may commit A once | Reconcile later in A | Apply response to B | Restart | F0-T06 | B mutated by A response | Cross-workspace mutation | E3-D7 |
| 16 | ACK arrives after switch | Same | K ACK late | Switch | B mounted | B unchanged by A ACK | A ACK recorded only in A context | A effect at most once | Original-context reconcile | ACK B; delete B ops | Restart | F0-T06 | B queue changed | Wrong ACK | E3-D7 |
| 17 | Snapshot arrives after switch | Snapshot started under A | — | Switch to B | B mounted | B persisted data unchanged | Queues unchanged | Unchanged | Discard or store A snapshot only in A context | Replace B with A snapshot | Restart | F0-T07 | B identity changed | Cross-workspace replace | E3-D7 |
| 18 | Membership revoked during in-flight request | U1/A in flight | K | Revoke | After authoritative revoke, no further drain | Honest denied state | K retained if not yet authoritatively acked | At most one authorized commit if already accepted | Record only authorized original outcome | Continue draining after revoke | Reconnect | F0-T04/T06 | Post-revoke drain | Unauthorized post | E3-D2 |
| 19 | Parked operation recovery | K parked after conflict | K/P/F parked | Switch/logout/restart | Original owner only | Parked visible only in original context | Parked identity retained | No silent success | Original-context review | Auto-convert parked to success; cross-context drain | Restart | F0-T11 | Parked lost or posted | False success | E3-D7 |
| 20 | Ambiguous historically unscoped row | Legacy row without provable owner | Legacy K | Any transition | Dispatch blocked | Not shown as another context’s books | Row retained; unresolved marked | Unchanged | Fail-closed recovery | Guess owner from pin/user/name/amount | Restart | F0-T10 | Guessed drain | Wrong-workspace post | E3-D7; F0-D1 |

---

## 7. Transactional durability and failure boundaries

**B.** SYS-07 requires enqueue in the same commit. Accounting path already enqueues inside the SQLite transaction (`ZarPersistentAccountingRepository` 15–16, `_enqueueOutboxRaw`). Accepted H2, remint, exact replay, lost ACK, and structured lineage remain in force.

**C/D.** Switch `clearAll` and unscoped drain are outside that accepted accounting atomicity and currently violate the umbrella S3 closure condition.

Proposed atomicity oracles (all **NOT EXECUTED**):

| Boundary | Proposed independent oracle |
| --- | --- |
| Financial operation + durable enqueue | After local commit, exactly one durable row for K with original owner; no committed local effect with missing enqueue; no enqueue without its canonical local financial state |
| Context switch persistence | Switch persists the new pin/context without deleting K |
| Original-context dispatch | Drain posts only through original owner + currently valid authorization |
| Authoritative server commit | Server remains source of truth; client journal rejected (SYS-03) |
| ACK receipt | ACK must match workspace, key, fingerprint, effects (SYS-08) |
| Durable ACK recording | Local acknowledged state is durable before queue finalization rules already accepted for remap |
| Queue removal / acknowledged transition | Do not delete before authoritative ACK is durably established; retain agreement row until dependent remap completes |
| Snapshot application | Truncated/wrong-workspace snapshot rejected; late snapshot cannot replace another workspace |
| ID remapping | Accepted remap preserves outbox id / idempotency key |
| Restart after interrupt | No silent loss, no duplicate effect, no reassignment |

Crash injection is required between each material persisted-state boundary in future authorized engineering. No proposed recovery may lose a locally committed financial intent; create a pending operation without its required canonical local state; create a committed local effect with an irrecoverably missing enqueue; treat transport failure as confirmed rejection; treat lost ACK as an extra financial transaction; delete an operation before durable ACK; or bypass server authorization.

**Already accepted (do not reopen):** E1-C5/E2 remap, H2, lost-ACK replay, fingerprint conflict, same-commit accounting enqueue, workspace-scoped accounting events, truncated accounting snapshot reject.

**Partially implemented:** outbox exists; park/conflict exists; restoreSession 401 vs transport distinction exists; accounting snapshot workspace check exists.

**Specific F0 gaps requiring future engineering:** unscoped shared queue; switch `clearAll`; unscoped Drift ops mirror; drain bound to currently mounted workspace rather than original owner; late ACK/snapshot isolation across remount; legacy unscoped rows; membership-before-drain after reconnect.

---

## 8. Session and authorization boundary

Preserve accepted E3-S1 separation:

1. Authoritative server session.
2. Bounded offline authorization.
3. Local biometric/OS unlock.
4. Workspace membership authority.
5. Sensitive-operation reauthentication (SYS-12 owner password; F0 does not implement restore).

F0 requires only the minimum session/workspace binding necessary for durable operations. It does not claim full E3-A session lifecycle or full E3-B membership-policy acceptance.

| Condition | Proposed F0 behavior (E) | Not decided here (F) |
| --- | --- | --- |
| Valid server session | May hydrate/drain only original-owner operations after membership validity | Duration remains E3-D1 |
| Transport outage | Keep cached session per current restoreSession; retain pending rows; do not invent offline write policy | E3-D2 |
| Authoritative 401/403 | Clear session; deny drain; retain pending rows | E3-D1 |
| Expired authorization | Deny drain/hydrate; retain rows; biometric does not restore authority | E3-D1/D2 |
| Offline capability expiry | Deny further offline writes/drain as later selected; retain rows | E3-D2 |
| Account/device/workspace mismatch | Fail closed; retain rows; no reassignment | F0-D1/D2 |
| Reconnect after remote revoke | Authoritative membership validation **before** authorized drain | E3-D2 |
| Membership refresh before authorized drain | Required | Full role matrix remains E3-B / SYS-17 |

A device disconnected from the server cannot guarantee immediate discovery of remote revocation. After reconnect, a revoked user must not drain merely because the operation is still retained locally. This package does not invent approved durations or permissions.

---

## 9. Legacy ownership and migration design

**C.** Current shared outbox records lack durable account/workspace columns.

Do **not** infer original ownership from currently mounted workspace, currently authenticated user, same person name, same amount, similar payload, random record ordering, or current workspace pin.

### 9.1 Alternatives (E)

| Option | Behavior | Recommendation |
| --- | --- | --- |
| **F0-LEG-1** | If historical ownership cannot be proven: retain the original record; block unauthorized dispatch; prevent cross-context exposure; prevent silent reassignment; mark unresolved ownership honestly; fail-closed recovery | **Recommended** |
| **F0-LEG-2** | Guess owner from current pin/user | **Rejected** |
| **F0-LEG-3** | Discard ambiguous rows on upgrade | Requires separate E3-D7 owner approval; not authorized here |
| **F0-LEG-4** | Manual reassignment / admin transfer | Requires separate E3-D7 owner approval; not authorized here |

This mission authorizes design of a migration **contract** only. Do not write a migration, alter a schema, modify a database, or run migration tests.

---

## 10. Independent numeric and behavioral oracles

Expected results are written before any future implementation. All proposed F0 oracles are **NOT EXECUTED** and are **not** PASS. Counts alone are insufficient.

### F0-T01 — Canonical enqueue durability

One valid locally committed pending operation K.  
Expected: exactly one corresponding durable operation; original identity K preserved; original payload P preserved; original fingerprint F preserved; local financial effect matches its accepted canonical fixture; restart does not create an additional effect.

### F0-T02 — Workspace switch

Workspace A owns pending operation K. Switch to B.  
Expected: K survives in its original authorized context; P and F remain unchanged; B cannot see or drain K; B has zero financial effect attributable to K; return to valid A permits normal recovery.

### F0-T03 — Account isolation

Original account U1 owns K in workspace A. Logout and sign in as account U2.  
Expected: U2 cannot read, drain or acknowledge K; K is not reassigned or deleted; U1’s valid return preserves recovery.

### F0-T04 — Expiry and revoke

K is pending. Original authorization expires or is revoked.  
Expected: unauthorized drain denied; original operation retained; no new canonical financial effect; no silent destruction of financial intent.

### F0-T05 — Lost acknowledgement

Authorized server commit occurs once. Client loses the acknowledgement.  
Expected: exact replay follows accepted idempotency; canonical remote effect count 1 → 1; original payload/fingerprint preserved; no duplicate journal, movement, fulfilment, cost-layer or person-balance effect.

### F0-T06 — Late acknowledgement

K was sent from workspace A. Switch to B before its response arrives.  
Expected: no mutation of workspace B; no deletion of unrelated B operation; no incorrect acknowledgement; original A outcome reconciled only through the correctly authorized original context.

### F0-T07 — Stale snapshot

A snapshot request starts under A. Switch to B before response.  
Expected: A snapshot cannot replace B’s persisted data; B’s canonical financial identity unchanged; no cross-workspace exposure.

### F0-T08 — Same-key conflict

Replay the same idempotency key with materially different payload.  
Expected: conflict rejected; no false ACK; no additional financial effect; original accepted identity preserved.

### F0-T09 — Reopen and recovery

Interrupt an operation at a material persisted transaction boundary. Reopen the original store.  
Expected: no silent loss; no duplicate financial effect; no reassignment; exact replay and remap semantics preserved.

### F0-T10 — Ambiguous legacy ownership

A legacy pending record has no provable owner or workspace.  
Expected: record retained; dispatch blocked; no guessed scope; no invented authorization; no financial mutation.

### F0-T11 — Parked operation preservation

Operation becomes parked after a supported conflict. Switch, logout or restart.  
Expected: original parked identity and payload retained; no cross-context drain; no silent automatic conversion into a successful transaction.

### F0-T12 — Approved accounting regression fixtures

Use accepted E1/E2 fixtures. Amounts are integer Toman. These numbers are expected results for future execution, not current PASS.

**F0-T12-GWAC** — source `docs/stabilization/E1-CORE-C5-CROSS-ENGINE-PARITY-EVIDENCE-2026-12-14.md` fixture B.  
Starting: gold 0; carrying 0; AP 0; AR 0.  
Transactions: buy 100g / 1,000,000,000; buy 50g / 600,000,000; sell 30g / 390,000,000 unpaid.  
Expected remaining: gold 120g; carrying 1,280,000,000; revenue 390,000,000; COGS 320,000,000; managerial margin 70,000,000; AP 1,000,000,000 and 600,000,000; AR 390,000,000.  
F0 persistence overlay: after enqueue of the unpaid sale, restart/switch/logout must not change those expected identities; after authorized drain, journals/events/obligations/outbox identities match the accepted fixture; counts alone fail.

**F0-T12-TX16A** — source accepted TX16-A.  
Starting: AR 100,000,000; USD 400; carrying 40,000,000; cash 50,000,000; Bank A 50,000,000.  
T2 confirmed receipt 200 USD @ 300,000.  
Expected: remaining AR 40,000,000; USD 600; carrying 100,000,000; cash/bank unchanged; new sale revenue 0; new COGS 0; new FX gain/loss 0.  
F0 persistence overlay: lost ACK replay remains 1→1; switch before ACK cannot apply the receipt to workspace B; restart preserves K/P/F.

**F0-T12-TX16A-T3** — source accepted TX16-A T3.  
Starting after TX16-A T2: remaining AR 40,000,000; cash 50,000,000; USD 600; carrying 100,000,000.  
Independent Toman collection 40,000,000.  
Expected: remaining AR 0; cash 90,000,000; USD 600 unchanged; carrying 100,000,000 unchanged.  
F0 persistence overlay: restart/switch/logout must not change those expected identities; lost ACK replay remains 1→1.

Compare applicable full financial identity: canonical events; journals and journal lines; inventory movements; obligations; fulfilments; WAC/SID cost layers; cash and native inventory; AR/AP; outbox and correlation identities; audit lineage.

---

## 11. Proposed path-by-path engineering boundary (not implemented)

| Source/test path | Existing behavior | Proposed F0 responsibility | Reason change may be needed | Governing IDs | Future oracle | Out-of-scope neighboring responsibility |
| --- | --- | --- | --- | --- | --- | --- |
| `lib/features/auth/zar_cloud_shell.dart` | Switch calls `clearAll` | Stop destructive clear; remount without deleting retained rows | Verified S3 defect | SYS-07/09/13, UX-18 | F0-T02/T03 | Full workspace UI redesign |
| `lib/data/local/zar_sync_outbox.dart` | Unscoped enqueue/pending/`clearAll` | Stamp/filter original owner; retain rows | Unscoped queue | SYS-04/07 | F0-T01–T04 | Second queue |
| `lib/data/local/zar_local_database.dart` | Outbox columns lack owner/workspace | Later authorized persistence adaptation only | Durable ownership missing | SYS-01/07 | F0-T01/T10 | Selecting schema now |
| `lib/data/local/zar_accounting_outbox.dart` | Accounting wrapper on same table | Preserve same-commit enqueue; add owner stamp without rewriting payload | Accounting shares the unscoped table | SYS-07/08 | F0-T01/T05/T08 | New accounting policy |
| `lib/data/local/zar_persistent_accounting_repository_impl.dart` | Same-commit raw insert | Preserve accepted atomic enqueue; include original owner in that commit | SYS-07 | SYS-01/07 | F0-T01/T09 | Engine rewrite |
| `lib/data/pocketbase/zar_cloud_offline_repository.dart` | Drain/hydrate/ACK/remap bound to current mount | Original-context drain; late ACK/snapshot isolation; membership before drain | Stale response and wrong-workspace post risk | SYS-03/04/08/09/13/16 | F0-T05–T08/T12 | Full E3-C reconnect matrix |
| `lib/data/local/zar_local_repository.dart` | `replaceCompleteSnapshot` wipes unscoped ops tables | Apply snapshot only to originating authorized context | Cross-workspace replace | SYS-02/06/08 | F0-T07 | Backup restore |
| `lib/features/auth/zar_pocketbase_auth_service.dart` | 401/403 clear session; transport keeps it | Retain pending rows across expiry/logout; no F0 session-TTL invention | S1 distinction | SYS-16 | F0-T04 | OTP/linking/SMS |
| `lib/features/auth/zar_biometric_unlock.dart` | Local 15-minute lease | Must not grant drain authority | S1 | SYS-16 | F0-T04 | Full biometric E2E |
| `lib/features/auth/zar_workspace_pin_store.dart` | Current pin | Pin is not original ownership | Guessing forbidden | SYS-13 | F0-T10 | — |
| `lib/repository_phase_a2_app_v2.dart` | Owner posting gate; remount host | Keep posting gate; do not expand roles in F0 | Membership sufficient for drain only | SYS-13 | F0-T04 | SYS-17 matrix |
| `lib/data/pocketbase/zar_workspace_membership.dart` | Membership reads | Refresh/validate before authorized drain | Revoke-after-reconnect | SYS-13 | F0-T04/T12 | Shared industry settings |
| `server/pb_hooks/*` write/snapshot/authz | Workspace-scoped server authz | Preserve; F0 must not bypass | Server remains authoritative | SYS-03/13 | F0-T05/T08 | Production deploy |
| `server/tests/pocketbase_authz_test.py` | Existing authz suite | Future F0 HTTP negatives reuse disposable lab | Authorization witness | SYS-13, GATE-03 | F0-T03/T04 | Production credentials |
| `test/zar_sync_outbox_test.dart` | FIFO/park/remove | Future ownership/switch witnesses | Current tests do not cover S3 | SYS-07 | F0-T01–T03 | — |
| Accepted E1/E2 accounting tests | Numeric fixtures | Future F0-T12 regressions | Persistence must not change accepted numbers | SYS-04/07/08 | F0-T12 | Reopening E1/E2 packages |

**Required future F0 source changes (if later authorized):** cloud shell remount; outbox ownership stamp/filter; drain/ACK/snapshot isolation; ops-mirror isolation; session retain-without-wipe; membership-before-drain.

**Potential dependencies:** Drift schema adaptation; accounting same-commit insert columns; membership client refresh.

**Existing accepted files that should remain untouched except as required by the F0 boundary:** canonical accounting engines; accepted E1/E2 industry posting; backup restore/SYS-12 path; OTP/linking; industry settings.

**Future test witnesses:** local unit/integration; actual SQLite persistent-store; restart/crash injection; disposable PocketBase HTTP; isolation negatives; authorized drain/replay; stale ACK/snapshot; H2/lost-ACK; E1/E2 financial regressions; full Flutter where applicable; five required CI checks on an exact future engineering SHA including GitGuardian.

**Deferred E3-A/B/C/D/E paths:** OTP/linking/SMS/biometric E2E; full role matrix and shared settings; full reconnect product matrix; v11 restore live 0→1→1; Android/Windows SYS-10 numeric parity.

---

## 12. Future F0 acceptance gate (proposed; not executed)

F0 may be independently accepted only after future explicit engineering authorization and successful mandatory evidence. This documentation mission does not run CI, engineering tests, or create an engineering pin.

**Mandatory for F0 closure (future):**

- F0-T01 through F0-T12 independently matching expected results.
- Actual SQLite persistent-store tests, not in-memory-only proof of durability.
- Restart and crash-injection recovery across §7 boundaries.
- Disposable PocketBase HTTP authorization negatives.
- Workspace/account isolation negatives.
- Authorized drain and exact replay.
- Stale ACK and stale snapshot witnesses.
- Existing H2 and lost-ACK regressions.
- Accepted E1/E2 financial regressions used in F0-T12.
- Five required CI checks on the exact future engineering SHA, including GitGuardian.

**Intermediate only:** widget-only switch tests; in-memory outbox FIFO tests; lab OTP; codec roundtrip.

**Later E3 packages, not F0 closure:** full SYS-10 Android+Windows numeric parity (E3-E); SYS-12 live 0→1→1 owner-password restore (E3-D); production SMS; SYS-17 matrix; GATE-06.

**Blocks F0:** any reachable context transition that silently destroys, reassigns, cross-posts, or cross-applies pending/parked operations; guessed legacy ownership; SKIP/BLOCKED/NOT EXECUTED on a mandatory F0 oracle; self-acceptance.

Do not make F0 responsible for closing full SYS-10 or SYS-12. Do not defer a material destructive context-transition risk to E3-A/B/C while declaring F0 accepted.

---

## 13. Staged sequencing

E3 umbrella design/scope acceptance → Owner Proposal A selection → Prepare exact E3-F0 design/scope → Independent E3-F0 scope review → Explicit approval of applicable F0 policies → Explicit E3-F0 engineering authorization → Future E3-F0 implementation → Independent E3-F0 implementation acceptance → E3-A → E3-B → E3-C → E3-D → E3-E → Independent full E3 closure → Later product/E4/E5/release gates.

Every later engineering slice requires its own applicable authorization. No subpackage automatically authorizes the next one. E3-A must not start until F0 is independently accepted, including closure of destructive context transitions.

---

## 14. Requirement coverage note (this documentation preparation)

| ID | InitialStatus | This preparation |
| --- | --- | --- |
| SYS-04 | BASELINE | Remains BASELINE; F0 proposes original-owner idempotent replay |
| SYS-07 | BASELINE | Remains BASELINE; same-commit enqueue preserved; switch deletion is the gap |
| SYS-08 | BASELINE | Remains BASELINE; ACK/snapshot isolation proposed |
| SYS-09 | PARTIAL | Remains PARTIAL; park preservation proposed |
| SYS-13 | PARTIAL | Remains PARTIAL; workspace binding only |
| SYS-16 | PARTIAL | Remains PARTIAL; session validity for drain only |
| UX-18 | DESIGN | Remains DESIGN; pending/recovery states |
| SYS-10/11/12 | BASELINE | Unchanged; not closed by F0 |
| SYS-17 | DECISION | Unchanged |
| GATE-06 | OPEN | Unchanged |

No product-status upgrade. InitialStatus unchanged.

---

## 15. Evidence honesty

| Item | Status |
| --- | --- |
| F0 engineering tests | NOT EXECUTED |
| Actual device QA | NOT EXECUTED |
| Live backup drain | NOT EXECUTED in this mission; historical SKIP is not PASS |
| Production | NOT EXECUTED |
| Proposed F0 oracles | NOT EXECUTED; not PASS |
| F0 independent scope acceptance | PENDING |
| Umbrella E3 design/scope | ACCEPTED by 6576447458 — bounded design/scope only |

---

## 16. STOP

**STOP: E1/E2 — ACCEPTED IN THEIR EXISTING BOUNDED DEV SCOPES.**  
**STOP: E2-TX-16 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E3 DESIGN/SCOPE — ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.**  
**STOP: PROPOSAL A — OWNER SELECTED.**  
**STOP: E3-F0 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3-F0 OWNER POLICIES — PENDING EXPLICIT OWNER DECISIONS.**  
**STOP: E3-F0 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: E3-A THROUGH E3-E ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: SYS-17 — DECISION.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next permitted action: independent review of this exact proposed E3-F0 design/scope. Do not start F0 engineering without independent F0 scope acceptance, explicit applicable owner policy decisions, and explicit F0 engineering authorization. Do not merge. Do not claim production readiness. Do not self-accept.
