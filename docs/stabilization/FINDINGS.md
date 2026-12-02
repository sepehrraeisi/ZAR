# ZAR+ Stabilization Findings Register

Updated: 2026-12-02 (Asia/Tehran)
Baseline source: `e60d68dda3c1876dc5af99e36c1f455b76fd8a50`  
Working branch historically `codex/stabilization-baseline`; current shipping tip
is `master` (APK **20087** / physical soak Pass).

This register is evidence-driven. Historical “Locally fixed” lines below mean
code existed only on a branch at the time of writing; many items have since
shipped to production — see Status lines and `HANDOFF.md` §0.

## Verified quality baseline

- Flutter: `3.47.2`, Dart toolchain from the stable Flutter release.
- `flutter pub get --enforce-lockfile`: passed.
- Baseline `flutter analyze --no-fatal-infos`: passed with no findings.
- Full baseline `flutter test --coverage`: **327 tests passed**, zero failures, 511.5 seconds.
- Raw line coverage: `10,058 / 17,595 = 57.16%`.
- Non-generated line coverage (excluding Drift `.g.dart`): `8,617 / 12,445 = 69.24%`.
- Critical coverage gaps: PocketBase auth service `0%`, cloud shell `0%`, backup screen `0%`, PocketBase repository `22.8%` at baseline.
- PocketBase `0.40.4` isolated integration tests: passed, including security migration `up / down 2 / up` and supported migration lineages.
- Draft PR #3 GitHub Actions run #257 (ID `41343818686`) passed both Flutter
  and real PocketBase authorization/migration jobs at exact rate-limit
  deployment head `8c060542a88b37b26ff1637ea9c56fde1bf4460b`.
- The rate-limit checkpoint added three focused client tests; at exact
  deployment head `8c06054` the complete local suite passed 331 tests with
  zero failures. After adding cash-restore containment and its UI regression
  test, the complete suite passed 337 tests with zero failures on 2026-11-02;
  full analyzer had no findings.
- On the current 2026-11-03 local candidate, the exact-tree complete Flutter
  suite passed **345 tests** with zero failures and `flutter analyze --no-pub`
  reported no findings. GitHub Actions run #261 (ID `42042024671`) subsequently
  passed both jobs at exact code/evidence checkpoint
  `e9ee6e08372d6769b95b78dccff60c4aeb2246f5`.
- On the final 2026-11-05 guarded-tooling tree, **24 deterministic
  state/manifest/canary tests ran: 22 passed and two were expected platform
  skips**; the
  real PocketBase commit → restart → replay test and all three authorization,
  migration-lineage and transactional-restore suites also passed. The same
  bytes then passed the isolated current-production clone harness.

The green baseline is valuable but does not prove production safety. Existing tests are strong around exact numeric domain behavior, local Drift transactions, projections, UI and backup codecs; they are weak around real PocketBase authorization, multi-device concurrency, Android data protection and disaster recovery.

## Critical and P0 findings

### ZAR-SEC-001 — public workspace deletion

- Severity: Critical.
- Evidence: `server/pb_migrations/1758400000_zar_collections.js:43` sets `deleteRule: ''`.
- Real integration reproduction: anonymous `DELETE` returned HTTP `204`; the workspace was gone.
- Production: **contained on 2026-10-30**; `deleteRule=NULL` verified after migration and restart.
- Local remediation: `server/pb_migrations/1793260800_lock_workspace_deletion.js` sets the rule to `null` in both migration directions.
- Regression evidence: anonymous delete `403`, member delete `403`, member view/update remain `200`, record survives.
- Status: **fixed in production and tested** (merged long since; workspace delete locked).
- Production gate: verified full backup/restore point, migration checksum, maintenance plan, health/auth test and rollback procedure.

### ZAR-DATA-001 — cloud reads/restores were not scoped to the selected workspace

