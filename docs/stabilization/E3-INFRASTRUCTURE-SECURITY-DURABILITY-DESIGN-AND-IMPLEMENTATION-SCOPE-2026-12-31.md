# E3 — Infrastructure, Security and Data Durability Proposed Design and Implementation Scope

**Package status:** **E3 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**Engineering status:** **E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**Date:** 2026-12-31  
**This document:** proposed E3 design/scope derived from the existing approved roadmap, Master Handoff, 153-ID registry, current coverage matrix, current blockers, accepted E1/E2 contracts, actual source, and recorded runtime/recovery evidence. It is **not** independent scope acceptance, **not** owner authorization to implement E3, **not** product acceptance, and **not** a merge/production authorization.  
**Predecessor:** E2-TX-16 **ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY**. Independent acceptance [`6575372436`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575372436). Accepted engineering `3044125bd6c31baec608a4ec5b8c9a42fff205f6` / tree `a566f99d4a9c7fc96844a2b8c6ebf1045f200181`. Reviewed evidence `8478ef1981c24bb5a735168f60464c235228b9d6`. Reviewed pointer `dd2457b234be565fe080543d481cfd45c7e39e1b`. Reviewed docs tip `08978e5e51007041b9c01cf271abf4dc0f9ecec8`. TX-16 remains product **PLANNED**.  
**Accepted E2-TX-core scope pointer:** `c2655aefa2b104d7040b5c95cb98d93bca949011`. Independent scope acceptance [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453).  
**Roadmap authority:** `docs/product/TITAN-GOLD-OWNER-ROADMAP.md` §5 and `docs/product/TITAN-GOLD-ENGINEERING-FIRST-ADR.md` E-3. This proposal does **not** invent a replacement roadmap.  
**Auth contract:** `docs/product/TITAN-GOLD-AUTH-AND-EXPERIENCE-MODES.md` records required phone-first OTP, email/password fallback, and biometric unlock only with a valid session. That document is **not** implementation acceptance.  
**Requirements registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**ECC:** FALLBACK.

**Primary E3 requirement IDs:** **SYS-09, SYS-10, SYS-13, SYS-14, SYS-15, SYS-16, UX-16**.  
**Directly applicable dependencies (registry IDs only):** **SYS-01/02/03/04/05/06/07/08/11/12**, **SYS-17** (DECISION; not approved here), **PRD-03/04/08/09/10/11**, **MIX-01**, **UX-17/18**, **GATE-03/04/05/07/08**.  
**Remain product-incomplete / open:** SYS-09/13/14/15/16 remain PARTIAL. UX-16 remains DESIGN. SYS-17 remains DECISION. PRD-09 and MIX-01 remain DESIGN. TX-14/15/16/17/18 remain PLANNED. FX-04 and ACC-20/21 remain DECISION. C4-D6/D7/D8 remain UNRESOLVED. GATE-06 remains OPEN.

No recommendation in this document is owner-approved. Independent review and explicit owner authorization are required before any E3 engineering.

---

## 1. Purpose and boundary

If later independently accepted as scope **and** separately authorized by the owner, E3 would close remaining infrastructure, security and durability gaps on the existing canonical ledger, writer, SQLite authority, PocketBase counterpart, outbox/idempotency path, backup v11, and membership model.

This proposal does **not**:

- implement E3;
- write production or test code;
- change `lib/`, `server/`, `test/`, workflows, feature flags, or accepted accounting policies;
- reopen accepted E1 or E2 accounting packages without a specific material regression;
- invent new financial policy, FX-04, ACC-20/21, SYS-17, or C4-D6/D7/D8 decisions;
- authorize GATE-06, E4, E5, merge, production, or commercial activation;
- treat historical lab, CI, or SKIP evidence as current product completion.

One ledger. One writer. One reporting engine. No second source of truth. Lab and production remain distinct.

---

## 2. Status vocabulary used in this proposal

| Class | Meaning |
| --- | --- |
| Existing verified behavior | Source and recorded tests/evidence exist; not necessarily product-complete |
| Existing partial behavior | Capability exists with material remaining gaps |
| Missing implementation | Roadmap item with no current complete implementation |
| Unexecuted evidence | Required witness not run, SKIP, or historical-only |
| Owner policy decision | Requires explicit owner selection; not approved here |
| Blocked dependency | Cannot close without a listed unresolved item |
| Deferred work | Explicitly postponed; not silently dropped |

---

## 3. Roadmap areas A–E

