# E3 — Infrastructure, Security and Data Durability Proposed Design and Implementation Scope

**Package status:** **E3 — CORRECTED DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**Engineering status:** **E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**Date:** 2026-12-31  
**Correction:** This document is the consolidated docs-only correction of E3-S1 through E3-S6 after independent review [`6575732042`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575732042). Review `6575732042` remains **NOT ACCEPTED YET** for its original snapshot: reviewed docs tip `defba49312b2a26cdc8ef7b29a94ee3f479f1e2a`, original scope blob `2a334f78bc44672b290659029c5b15f7ce7b9da8`. This correction is **not** independent scope acceptance, **not** owner policy approval, **not** owner authorization to implement E3, **not** product acceptance, and **not** a merge/production authorization.  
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

No recommendation in this document is owner-approved. Independent review and explicit owner authorization are required before any E3 engineering.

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

This is an explicit **cross-package E3-A/B/C dependency and closure condition**. E3-A, E3-B, or E3-C cannot close while switch/logout/expiry/revoke still silently deletes or reassigns pending operations.

Any new manual discard, reassignment, administrative recovery, or irreversible disposal policy requires **separate explicit owner authorization** (E3-D7). This correction does not authorize disposal.

---

## 7. Corrected E3-S4 contract — SYS-11 / SYS-12 backup and restore

Preserve the accepted v11 contract and explicitly limited v10 compatibility.

Mandatory independent actual live backup recovery and drain oracle (NOT EXECUTED in this mission; not PASS):

1. Authorized source has one valid pending operation with idempotency key `K` and fingerprint `F`.
2. Export a complete v11 backup.
3. Restore into an independent persisted destination (file-backed store, not a second in-memory database).
4. Prove real owner reauthentication through the product path. A nonempty confirmation secret, a mocked UI callback, or an in-memory demonstration does **not** independently prove authoritative owner reauthentication.
5. Before drain: remote effect count for `K` = **0**.
6. After first drain: remote effect count for `K` = **1**.
7. After repeated drain/replay: remote effect count for `K` = **1**.
8. Verify exact financial identity and exact outbox identity (`K`, payload, fingerprint, status).
9. Verify restart/reopen durability of the restored destination.
10. No partial or duplicate financial effect.

Require the actual authorized disposable PocketBase path and independent persistent stores.

Fail-closed oracles:

- Wrong owner.
- Missing or expired reauthentication.
- Wrong workspace.
- Tampered backup.
- Incomplete accounting data.
- Invalid or missing encryption material.
- Crash during restore.
- Failure before durable commit.
- Secret leakage (raw credentials, tokens, encryption keys, or raw OTPs must never be requested, exposed, committed, or printed).

Absence of authorized lab credentials means **SKIP / BLOCKED / NOT EXECUTED**, never PASS. Do not access production.

**Closure consequence:** full SYS-12 and full E3-D acceptance require the live 0→1→1 independent restore/drain oracle with real owner reauthentication. Narrower interim DEV evidence (codec roundtrip, mocked owner-auth widget, server restore password check) may be recorded honestly but **does not close SYS-12 or E3-D**. Current live drain SKIP remains SKIP.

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

Independent numeric oracles, written from accepted contracts rather than future implementation output (NOT EXECUTED; not PASS):

| Oracle ID | Source of independent numbers | Expected values after the stated operation |
| --- | --- | --- |
| SYS10-P1 | AUTH modes §3 / PRD-02 example | Person opening AR **100000000** toman; collection **40000000** toman; remaining AR confirmed **60000000**; remaining AR operational **60000000**; new revenue from the collection **0** |
| SYS10-G1 | Accepted gold trade fixture used by later live-drain inputs, independent of test outcome | Sell gold fineness **875**, quantity **1.000**, consideration **1000** toman. After fulfilment: cashbox **+1000** toman; owned gold quantity **−1.000** g at fineness 875. WAC/SID carrying amounts equal on both devices. Managerial profit equal on both devices |
| SYS10-FX1 | Accepted E2-D same-identity FX posting | Per-asset FX quantities, Toman consideration, and person subledger equal on both devices; no silent identity conversion |
| SYS10-H1 | Accepted E2-H Toman bank/POS/check | Bank/cash/POS/check balances and receipt lineage equal; unsettled POS/check is not counted as settled cash |
| SYS10-TX16 | Accepted E2-TX-16 mixed receipt | Native FX identity preserved; Toman AR remaining equals opening AR minus allocated Toman equivalent; no implicit netting |
| SYS10-N1 | Registry SYS-10 | Equal record counts with unequal remaining balance, carrying, revenue, COGS, profit, person, or receipt amounts **FAIL** |