- Severity: P0 data isolation/integrity.
- Evidence: baseline `lib/data/pocketbase/zar_pocketbase_repository.dart:80-110` listed each collection without a workspace filter; restore discovery at baseline lines `137-155` did the same.
- Impact: a user who is a member of multiple workspaces could load a mixed snapshot; restoring one workspace could delete records visible from another.
- Local remediation: every cloud snapshot read and restore-discovery query now uses `workspace='<selected id>'`.
- Regression evidence: `test/zar_pocketbase_repository_test.dart` proves all 14 load/restore discovery requests are scoped to `w1`.
- Status: **fixed in production** (PR #3 era; workspace-scoped reads + restore discovery).

### ZAR-DATA-002 — multi-device last-write-wins can silently lose changes

- Severity: P0 for the advertised cloud/multi-device path.
- Evidence: `_upsert` performs an unconditional PATCH with no revision, ETag, compare-and-swap or idempotency key; the app has no realtime subscription or conflict workflow.
- Impact: two phones can overwrite completion, cancellation, reminder or record changes without warning.
- Required remediation: server-issued revision, optimistic concurrency, explicit conflict handling and idempotency keys for business writes.
- Required regression: two clients read revision N; the first update succeeds and the stale second update is rejected with a recoverable conflict.
- Progress (2026-11-23): people/deals/settlements/coin/currency use `/api/zar/write/upsert` with revision CAS + receipts; allocation replace + cash append CAS; concurrent soak suite; typed 409 UX. Evidence docs under `CLOUD-WRITE-CAS*`, `ALLOCATION-REPLACE-CAS*`, `CASH-APPEND-CAS*`, `MULTI-DEVICE-CAS-SOAK*`.
- Progress (2026-11-24): conflict snackbar offers **تازه‌سازی** (reload snapshot) for stale/lifecycle/terminal/idempotency conflicts — no blind retry (`CONFLICT-RELOAD-UX-EVIDENCE-2026-11-24.md`).
- Progress (2026-11-24): confirmed person/record/quick-add sheets also offer **تازه‌سازی از سرور** on reload-needed conflicts.
- Progress (2026-11-24): workspace epoch remote watch — poll + resume reload when another device advances epoch (`WORKSPACE-EPOCH-REMOTE-WATCH-EVIDENCE-2026-11-24.md`).
- Progress (2026-11-24): PocketBase SSE subscribe on `zar_workspaces/{id}` with poll fallback (`WORKSPACE-EPOCH-SSE-EVIDENCE-2026-11-24.md`).
- Progress (2026-11-24): Caddy `flush_interval -1` so `/api/realtime` is not TLS-buffered (`CADDY-SSE-FLUSH-EVIDENCE-2026-11-24.md`). Remaining: physical multi-device soak.
- Progress (2026-11-24): Device QA APK **20083** built and installed on owner Samsung with actor stamp + epoch poll/SSE (`DEVICE-QA-APK-20083-EVIDENCE-2026-11-24.md`; audit `APK-AUDIT-20083-EVIDENCE-2026-11-25.md`).
- Progress (2026-11-25): concurrent soak asserts cross-session epoch + snapshot parity (client peek path).
- Progress (2026-11-27): physical dual-USB soak sync/lifecycle/airplane/resume **Pass** on APK 20085 (`MULTI-DEVICE-PHYSICAL-SOAK-EVIDENCE-2026-11-27.md`).
- Progress (2026-11-29): ADR #80 Option B + device labels + dual-USB attribution create smoke on APK **20091** (`DEVICE-QA-APK-20091-EVIDENCE-2026-11-29.md`). Owner: technical advertise gates Pass; public advertise waits RC2 soak close.
- Status: **write-path contained in production**; epoch poll+SSE (+ Caddy flush) in APK 20083+; physical soak Pass; attribution Pass; public advertise gated on RC2 calendar soak.

### ZAR-DATA-003 — server does not enforce critical domain invariants

- Severity: P0/High integrity.
- Evidence: PocketBase stores a free-form `data` JSON field and rules only check workspace membership. A member or stolen member token can bypass Dart validations using the API directly.
- Parity gap: local Drift validates cash, allocations and related writes transactionally; cloud save paths do not enforce the same rules.
- Impact: invalid references, forged actor fields, outer/inner ID mismatch, impossible state transitions and unbalanced business state can be stored.
- Required remediation: versioned server command/API boundary with schema validation, invariant checks and atomic transactions; shared parity suite across local and cloud repositories.
- Progress (2026-11-23): upsert path validates id match, enums, required scalars, person references; cash append already validates kind/direction; evidence `DOMAIN-WRITE-INVARIANTS-EVIDENCE-2026-11-23.md`.
- Progress (2026-11-24): deep amount/pricing on upsert via `zar_domain_validate.js` (currency/gold/coin + deal pricing); `createdBy` immutable on update; evidence `DOMAIN-UPSERT-AMOUNT-PRICING-EVIDENCE-2026-11-24.md`.
- Progress (2026-11-24): create-time `createdBy` must match auth actor; cloud shell stamps PocketBase uid (`CREATE-TIME-ACTOR-STAMP-EVIDENCE-2026-11-24.md`).
- Progress (2026-11-24): transitional `local-user` create allowance removed after APK 20083 (`DROP-LOCAL-USER-ACTOR-EVIDENCE-2026-11-24.md`).
- Progress (2026-11-24): `createdAt` immutable on upsert updates (`CREATED-AT-IMMUTABLE-EVIDENCE-2026-11-24.md`).
- Progress (2026-11-24): restore amount structural gate shares `zar_domain_validate.parseAssetAmount` (`RESTORE-DOMAIN-AMOUNT-SHARE-EVIDENCE-2026-11-24.md`).
- Progress (2026-11-24): restore deal-pricing structural gate shares `zar_domain_validate.validateDealPricing` + purity-unknown parity (`RESTORE-DOMAIN-PRICING-SHARE-EVIDENCE-2026-11-24.md`). Remaining: period lock + reversal-only correction (accountant), richer audit trail.
- Status: **mostly contained** on write CAS routes; restore↔upsert amount/pricing share closed; create-time actor stamp enforced (no `local-user` create allow).

### ZAR-DATA-004 — historical records are deletable and audit evidence is absent

- Severity: P0/High.
- Evidence: normal members have delete rights on financial collections. `zar_cash_entries` blocks updates but permits member deletion; a real isolated API test returned `204` for cash-entry deletion.
- `auditAction` parameters in the PocketBase repository are ignored; actor identity is also recorded as `local-user` in cloud presentation paths.
- Required remediation: deny hard delete for financial/history collections, introduce reversal/tombstone flows, append-only audit events, server time, authenticated actor, reason, request/idempotency ID and before/after linkage.
- Local containment in commit `87f4a6e`: `1793347200_lock_cash_entry_deletion.js` denies hard deletion in both migration directions. Real API regression proves create `200`, update/delete `403`, original record survival and reversal create `200`.
- Progress: hard-delete denied for people/deals/settlements/coin/currency (`DOMAIN-HARD-DELETE-EVIDENCE-2026-11-06.md`); allocation Record API locked + replace audit in receipts (`1793604698`); cash append-only CAS.
- Status: **hard-delete contained** for history/catalog collections in production. Remaining: reversal/tombstone UX + richer append-only audit design (period lock / accountant).

### ZAR-DATA-005 — workspace bootstrap is non-atomic and non-idempotent

- Severity: P0/P1.
- Evidence: `lib/features/auth/zar_cloud_shell.dart:89-100` creates a workspace, then patches the user in a separate request.
- Impact: network loss or simultaneous first launch can create orphan or duplicate workspaces.
- Required remediation: one server-side transactional/idempotent bootstrap command with a deterministic ownership constraint.
- Status: **contained in production** — `POST /api/zar/bootstrap/workspace` + migration `1793604699` (evidence `WORKSPACE-BOOTSTRAP-EVIDENCE-2026-11-23.md`).

## High findings

### ZAR-OPS-001 — shared `pb_hooks` overwrite dropped prior prod contracts

- Severity: High (ops / prod integrity).
- Date: 2026-12-02.
- Evidence: period-lock deploy installed `zar_read.js` /
  `zar_workspace_members.js` from a feature tip that lacked shop-rename
  contracts already on production. Host lost snapshot `workspaceDisplayName`
  and `renameWorkspace` export while routes still called rename → client
  header fell back to «فروشگاه من»; rename API broken.
- Root cause: treating hook files as feature-owned replacements instead of
  **unions** with live host + prior evidence SHAs; client branding/history
  WIP left only in `git stash` across that deploy.
- Remediation: restored hooks
  (`PROD-DEPLOY-SHOP-NAME-READ-RESTORE-EVIDENCE-2026-12-02.md`); client
  retains last known shop name when snapshot omits the field; membership
  list reseeds header. Hard rule `AGENTS.md` §0.3b + `RELEASE-RUNBOOK.md` §۵.۱
  overlay checklist.
- Status: **contained on production** (hooks restored 2026-12-02); process
  rule active — do not repeat.

### ZAR-DATA-006 — cloud snapshots can mix revisions

- Seven collections were read independently and concurrently; concurrent writes could mix revisions across collections.
- Required: consistent snapshot/revision protocol and reconciliation checks.
- Status: **contained (2026-11-23)** — workspace `epoch` + `GET /api/zar/read/snapshot` with before/after epoch fence; client load path uses the route. Evidence: `SNAPSHOT-CONSISTENCY-EVIDENCE-2026-11-23.md`.

### ZAR-DATA-007 — allocation replacement can become partially applied

- More than 400 delete/create operations were split into independent transactions. Failure after the first batch left partial state.
- Required: server-side atomic command or versioned replacement object; inject failure in regression tests.
- Status: **contained (2026-11-23)** — `POST /api/zar/write/allocations/replace` + set CAS (`ALLOCATION-REPLACE-CAS-EVIDENCE-2026-11-23.md`).

### ZAR-DATA-008 — completed/posting state is mutable

- Client mappings and server update rules permit previously completed records to be reopened/cancelled or rewritten.
- Required: approved lifecycle transition matrix, period lock and reversal-only correction for posted history.
- Progress (2026-11-23): terminal deal/settlement statuses cannot leave `completed`/`cancelled` via upsert (409 `lifecycle_locked`). Evidence shared with `DOMAIN-WRITE-INVARIANTS-EVIDENCE-2026-11-23.md`.
- Progress (2026-11-24): field-level freeze on terminal rows — only `note`/`updatedAt` mutable; rewrite → 409 `terminal_field_locked` (`TERMINAL-FIELD-FREEZE-EVIDENCE-2026-11-24.md`). Remaining: period lock, reversal-only posted correction (**accountant sign-off**).
- Status: **lifecycle + field freeze contained** on upsert; period lock / reversal-only still open.

### ZAR-MOB-001 — session token and local financial data protection are insufficient

- PocketBase token was stored in `SharedPreferences` rather than platform secure storage.
- Local SQLite is not encrypted.
- Android manifest previously had no explicit backup/data-extraction policy.
- JSON export/share is plaintext and not tamper-evident.
- Required: Android Keystore-backed token storage, explicit backup rules, data classification, encrypted/authenticated exports where required, and documented recovery trade-offs.
- Progress: `ZarSecureTokenStore` / `flutter_secure_storage` (EncryptedSharedPreferences + Keystore) — ROADMAP Phase 2 done.
- Progress (2026-11-25): `android:allowBackup="false"` + `fullBackupContent` / `dataExtractionRules` exclude app data from cloud backup and device transfer (`ANDROID-BACKUP-DENY-EVIDENCE-2026-11-25.md`).
- Progress (2026-11-25): local DB encryption ADR proposed (Option A SQLCipher; owner decision) — `LOCAL-DB-ENCRYPTION-ADR-2026-11-25.md`.
- Status: **token + backup-deny contained**; remaining: owner decision on local DB encryption, export authenticity.

### ZAR-OPS-001 — production service hardening is below baseline

- PocketBase previously ran as root, bound `0.0.0.0:8090`, and stored its database as `0644`. **Contained on 2026-10-30:** locked `zarapp` service account, loopback-only listener, `0700` data directory, `0600` database, empty capabilities, write confinement and a `2.8 OK` systemd exposure score.
- SSH previously permitted password and direct root login under sustained brute-force traffic. **Contained on 2026-10-30:** named `zaradmin`, key-only authentication, root login disabled, password authentication disabled, `MaxAuthTries=3`, `LoginGraceTime=30`.
- The admin UI, superuser name/ID routes and management APIs were **contained on
  2026-10-31** behind Caddy public `404`; SSH-tunnel access, a private
  always-overwritten Real-IP header and loopback-only superuser whitelist passed
  canary and production tests.
- A ZAR-specific 11-rule rate-limit policy passed exact boundaries, natural
  expiry, independent-IP, Caddy overwrite, loopback superuser, 500-operation
  batch, sequential 400-operation chunk and migration-down canaries. Its exact
  guarded deploy path, both forced recovery branches and rollback also passed
  against a full two-database production clone.
- **Deployed and tested in production on 2026-11-01:** exact-head CI,
  preflight, fresh backup, guarded deployment and minute 0/5/15 observations
  passed. The policy remains `enabled=true` with the exact 11 rules and no
  excluded IPs; health/count/integrity/restart gates stayed stable and the
  bounded interval contained no HTTP 429 or status greater than or equal to
  500. Rollback was not required. See
  `RATE-LIMITING-PRODUCTION-EVIDENCE-2026-11-01.md`.
- Required next: add an external monitoring/alert destination and prove the
  installed Android client behavior before release.

### ZAR-REC-001 — backups are not disaster-recovery ready

- Initial backups were local, same-disk, seven-day copies of only `data.db` with unsafe deletion scope and no checksum/integrity gate.
- All captured files passed SQLite `quick_check`.
- A production-derived backup was successfully restored and reconciled in isolation on 2026-10-30 with zero domain-table differences; the source hash remained unchanged and PocketBase health passed.
- The local drill is now reproducible through `server/tools/verify_recovery_set.py` and `docs/stabilization/RESTORE-RUNBOOK.md`.
- **Contained locally on 2026-10-30:** versioned atomic systemd backup timer, `0600` snapshots, SHA-256, metadata, quick/integrity/schema verification, exact-name 30-day/minimum-seven retention, no-network sandbox and a successful isolated restore of the generated format.
- The first natural timer event at `2026-10-31 03:01:02 UTC` reported
  `BACKUP_OK`; a fresh pre-change run later that morning also passed.
- Off-site encrypted replication, automated age monitoring, owner-approved RPO/RTO and a second-operator drill still do not exist.
- Required: full recovery set, 3-2-1 placement, encryption, retention, automated age/integrity monitoring and isolated restore with zero unexplained reconciliation difference.

### ZAR-REC-002 — cloud snapshot restore conflicts with append-only cash history

- Severity: P1/High recovery integrity and availability; pre-release blocker.
- Original evidence: cloud `replaceCompleteSnapshot` queued delete then create
  for every visible collection, including `zar_cash_entries`. The deployed cash
  containment migration intentionally sets cash update/delete rules to `NULL`,
  and real authorization tests return `403` for member delete.
- Original impact: any existing cash row made an otherwise valid cloud restore
  fail. Restoring cash into an empty workspace could succeed once, but repeating
  the same restore failed, so the path was not idempotent. The backup screen also
  mislabeled the authorization failure as a device/file-access problem.
- Original safety property: the pre-containment delete/create requests were one
  PocketBase batch, and the isolated invalid-batch canary proved complete
  transaction rollback; no partial restore was observed in that reproduction.
- Current containment has two parts: production denies normal cash
  update/delete, and the reviewed branch client rejects incoming or currently
  observed cash before any cloud batch/write with a controlled Persian
  recovery message. Presence of that guard in the installed Android APK is not
  proven. This removes the known branch path but does not make cloud cash
  restore available.
- Local candidate: migration `1793604800_transactional_restore.js` and the
  `zar_restore` hooks implement state-hash compare-and-swap, seven-collection
  replacement and a private idempotency receipt in one server transaction.
  Commit requires password re-authentication and a single-member workspace;
  workspace membership is made immutable through Record API. The client
  retries ambiguous responses once with the same request ID and otherwise
  reports an unknown outcome rather than false success.
- Current local integration evidence exercises cash restore, normal cash
  update/delete denial, stale-state conflict, idempotent replay, transaction
  rollback, case-insensitive duplicate IDs, malformed accounting references,
  receipt privacy/recovery and shared-workspace denial. The complete server
  authorization, migration-lineage and destructive-restore suites pass.
- An independent security review found that a 4xx response to the retry after
  an ambiguous first commit could be misreported as definite failure even if
  the first request had committed. The client now keeps every unverified retry
  outcome unknown; regression coverage includes 400/401/403/404/409/413/422/
  428/429 and an invalid replay receipt. The later exact-tree review retained
  this fail-closed behavior; installed-APK proof remains a separate release
  gate.
- The recovery verifier now hashes the exact hook set, reconciles private
  receipt metadata without payloads and proves restart recovery. It passed a
  production-derived historical snapshot on the current local hook/migration
  set. That evidence started at four rate rules, so it does **not** replace the
  current-production evidence by itself.
- Dedicated no-default guarded deploy, rollback and forward-only containment
  tools now pin the expected manifest, PocketBase binary, candidate artifacts,
  production unit/hardening boundary and exact rate policies. They require a
  verified stopped listener before any down migration, refuse rollback when a
  receipt exists and preserve route-only containment for receipt/ambiguous
  outcomes.
- The accepted current-production clone rehearsal is the fresh `0004` run on
  2026-11-05. It proved the exact `11`→`13` policy; six ordered deployment
  failpoints; pre-receipt rollback; zero-receipt ambiguous containment; real
  commit/restart/replay; receipt-bearing deploy recovery; wrapper and raw-down
  refusal after a receipt; receipt-present containment; and fail-closed
  rollback/containment recovery before and after service start. It also proved
  refusal of pre-populated/symlinked evidence, writable-parent evidence and a
  privileged input below an untrusted parent without restarting the clone.
- Two operational security-review rounds were remediated before `0004`. The
  first closed privileged-input trust/TOCTOU, containment recovery, disposable
  canary identity/production-port rejection and non-rate-settings drift. The
  follow-up closed failure-file symlink writes, containment arming before stop,
  restart from unvalidated state and clone-path traversal/production aliasing.
  Independent closure audits then found and closed cross-name database
  hardlinks, receipt-safe recovery gating, rollback restart/artifact fail-open
  paths and asynchronous harness cleanup/readiness races. The final closure
  audits reported no blocking finding.
- Production pre/post sanitized state SHA-256 values were both
  `de933d1a36a3b18816f6b26a2f019ff3739acc0854b57c293b39cbcdc21b1ed3`;
  no candidate production path changed. The sanitized archive has `365`
  entries, no symlink/database/private-state/unsafe path, and SHA-256
  `a23327950bef4b5b997233c6b58e7d02d88569475fad632bf2dd42322a85e927`.
  See `TRANSACTIONAL-RESTORE-CLONE-EVIDENCE-2026-11-05.md`.
- Remaining pre-deployment gates: make a separate explicit owner-approved
  production change decision with a fresh recovery set and named operators,
  and require any later deployment commit to retain green exact-head CI. The
  installed Android APK remains a separate client-release gate.
- Operational status: **local candidate only; production is unchanged with 11
  rate rules and the cash update/delete lock.** The candidate
  expects 13 rules. Rollback after any receipt exists must preserve the
  migration and receipts and use a forward-only repair. See
  `TRANSACTIONAL-RESTORE-PLAN.md`.
- DB-level disaster restore remains the tested operational full recovery path.

### ZAR-CI-001 — release/supply-chain controls are incomplete

- Status (2026-11-28): **largely closed on `master`**. Branch protection +
  required checks (`flutter-checks`, `pocketbase-authorization`,
  `secrets-scan`, `dependency-sbom`); Actions SHA-pinned; GitGuardian +
  gitleaks; SBOM job; `--enforce-lockfile`; v1.0.0 GitHub release published;
  release APK signing cert pinned in `RELEASE-SIGNING-EVIDENCE` /
  DEVICE-QA APK evidence (SHA-256 `d19ad112…2667`).
- Remaining polish: signed commit policy / provenance attestation if desired;
  not a launch blocker.

## Medium findings and constraints

- Release HTTPS + REST timeout shipped (APK 20084+;
  `RELEASE-HTTPS-CLIENT-TIMEOUT-EVIDENCE-2026-11-25.md`). Cleartext rejected in
  release; debug overlay may still allow loopback.
- The local transactional-restore candidate replaces the former 500-operation
  client batch ceiling with explicit 8 MiB, 5,000-per-collection and
  10,000-total limits. Practical maximum size, transaction duration and failure
  behavior still require clone evidence before release.
- UI defaults most non-Toman currencies to scale 2 even though the domain model supports scales 0–6.
- Device QA APK hashes + signing cert captured through APK **20087**
  (`DEVICE-QA-APK-20087-EVIDENCE-2026-11-28.md` and priors).

## Scope decision required

Repository documentation calls ZAR+ an operational assistant and explicitly excludes a general ledger, profit/loss, tax, cost basis and financial statements. The owner describes it as accounting software. Before architectural expansion, the owner and a qualified accountant must confirm whether the stabilization target is:

1. the current operational gold/currency workflow with exact balances and auditability; or
2. a true accounting/general-ledger product with jurisdiction-specific posting and reporting.

Stabilization of security, recovery and current data integrity can continue without that decision. New accounting behavior cannot.

## Next implementation order

1. Implement device attribution (ADR #80 **Accepted** 2026-11-28) then
   advertise multi-device only after APK+evidence.
2. Signup reopen: owner **authorized** 2026-11-28 — merge draft PR #77 after
   rebase/CI, guarded production migrate per packet.
3. Period lock + reversal-only correction (still **accountant** sign-off).
4. Local DB encryption spike (ADR **Accepted** Option A; after attribution).
5. Second-operator runbook drills (human / separate machine).
6. Finish RC2 calendar soak (7–14d) then launch sign-off checklist.