### A. Authentication and session lifecycle

Roadmap: phone-first OTP, approved fallback authentication, biometric quick unlock only with a valid session, expiry/revocation/reauthentication, recovery and multi-device behavior.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Phone OTP request/verify routes and hashed challenges | Existing verified / partial | `server/pb_hooks/zar_otp.js`, `zar_otp_routes.pb.js`, `1793604710_zar_otp_challenges.js`, `server/tests/pocketbase_otp_auth_test.py`; ADR `SMS-OTP-MELIPAYAMAK-ADR-2026-12-02.md` Accepted historically |
| Lab OTP stub vs production SMS | Existing partial | Stub `ZAR_OTP_STUB=1` is CI-only; real SMS remains a release dependency |
| Email/password fallback | Existing verified / partial | `lib/features/auth/login_screen.dart`, `zar_pocketbase_auth_service.dart`; AUTH modes document requires this fallback |
| Phone identity normalize | Existing partial | `zar_auth_identity.dart` historical synthetic `p{digits}@phone.zar.local` plus later OTP identity |
| Biometric / local unlock | Existing partial | `zar_biometric_unlock.dart`, `zar_local_unlock_host.dart`, `test/p6_i1_biometric_unlock_test.dart`; P6-I1 OPEN / NOT ACCEPTED |
| Token / workspace PIN stores | Existing partial | `zar_token_store.dart`, `zar_workspace_pin_store.dart` |
| Session expiry, revocation, reauth | Existing partial / missing | Revoke exists in membership tests; full expiry/reauth matrix is not currently accepted as E3 |
| Biometric E2E on disposable PB | Unexecuted / still open | Blockers register: UX-16 / SYS-16 still open |
| Production SMS login | Unexecuted for current E3 acceptance | Historical Melipayamak deploy evidence exists; current E3 acceptance is not claimed |

**Mapped IDs:** SYS-16, UX-16, SYS-13, SYS-14, GATE-03.  
**Accepted contracts preserved:** AUTH modes document; SMS-OTP Melipayamak ADR 2026-12-02 (historical Accepted; not current E3 acceptance); P6 implementation gate for biometric quick unlock; membership revoke contract.

**Blocked / deferred / unexecuted:** production SMS login remains a release/E3 evidence item until separately witnessed; biometric E2E on disposable PB is still open; local-only onboarding without internet remains an owner decision and is not approved here.

**Owner decisions required if engineering is later authorized (not approved here):** session lifetime and reauth window; whether production SMS is in the first E3 engineering slice or remains a later release gate; local-only onboarding without any internet.

### B. Workspace isolation and authorization

Roadmap: membership, role and capability boundaries, cross-workspace negative tests, shared versioned industry settings, applicable CAS and conflict handling.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Workspace-scoped reads/writes and membership | Existing verified / partial | `server/tests/pocketbase_authz_test.py`; `zar_workspace_membership.dart`; membership ADRs 2026-11-30 / invite v2 2026-12-01 |
| Revoke kick | Existing partial | `test/zar_membership_revoke_test.dart`; membership slice evidence 2026-11-30 |
| Cross-workspace denial | Existing partial | Authz tests exist; full role/device matrix remains open |
| Shared PocketBase industry profile CAS | Missing implementation | Blockers: no shared PB industry config; device-local SQLite only |
| Permission matrix for profit/capital/reports/manual | Owner policy decision | SYS-17 remains DECISION |
| Cloud workspace resolve 404 | Existing partial / unexecuted current proof | Blockers still list 404 as E3; current closure must not be claimed without fresh evidence |

**Mapped IDs:** SYS-13, SYS-17, PRD-04, PRD-08, PRD-09, MIX-01, UX-16.  
**Accepted contracts preserved:** E2-A local industry selection; workspace-scoped authz; CAS write patterns already accepted for people/deals/catalog/cash. E2-A left shared PocketBase industry settings for E3.

**Blocked / deferred / unexecuted:** SYS-17 remains DECISION and is not approved here. Shared PB industry config remains missing. Current 404 resolve proof must not be claimed without fresh evidence.

**Owner decisions required if engineering is later authorized (not approved here):** SYS-17 matrix; shared industry-profile write authority.

### C. Offline and synchronization reliability

