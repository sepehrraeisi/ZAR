# AGENTS.md — ZAR+ agent onboarding (Cursor / Claude / any coding agent)

> این سند نقطه‌ی شروع هر ایجنت هوش مصنوعی در این ریپوست. عمق کامل: `docs/stabilization/PROGRAMMER-HANDOFF.md` (فارسی). قبل از هر تغییر سخت‌گیرانه، بخش "Hard rules" را بخوان.

## Permanent Product Source of Truth (do not skip)

**Resume first:** `docs/product/TITAN-GOLD-PROJECT-STATE.md` (canonical current-state; does not replace Master Handoff / CSV / ADRs).

Official product baseline (registered 2026-12-09; owner-controlled):

- `docs/product/TITAN-GOLD-PROJECT-STATE.md` — current phase, accepted SHAs, blockers, next authorized vs proposed
- `docs/product/TITAN-GOLD-MASTER-HANDOFF.md` — master product / accounting / design / delivery handoff
- `docs/product/TITAN-GOLD-REQUIREMENTS.csv` — stable Requirement ID register (**153** IDs)
- `docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md` (+ CSV) — current coverage matrix
- `docs/stabilization/TITAN-GOLD-CURRENT-BLOCKERS-AND-DECISIONS-2026-12-14.md` — current blockers / decisions
- Index: `docs/product/README.md`

**Required read order for every new agent session:**

1. Current Project State  
2. Master Handoff  
3. Requirements CSV  
4. Current Coverage Matrix  
5. Current Roadmap + Blockers (`E1-CORE-ROADMAP-2026-12-12.md` + current blockers register)  
6. Applicable ADRs (engineering-first, ECC, P6 gate/auth as needed)  
7. Applicable evidence / accepted checkpoints  
8. ECC workflow + security constraints (`AGENTS.md` Hard rules; ECC remains FALLBACK unless independently evidenced)

**Enforcement for every agent session:**

1. Never forget, delete, or change a registered requirement without owner-approved ADR/Change Request.
2. Every Task and Pull Request must name the exact Requirement ID(s) in scope.
3. Track real status, source paths, tests, runtime evidence, Commit SHA, and blockers per ID.
4. Deferred items stay in the register; never declare incomplete work complete.
5. Final product scope ≠ single-phase delivery scope.
6. Six industries are core: manufactured gold, melted gold, FX, coin, silver, jewelry.
7. Green CI / a button / a mockup / a widget test ≠ real capability completion.
8. Every future status report must include a **Requirement Coverage Matrix**.
9. Changing SoT, acceptance criteria, or product scope requires owner confirmation.
10. P6.2 visual design is **REJECTED**; Emerald/Champagne is color direction only; no Flutter UI before design approval (`GATE-06`, `UX-01`).
11. **Before declaring any task complete**, update applicable project memory (Project State, coverage, blockers, evidence) so the next agent can resume from the repository alone.
12. Task reports must list: changed IDs, preserved IDs, implementation SHA, evidence SHA, tests, runtime verification, blockers, and next **authorized** action. Handoffs must be reproducible from docs — not chat memory.
13. Development acceptance (e.g. E1-C5 DEV SCOPE ONLY) ≠ product acceptance ≠ production readiness. Policy-blocked and SKIP tests are never PASS.
14. Do not reopen accepted engineering packages for unrelated work.

These rules **add** to (do not replace) the Hard rules and ops constraints below.

ZAR+ / **Titan Gold** is an **operational gold & currency shop app** for Iranian shopkeepers:
Flutter (Android, Persian/RTL, Material 3) + a self-hosted PocketBase backend.
It tracks customers, buy/sell deals (gold/USD/AED/coins), pending settlements
with reminders, and a physical cashbox. Full six-industry product scope and
canonical accounting rules live in the Product SoT above — phase delivery may
lag final scope. Ledger/tax/P&L and policy-sensitive features still require
owner + specialist accountant sign-off where the register marks `DECISION`.

Owner & product decisions live with **sepehrraeisi** (GitHub) — this repo is
public. Everything below assumes you are an AI agent working on this repo.

## 0. Hard rules (read first, never skip)

1. **No secrets anywhere**: repo/PRs/commits/docs/issues must never contain
   passwords, tokens, private keys, customer data or DB files. CI enforces
   this (GitGuardian + gitleaks + a hidden-character scan). Do not read or
   print `~/.ssh/**`, `~/.aws/**`, `*.jks`, `*.keystore`, `.env*`,
   `**/*credentials*.txt` — deny rules block these for agents on purpose.
2. **`master` is protected**: no direct pushes. Every change = branch → CI
   green → PR → merge. Required checks: `flutter-checks`,
   `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`.
