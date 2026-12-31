# E3 — Infrastructure, Security and Data Durability Proposed Design and Implementation Scope

**Package status:** **E3 DESIGN/SCOPE — ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.**  
**Engineering status:** **E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**Date:** 2026-12-31  
**Acceptance:** Independent review [`6576447458`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6576447458) accepted this umbrella E3 design/scope on reviewed docs tip `615e6a578f40991bcf5d932826ade507800b8e0a` / accepted scope blob `3b095afe525ce3e7b66374161ed3d99144e1e088` / owner-decision package blob `4ccfe6ae78d07ff7f9ed00d6683c7363d07e4c5e` / correction-matrix blob `b9a8f5ec68bd7e9a42aa0c7d0564f8169493a083`. Findings E3-S1, E3-S2, E3-S3, E3-S4a, E3-S5a and E3-S6a are closed at design level. This is umbrella design/scope acceptance only. It is **not** E3-F0 implementation acceptance, **not** E3 implementation acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Owner path selection:** Proposal A (narrow E3-F0 shared durability and session foundation) is **OWNER SELECTED**. That selection is **not** implementation authorization and is **not** approval of session, permission, offline, disposal, or authentication policies. Proposed F0 scope: `docs/stabilization/E3F0-SHARED-DURABILITY-AND-SESSION-FOUNDATION-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-31.md`. Proposed F0 decisions: `docs/stabilization/E3F0-OWNER-DECISION-PACKAGE-2026-12-31.md`.  
**Historical reviews preserved:** [`6575994578`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575994578) remains **NOT ACCEPTED YET** for the prior corrected snapshot: reviewed docs tip `70948ee6466c9e26cd76a5330c161e7405eca383`, corrected scope blob `251bbe2b5a16f9ae16ab4e3348a7373277a3e404`, owner-decision package blob `972498ad58d5130e37fa64705e3928f4b9384f71`, correction-matrix blob `6521828cdaa17dd54c53b8beee155eea888de044`. [`6575732042`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575732042) remains **NOT ACCEPTED YET** for its original snapshot: reviewed docs tip `defba49312b2a26cdc8ef7b29a94ee3f479f1e2a`, original scope blob `2a334f78bc44672b290659029c5b15f7ce7b9da8`. Valid E3-S1 / E3-S2 / E3-S3 / E3-S4a / E3-S5a / E3-S6a corrections are preserved and are **not** reopened without a concrete material regression.  
**Predecessor:** E2-TX-16 **ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY**. Independent acceptance [`6575372436`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575372436). Accepted engineering `3044125bd6c31baec608a4ec5b8c9a42fff205f6` / tree `a566f99d4a9c7fc96844a2b8c6ebf1045f200181`. Reviewed evidence `8478ef1981c24bb5a735168f60464c235228b9d6`. Reviewed pointer `dd2457b234be565fe080543d481cfd45c7e39e1b`. Reviewed docs tip `08978e5e51007041b9c01cf271abf4dc0f9ecec8`. TX-16 remains product **PLANNED**.  
**Accepted E2-TX-core scope pointer:** `c2655aefa2b104d7040b5c95cb98d93bca949011`. Independent scope acceptance [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453).  
**Roadmap authority:** `docs/product/TITAN-GOLD-OWNER-ROADMAP.md` §5 and `docs/product/TITAN-GOLD-ENGINEERING-FIRST-ADR.md` E-3. This proposal does **not** invent a replacement roadmap.  
**Auth contract:** `docs/product/TITAN-GOLD-AUTH-AND-EXPERIENCE-MODES.md` records required phone-first OTP, email/password fallback, proof of both identities before linking, and biometric unlock only with a valid session. That document is **not** implementation acceptance.  
**P6 limited gate:** `docs/product/TITAN-GOLD-P6-IMPLEMENTATION-GATE-AND-PERSONALIZATION.md` records that local OS unlock is not server authorization. P6-I1 remains **OPEN / NOT ACCEPTED**.  
**Requirements registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**Owner-decision package (proposals only; not approved):** `docs/stabilization/E3-OWNER-DECISION-PACKAGE-2026-12-31.md`.  
**S1–S6 traceability:** `docs/stabilization/E3-S1-S6-CORRECTION-MATRIX-2026-12-31.md`.  
**ECC:** FALLBACK.

**Primary E3 requirement IDs:** **SYS-09, SYS-10, SYS-13, SYS-14, SYS-15, SYS-16, UX-16**.  
**Directly applicable dependencies (registry IDs only):** **SYS-01/02/03/04/05/06/07/08/11/12**, **SYS-17** (DECISION; not approved here), **PRD-03/04/08/09/10/11**, **MIX-01**, **UX-17/18**, **GATE-03/04/05/07/08**.  
**Remain product-incomplete / open:** SYS-09/13/14/15/16 remain PARTIAL. UX-16 remains DESIGN. SYS-10/11/12 remain BASELINE. SYS-17 remains DECISION. PRD-09 and MIX-01 remain DESIGN. TX-14/15/16/17/18 remain PLANNED. FX-04 and ACC-20/21 remain DECISION. C4-D6/D7/D8 remain UNRESOLVED. GATE-06 remains OPEN.

No recommendation in this document is owner-approved, except the separately recorded owner selection of Proposal A as the F0 path. That selection is not engineering authorization and is not approval of session, permission, offline, disposal, or authentication policies. Independent F0 scope review and explicit owner authorization are required before any F0 or E3 engineering.

This documentation mission did **not** execute E3 implementation tests, actual device tests, live backup drain, or production access. Proposed acceptance oracles below are **NOT EXECUTED** and must not be labeled PASS.

---

## 1. Purpose and boundary

If later independently accepted as scope **and** separately authorized by the owner, E3 would close remaining infrastructure, security and durability gaps on the existing canonical ledger, writer, SQLite authority, PocketBase counterpart, outbox/idempotency path, backup v11, and membership model.

This proposal does **not**:

- implement E3;
- write production or test code;
- change `lib/`, `server/`, `test/`, workflows, feature flags, or accepted accounting policies;
- reopen accepted E1 or E2 accounting packages without a specific material regression;
- invent new financial policy, FX-04, ACC-20/21, SYS-17, or C4-D6/D7/D8 decisions;
- approve session duration, offline grace period, or reauthentication window;
- authorize GATE-06, E4, E5, merge, production, or commercial activation;
- treat historical lab, CI, or SKIP evidence as current product completion;
- introduce a second ledger, writer, reporting engine, WAC engine, or parallel synchronization system.

One ledger. One writer. One reporting engine. No second source of truth. Lab and production remain distinct.

---

## 2. Status vocabulary used in this proposal

| Class | Meaning | Must not be promoted into |
| --- | --- | --- |
| A. Established product requirement | Registry / AUTH / P6 gate / accepted ADR product intent | Implementation completion |
| B. Previously accepted bounded DEV contract | Independently accepted E1/E2 package behavior | Product acceptance or E3 runtime acceptance |
| C. Actual current source behavior | Inspected Dart/JS/test source on accepted engineering `3044125…` | A required future contract |
| D. Missing or partial implementation | Gap between A/B and C | Silent completion |
| E. Proposed E3 policy | Future contract proposed here; not approved | Owner-approved policy |
| F. Owner decision not yet made | Requires explicit owner selection | Assumed default duration or matrix |
| G. Evidence not executed | SKIP, NOT EXECUTED, BLOCKED, or historical-only | PASS |

| Review class | Meaning |
| --- | --- |
| Existing verified behavior | Source and recorded tests/evidence exist; not necessarily product-complete |
| Existing partial behavior | Capability exists with material remaining gaps |
| Missing implementation | Roadmap item with no current complete implementation |
| Unexecuted evidence | Required witness not run, SKIP, or historical-only |
| Owner policy decision | Requires explicit owner selection; not approved here |
| Blocked dependency | Cannot close without a listed unresolved item |
| Deferred work | Explicitly postponed; not silently dropped |

---

## 3. Roadmap areas A–E (current source vs requirement)

### A. Authentication and session lifecycle