Roadmap: canonical outbox and replay, pending/confirmed/rejected, lost acknowledgements, idempotency and remap, snapshot integrity, conflict and corruption rejection, reconnect/interruption/restart.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Canonical outbox | Existing verified / partial | `lib/data/local/zar_sync_outbox.dart`; `test/zar_sync_outbox_test.dart`; offline outbox ADR/evidence 2026-11-30 |
| Idempotency and SHA-256 fingerprints | Existing verified for accepted packages | SYS-04 BASELINE; E2 recovery tests include lost-ack / H2 / remap |
| Snapshot integrity fail-closed | Existing verified for accepted accounting packages | E1-C5 and E2-TX-16 production `loadCompleteSnapshot()` freeze witnesses |
| Pending / rejected / degraded UI | Existing partial | SYS-09 PARTIAL; `operational_pending_screen` coverage incomplete |
| Airplane offline device QA | Historical verified / not current E3 acceptance | `OFFLINE-AIRPLANE-DEVICE-QA-EVIDENCE-2026-11-30.md` |
| Live outbox drain without lab credentials | Unexecuted | Flutter SKIP is not PASS |

**Mapped IDs:** SYS-01, SYS-04, SYS-05, SYS-07, SYS-08, SYS-09, UX-18, GATE-03.  
**Accepted contracts preserved:** canonical outbox; SYS-04 idempotency; E1-C5 and accepted E2 remap/H2/lost-ack/recovery oracles; production `loadCompleteSnapshot()` freeze.

**Blocked / deferred / unexecuted:** live outbox drain without lab credentials remains SKIP / not PASS. E1-C5 fulfilment `at` vs event `effectiveAt` follow-up remains open and is not closed here.

Accepted E2 accounting remaps must be preserved. E3 must not rewrite historical payloads or fingerprints.

### D. Backup, restore and recovery

Roadmap: v11 compatibility, encryption and authorization boundaries, restore and reauthentication, crash recovery, upgrade/migration evidence, existing live backup-drain SKIP.

| Item | Class | Source / evidence |
| --- | --- | --- |
| JSON v11 roundtrip | Existing verified / partial | SYS-11 BASELINE; `test/zar_domain_backup_v11_accounting_test.dart`; `test/zar_backup_v11_owner_auth_test.dart` |
| Restore owner reauth | Existing verified / partial | SYS-12 BASELINE; owner-auth tests |
| Transactional restore CAS + receipts | Existing verified on server lineage | `zar_restore.js`; lineage top `1793604800_transactional_restore.js` |
| Local DB encryption Option A | Existing partial | LOCAL-DB-ENCRYPTION ADR Accepted historically; `test/zar_local_db_encryption_test.dart`; APK 20090 historical device QA |
| Live v11 backup drain | Unexecuted | `test/zar_backup_v11_live_drain_test.dart` SKIP when `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` unset. SKIP is not PASS |
| Migration lineage | Existing verified in CI | `pocketbase_migration_lineage_test.py`; product cutover/rollback proof still open |
| Crash/restart without silent mutation | Existing partial | Accepted recovery tests exist per package; full E3 crash matrix not claimed |

**Mapped IDs:** SYS-06, SYS-11, SYS-12, SYS-14, SYS-15, UX-17.  
**Accepted contracts preserved:** transactional restore lineage top `1793604800_transactional_restore.js`; local DB encryption ADR Option A historically Accepted; v11 codec; owner restore reauth.

**Blocked / deferred / unexecuted:** live v11 backup drain SKIP is not PASS. Production cutover/rollback proof remains open. Historical APK 20090 encryption QA is not current E3 acceptance.

### E. Actual device and runtime validation

Roadmap: Android and Windows according to roadmap; laboratory versus actual device limits; 404 and invalid hydration failure behavior; recovery without silent financial mutation.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Disposable PocketBase HTTP labs | Existing verified for accepted E2 packages | Isolated labs; production `loadCompleteSnapshot()` used as recovery witness |
| Historical dual-device soak | Historical verified / not current acceptance | MULTI-DEVICE soak evidence 2026-11-27 |
| Current Device QA for E2-TX-16 | Unexecuted | Explicitly NOT EXECUTED |
| Windows acceptance | Unexecuted / incomplete | SYS-10 BASELINE historically; current Windows matrix not claimed |
| Invalid hydration / 404 | Existing partial | Fail-closed hydrate exists in accepted C5/E2 paths; workspace 404 remains an E3 blocker |
| Lab segregation | Existing partial | `.p6lab` historical; current E3 proof not claimed |