3. **Production discipline**: never mutate the production server without
   (a) a fresh atomic backup (`sudo /usr/local/sbin/zar-backup`), (b) the
   off-site pull verified, (c) a rollback path, (d) the owner's ok. Only
   versioned migrations — never edit an applied one.
3b. **Hook overlay — never clobber prior exports/fields**: when deploying
   `server/pb_hooks/*.js`, treat each file as a **union**. Diff against the
   live host SHA **and** against the last deployed evidence for that file.
   Before install, verify critical contracts still exist (at minimum:
   `workspaceDisplayName` in `zar_read.js` snapshot; `renameWorkspace` in
   `zar_workspace_members.js` exports; period/CAS/restore keys already on
   prod). A green feature PR that rewrites a shared hook without merging
   earlier prod capabilities is a deploy blocker — lesson
   `ZAR-OPS-001` / `PROD-DEPLOY-SHOP-NAME-READ-RESTORE-EVIDENCE-2026-12-02.md`.
   Do not leave client WIP (branding/history) only in `git stash` across a
   prod deploy of overlapping hooks.
4. **Migration lineage**: `1793604800_transactional_restore.js` is the lineage
   top. After the first restore receipt, **down-migrations below it are
   forbidden (forward-only)**. New migrations must be numbered **below** it
   (e.g. `17936047xx`) — the transactional restore test assumes it stays last.
5. **PocketBase listener is loopback-only (127.0.0.1:8090), always.** Never
   expose it. The VPS also hosts shared DNS (BIND9) and mail (Postfix) for
   other things — do not touch them.
6. **Financial scope**: integer minor units + decimal strings for amounts, no
   floats; money domain rules are validated by tests; no accounting features
   without the accountant sign-off above.

## 1. Repo map

```
lib/                 Flutter app (Persian/RTL, Material 3)
  features/          auth, theme (ZarTheme = design tokens), backup, cashbox,
                     inventory, notifications, people …
  data/              domain models + zar_domain_backup_codec.dart (backup V8
                     JSON shapes = the cloud payload shapes) +
                     data/pocketbase/ (client, repository)
  repository_phase_a2_app_v2.dart   production shell wiring
server/
  pb_migrations/     versioned PocketBase migrations (collections + rules)
  pb_hooks/          zar_restore.js / zar_restore_routes.pb.js (transactional
                     cloud restore: CAS + idempotency receipts)
  deploy/            systemd unit overlays (containment, transactional restore)
  scripts/           guarded deploy/rollback/containment/clone-rehearsal +
                     transactional_restore_state*.py, canary, expected_state
  tools/             zar_backup source, zar_health_check.sh, off-site pull
  tests/             python suites run against a real PocketBase binary
test/                349 Flutter tests (widget + domain)
docs/product/        TITAN GOLD permanent Product SoT + requirements register
docs/stabilization/  the deep docs (handoff, roadmap, runbooks, evidence)
DESIGN.md            the design system — read it before ANY UI change
.github/workflows/   phase_a2_ci.yml + supply_chain.yml (Actions are SHA-pinned)
```

## 2. Commands

Client (from repo root):

```bash
flutter pub get
flutter analyze --no-fatal-infos      # must be clean
flutter test                          # 349 tests, must be green
flutter build apk --release --split-per-abi --target-platform android-arm64 \
  --dart-define=ZAR_SERVER_URL=https://app.titangold.ir --build-number=<N+1>
```

Server invariant suites (need a PocketBase 0.40.4 binary; CI downloads it):

```bash
python3 server/tests/pocketbase_authz_test.py --pocketbase <binary>
python3 server/tests/pocketbase_domain_hard_delete_test.py --pocketbase <binary>
python3 server/tests/pocketbase_transactional_restore_test.py --pocketbase <binary>
python3 server/tests/pocketbase_migration_lineage_test.py --pocketbase <binary>
```

## 3. Data model (what the backend stores)

Seven collections, all rows `{id, workspace, data:<domain JSON>}` — the
`data` payload shapes come from `ZarDomainBackupCodec` (`lib/data/zar_domain_backup_codec.dart`):
`zar_people`, `zar_deals`, `zar_settlements`, `zar_allocations`,
`zar_coin_types`, `zar_currency_types`, `zar_cash_entries`, plus
`zar_workspaces` (members list) and `zar_restore_receipts`.