Roadmap: phone-first OTP, approved fallback authentication, biometric quick unlock only with a valid session, expiry/revocation/reauthentication, recovery and multi-device behavior.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Phone OTP request/verify routes and hashed challenges | C / D | `server/pb_hooks/zar_otp.js` `zarOtpNormalizePhone` 18–32, `zarOtpFindUserByPhone` 275–309, `zarOtpVerify` 327–390; `zar_otp_routes.pb.js` 3–38; `1793604710_zar_otp_challenges.js`; `server/tests/pocketbase_otp_auth_test.py`; ADR `SMS-OTP-MELIPAYAMAK-ADR-2026-12-02.md` Accepted historically |
| Lab OTP stub vs production SMS | C / G | Stub `ZAR_OTP_STUB=1` / `ZAR_OTP_STUB_CODE = '4242'` in `zar_otp.js` 9–10. Lab stub is CI-only and **never** real SMS evidence. Real SMS remains a release dependency |
| Email/password fallback | C / D | `lib/features/auth/zar_pocketbase_auth_service.dart` `signIn` 133–158, `signUp` 161–190, `sendPasswordReset` 193–204; AUTH modes require this fallback |
| Phone identity normalize | C / D | Client `zar_auth_identity.dart` `zarNormalizePhoneDigits` 8–21 and synthetic `p{digits}@phone.zar.local`; server sequential lookup `zarOtpFindUserByPhone` |
| Identity lookup vs proof of ownership | C / D | Lookup by `phone` / local `09…` / synthetic email is **not** proof that both identities belong to one person. After a successful OTP, `zarOtpVerify` 376–388 may create a new user or attach `phone` if empty |
| Server session restore | C / D | `restoreSession` 41–69: 401/403 clear the persisted session; non-401/403 and transport failures keep tokens and `_hydrateOfflineUser` 71–74 |
| Logout | C / D | `signOut` 292–295 calls `_clear` 309–315: deletes token/user/email/workspace pin. Current source does **not** clear the outbox on logout |
| Biometric / local unlock | C / D | `zar_biometric_unlock.dart`: `leaseTtl = Duration(minutes: 15)` 75; `hasValidLease` 194–209 is a local workspace-bound UTC lease. Comments 63–70: boolean OS auth is **not** a network credential. Lease does not record biometric enrollment generation |
| Local unlock host | C / D | `zar_local_unlock_host.dart` `_bootstrap` 79–99 unlocks UI when lease is valid. It does not revalidate server membership |
| Token / workspace PIN stores | C / D | `zar_token_store.dart`, `zar_workspace_pin_store.dart` |
| Session expiry, revocation, reauth | D / F | Revoke exists in membership tests; full expiry/reauth matrix is not currently accepted as E3. Durations are **not** approved here |
| Biometric E2E on disposable PB | G | Blockers register: UX-16 / SYS-16 still open |
| Production SMS login | G | Historical Melipayamak deploy evidence exists; current E3 acceptance is not claimed |

**Mapped IDs:** SYS-16, UX-16, SYS-13, SYS-14, GATE-03.  
**Accepted contracts preserved:** AUTH modes document; SMS-OTP Melipayamak ADR 2026-12-02 (historical Accepted; not current E3 acceptance); P6 implementation gate for biometric quick unlock; membership revoke contract.

**Blocked / deferred / unexecuted:** production SMS login remains a release/E3 evidence item until separately witnessed; biometric E2E on disposable PB is still open; local-only onboarding without internet remains an owner decision and is not approved here.

### B. Workspace isolation and authorization

Roadmap: membership, role and capability boundaries, cross-workspace negative tests, shared versioned industry settings, applicable CAS and conflict handling.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Workspace-scoped reads/writes and membership | C / D | `server/tests/pocketbase_authz_test.py`; `zar_workspace_membership.dart`; membership ADRs 2026-11-30 / invite v2 2026-12-01 |
| Revoke kick / pin drop | C / D | `ZarPocketBaseWorkspaceBootstrapper.resolveFor` in `zar_cloud_shell.dart` 299–338: if `users.workspace` is empty, comment 310–311 drops the pin and bootstraps a personal workspace |
| Cross-workspace denial | C / D | Authz tests exist; full role/device matrix remains open |
| Shared PocketBase industry profile CAS | D | Blockers: no shared PB industry config; device-local SQLite only |
| Permission matrix for profit/capital/reports/manual | F | SYS-17 remains DECISION. Professional mode is not a security role |
| Cloud workspace resolve 404 | D / G | Blockers still list 404 as E3; current closure must not be claimed without fresh evidence |
| Workspace switch vs pending operations | C / D | See area C and E3-S3. `_remountActiveWorkspace` currently deletes the shared outbox |

**Mapped IDs:** SYS-13, SYS-17, PRD-04, PRD-08, PRD-09, PRD-10, MIX-01, UX-16.  
**Accepted contracts preserved:** E2-A local industry selection (accepted HEAD `932c8d3484b6e697179c4a04b01a86a583cdc0e0`, DEV only); workspace-scoped authz; CAS write patterns already accepted for people/deals/catalog/cash. E2-A left shared PocketBase industry settings for E3. PRD-10 requires historical visibility of a disabled asset.

**Blocked / deferred / unexecuted:** SYS-17 remains DECISION and is not approved here. Shared PB industry config remains missing. Current 404 resolve proof must not be claimed without fresh evidence.

### C. Offline and synchronization reliability

Roadmap: canonical outbox and replay, pending/confirmed/rejected, lost acknowledgements, idempotency and remap, snapshot integrity, conflict and corruption rejection, reconnect/interruption/restart.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Canonical outbox | C / D | `lib/data/local/zar_sync_outbox.dart`; table `ZarSyncOutboxEntries` in `zar_local_database.dart` 211–226 has **no** `workspaceId`, `accountId`, or fingerprint column; payload is stored as `payloadJson` |
| Shared queue not workspace-tagged | C | `zar_cloud_shell.dart` `_remountActiveWorkspace` 63–75 comment: “Shared Drift outbox is not workspace-tagged” |
| Workspace switch deletes queued rows | C | `_remountActiveWorkspace` 69 calls `ZarSyncOutbox(widget.localDatabase).clearAll()`; `clearAll` 85–88 deletes every outbox row (pending + parked) |
| Idempotency and SHA-256 fingerprints | B / C | SYS-04 BASELINE; drain path `zar_cloud_offline_repository.dart` `drainOutbox` 441+; acknowledged-agreement fingerprint/workspace mismatch 703–714 |
| Drain before hydrate | C | `loadCompleteSnapshot` 238–256 drains the outbox then may replace the local mirror from remote |
| Snapshot integrity fail-closed | B | E1-C5 and E2-TX-16 production `loadCompleteSnapshot()` freeze witnesses |
| Pending / rejected / degraded UI | D | SYS-09 PARTIAL; `operational_pending_screen` coverage incomplete |
| Airplane offline device QA | G historical | `OFFLINE-AIRPLANE-DEVICE-QA-EVIDENCE-2026-11-30.md` is not current E3 acceptance |
| Live outbox drain without lab credentials | G | Flutter SKIP is not PASS |

**Mapped IDs:** SYS-01, SYS-04, SYS-05, SYS-07, SYS-08, SYS-09, UX-18, GATE-03.  
**Accepted contracts preserved:** canonical outbox; SYS-04 idempotency; E1-C5 and accepted E2 remap/H2/lost-ack/recovery oracles; production `loadCompleteSnapshot()` freeze.

**Blocked / deferred / unexecuted:** live outbox drain without lab credentials remains SKIP / not PASS. E1-C5 fulfilment `at` vs event `effectiveAt` follow-up remains open and is not closed here.

Accepted E2 accounting remaps must be preserved. E3 must not rewrite historical payloads or fingerprints. Current `clearAll` on workspace switch is a **material durability boundary**, not an accepted product contract.

### D. Backup, restore and recovery

Roadmap: v11 compatibility, encryption and authorization boundaries, restore and reauthentication, crash recovery, upgrade/migration evidence, existing live backup-drain SKIP.

| Item | Class | Source / evidence |
| --- | --- | --- |
| JSON v11 roundtrip | C / D | SYS-11 BASELINE; `test/zar_domain_backup_v11_accounting_test.dart`; `test/zar_backup_v11_owner_auth_test.dart` |
| Local restore owner check | C / D | `zar_backup_manager.dart` restore 198–230: if `_requireOwnerConfirmation`, a **non-empty** `confirmationSecret` is accepted; the local branch does **not** call `validatePassword` or a server reauth route. Comment 89: “a non-empty owner confirmation secret (UI re-auth). Format ≠ authority.” |
| UI owner-auth test | C / G | `test/zar_backup_v11_owner_auth_test.dart` 87–157 uses a mocked `confirmPassword` callback. That widget path is **not** independent proof of authoritative owner reauthentication |
| Cloud restore reauth | C | `server/pb_hooks/zar_restore.js` `zarRestoreAuthorize` 304–315 validates password when provided; restore body 1431–1437 requires a non-empty confirmation password |
| Transactional restore CAS + receipts | C | `zar_restore.js`; lineage top `1793604800_transactional_restore.js` |
| Local DB encryption Option A | C / D | LOCAL-DB-ENCRYPTION ADR Accepted historically; `test/zar_local_db_encryption_test.dart`; APK 20090 historical device QA |
| Live v11 backup drain | G | `test/zar_backup_v11_live_drain_test.dart` 36–68 SKIP when `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` unset or lab auth fails. SKIP is not PASS. Source uses `ZarAccountingSqlite.openUnifiedMemory()` at 75 and 147; that is in-memory, **not** an independent persisted destination. The test then passes the lab password as `confirmationSecret` 171–174. The 0→1→1 assertions at 208–226 have **not** passed as E3 closure on the accepted baseline |
| Migration lineage | C / G | `pocketbase_migration_lineage_test.py`; product cutover/rollback proof still open |
| Crash/restart without silent mutation | C / D | Accepted recovery tests exist per package; full E3 crash matrix not claimed |

**Mapped IDs:** SYS-06, SYS-11, SYS-12, SYS-14, SYS-15, UX-17.  
**Accepted contracts preserved:** transactional restore lineage top `1793604800_transactional_restore.js`; local DB encryption ADR Option A historically Accepted; v11 codec; limited v10 compatibility; owner restore reauth as a product requirement.