**Mapped IDs:** SYS-02, SYS-03, SYS-10, SYS-14, UX-07, GATE-03, GATE-08.  
**Accepted contracts preserved:** PocketBase authoritative parity; fail-closed hydration in accepted C5/E2 paths; lab vs production segregation rule.

**Blocked / deferred / unexecuted:** current Device QA for E2-TX-16 is NOT EXECUTED. Windows acceptance is incomplete. Historical dual-device soak is not current E3 acceptance. Workspace 404 remains an E3 blocker.

---

## 4. Dependencies and overlaps with E1 / E2

- E1-C5 accepted parity, residual integrity, and the still-open fulfilment `at` vs event `effectiveAt` follow-up remain preserved. E3 may witness that follow-up only if later independently scoped and authorized; it is not authorized here.
- Accepted E2-A through E2-H and E2-TX-14/15/16 remain the accounting contracts E3 must not reopen.
- E2-A left shared PocketBase industry settings for E3.
- E2 recovery, remap, H2, lost-ack, rollback and production pull contracts remain regression oracles for later E3 work.
- E4 owns Simple/Professional, dashboard persistence, onboarding completeness, and product UI states. E3 may expose real auth/sync/backup states; it does not close E4 or GATE-06.
- E5 remains the later comprehensive engineering-acceptance gate.

---

## 5. Proposed bounded E3 subpackages

Sequence is dependency-driven: session and membership first, then shared settings, then sync/recovery, then backup/durability, then device evidence. No subpackage is authorized by this proposal.

### E3-A — Authentication and session lifecycle

- **Requirement IDs:** SYS-16, UX-16, SYS-13, SYS-14, GATE-03.
- **Existing behavior and evidence:** OTP routes, email/password fallback, biometric unit/widget tests, token store, historical SMS ADR and deploy evidence.
- **Exact material gaps:** current E3 acceptance of OTP/SMS; biometric E2E on disposable PB; expiry/revocation/reauth matrix; lab vs production login segregation proof on current tree; Windows Hello path.
- **Proposed scope:** prove and, if later authorized, close phone-first OTP + email/password fallback + biometric unlock only with a valid session, including expiry, revoke, reauth, recovery and multi-device session behavior.
- **Explicit exclusions:** GATE-06 visual login redesign; production SMS provider change; fake offline cloud login; storing raw OTP/password/token in logs or backups.
- **Owner decisions if required:** session lifetime; SMS-in-first-slice vs later release; offline-first new-shop onboarding.
- **Independent acceptance criteria:** server-validated OTP only; failed/expired/rate-limited OTP rejected; email fallback works; biometric fails closed without a valid session; revoke/reauth denies access; no duplicate account on phone normalize.
- **Positive oracles:** existing user OTP login; new user OTP then onboarding entry; email/password login; biometric unlock after valid session.
- **Negative oracles:** wrong/expired OTP; replayed OTP; revoked membership; biometric without session; token reuse after logout; lab stub in a production build.
- **Runtime/device evidence:** disposable PB OTP tests; actual Android biometric E2E if later authorized; Windows manual/paste fallback; production SMS remains separately evidenced and is not claimed by lab stub.
- **Security/authorization:** no client Melipayamak secrets; hashed challenges; rate limits; workspace selection only after auth.
- **Recovery/durability:** restart preserves authorized session state without wiping outbox; logout does not silently delete financial data.
- **E2 regression preservation:** accepted E2 posting/recovery paths remain unchanged.

### E3-B — Workspace isolation, membership and shared industry settings

- **Requirement IDs:** SYS-13, SYS-17, PRD-04, PRD-08, PRD-09, MIX-01, UX-16.
- **Existing behavior and evidence:** workspace-scoped authz tests; membership slices; revoke tests; E2-A local industry selection.
- **Exact material gaps:** full role/capability matrix; current 404 resolve proof; shared versioned PB industry settings with CAS; multi-device industry parity.
- **Proposed scope:** membership/role boundaries, cross-workspace negatives, 404/unauthorized hydrate fail-closed, and shared versioned industry settings with CAS if later authorized.
- **Explicit exclusions:** SYS-17 policy invention; E4 settings IA/visual design; silent default-true permissions.
- **Owner decisions if required:** SYS-17; who may change shared industry profile.
- **Independent acceptance criteria:** unauth/revoked/cross-workspace denied; export/sensitive actions independently gated; industry setting writes CAS-conflict fail closed; no financial mutation from profile change.
- **Positive oracles:** member reads own workspace; owner updates versioned profile; second device hydrates the same profile.
- **Negative oracles:** cross-workspace read/write; revoked member; stale CAS; 404 workspace; unauthorized industry change.
- **Runtime/device evidence:** `pocketbase_authz_test.py` plus current HTTP negatives; multi-device hydrate if later authorized.
- **Security/authorization:** membership immutable via ordinary record API as already required; no hardcoded permission true.
- **Recovery/durability:** conflict leaves prior profile intact; no silent overwrite.
- **E2 regression preservation:** E2-A local behavior remains until shared settings are independently accepted.