Enum names that matter (wrong names fail decode → workspace won't load):
- deal `type`: `buy` / `sell`; deal `status`: `active` / `completed` / `cancelled`
- settlement `direction`: **`receive` / `deliver`** (NOT "pay")
- settlement `status`: **`open` / `completed` / `cancelled`** (NOT "pending")
- amounts: `{assetType:'currency', currency:{code, minorUnits, minorUnitScale}}`
  or `{assetType:'gold', gold:{decimal, unit, purity}}`; toman pricing uses
  `{wholeTomans: int}`.

Invariants already enforced server-side: workspace-scoped reads/writes, cash
append-only, workspace deletion locked, workspace membership immutable via
Record API, hard-delete denied on people/deals/settlements/coin/currency
types (reversal semantics instead), transactional restore with CAS +
idempotency receipts, ordinary people/deals/settlements upserts via
`/api/zar/write/upsert` (revision CAS + write receipts; evidence
`CLOUD-WRITE-CAS-EVIDENCE-2026-11-23.md` — deployed to production
2026-11-23). Coin/currency CAS deployed (`1793604695`, evidence
`CLOUD-WRITE-CAS-CATALOG-EVIDENCE-2026-11-23.md`). Allocation replace CAS
deployed (`1793604698`, evidence
`ALLOCATION-REPLACE-CAS-EVIDENCE-2026-11-23.md`). Atomic workspace bootstrap
deployed (`1793604699`, evidence
`WORKSPACE-BOOTSTRAP-EVIDENCE-2026-11-23.md`). Cash append CAS deployed
(`1793604701`, evidence `CASH-APPEND-CAS-EVIDENCE-2026-11-23.md`). Upsert
amount/pricing parity via `zar_domain_validate.js` (evidence
`DOMAIN-UPSERT-AMOUNT-PRICING-EVIDENCE-2026-11-24.md`). Create-time actor
stamp (evidence `CREATE-TIME-ACTOR-STAMP-EVIDENCE-2026-11-24.md`). Restore
amount structural share (evidence `RESTORE-DOMAIN-AMOUNT-SHARE-EVIDENCE-2026-11-24.md`).
Signup reopen **deployed** (`1793604704`; evidence
`SIGNUP-REOPEN-DEPLOY-EVIDENCE-2026-11-28.md`). Device-attribution ADR #80
**Accepted** + Option B hooks + label UI (APK ≥**20091**; dual-USB stamp smoke
Pass). Local DB encryption ADR **Accepted** Option A (spike + APK 20090 enc
QA). Multi-device **technical** advertise gates Pass (owner 2026-11-29);
public advertise waits RC2 soak close (≥2026-12-02 UTC). Ops2 drills Pass
(APK **20092**; `OPS2-DRILLS-EVIDENCE-2026-11-29.md`). Open: period lock
(accountant); RC2 close ≥2026-12-02 then public advertise. Post-RC2
product backlog (owner 2026-11-30): offline outbox, multi-cashbox,
silver weight metal, default catalogs, Excel+PDF export, membership —
`PRODUCT-BACKLOG-POST-RC2-2026-11-30.md` / ROADMAP فاز ۵; ADRs
`OFFLINE-COLD-START-OUTBOX`, `MULTI-CASHBOX`, `SILVER-ASSET`. Physical
sync/lifecycle soak Pass
(`MULTI-DEVICE-PHYSICAL-SOAK-EVIDENCE-2026-11-27.md`). Transitional
`local-user` cloud create allowance removed after APK 20083.

## 4. Production server (owner's VPS)

- URL: **https://app.titangold.ir** (Caddy TLS) — PocketBase only listens on
  loopback; access the server via SSH alias **`zar-vps`** (`ssh zar-vps`,
  user `zaradmin`, key `~/.ssh/zar_vps`, `sudo -n` for root).
- Services (systemd): `zar-server` (PocketBase 0.40.4), `caddy`,
  `zar-backup.timer` (03:00 UTC atomic backups → `/backups/zar-daily`, with
  `SHA256SUMS` + `METADATA`), `zar-health-check.timer` (10 min checks, emails
  the owner via local Postfix).
- Off-site copy: the owner's PC pulls snapshots nightly
  (`server/tools/pull-offsite-backups.ps1`, deployed copy in
  `C:\Users\simin\ZAR-Ops\`).
- Deploy discipline for server changes: fresh backup → off-site pull →
  guarded deploy script or stop → `migrate up` → schema verify → start →
  postflight (health, NRestarts=0, listener, minute 0/5/15). Evidence doc per
  change in `docs/stabilization/`.
- Test data currently on production: 11 UX-campaign users
  `<ascii-name>@zarplus.cloud` (passwords in the local seeder script only) +
  the original `test@zarplus.cloud`. A stray Persian-email user
  (`سپهر@zarplus.cloud`) is pending cleanup.

## 5. Current project state (as of 2026-11-30 evening)

- **v1.0.0** tagged + published as a GitHub release (post RC1 soak). Device QA
  APK **20091** on Samsung + moto e13 (cloud + labels + dual-USB attribution
  smoke). Encryption local-first APK **20090**. Ops2 drills Pass (APK
  **20092**). RC2 soak window started 2026-11-25 — earliest close
  **2026-12-02 UTC** (`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`).
- Phase 0/1/2 of `docs/stabilization/ROADMAP-2026-11.md` are complete.
  Physical dual-USB soak + device attribution Option B **Pass**; public
  advertise waits RC2 calendar soak close.
- Post-RC2 client slices on `master` (offline outbox, silver, default
  catalogs, CSV/PDF including settlements #142 + cash journal #143,
  multi-cashbox UI+picker+daily filter, membership admin + revoke kick).
  Prod `1793604705` / `1793604706` + silver restore hooks **deployed**
  2026-11-30 (`PROD-DEPLOY-4705-4706-SILVER-EVIDENCE-2026-11-30.md`).
- Remaining soft gates: RC2 close ≥2026-12-02 + public advertise; period
  lock (accountant); multi-cashbox transfer (not day-1); membership
  invite/ownership later. Airplane offline QA Pass (APK ≥20095, #145).
  Detail: `PRODUCT-BACKLOG-POST-RC2-2026-11-30.md` / HANDOFF §0.
- Android phone for device QA: Samsung + moto e13, versionCode ≥ **20092**
  (installed versionCode = build-number + 2000), release-signed with the
  owner's keystore (cert pinned in `RELEASE-SIGNING-EVIDENCE`). adb notes:
  `input text` cannot type Persian; screencap+Read for verification;
  versionCode offset trap; dl.google.com is blocked on this network so
  `android/settings.gradle.kts` uses the Aliyun Google-Maven mirror.

## 6. Where to start

1. Read `docs/product/TITAN-GOLD-PROJECT-STATE.md` first (current authority),
   then Master Handoff + Requirements CSV + current coverage matrix.
2. Historical depth: `docs/stabilization/PROGRAMMER-HANDOFF.md` /
   `HANDOFF.md` / `NEXT-CHAT-*` are **dated snapshots** — not current
   development authority; follow their banners to Project State.
3. Reproduce local CI when changing code:
   `flutter analyze --no-fatal-infos && flutter test`.
4. For UI work: `DESIGN.md` is mandatory. For server work:
   `TRANSACTIONAL-RESTORE-PLAN.md` + dated ops notes in `HANDOFF.md` §0.
5. Ship via branch → PR → CI → merge. Runbooks: `RELEASE-RUNBOOK.md`,
   `INCIDENT-RUNBOOK.md`, `RESTORE-RUNBOOK.md`.
## Supplementary product research (P6)

Required reading for design, UX copy and industry workflows: `docs/product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md`. Record evidence and unresolved terminology/market hypotheses before design approval; no scope or accounting changes by inference. This supplements the product SoT and does not replace existing security, development or approval gates.

## P6 limited implementation gate (owner decision 2026-12-09)

Read `docs/product/TITAN-GOLD-P6-IMPLEMENTATION-GATE-AND-PERSONALIZATION.md` and the auth/modes supplement before UI work. The owner requested starting implementation after the Figma quota. This later decision narrowly permits dev-only P6-I1 on a separate stacked branch; it supersedes the earlier blanket no-Flutter-before-all-design rule ONLY for that slice. No final design acceptance, P7 work, merge, production, financial-engine rewrite or destructive worktree action. Keep all original requirement IDs and GATE-06 open for owner review.

## Current owner decision — engineering first + ECC (2026-12-10; read before every new task)

Read `docs/product/TITAN-GOLD-ENGINEERING-FIRST-ADR.md` and `docs/product/TITAN-GOLD-ECC-CURSOR-WORKFLOW.md` in addition to the complete SoT. These are the current sequencing and engineering-workflow authority. Stabilize and preserve the current P6-I1 checkpoint (OPEN / NOT ACCEPTED), then E0 source-to-ID audit; only specifically approved engineering packages after E0. Defer visual I2/I3 to professional page-by-page redesign after engineering acceptance. The old UI can be used as a functional harness; a recolor or checklist is not acceptance. Do not start P7 implementation merely from this decision. Preserve all IDs, GATE-06 and all security/release rules. Cursor Local only at present. Evaluate ECC in a separate reviewed project-local pilot; do not assume installed/active, do not overwrite existing rules, do not activate unreviewed hooks/MCP/remote services. For every task: read sources → plan → independent expected tests → bounded implementation → fresh-context review → real verification → durable evidence/coverage. ECC supplements, never supersedes, Titan's SoT. If native roles unavailable, document honest fallback. No parallel writes to the same worktree. No production, PR merge, force, destructive cleanup.