**Blocked / deferred / unexecuted:** live v11 backup drain SKIP is not PASS. Production cutover/rollback proof remains open. Historical APK 20090 encryption QA is not current E3 acceptance. Absence of authorized lab credentials is SKIP / BLOCKED / NOT EXECUTED, never PASS.

### E. Actual device and runtime validation

Roadmap: Android and Windows according to roadmap; laboratory versus actual device limits; 404 and invalid hydration failure behavior; recovery without silent financial mutation.

| Item | Class | Source / evidence |
| --- | --- | --- |
| Disposable PocketBase HTTP labs | B | Isolated labs; production `loadCompleteSnapshot()` used as recovery witness for accepted E2 packages |
| Historical dual-device soak | G historical | MULTI-DEVICE soak evidence 2026-11-27 is not current acceptance |
| Current Device QA for E2-TX-16 | G | Explicitly NOT EXECUTED |
| Windows acceptance | G | SYS-10 BASELINE text requires independent Android **and** Windows devices with exact financial parity, not counts only. Current Windows matrix is not claimed |
| Invalid hydration / 404 | C / D / G | Fail-closed hydrate exists in accepted C5/E2 paths; workspace 404 remains an E3 blocker |
| Lab segregation | C / D | `.p6lab` historical; current E3 proof not claimed |

**Mapped IDs:** SYS-02, SYS-03, SYS-10, SYS-14, UX-07, GATE-03, GATE-08.  
**Accepted contracts preserved:** PocketBase authoritative parity; fail-closed hydration in accepted C5/E2 paths; lab vs production segregation rule; SYS-10 original text: “مانده، carrying، revenue/COGS/profit/person/receipt برابر با actual PB، نه count فقط”.

**Blocked / deferred / unexecuted:** current Device QA for E2-TX-16 is NOT EXECUTED. Windows acceptance is incomplete. Historical dual-device soak is not current E3 acceptance. Workspace 404 remains an E3 blocker. Neither platform may be silently removed from SYS-10.

---

## 4. Corrected E3-S1 contract — session, offline authorization, biometric unlock

Five distinct authorities must never be treated as interchangeable:

1. **Authoritative server session** — PocketBase token accepted by the server.
2. **Bounded offline authorization** — cached authorization that may keep a previously authenticated device usable while the network is unavailable, only under an owner-selected policy that is **not** approved here.
3. **Local biometric or OS unlock** — device-local UX lock. Current `hasValidLease` is a 15-minute local lease. It is **not** proof of a server session, membership, or capability.
4. **Workspace membership and capability validity** — server-authoritative; discovered at reconnect, not while fully disconnected.
5. **Sensitive-operation reauthentication** — restore, account security, and role/membership changes. Local unlock never substitutes.

Proposed behavior (E; not implemented, not accepted):

| Scenario | Proposed contract | Independent oracle |
| --- | --- | --- |
| Valid online session | Server accepts token; membership current; hydrate/drain allowed only for that workspace | Token accepted; workspace id matches; pending ops drain once under accepted idempotency |
| Network outage vs 401/403 | Outage/5xx/status 0 may keep cached session material; authoritative 401/403 fail closed and clear server-session material | Outage: no new login fabricated; 401/403: session cleared; outbox **not** deleted |
| Valid offline authorization | Only a previously authenticated device with still-valid cached authorization under owner policy may open locally | UI opens for bound account/device/workspace; no new cloud identity created |
| Expired offline authorization | Fail closed before hydrate or drain; pending data retained | Hydrate/drain denied; queued rows still present with original payload/fingerprint |
| First installation without authenticated session | Internet required; no fake cloud login | No workspace mount from empty store; no fabricated token |
| Logout and explicit revocation | Clear server-session and local unlock material; do not wipe unsettled operations | Token gone; lease gone; original-context pending rows retained |
| Biometric enrollment change | Invalidate local unlock binding; require OS re-proof; do not create server authority | Old lease rejected; no token minted by OS unlock |
| Local clock rollback | Lease/expiry evaluation fail closed; do not extend authority because the clock moved backward | Expired authorization remains expired after rollback |
| Account / device / workspace binding | Offline authorization and unlock bound to account + device + workspace | Mismatch denies access; other workspace data not visible |
| Remote membership revoke while disconnected | Cannot be guaranteed to be discovered until reconnect | Offline device may still hold cached material until reconnect; this limitation is recorded, not denied |
| Reconnect | Authoritative membership refresh **before** hydrate or drain | Revoked membership: drain denied; pending preserved |
| Expired authorization before hydrate or drain | Deny both | No remote mutation; no snapshot replace from stale context |
| Sensitive-operation reauthentication | Required independently of local unlock | Restore without real owner reauth fails; nonempty string alone is insufficient |
| Protection of unsettled local operations | Lock, logout, expiry, switch, revoke, and restart must not silently delete or reassign pending data | See E3-S3 oracles A–E |

Remote revocation cannot be guaranteed to be discovered while a device is disconnected. This is an established AUTH/P6 limitation.

**Owner decisions (F; not approved):** session duration, offline grace period, and reauthentication window. See `E3-OWNER-DECISION-PACKAGE-2026-12-31.md` decisions E3-D1, E3-D2, E3-D3. No inferred time allowance is authorized by this correction. The existing 15-minute biometric lease in source is current behavior (C), not an approved offline-authorization duration.

---

## 5. Corrected E3-S2 contract — safe account identity and linking

**Lookup is not proof of ownership.** `zarOtpFindUserByPhone` performs sequential lookups on normalized `98…`, local `09…`, then synthetic email. A match identifies a candidate row. It does not prove that the requester owns both phone and email, and a per-query `matches.length > 1` check is not a cross-representation uniqueness guarantee.

Proposed contracts (E):

| Path | Proposed contract |
| --- | --- |
| Phone-first OTP | Request/verify with server validation; hashed challenge; TTL and attempt limits; success only after valid proof |
| Email/password fallback | Remains permanently available, including during internet recovery of email/password credentials; it does not itself create an offline server login |
| Email registration and verification | Distinct from phone OTP; unverified email cannot silently attach to a phone identity |
| Password recovery | Email reset for real email identities; phone recovery is a new OTP, not silent password attach |
| Proof of both identities before linking | Linking OTP/phone to an email identity requires proof of **both** identities and a conflict check. Lookup match alone is insufficient |
| Phone normalization | `09…`, `9…`, `+98…`, and `98…` resolve to one canonical phone form |
| Identity uniqueness across representations | One canonical user ID across normalized phone, local phone, and synthetic email representations |
| Existing-account conflicts | Fail closed; no silent attachment, merger, or reassignment |
| Stable canonical user ID | Login, linking, and recovery preserve the existing `users.id` |
| Workspace and membership preservation | Successful identity proof returns the existing authorized workspace; it does not mint a replacement account |
| Simultaneous OTP verification | Concurrent verify of the same challenge yields at most one successful session; the other fails closed |
| Replay / expired / wrong proof | Consumed, expired, and incorrect proofs rejected; no session |
| No silent account attachment | Empty `phone` on a found row is not silently filled unless the linking contract’s dual proof is satisfied; current source 380–387 is recorded as C, not as accepted linking policy |

Positive oracles:

- Existing phone identity verifies OTP and returns the same canonical user ID and workspace.
- New phone identity after valid OTP may create one new account, then later login returns that same ID.
- Email/password login of an existing verified email returns the same user ID.
- `0912…` and `98912…` resolve to the same canonical identity.

Negative oracles:

- Wrong OTP, expired OTP, replayed consumed OTP: rejected, no session, no new account.
- Lookup finds a row, but the second identity is unproved: no link, no merge, no reassignment.
- Two representations collide: fail closed; no account created.
- Lab stub `ZAR_OTP_STUB=1` success is **not** production SMS evidence.
- Production SMS and lab authentication remain separate. This correction does not change the SMS provider or authorize production.

Unresolved linking/recovery choices remain owner decisions E3-D5 / E3-D10 / E3-D11. They are not assumed policy.

---

## 6. Corrected E3-S3 contract — durable pending operations across transitions

**Existing source evidence (C):**

- `lib/features/auth/zar_cloud_shell.dart` `_remountActiveWorkspace` 63–75 calls `ZarSyncOutbox(widget.localDatabase).clearAll()`.
- The comment at 67–68 states the shared Drift outbox is not workspace-tagged.
- `lib/data/local/zar_local_database.dart` `ZarSyncOutboxEntries` 211–226 stores `id`, `entityType`, `entityId`, `op`, `payloadJson`, `baseRevision`, attempts, status, lastError, timestamps. There is no durable account/workspace column.
- `lib/data/local/zar_sync_outbox.dart` `clearAll` 85–88 deletes every pending and parked row.
- `ZarPocketBaseAuthService.signOut` / `_clear` 292–315 currently clear session and workspace pin; they do not call `clearAll`. That does not make switch-time `clearAll` acceptable.

This is a **material durability boundary**. A successful workspace switch must not silently erase unsettled operations.

Proposed contract (E):