### E3-C — Offline outbox, replay and snapshot integrity

- **Requirement IDs:** SYS-04, SYS-07, SYS-08, SYS-09, UX-18, GATE-03.
- **Existing behavior and evidence:** outbox tests; accepted E2 lost-ack/H2/remap/recovery; production `loadCompleteSnapshot()` freeze on corruption.
- **Exact material gaps:** current full pending/rejected/degraded matrix; live drain SKIP; SYS-09 UI completeness; E1-C5 fulfilment timestamp follow-up remains open and is not closed here.
- **Proposed scope:** canonical enqueue/replay, lost-ack idempotency, remap without payload rewrite, snapshot integrity, conflict/corruption rejection, reconnect/interruption/restart.
- **Explicit exclusions:** rewriting accepted E2 historical payloads; treating SKIP as PASS; second writer.
- **Owner decisions if required:** none for preserving existing fail-closed sync; lab credential operations decision for live drain.
- **Independent acceptance criteria:** same key + same payload replays once; different payload conflicts; lost ack does not duplicate financial effect; corrupt snapshot freezes; restart resumes pending without silent mutation.
- **Positive oracles:** offline write then reconnect drain; lost-ack replay; remap of local ids.
- **Negative oracles:** duplicate drain; fingerprint mismatch; truncated snapshot; rejected effect remaining in books.
- **Runtime/device evidence:** disposable PB HTTP; airplane/reconnect on actual Android if later authorized; live drain only with explicit lab credentials.
- **Security/authorization:** drain only for authorized workspace session.
- **Recovery/durability:** outbox survives restart; ack once.
- **E2 regression preservation:** TX-14/15/16, E2-D, E2-H, C5/B5 remap and recovery oracles remain required.

### E3-D — Backup v11, encryption, restore and migration durability

- **Requirement IDs:** SYS-06, SYS-11, SYS-12, SYS-14, SYS-15, UX-17.
- **Existing behavior and evidence:** v11 tests; owner reauth tests; transactional restore; encryption ADR/tests; migration lineage CI.
- **Exact material gaps:** live v11 backup drain SKIP; current release-build insecure-fallback proof; full upgrade/cutover/rollback product evidence; restore after crash.
- **Proposed scope:** v11 compatibility, encryption/authorization boundaries, restore reauth, crash recovery, upgrade/migration evidence, honest SKIP handling.
- **Explicit exclusions:** production restore; editing applied migrations; committing DB files or secrets; treating historical APK QA as current acceptance.
- **Owner decisions if required:** production cutover remains separately gated.
- **Independent acceptance criteria:** v11 roundtrip preserves accounting identity; restore requires owner reauth; invalid backup rejected; encryption has no insecure release fallback; lineage remains forward-only below restore top.
- **Positive oracles:** export/restore v11; owner reauth restore; encrypted local open.
- **Negative oracles:** restore without reauth; tampered backup; missing key; down-migration below restore top; secret in backup JSON.
- **Runtime/device evidence:** local tests plus later authorized device restore; live drain remains SKIP until executed.
- **Security/authorization:** no raw credentials; lab/prod segregation; backup permission guards.
- **Recovery/durability:** crash during restore leaves prior identity or fail-closed; no fabricated history.
- **E2 regression preservation:** backup codec remains compatible with accepted E2 payloads.

### E3-E — Device, hydration and runtime validation