Cover applicable: opening and remaining balances; per-asset quantities; WAC and SID carrying amounts; revenue and COGS; managerial profit; AR/AP and person subledger; receipt and fulfilment lineage; cash, gold, FX and other accepted assets; owned versus custody inventory; confirmed versus operational state; historical cutoff; replay and lost acknowledgement; offline/reconnect and restart; revoked or unauthorized context; 404 and invalid hydration; no silent financial mutation.

For each future evidence run, require:

- exact engineering SHA;
- build identity;
- device/OS identity;
- independent persisted data identity;
- disposable server identity;
- expected numeric oracle;
- observed values from **both** devices;
- before/after durable identity where applicable.

Device scheduling and Windows priority may remain owner decisions (E3-D8). Neither platform may be silently removed from SYS-10. Unexecuted mandatory evidence retains its blocker.

---

## 9. Dependencies and overlaps with E1 / E2

- E1-C5 accepted parity, residual integrity, and the still-open fulfilment `at` vs event `effectiveAt` follow-up remain preserved. E1-C5 accepted HEAD `7e68311653c24545f5bea643696b6a63f45f71e7` is DEV only, not E3 runtime acceptance. E3 may witness that follow-up only if later independently scoped and authorized; it is not authorized here.
- Accepted E2-A through E2-H and E2-TX-14/15/16 remain the accounting contracts E3 must not reopen. E2-A accepted HEAD `932c8d3484b6e697179c4a04b01a86a583cdc0e0` is DEV only.
- E2-A left shared PocketBase industry settings for E3 and must preserve PRD-10 historical disabled-asset visibility.
- E2 recovery, remap, H2, lost-ack, rollback and production pull contracts remain regression oracles for later E3 work.
- E4 owns Simple/Professional, dashboard persistence, onboarding completeness, and product UI states. Professional mode is not a security role. E3 may expose real auth/sync/backup states; it does not close E4 or GATE-06.
- E5 remains the later comprehensive engineering-acceptance gate.

---

## 10. Proposed bounded E3 subpackages (preserved A–E decomposition)

Sequence is dependency-driven: session and membership first, then shared settings, then sync/recovery, then backup/durability, then device evidence. No subpackage is authorized by this proposal.

Acceptance gates that apply to every subpackage, in order, with no automatic next step:

1. Independent design/scope acceptance.
2. Explicit owner policy approval where a listed decision is required.
3. Explicit owner engineering authorization.
4. Independent implementation acceptance.
5. Full E3 closure.
6. Product acceptance.
7. E4/E5 and release gates.

PASS / FAIL / SKIP / NOT EXECUTED / BLOCKED must be recorded against the required harness. SKIP and NOT EXECUTED are never PASS. Aggregate CI or self-review cannot accept a subpackage.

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
| Inter-package dependencies | E3-S3 pending-data preservation; E3-B membership refresh before hydrate/drain |
| Conditions preventing acceptance | Unapproved duration policy treated as default; lab stub as SMS; pending data wiped on logout/expiry; self-acceptance |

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
| Inter-package dependencies | E3-A session validity; E3-S3 durable pending ownership |
| Conditions preventing acceptance | SYS-17 assumed approved; switch `clearAll` remaining; 404 claimed closed without evidence |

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
| Inter-package dependencies | E3-A authorization before drain; E3-B workspace isolation; E3-S3 closure condition |
| Conditions preventing acceptance | `clearAll` on switch remaining; stale ack mutating new workspace; SKIP labeled PASS |

### E3-D — Backup v11, encryption, restore and migration durability