- Durable original account/workspace ownership on every pending and parked operation.
- Isolation of pending and parked operations from every other account/workspace context.
- Preservation of original payload and fingerprint.
- No deletion solely because a session expires.
- No deletion solely because membership is revoked.
- No silent deletion on account or workspace switch.
- No cross-workspace visibility.
- No cross-workspace or unauthorized replay.
- No stale acknowledgement applied to a new context.
- No stale snapshot applied after a context transition.
- Safe handling of in-flight requests: an acknowledgement that arrives after a switch cannot mutate the newly mounted workspace.
- Recovery after restart in the original authorized context.
- Fail-closed retention of ambiguous legacy records that lack durable ownership tags.

Acceptance oracles (compare financial identity **and** full durable queue identity, not row counts):

**A.** Workspace A has a pending financial operation with idempotency key `K`, payload `P`, and fingerprint `F`. Switch to workspace B. After the switch: the row for `K` remains durably present in A’s store; payload remains `P`; fingerprint remains `F`; B cannot list, display, or drain `K`; B’s remote workspace has no effect from `K`.

**B.** Membership of A is revoked. Drain is denied. The pending operation for `K` survives with original payload/fingerprint. Financial books of A are not silently discarded.

**C.** Reauthorize the original valid context (same account, same workspace, membership valid). Replay follows the accepted idempotency contract: same key + same payload posts once; remote effect count for `K` is 1 after first drain and remains 1 after repeated drain.

**D.** A late acknowledgement for `K` arrives after a switch to B. It cannot mutate workspace B’s local mirror, remote books, or pending queue. B’s financial identity is unchanged by that acknowledgement.

**E.** Account logout, process restart, or expired session. No silent loss or reassignment of pending data. After restart in the original authorized context, `K`/`P`/`F` are unchanged until a successful authorized drain.

This remains an explicit **closure condition**. E3-A, E3-B, or E3-C cannot close while switch/logout/expiry/revoke still silently deletes or reassigns pending operations. E3-A must **not** be accepted while reachable context transitions can still silently destroy unsettled operations. The executable sequence that makes this condition closable without a circular A/B/C wait is recorded in §10–§11 (E3-S6a). Proposal A is **OWNER SELECTED**. F0 design preparation is owner-authorized. F0 engineering is **not** authorized. E3-A must not start until F0 is independently accepted.

Any new manual discard, reassignment, administrative recovery, or irreversible disposal policy requires **separate explicit owner authorization** (E3-D7). This correction does not authorize disposal.

---

## 7. Corrected E3-S4 contract — SYS-11 / SYS-12 backup and restore

Preserve the accepted v11 contract and explicitly limited v10 compatibility.

Mandatory independent actual live backup recovery and drain oracle (NOT EXECUTED in this mission; not PASS):

1. Authorized source has one valid pending operation with idempotency key `K` and fingerprint `F`.
2. Export a complete v11 backup.
3. Restore into an independent persisted destination (file-backed store, not a second in-memory database).
4. Prove real **owner password** reauthentication through the product path, as required by registry SYS-12 (“Restore owner password” and “مالک reauth حتی v11”). A nonempty confirmation secret, a mocked UI callback, an in-memory demonstration, OTP, or local biometric unlock does **not** independently prove authoritative owner reauthentication. Do not treat OTP as interchangeable with owner password.
5. Before drain: remote effect count for `K` = **0**.
6. After first drain: remote effect count for `K` = **1**.
7. After repeated drain/replay: remote effect count for `K` = **1**.
8. Verify exact financial identity and exact outbox identity (`K`, payload, fingerprint, status).
9. Verify restart/reopen durability of the restored destination.
10. No partial or duplicate financial effect.

Require the actual authorized disposable PocketBase path and independent persistent stores.

**E3-S4a owner-password contract (SYS-12 / v11):** Restore requires the existing owner-password reauthentication. Owner password is the required proof. OTP is **not** approved as interchangeable restore reauthentication. Local biometric unlock is **not** restore reauthentication. A nonempty string is **not** proof. A mocked callback is **not** proof. Selecting a reauthentication window (E3-D3) must not weaken owner-password proof. If a phone-only account cannot satisfy the existing owner-password contract, restore remains **blocked**. That limitation is recorded here. Any alternative proof requires a separate compatible design, requirement/policy decision, independent review, and explicit owner authorization. This mission does **not** approve such an alternative.

Fail-closed oracles:

- Wrong owner.
- Missing or expired owner-password reauthentication.
- OTP or biometric unlock offered as restore reauthentication.
- Phone-only account without an owner password: restore blocked; financial identity unchanged.
- Wrong workspace.
- Tampered backup.
- Incomplete accounting data.
- Invalid or missing encryption material.
- Crash during restore.
- Failure before durable commit.
- Secret leakage (raw credentials, tokens, encryption keys, or raw OTPs must never be requested, exposed, committed, or printed).

Absence of authorized lab credentials means **SKIP / BLOCKED / NOT EXECUTED**, never PASS. Do not access production.

**Closure consequence:** full SYS-12 and full E3-D acceptance require the live 0→1→1 independent restore/drain oracle with real owner **password** reauthentication. Narrower interim DEV evidence (codec roundtrip, mocked owner-auth widget, server restore password check) may be recorded honestly but **does not close SYS-12 or E3-D**. Current live drain SKIP remains SKIP. Phone-only restore remains blocked until an independently reviewed, owner-authorized compatible password/reauth contract exists; that alternative is not approved here.

---

## 8. Corrected E3-S5 contract — actual two-device financial parity

Preserve the original SYS-10 requirement: independent actual Android and Windows devices using actual PocketBase, with exact financial parity.

SYS-10 may **not** be weakened into:

- equal record counts;
- two in-memory repositories;
- widget tests alone;
- HTTP tests alone;
- historical soak evidence alone;
- Android-only acceptance silently excluding Windows.

Specify independent persistent client stores and the same authorized disposable PocketBase workspace.

**E3-S5a acceptance rule.** Two devices agreeing on the same incorrect result **FAIL**. Client-to-client equality alone is insufficient. Each actual Android device, each actual Windows device, **and** the authorized canonical PocketBase result must independently match the expected oracle below. Observed values must not be rewritten from future implementation output. All proposed witnesses remain **NOT EXECUTED** and are **not** PASS.

Independent numeric oracles are copied from previously accepted E1/E2 fixtures. Amounts are integer Toman. Native quantities are exact. No new accounting policy is invented.

### SYS10-P1 — person AR collection (preserved)

Source: AUTH modes §3 / PRD-02 example.  
Starting financial state: person opening AR **100,000,000**. Transaction: collection **40,000,000**.  
Expected: remaining AR confirmed **60,000,000**; remaining AR operational **60,000,000**; new revenue from the collection **0**.

### SYS10-GWAC — Gold WAC (E1-C5 fixture B)

Evidence: `docs/stabilization/E1-CORE-C5-CROSS-ENGINE-PARITY-EVIDENCE-2026-12-14.md` § Mandatory fixtures **B. WAC**.  
Starting: gold **0**; carrying **0**; AP **0**; AR **0**.  
Transactions: buy **100g / 1,000,000,000**; buy **50g / 600,000,000**; sell **30g / 390,000,000**. Unpaid.  
Expected remaining: gold **120g**; carrying **1,280,000,000**.  
Expected revenue **390,000,000**; COGS **320,000,000**; managerial margin **70,000,000**.  
Expected AP **1,000,000,000** and **600,000,000**; AR **390,000,000**.  
Cash unchanged by the unpaid sale. Events **6**. Journals **3**.

### SYS10-MSID-P — Manufactured gold SID purchase (E2-B3 fixtures C–D)

Evidence: `docs/stabilization/E2B3-MANUFACTURED-PURCHASE-EVIDENCE-2026-12-15.md` Independent fixture A–D.  
Starting: cash **50,000,000**; manufactured inventory **0**.  
C receive `pA`: Inv **+12,800,000**; AP-A **7,800,000**; SID layer **12,800,000**; cash **45,000,000**.  
D1 receive `pB`: manufactured inventory **32,000,000** (`pA` **12,800,000** + `pB` **19,200,000** SID); AP total **27,000,000**.  
D2 two payable payments: cash **18,000,000**; AP **0**; melted layer **200,000,000** unchanged; revenue/COGS/GP **0**.  
SID identities remain distinct. Averaging `pA`/`pB` is not the accepted result.

### SYS10-MSID-S — Manufactured gold SID sale (E2-B4 fixture E)

Evidence: accepted E2-B4 DEV package; independent literals in accepted fixture E (`test/accounting/zar_e2b4_manufactured_sale_test.dart` Fixture E; package evidence `docs/stabilization/E2B4-MANUFACTURED-SALE-RETURNS-EVIDENCE-2026-12-15.md`).  
Starting after D-like seed: cash **18,000,000**; `pA` SID **12,800,000**; `pB` SID **19,200,000**; `gold:750` carrying **200,000,000**.  
Transaction: sell `pA` for **12,800,000**, collected.  
Expected: cash **30,800,000**; `pA` layer gone; `pB` carrying **19,200,000**; `gold:750` carrying **200,000,000**; revenue **12,800,000**; COGS **12,800,000**; managerial margin **0**.  
Sale of `pA` must not consume `pB` SID cost.