- **Requirement IDs:** SYS-02, SYS-03, SYS-10, SYS-14, UX-07, GATE-03, GATE-08.
- **Existing behavior and evidence:** accepted package HTTP labs; historical Android soak; C5/B5 hydration flags.
- **Exact material gaps:** current Device QA NOT EXECUTED; Windows matrix incomplete; current 404/invalid-hydration device proof; lab vs device distinction.
- **Proposed scope:** Android and Windows runtime witnesses; 404 and invalid hydration fail-closed; recovery without silent financial mutation; honest recording of SKIP / NOT EXECUTED.
- **Explicit exclusions:** GATE-06 visual acceptance; production deploy; claiming historical soak as current E3 completion.
- **Owner decisions if required:** device matrix and Windows priority.
- **Independent acceptance criteria:** two independent clients agree on exact balances after sync; 404/invalid hydrate does not invent books; interrupted recovery does not silently mutate finance.
- **Positive oracles:** Android lab hydrate; Windows hydrate if later authorized; restart then same identity.
- **Negative oracles:** 404 workspace; truncated snapshot; stale session hydrate; cross-device conflict overwrite.
- **Runtime/device evidence:** actual Android device; Windows according to roadmap; disposable PB; Device QA remains NOT EXECUTED until run.
- **Security/authorization:** device attribution does not weaken workspace isolation.
- **Recovery/durability:** interrupted hydrate leaves previous valid identity or fail-closed freeze.
- **E2 regression preservation:** accepted E2 five-path and recovery suites remain mandatory.

---

## 6. Requirement coverage matrix (this documentation task)

| ID | Register InitialStatus | Current coverage note | This proposal |
| --- | --- | --- | --- |
| SYS-09 | PARTIAL | Reject/conflict/degraded handling incomplete | Remains PARTIAL; E3-C proposed |
| SYS-10 | BASELINE | Historical soak only; current Android/Windows matrix not claimed | Remains BASELINE; E3-E proposed |
| SYS-13 | PARTIAL | Workspace membership exists; current 404/role matrix open | Remains PARTIAL; E3-B proposed |
| SYS-14 | PARTIAL | Encryption/lab segregation incomplete | Remains PARTIAL; E3-D/E proposed |
| SYS-15 | PARTIAL | Lineage tests exist; cutover/rollback product proof open | Remains PARTIAL; E3-D proposed |
| SYS-16 | PARTIAL | OTP/email fallback exist; production SMS and current E3 proof open | Remains PARTIAL; E3-A proposed |
| UX-16 | DESIGN | Login/OTP/workspace/onboarding; biometric E2E and 404 open | Remains DESIGN; E3-A/B proposed |
| SYS-01/02/03/04/05/06/07/08/11/12 | BASELINE | Accepted E1/E2 durability/parity contracts | Preserved; E3 must not reopen accounting packages |
| SYS-17 | DECISION | Permission matrix open | Unchanged DECISION; not approved here |
| UX-17 / UX-18 | DESIGN | Settings/backup and pending/rejected states | Remains DESIGN |
| PRD-03/04/08/09/10/11 | BASELINE/PARTIAL/DESIGN | One ledger; six industries; shared settings missing | Product IDs unchanged |
| MIX-01 | DESIGN | Mixed workspace | Unchanged |
| GATE-03/04/05/07/08 | PARTIAL/PLANNED | Evidence honesty and later delivery gates | Unchanged; GATE-06 OPEN |
| TX-14/15/16/17/18 | PLANNED | Accepted bounded DEV packages do not complete product IDs | Unchanged PLANNED |
| FX-04 / ACC-20/21 | DECISION | Policy open | Unchanged DECISION |
| C4-D6/D7/D8 | UNRESOLVED | Not E3 policy | Unchanged |

No product-status upgrade is made from this documentation package. InitialStatus values remain unchanged.

---

## 7. Preserved unresolved matters

- C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.
- FX-04 — DECISION.
- ACC-20 / ACC-21 — DECISION.
- SYS-17 — DECISION.
- GATE-06 — OPEN.
- E1-C5 follow-up: fulfilment `at` vs event `effectiveAt` — still open; not authorized here.
- Live v11 backup drain SKIP — not PASS.
- Device QA and Production for E2-TX-16 — NOT EXECUTED.
- E4, E5, D and R remain later roadmap stages.

---

## 8. STOP

**STOP: E2-A THROUGH E2-H — ACCEPTED IN THEIR EXISTING BOUNDED DEV SCOPES.**  
**STOP: E2-TX-14 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-TX-15 — ACCEPTED — BOUNDED CAPTURE-ONLY DEV SCOPE ONLY.**  
**STOP: E2-TX-16 — ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY.**  
**STOP: E3 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.**  
**STOP: FX-04 / ACC-20 / ACC-21 — OPEN.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next permitted action: independent review of this proposed E3 design/scope. Do not start E3 engineering without independent scope review and explicit owner authorization. Do not merge. Do not claim production readiness. Do not self-accept.