| Field | Content |
| --- | --- |
| Requirement IDs | SYS-06, SYS-11, SYS-12, SYS-14, SYS-15, UX-17 |
| Existing accepted contract | v11 codec; limited v10 compatibility; transactional restore lineage; encryption ADR Option A; SYS-12 reauth and live 0→1→1 |
| Current source behavior | Local restore accepts nonempty secret; UI test mocks confirmPassword; live drain uses in-memory SQLite and SKIP without lab creds; server restore validates password |
| Material gap | Real owner reauth on the product path; independent persisted destination; live 0→1→1 not executed; crash/cutover product proof |
| Proposed bounded DEV scope | v11 roundtrip; real restore reauth; independent persisted restore and drain; encryption boundaries; crash recovery; honest SKIP handling |
| Explicit exclusions | Production restore; editing applied migrations; committing DB files or secrets; treating historical APK QA as current acceptance |
| Owner decisions required | E3-D9 lab credentials; E3-D13 production cutover remains separately gated |
| Positive acceptance oracles | Mandatory 10-step live oracle in §7 |
| Negative acceptance oracles | §7 fail-closed list |
| Numerical and durable-identity oracles | Remote effect 0 then 1 then 1; exact financial and outbox identity; restart/reopen same identity |
| Mandatory local tests | v11 complete roundtrip; incomplete accounting refused; tamper; missing key; nonempty secret is not by itself authoritative reauth |
| Mandatory server/HTTP tests | Restore password/membership/workspace; CAS receipt idempotency; migration lineage |
| Actual device evidence requirements | Later authorized device restore; live drain on disposable PB with independent persisted stores |
| Deferred commercial/release evidence | Production cutover/rollback |
| Inter-package dependencies | E3-C pending identity in backup; E3-A real reauth |
| Conditions preventing acceptance | Live drain SKIP; mocked UI as reauth proof; in-memory destination; secret leakage |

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
| Positive acceptance oracles | Both devices report the SYS10-* numeric oracles after sync against the same disposable PB |
| Negative acceptance oracles | 404 workspace; truncated snapshot; stale session hydrate; cross-device conflict overwrite; count-only comparison |
| Numerical and durable-identity oracles | SYS10-P1, G1, FX1, H1, TX16, N1; before/after durable identity |
| Mandatory local tests | Hydration fail-closed; no silent mutation on invalid snapshot |
| Mandatory server/HTTP tests | Disposable PB snapshot parity for the same workspace |
| Actual device evidence requirements | Independent actual Android and Windows devices; persisted stores; recorded SHA/build/device/data/server identities |
| Deferred commercial/release evidence | Production device matrix |
| Inter-package dependencies | E3-A/B/C/D contracts must already hold on the witnessed clients |
| Conditions preventing acceptance | Windows omitted; in-memory or widget/HTTP-only evidence labeled SYS-10 PASS; unexecuted evidence treated as complete |

---

## 11. Mandatory dependency and closure matrix

| Package | Depends on | Blocks | Mandatory vs deferred evidence | Full E3 closure requires |
| --- | --- | --- | --- | --- |
| E3-A | Accepted E1/E2; AUTH/P6 contracts; E3-D1–D5/D10/D11 if engineering later authorized | E3-B membership use; E3-C authorized drain | Lab OTP ≠ SMS; biometric E2E mandatory for SYS-16 device claim; production SMS may be owner-placed but cannot be silently deferred if claimed | Session/offline/biometric distinction implemented and independently accepted; linking dual proof; pending data not wiped |
| E3-B | E3-A valid session/membership refresh | E3-C drain isolation; E3-E hydrate | 404 and unauthorized hydrate mandatory; SYS-17 remains DECISION and is not inferred | Cross-workspace deny; switch does not erase pending; shared settings only if authorized; PRD-10 preserved |
| E3-C | E3-A/B authorization and isolation; E3-S3 | E3-D backup of pending identity; E3-E reconnect parity | Lost-ack/idempotency mandatory; live drain SKIP remains unless executed | Durable ownership; A–E oracles; stale ack/snapshot rejected |
| E3-D | E3-A real reauth; E3-C pending identity in v11 | SYS-12 / E3-D full acceptance | Live 0→1→1 with independent persisted restore is **mandatory** for SYS-12 and full E3-D; codec/widget tests are interim only | Live oracle executed and independently accepted; SKIP cannot close |
| E3-E | E3-A/B/C/D holding on witnessed clients | Full E3 closure | SYS-10 Android **and** Windows actual-device evidence mandatory; historical soak deferred as historical only | Both platforms; exact numeric oracles; unexecuted evidence retains blocker |

Cross-package closure condition (E3-S3): E3-A, E3-B and E3-C cannot close while workspace switch, logout, expiry, or revoke silently deletes or reassigns pending operations.

No package automatically authorizes the next package, full E3, product acceptance, E4, E5, or release.

---

## 12. Requirement coverage matrix (this documentation correction)

| ID | Register InitialStatus | Current coverage note | This correction |
| --- | --- | --- | --- |
| SYS-09 | PARTIAL | Reject/conflict/degraded handling incomplete | Remains PARTIAL; E3-C proposed |
| SYS-10 | BASELINE | Historical soak only; current Android/Windows matrix not claimed | Remains BASELINE; E3-E must keep original exact-parity Android+Windows text |
| SYS-11 | BASELINE | Partial v11 suite | Remains BASELINE; complete roundtrip + secret scrub not closed |
| SYS-12 | BASELINE | Live SKIP remaining; SKIP ≠ PASS | Remains BASELINE; full closure requires live 0→1→1 with real owner reauth |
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
**STOP: E3 — CORRECTED DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: SYS-17 — DECISION.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Historical review `6575732042` remains **NOT ACCEPTED YET** for snapshot `defba49312b2a26cdc8ef7b29a94ee3f479f1e2a` / blob `2a334f78bc44672b290659029c5b15f7ce7b9da8`.

Next permitted action: independent review of this corrected E3 design/scope. Do not start E3 engineering without independent scope review and explicit owner authorization. Do not merge. Do not claim production readiness. Do not self-accept.