### SYS10-SWAC — Silver WAC (E2-F T04)

Evidence: `docs/stabilization/E2F-SILVER-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-24.md` §5 **E2F-T04 WAC**.  
Starting pool: **200g** / **12,000,000**. Transaction: sell **40g** for **3,000,000**.  
Expected remaining **160g** / **9,600,000**; COGS **2,400,000**; margin **600,000**. First-lot COGS **2,000,000** is **not** the result.

### SYS10-JSID — Unique-piece jewelry SID (E2-G T02 / T03)

Evidence: `docs/stabilization/E2G-JEWELRY-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-26.md` §5 **T02** / **T03**.  
Opening cash **1,000,000,000**. Unique piece quantity **1**.  
T02 paid A then B: after A owned **1**, carrying **8,000,000**, cash **992,000,000**, AP **0**. After B owned **2**, carrying **19,000,000**, cash **981,000,000**. Average **9,500,000** fails.  
T03 sell P-B **14,000,000**: remaining P-A **8,000,000**; revenue **14,000,000**; COGS **11,000,000**; margin **3,000,000**; AR **14,000,000**; cash **981,000,000**. After collection: cash **995,000,000**; AR/AP **0**. COGS **8,000,000** and **9,500,000** fail.

### SYS10-JCST — Jewelry custody distinction (E2-G T13)

Evidence: same E2-G file, **T13 custody**.  
After receive H: physical **3**, owned **2**, consigned **1**, custody **1**, carrying **19,000,000**. After return: physical **2**, owned **2**, custody **0**. Cash/AP/AR/revenue/COGS/margin unchanged. Consigned sale rejected. Isolated HTTP for T13 was historically **NOT EXECUTED** in the accepted jewelry package and remains **NOT EXECUTED** for E3.

### SYS10-FX — FX WAC lifecycle (E2-D T05)

Evidence: `docs/stabilization/E2D-FX-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-22.md` §5 **T05 — USD lifecycle**.  
Opening cash **100,000,000**. Buy **1,000 USD** for **100,000,000**. Sell **400 USD** for **44,000,000**. Complete delivery and Toman settlement.  
Expected: USD remaining **600**; cash **44,000,000**; historical carrying **60,000,000**; allocated COGS **40,000,000**; managerial margin **4,000,000**. No silent identity conversion.

### SYS10-HBANK — Bank transfer (E2-H T-A)

Evidence: `docs/stabilization/E2H-BANK-POS-CHECK-IMPLEMENTATION-EVIDENCE-2026-12-26.md` §5 Transfer opening / **T-A**; accepted scope `docs/stabilization/E2H-BANK-POS-CHECK-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-26.md` common opening.  
Starting: cash main **100,000,000**; Bank A **50,000,000**; Bank B **20,000,000**; transit **0**.  
T-A initiate **10,000,000** cash→A: cash **90,000,000**; A **50,000,000**; transit **10,000,000**.  
T-A confirm: cash **90,000,000**; A **60,000,000**; transit **0**. Unconfirmed transit is not settled bank cash.

### SYS10-HPOS — POS capture and settlement (E2-H T-B)

Evidence: E2-H implementation evidence §5 POS **T-B**; accepted scope Oracle B.  
Starting: cash **100,000,000**; Bank A **50,000,000**; POS **0**; AR **0**.  
After delivery: revenue **5,000,000**; COGS **3,200,000**; AR **5,000,000**; POS **0**; Bank unchanged; cash **100,000,000**.  
After capture: AR **0**; POS **5,000,000**; Bank unchanged; revenue/COGS unchanged.  
After settlement: Bank A **54,950,000**; fee **50,000**; POS **0**; AR **0**; revenue/COGS still once. Unsettled POS is not settled bank cash.

### SYS10-HCHK — Whole-check (E2-H T-C)

Evidence: E2-H implementation evidence §5 Checks **T-C**; accepted scope Oracle C.  
Starting: cash **100,000,000**; Bank A **50,000,000**; C1 AR **20,000,000**; notes receivable **0**.  
Receive check **20,000,000**: AR **0**; notes receivable **20,000,000**; exposure **20,000,000**; Bank A **50,000,000**.  
Present: no financial change.  
Collect: notes **0**; exposure **0**; Bank A **70,000,000**; AR not reduced again. Outstanding check is not settled bank cash.

### SYS10-TX16A — FX receipt against Toman AR (accepted TX16-A)

Evidence: `docs/stabilization/E2TX16-OWNER-DECISION-PACKAGE-2026-12-29.md` Oracle TX16-A; `docs/stabilization/E2TX16-FX-AR-MIXED-SETTLEMENT-IMPLEMENTATION-EVIDENCE-2026-12-29.md` TX16-A.  
Starting: C1 recognized Toman AR **100,000,000**; USD owned **400**; USD carrying **40,000,000**; cash **50,000,000**; Bank A **50,000,000**.  
T1 agreement only: AR remains **100,000,000**; USD remains **400**; carrying **40,000,000**; no receipt journal. Cutoff after T1: AR **100,000,000**; USD **400**.  
T2 confirmed receipt **200 USD** @ **300,000**: remaining AR **40,000,000**; USD quantity **600**; USD carrying **100,000,000**; cash **50,000,000**; Bank A **50,000,000**; new sale revenue **0**; new COGS **0**; new FX gain/loss **0**. Lineage: Dr FX inventory **60,000,000** / Cr AR **60,000,000**.  
T3 collect remaining **40,000,000**: cash **90,000,000**; AR **0**.

### SYS10-TX16B — Atomic mixed Toman + FX receipt (accepted TX16-B)

Evidence: same TX-16 owner package Oracle TX16-B; implementation evidence TX16-B.  
Starting: C1 AR **100,000,000**; cash **50,000,000**; USD **400**; carrying **40,000,000**.  
Transaction: one mixed receipt of **40,000,000** Toman cash **and** **200 USD** @ **300,000**, allocating exactly the one C1 AR **100,000,000**.  
Expected: AR **0**; cash **90,000,000**; USD **600**; carrying **100,000,000**; revenue **0**; COGS **0**; FX P&L **0**; one atomic journal debit = credit = **100,000,000**. If the USD leg is invalid, the cash leg also has zero effect.

### SYS10-TX16-OP — Confirmed vs operational TX-16 receipt

Evidence: E2-TX-16 implementation evidence operational/confirmed witnesses after provisional receipt.  
Provisional receipt keeps confirmed AR **100,000,000** / USD **400** while operational AR is **40,000,000** / USD **600**. After confirm both scopes agree. After valid reverse: AR **100,000,000** / USD **400** / carrying **40,000,000**.

### SYS10-N1 — count equality is insufficient (preserved)

Equal record counts with unequal remaining balance, carrying, revenue, COGS, profit, person, or receipt amounts **FAIL**. Two devices that agree on a wrong independent expected number also **FAIL**.

Cover applicable: opening and remaining balances; per-asset quantities; WAC and SID carrying amounts; revenue and COGS; managerial profit; AR/AP and person subledger; receipt and fulfilment lineage; cash, bank, POS, check, gold, silver, jewelry, FX and other accepted assets; owned versus custody inventory; confirmed versus operational state; historical cutoff; replay and lost acknowledgement; offline/reconnect and restart; revoked or unauthorized context; 404 and invalid hydration; no silent financial mutation; durable identity / idempotency outcome where the fixture states it.

For each future evidence run, require:

- exact engineering SHA;
- build identity;
- Android device identity **and** Windows device identity;
- independent persisted data identity for each device;
- disposable server identity;
- independent expected numeric oracle;
- observed values from the Android device;
- observed values from the Windows device;
- observed values from the authorized canonical server;
- before/after durable identity where applicable.

Device scheduling and Windows priority may remain owner decisions (E3-D8). Neither platform may be silently removed from SYS-10. Unexecuted mandatory evidence retains its blocker. HTTP-only, widget-only, in-memory, or historical soak evidence cannot close SYS-10.

---

## 9. Dependencies and overlaps with E1 / E2

- E1-C5 accepted parity, residual integrity, and the still-open fulfilment `at` vs event `effectiveAt` follow-up remain preserved. E1-C5 accepted HEAD `7e68311653c24545f5bea643696b6a63f45f71e7` is DEV only, not E3 runtime acceptance. E3 may witness that follow-up only if later independently scoped and authorized; it is not authorized here.
- Accepted E2-A through E2-H and E2-TX-14/15/16 remain the accounting contracts E3 must not reopen. E2-A accepted HEAD `932c8d3484b6e697179c4a04b01a86a583cdc0e0` is DEV only.
- E2-A left shared PocketBase industry settings for E3 and must preserve PRD-10 historical disabled-asset visibility.
- E2 recovery, remap, H2, lost-ack, rollback and production pull contracts remain regression oracles for later E3 work.
- E4 owns Simple/Professional, dashboard persistence, onboarding completeness, and product UI states. Professional mode is not a security role. E3 may expose real auth/sync/backup states; it does not close E4 or GATE-06.
- E5 remains the later comprehensive engineering-acceptance gate.

---

## 10. Proposed bounded E3 subpackages (preserved A–E decomposition) and E3-S6a executable sequence

E3-A through E3-E remain the roadmap structure. Proposal A is **OWNER SELECTED**. No F0, E3-A–E3-E, or jointly authorized engineering slice is authorized by this umbrella acceptance or by that path selection.

### 10.1 Gate classes that must not be collapsed

| Gate class | Meaning | Cannot be satisfied by |
| --- | --- | --- |
| Conditions required before engineering **START** | Independent scope acceptance of the exact slice; applicable owner policy selections; explicit owner engineering authorization of that slice only; exact source and requirement boundaries | Self-review; unapproved recommendations; an A-only authorization used to start B or C |
| Shared prerequisites | Common durability and session/workspace binding that later packages consume | Treating S3 as an after-the-fact cross-package close condition that A, B and C each wait on |
| Intermediate engineering evidence | Bounded interim DEV evidence recorded honestly during an authorized slice | Labeling SKIP / BLOCKED / NOT EXECUTED as PASS or as closure |
| Conditions required before independent **ACCEPTANCE** | Mandatory subpackage closure evidence; independent implementation review; durability oracles that the slice claims | Interim codec/widget/HTTP-only evidence labeled as full package acceptance |
| Conditions required for **full E3 closure** | Independently accepted A–E plus mandatory SYS-10/SYS-12 live evidence | Partial subpackage acceptance; historical soak |
| Product / release requirements | GATE-06, E4, E5, production, commercial activation | E3 bounded DEV evidence |

PASS / FAIL / SKIP / NOT EXECUTED / BLOCKED must be recorded against the required harness. SKIP, BLOCKED and NOT EXECUTED cannot close a mandatory acceptance gate. Aggregate CI or self-review cannot accept a subpackage.

Acceptance sequence that applies to every later authorized slice, with no automatic next step:

1. Independent design/scope acceptance.
2. Explicit owner policy approval where a listed decision is required.
3. Explicit owner engineering authorization of that slice only.
4. Intermediate engineering evidence.
5. Independent implementation acceptance of that slice.
6. Full E3 closure.
7. Product acceptance.
8. E4/E5 and release gates.

### 10.2 Why the previous staged A then B then C sequence is not executable as written

The prior matrix sequenced A then B then C, while also requiring A/B/C each to remain unclosed until the common durable outbox/switch/revoke invariant is implemented. A listed E3-B membership refresh as a dependency; B listed E3-A session validity; C listed A/B and E3-S3. If prior-package independent acceptance is required before the next START, and S3 remains a cross-package close condition, the graph can wait on itself. That circular acceptance dependency is not an executable path.

Two bounded proposals were recorded. Proposal A is now **OWNER SELECTED**. Proposal B was not selected. Neither proposal authorizes engineering.

### 10.3 Proposal A — narrow shared durability and session foundation (OWNER SELECTED; engineering not authorized)

Define a narrowly scoped prerequisite **E3-F0 — shared durability and session foundation**. E3-F0 is **not** a replacement of E3-A–E3-E. It is the minimum shared work required so later packages can START and CLOSE without waiting on each other.

E3-F0 exact source/requirement boundary (proposal only):

- Durable original account/workspace ownership on every pending and parked outbox operation (E3-S3).
- Isolation and preservation of pending/parked operations across switch, logout, expiry, restart and revoke.
- Session validity and workspace binding sufficient to tag and reject unauthorized drain, without claiming full E3-A OTP/biometric/linking closure and without claiming full E3-B membership/role/settings closure.
- Mandatory independent durability oracles §6 A–E.
- Requirement IDs in this foundation only: SYS-04, SYS-07, SYS-08, SYS-09, SYS-13 (workspace identity binding only), SYS-16 (session validity sufficient for drain authorization only), UX-18.

E3-F0 explicitly excludes: full E3-A linking/SMS/biometric E2E; full E3-B role matrix and shared industry settings; full E3-C reconnect product matrix; E3-D restore; E3-E device parity; SYS-17 invention; disposal policy; production.

Any START of E3-F0 still requires: independent scope acceptance of E3-F0; explicit owner approval of applicable policies (at least E3-D1/D2/D7 where claimed); explicit owner engineering authorization of E3-F0 only; exact source and requirement boundaries; mandatory independent durability oracles; later independent implementation acceptance.

**Selected sequence (engineering not authorized):** E3-F0 independently accepted → E3-A → E3-B → E3-C → E3-D → E3-E → full E3 closure review. Exact F0 scope is prepared separately and is pending independent F0 scope review.

Tradeoff versus Proposal B: smaller authorization surface; E3-A cannot start until destructive context transitions are independently accepted as closed in the foundation; A-only authorization cannot silently implement B or C. The foundation must still not be accepted while reachable transitions can destroy unsettled operations.

### 10.4 Proposal B — jointly authorized bounded A/B/C foundation (not recommended as first choice; not authorized)

Alternatively, the owner could later jointly authorize a bounded A/B/C foundation covering session validity, workspace isolation of pending operations, and durable outbox ownership in one engineering authorization, with **separate intermediate evidence** and **separate independent acceptance boundaries** for A, B and C.

Tradeoff: one authorization can land the coupled S3 work together, but the surface is wider; independent acceptance of A must still be withheld while destructive reachable transitions remain; A/B/C evidence must stay separable; E3-D and E3-E remain later. This proposal is recorded so reviewers can compare it. It is **not** recommended ahead of Proposal A and is **not** authorized.

### 10.5 Hard prohibitions that apply to both proposals

- Do not accept E3-A while reachable context transitions can still silently destroy unsettled operations.
- Do not silently implement E3-B or E3-C under an E3-A-only authorization.
- Do not treat a shared foundation as full E3-A, E3-B, E3-C, E3-D, E3-E, or full E3 acceptance.
- Proposal A path selection does not authorize F0 engineering.

### E3-A — Authentication and session lifecycle

| Field | Content |
| --- | --- |
| Requirement IDs | SYS-16, UX-16, SYS-13, SYS-14, GATE-03 |
| Existing accepted contract | AUTH modes; P6 gate biometric only with valid session; SMS-OTP ADR historical; membership revoke |
| Current source behavior | `restoreSession` keeps tokens on non-401/403; biometric 15-minute lease; OTP sequential lookup; lab stub |
| Material gap | Session vs offline authorization vs biometric lease not separated; linking without dual proof; biometric E2E unexecuted; production SMS not current E3 evidence |
| Proposed bounded DEV scope | Prove and, if later authorized, close phone-first OTP + email/password fallback + biometric unlock only with valid session/offline authorization, expiry, revoke, reauth, identity linking with dual proof |
| Explicit exclusions | GATE-06 visual login redesign; SMS provider change; fake offline cloud login; storing raw OTP/password/token; production authorization |
| Owner decisions required | E3-D1 session duration; E3-D2 offline grace; E3-D3 reauth window; E3-D4 local-only onboarding; E3-D5 SMS evidence placement; E3-D10/D11 linking/recovery |
| Positive acceptance oracles | Valid OTP/email login; same canonical user ID; biometric after valid session; outage keeps cached material without fabricating login |
| Negative acceptance oracles | Wrong/expired/replayed OTP; lookup-only link; 401/403 treated as outage; biometric creating server authority; lab stub counted as SMS |
| Numerical and durable-identity oracles | Canonical `users.id` unchanged across normalize/login/link; workspace membership preserved; pending ops identity preserved on logout/expiry |
| Mandatory local tests | Auth service restoreSession 401 vs transport; biometric lease is not session; identity normalize uniqueness |
| Mandatory server/HTTP tests | OTP request/verify fail-closed; concurrent verify; collision/ambiguity; membership after login |
| Actual device evidence requirements | Android biometric E2E if later authorized; Windows Hello/manual fallback; not satisfied by unit/widget alone |
| Deferred commercial/release evidence | Production SMS login; commercial GATE-06 |
| Inter-package dependencies | Shared durability/session foundation independently accepted before E3-A START (recommended sequence). E3-B membership refresh is an E3-B concern and is not a prerequisite that E3-A wait for E3-B acceptance |
| Conditions preventing acceptance | Unapproved duration policy treated as default; lab stub as SMS; pending data wiped on logout/expiry; reachable context transitions still destroy unsettled operations; silent implementation of E3-B or E3-C under E3-A-only authorization; self-acceptance |

### E3-B — Workspace isolation, membership and shared industry settings

| Field | Content |
| --- | --- |
| Requirement IDs | SYS-13, SYS-17, PRD-04, PRD-08, PRD-09, PRD-10, MIX-01, UX-16 |
| Existing accepted contract | Workspace-scoped authz; membership ADRs; E2-A local industry selection; PRD-10 historical disabled-asset visibility |
| Current source behavior | Authz tests; revoke pin drop + personal bootstrap; industry settings device-local; switch currently `clearAll` |
| Material gap | Full role/capability matrix; current 404 proof; shared versioned PB industry settings; switch durability |
| Proposed bounded DEV scope | Membership/role boundaries, cross-workspace negatives, 404/unauthorized hydrate fail-closed, shared versioned industry settings with CAS if later authorized |
| Explicit exclusions | SYS-17 invention; E4 settings IA; silent default-true permissions; Professional mode as a security role |
| Owner decisions required | E3-D6 SYS-17 matrix; E3-D12 shared industry-profile write authority |
| Positive acceptance oracles | Member reads own workspace; owner updates versioned profile; second device hydrates the same profile; disabled EUR remains historically visible |
| Negative acceptance oracles | Cross-workspace read/write; revoked member; stale CAS; 404 workspace; unauthorized industry change; switch deleting A’s pending ops |
| Numerical and durable-identity oracles | Profile change has zero financial mutation; pending `K`/`P`/`F` of workspace A survive switch to B |
| Mandatory local tests | Cross-workspace UI isolation; E2-A local regression |
| Mandatory server/HTTP tests | `pocketbase_authz_test.py` plus current HTTP negatives; CAS conflict; 404 |
| Actual device evidence requirements | Current 404/unauthorized hydrate on actual clients; multi-device industry hydrate if later authorized |
| Deferred commercial/release evidence | SYS-17 product matrix until owner decision |
| Inter-package dependencies | Shared durability/session foundation independently accepted; E3-A independently accepted before E3-B START under the recommended sequence |
| Conditions preventing acceptance | SYS-17 assumed approved; switch `clearAll` remaining; 404 claimed closed without evidence; silent E3-B work under an E3-A-only authorization |

### E3-C — Offline outbox, replay and snapshot integrity

| Field | Content |
| --- | --- |
| Requirement IDs | SYS-04, SYS-07, SYS-08, SYS-09, UX-18, GATE-03 |
| Existing accepted contract | Canonical outbox; SYS-04 idempotency; E1-C5/E2 remap/H2/lost-ack; `loadCompleteSnapshot()` freeze |
| Current source behavior | Shared untagged queue; `clearAll` on workspace switch; drain ordered by economic type; fingerprint/workspace mismatch park |
| Material gap | Durable ownership tags; pending/rejected/degraded matrix; live drain SKIP; SYS-09 UI; E1-C5 timestamp follow-up open |
| Proposed bounded DEV scope | Canonical enqueue/replay with durable original ownership; lost-ack idempotency; remap without payload rewrite; snapshot integrity; reconnect/restart; stale ack rejection |
| Explicit exclusions | Rewriting accepted E2 historical payloads; treating SKIP as PASS; second writer; silent disposal of pending data |
| Owner decisions required | E3-D7 disposal/reassignment; E3-D9 lab credentials for live drain |
| Positive acceptance oracles | Offline write then reconnect drain; lost-ack replay; remap of local ids; restart in original authorized context |
| Negative acceptance oracles | Duplicate drain; fingerprint mismatch; truncated snapshot; stale ack after switch; unauthorized drain |
| Numerical and durable-identity oracles | Same key + same payload → remote effect 1 then 1; payload/fingerprint unchanged; counts alone insufficient |
| Mandatory local tests | Outbox identity persistence; restart; switch isolation after later authorized engineering |
| Mandatory server/HTTP tests | Disposable PB drain/idempotency; 409 conflict; lost-ack |
| Actual device evidence requirements | Airplane/reconnect on actual Android if later authorized; live drain only with explicit lab credentials |
| Deferred commercial/release evidence | Production drain soak |
| Inter-package dependencies | Shared durability/session foundation independently accepted; E3-A and E3-B independently accepted before E3-C START under the recommended sequence |
| Conditions preventing acceptance | `clearAll` on switch remaining; stale ack mutating new workspace; SKIP labeled PASS; silent E3-C work under an E3-A-only or E3-B-only authorization |

### E3-D — Backup v11, encryption, restore and migration durability

| Field | Content |
| --- | --- |
| Requirement IDs | SYS-06, SYS-11, SYS-12, SYS-14, SYS-15, UX-17 |
| Existing accepted contract | v11 codec; limited v10 compatibility; transactional restore lineage; encryption ADR Option A; SYS-12 reauth and live 0→1→1 |
| Current source behavior | Local restore accepts nonempty secret; UI test mocks confirmPassword; live drain uses in-memory SQLite and SKIP without lab creds; server restore validates password |
| Material gap | Real owner reauth on the product path; independent persisted destination; live 0→1→1 not executed; crash/cutover product proof |
| Proposed bounded DEV scope | v11 roundtrip; real restore reauth; independent persisted restore and drain; encryption boundaries; crash recovery; honest SKIP handling |
| Explicit exclusions | Production restore; editing applied migrations; committing DB files or secrets; treating historical APK QA as current acceptance |
| Owner decisions required | E3-D3 owner-password reauthentication (OTP/biometric are not approved substitutes); E3-D9 lab credentials; E3-D13 production cutover remains separately gated |
| Positive acceptance oracles | Mandatory 10-step live oracle in §7 with real owner password reauthentication |
| Negative acceptance oracles | §7 fail-closed list |
| Numerical and durable-identity oracles | Remote effect 0 then 1 then 1; exact financial and outbox identity; restart/reopen same identity |
| Mandatory local tests | v11 complete roundtrip; incomplete accounting refused; tamper; missing key; nonempty secret is not by itself authoritative reauth |
| Mandatory server/HTTP tests | Restore password/membership/workspace; CAS receipt idempotency; migration lineage |
| Actual device evidence requirements | Later authorized device restore; live drain on disposable PB with independent persisted stores |
| Deferred commercial/release evidence | Production cutover/rollback |
| Inter-package dependencies | E3-C pending identity in backup; E3-A real reauth |
| Conditions preventing acceptance | Live drain SKIP; mocked UI as reauth proof; nonempty secret as proof; OTP or biometric as restore reauth; in-memory destination; secret leakage; phone-only restore claimed while owner-password contract cannot be satisfied |

### E3-E — Device, hydration and runtime validation

| Field | Content |
| --- | --- |
| Requirement IDs | SYS-02, SYS-03, SYS-10, SYS-14, UX-07, GATE-03, GATE-08 |
| Existing accepted contract | Accepted package HTTP labs; fail-closed hydrate; SYS-10 original Android+Windows exact parity text |
| Current source behavior | HTTP labs for accepted packages; historical soak; Windows matrix incomplete; Device QA NOT EXECUTED |
| Material gap | Current independent Android and Windows persisted stores against the same disposable PB with exact numeric oracles |
| Proposed bounded DEV scope | Actual Android and Windows runtime witnesses; 404 and invalid hydration fail-closed; recovery without silent financial mutation |
| Explicit exclusions | GATE-06 visual acceptance; production deploy; historical soak as current E3 completion; Android-only SYS-10 |
| Owner decisions required | E3-D8 device matrix and Windows priority/scheduling only; not removal of either platform |
| Positive acceptance oracles | Android device, Windows device, and authorized canonical server each match the §8 independent numeric oracles after sync against the same disposable PB |
| Negative acceptance oracles | 404 workspace; truncated snapshot; stale session hydrate; cross-device conflict overwrite; count-only comparison; two devices agreeing on a wrong independent expected number |
| Numerical and durable-identity oracles | SYS10-P1, GWAC, MSID-P, MSID-S, SWAC, JSID, JCST, FX, HBANK, HPOS, HCHK, TX16A, TX16B, TX16-OP, N1; before/after durable identity |
| Mandatory local tests | Hydration fail-closed; no silent mutation on invalid snapshot |
| Mandatory server/HTTP tests | Disposable PB snapshot parity for the same workspace |
| Actual device evidence requirements | Independent actual Android and Windows devices; persisted stores; recorded SHA/build/device/data/server identities |
| Deferred commercial/release evidence | Production device matrix |
| Inter-package dependencies | E3-A/B/C/D contracts must already hold on the witnessed clients |
| Conditions preventing acceptance | Windows omitted; in-memory or widget/HTTP-only evidence labeled SYS-10 PASS; client-to-client equality without independent expected numbers; unexecuted evidence treated as complete |

---

## 11. Mandatory dependency and closure matrix (E3-S6a)

Recommended non-circular graph (proposal only; not authorized):

```
Accepted E1/E2 + independent E3 scope review
        |
        v
Owner policy selections required for the chosen foundation
        |
        v
Independent scope acceptance of E3-F0 (Proposal A)
        |
        v
Explicit owner engineering authorization of E3-F0 only
        |
        v
E3-F0 intermediate evidence → independent E3-F0 implementation acceptance
  (oracles §6 A–E; pending K/P/F survive switch/logout/expiry/revoke)
        |
        v
E3-A START (A-only authorization; no silent B/C)
        → E3-A intermediate evidence → independent E3-A acceptance
        |
        v
E3-B START → intermediate evidence → independent E3-B acceptance
        |
        v
E3-C START → intermediate evidence → independent E3-C acceptance
        |
        v
E3-D START → live 0→1→1 with owner-password reauth → independent E3-D acceptance
        |
        v
E3-E START → Android AND Windows AND canonical server vs §8 oracles
        → independent E3-E acceptance
        |
        v
Independent full E3 closure review
        |
        v
Later product / E4 / E5 / GATE-06 / release gates
```

| Package or foundation | Prerequisites to START | Intermediate evidence | Prerequisites to CLOSE | Mandatory owner decisions | Required independent review | Evidence blocking full E3 | Evidence legitimately deferred to product/release |
| --- | --- | --- | --- | --- | --- | --- | --- |
| E3 residual scope (this document) | Reviewed docs tip `70948ee…`; review `6575994578` | Docs-only residual correction | Independent closure review of this corrected design/scope | None selected here | Independent scope/closure review | Unaccepted residual scope | None |
| E3-F0 shared foundation (Proposal A; unapproved) | Independent E3-F0 scope acceptance; applicable D1/D2/D7 selections; explicit E3-F0 engineering authorization; exact source/requirement boundary | Durability oracles A–E on disposable lab; restart/reopen identity | Independent E3-F0 implementation acceptance; no destructive reachable transition remaining | D1, D2, D7 if claimed; D9 if live drain used | Independent F0 scope review and independent F0 implementation review | Unaccepted or unimplemented F0; SKIP/NOT EXECUTED durability oracles | Production soak |
| E3-A | Independently accepted E3-F0; A-only authorization; applicable D1–D5/D10/D11 | Session/offline/biometric distinction tests; dual-proof linking negatives; lab OTP recorded as lab | Independent E3-A acceptance; pending data not wiped; biometric not treated as server authority | D1–D5, D10, D11 | Independent A implementation review | Unaccepted A; lab stub labeled SMS; biometric E2E if claimed and unexecuted | Production SMS; GATE-06 visual login |
| E3-B | Independently accepted F0 and A; B-only authorization | Cross-workspace negatives; 404 hydrate; settings only if authorized | Independent E3-B acceptance; switch does not erase pending; PRD-10 preserved | D6 SYS-17 remains DECISION; D12 if shared settings claimed | Independent B implementation review | Unaccepted B; SYS-17 assumed approved | SYS-17 product matrix until owner decision |
| E3-C | Independently accepted F0, A and B; C-only authorization | Lost-ack/idempotency; remap; snapshot freeze; restart | Independent E3-C acceptance; stale ack/snapshot rejected; SKIP not labeled PASS | D7 if disposal offered; D9 for live drain | Independent C implementation review | Unaccepted C; live drain SKIP if claimed | Production drain soak |
| E3-D | Independently accepted A and C; D-only authorization | v11 roundtrip; fail-closed restore negatives | Live 0→1→1 independent persisted restore with real **owner password** reauth; SKIP cannot close | D3 owner password; D9; D13 remains separately gated | Independent D implementation review | Live drain SKIP; OTP/biometric substituted for owner password; phone-only restore claimed without password contract | Production cutover/rollback |
| E3-E | Independently accepted A/B/C/D holding on witnessed clients; E-only authorization | Hydration fail-closed; snapshot parity | Android **and** Windows **and** canonical server match §8 independent oracles | D8 scheduling only; cannot remove Windows | Independent E implementation review | Unexecuted Android or Windows oracles; client-equality without independent numbers | Production device matrix |
| Full E3 | Independently accepted F0 (if Proposal A) and A–E | Package evidence preserved | Independent full E3 closure review | All remaining blocking owner decisions recorded | Independent full E3 review | Any mandatory SKIP/BLOCKED/NOT EXECUTED gate | Product acceptance; E4/E5; GATE-06; release |

Evidence class labels:

| Criterion example | Bounded interim DEV evidence | Mandatory subpackage closure evidence | Mandatory full E3 evidence | Deferred commercial/release evidence |
| --- | --- | --- | --- | --- |
| SYS-12 restore | Codec roundtrip; mocked widget; server password check | Live 0→1→1 independent persisted restore with owner-password reauth | Same live oracle independently accepted | Production restore/cutover |
| SYS-10 parity | HTTP/lab package witnesses already accepted in E1/E2 | Current Android and Windows plus canonical server matching §8 | Same both-platform independent oracles | Production device matrix |
| S3 durability | Unit persistence of `K`/`P`/`F` | Oracles A–E independently accepted on F0 or equivalent authorized foundation | Same durability holding on witnessed clients | Production multi-device soak |
| SYS-16 auth | Lab OTP; widget biometric | Distinct session/offline/unlock; dual proof; device biometric if claimed | Independently accepted A holding | Production SMS |
| SYS-17 | None that invents a matrix | Not inferred | Remains DECISION unless later owner-approved | Product role matrix |

Cross-package closure condition (E3-S3), preserved: E3-A, E3-B and E3-C cannot close while workspace switch, logout, expiry, or revoke silently deletes or reassigns pending operations. Under the recommended sequence that condition is closed first by independently accepted E3-F0, then preserved as a regression gate for A/B/C. E3-A is not accepted while that condition is open.

No package, foundation, or joint authorization automatically authorizes the next package, full E3, product acceptance, E4, E5, or release.

---

## 12. Requirement coverage matrix (this documentation correction)

| ID | Register InitialStatus | Current coverage note | This correction |
| --- | --- | --- | --- |
| SYS-09 | PARTIAL | Reject/conflict/degraded handling incomplete | Remains PARTIAL; E3-C proposed |
| SYS-10 | BASELINE | Historical soak only; current Android/Windows matrix not claimed | Remains BASELINE; E3-E must keep original exact-parity Android+Windows text; each device and canonical server must match independent numeric oracles |
| SYS-11 | BASELINE | Partial v11 suite | Remains BASELINE; complete roundtrip + secret scrub not closed |
| SYS-12 | BASELINE | Live SKIP remaining; SKIP ≠ PASS | Remains BASELINE; full closure requires live 0→1→1 with real owner **password** reauth; OTP is not interchangeable proof; phone-only restore remains blocked if the password contract cannot be satisfied |
| SYS-13 | PARTIAL | Workspace membership exists; current 404/role matrix open | Remains PARTIAL; E3-B proposed |
| SYS-14 | PARTIAL | Encryption/lab segregation incomplete | Remains PARTIAL; E3-D/E proposed |
| SYS-15 | PARTIAL | Lineage tests exist; cutover/rollback product proof open | Remains PARTIAL; E3-D proposed |
| SYS-16 | PARTIAL | OTP/email fallback exist; production SMS and current E3 proof open | Remains PARTIAL; E3-A proposed |
| UX-16 | DESIGN | Login/OTP/workspace/onboarding; biometric E2E and 404 open | Remains DESIGN; E3-A/B proposed |
| SYS-01/02/03/04/05/06/07/08 | BASELINE | Accepted E1/E2 durability/parity contracts | Preserved; E3 must not reopen accounting packages |
| SYS-17 | DECISION | Permission matrix open | Unchanged DECISION; not approved here |
| UX-17 / UX-18 | DESIGN | Settings/backup and pending/rejected states | Remains DESIGN |
| PRD-03/04/08/09/10/11 | BASELINE/PARTIAL/DESIGN | One ledger; six industries; shared settings missing; PRD-10 historical disabled asset | Product IDs unchanged |
| MIX-01 | DESIGN | Mixed workspace | Unchanged |
| GATE-03/04/05/07/08 | PARTIAL/PLANNED | Evidence honesty and later delivery gates | Unchanged; GATE-06 OPEN |
| TX-14/15/16/17/18 | PLANNED | Accepted bounded DEV packages do not complete product IDs | Unchanged PLANNED |
| FX-04 / ACC-20/21 | DECISION | Policy open | Unchanged DECISION |
| C4-D6/D7/D8 | UNRESOLVED | Not E3 policy | Unchanged |

No product-status upgrade is made from this documentation package. InitialStatus values remain unchanged.

---

## 13. Preserved unresolved matters

- C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.
- FX-04 — DECISION.
- ACC-20 / ACC-21 — DECISION.
- SYS-17 — DECISION.
- GATE-06 — OPEN.
- E1-C5 follow-up: fulfilment `at` vs event `effectiveAt` — still open; not authorized here.
- Live v11 backup drain SKIP — not PASS. NOT EXECUTED in this mission.
- Device QA and Production for E2-TX-16 — NOT EXECUTED.
- E3 engineering tests, actual device tests, live backup drain, and production — NOT EXECUTED.
- E4, E5, D and R remain later roadmap stages.
- ECC — FALLBACK.

---

## 14. STOP

**STOP: E1/E2 — ACCEPTED IN THEIR EXISTING BOUNDED DEV SCOPES.**  
**STOP: E2-TX-16 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E3 DESIGN/SCOPE — ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.**  
**STOP: PROPOSAL A — OWNER SELECTED.**  
**STOP: E3-F0 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: SYS-17 — DECISION.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Historical review `6575732042` remains **NOT ACCEPTED YET** for snapshot `defba49312b2a26cdc8ef7b29a94ee3f479f1e2a` / blob `2a334f78bc44672b290659029c5b15f7ce7b9da8`. Historical review `6575994578` remains **NOT ACCEPTED YET** for snapshot `70948ee6466c9e26cd76a5330c161e7405eca383` / blob `251bbe2b5a16f9ae16ab4e3348a7373277a3e404`. Independent acceptance `6576447458` accepts this umbrella design/scope only.

Next permitted action: independent review of the exact proposed E3-F0 design/scope. Do not start F0 or E3-A–E engineering without independent F0 scope acceptance, explicit applicable owner policy decisions, and explicit engineering authorization. Do not merge. Do not claim production readiness. Do not self-accept.
