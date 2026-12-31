# E3-S1 through E3-S6 — Consolidated correction matrix

**Status:** Documentation-only correction after independent review [`6575732042`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575732042). Review `6575732042` remains **NOT ACCEPTED YET** for original docs tip `defba49312b2a26cdc8ef7b29a94ee3f479f1e2a` / scope blob `2a334f78bc44672b290659029c5b15f7ce7b9da8`. This matrix is **not** independent acceptance.  
**Date:** 2026-12-31  
**Corrected scope:** `docs/stabilization/E3-INFRASTRUCTURE-SECURITY-DURABILITY-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-31.md`  
**Owner decisions (unapproved):** `docs/stabilization/E3-OWNER-DECISION-PACKAGE-2026-12-31.md`  
**Accepted engineering baseline:** `3044125bd6c31baec608a4ec5b8c9a42fff205f6` / tree `a566f99d4a9c7fc96844a2b8c6ebf1045f200181`  
**Registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`  
**This mission:** E3 implementation tests, actual device tests, live backup drain, and production — **NOT EXECUTED**. Proposed oracles are not PASS.

---

## E3-S1 — Session, offline authorization, biometric unlock

| Field | Record |
| --- | --- |
| Independent review requirement | Distinguish authoritative server session, bounded offline authorization, and local biometric unlock. Specify binding, expiry, logout, first install, biometric change, outage vs 401/403, clock rollback, revoke at reconnect, membership revalidation before hydrate/drain, and pending-data protection. OS unlock must not create or extend server authority. Do not invent session/offline/reauth durations |
| Actual source file and function | `lib/features/auth/zar_pocketbase_auth_service.dart` `restoreSession` 41–69, `_hydrateOfflineUser` 71–74, `signOut` 292–295, `_clear` 309–315; `lib/features/auth/zar_biometric_unlock.dart` constructor `leaseTtl` 75, `hasValidLease` 194–209, `invalidate` 219–224; `lib/features/auth/zar_local_unlock_host.dart` `_bootstrap` 79–99 |
| Relevant source evidence | 401/403 clear session; non-401/403/transport keep token and emit cached user. Biometric lease is workspace-bound UTC expiry, default 15 minutes, and is documented as not a network credential. Lease payload has no biometric-enrollment generation. `hasValidLease` uses local clock comparison |
| Governing requirement IDs | SYS-16, UX-16, SYS-13, SYS-14, UX-18, GATE-03 |
| Relevant accepted contract | AUTH modes: offline unlock only with valid cached authorization; remote revoke not knowable while disconnected; lock/reauth must not wipe outbox. P6 gate: local_auth is not server authorization; invalidate on logout/revocation/expiry/biometric enrollment change |
| Previous scope deficiency | Generic expiry/revoke criterion; biometric lease not separated from server session; offline authorization validity and reconnect ordering unspecified; durations not placed in an owner matrix |
| Corrected scope language | Five distinct authorities in corrected scope §4. Outage vs 401/403. Expired authorization denies hydrate/drain. First install requires authenticated session. Logout/revoke/enrollment-change/clock-rollback fail closed without wiping pending data. Durations are E3-D1/D2/D3, not approved |
| Expected independent oracle | Outage keeps cached material without fabricating login. 401/403 clears session and retains outbox. Expired offline authorization denies hydrate/drain and retains pending `K`/`P`/`F`. OS unlock without valid session/offline authorization cannot open books or mint a token. Clock rollback cannot revive expired authorization. Reconnect refreshes membership before drain |
| Required future execution environment | Disposable PocketBase; actual Android biometric E2E if later authorized; Windows Hello/manual fallback. NOT EXECUTED now |
| Remaining owner decisions | E3-D1, E3-D2, E3-D3, E3-D4 |
| Remaining limitations | Remote revoke cannot be discovered while fully disconnected. Current 15-minute lease is source behavior, not an approved offline duration |
| Closure dependency | E3-A cannot close without this distinction. E3-C drain requires membership revalidation. E3-S3 pending-data preservation is a cross-package closure condition |

---

## E3-S2 — Account identity and linking

| Field | Record |
| --- | --- |
| Independent review requirement | Distinguish identity lookup from proof of ownership. Specify dual-proof linking, canonical UID, workspace preservation, email verification/reset, normalize/collision, concurrent OTP/replay, wrong/expired proof, no silent link/merge. Lab stub is not real SMS |
| Actual source file and function | `server/pb_hooks/zar_otp.js` `zarOtpNormalizePhone` 18–32, `zarOtpFindUserByPhone` 275–309, `zarOtpVerify` 327–390; `server/pb_hooks/zar_otp_routes.pb.js` 3–38; `lib/features/auth/zar_pocketbase_auth_service.dart` `_resolveAuthIdentity` 99–130, `signUp` 161–190, `sendPasswordReset` 193–204, `verifyPhoneOtp` 233–289; `lib/features/auth/zar_auth_identity.dart` `zarNormalizePhoneDigits` 8–21; `server/tests/pocketbase_otp_auth_test.py` (stub OTP) |
| Relevant source evidence | Sequential lookup: `phone = 98…`, then local `09…`, then synthetic email. `matches.length > 1` fails one query; this is not cross-representation uniqueness. After successful OTP, missing user is created; found user with empty `phone` may receive `phone` without a second-identity proof |
| Governing requirement IDs | UX-16, SYS-16, SYS-13, SYS-14 |
| Relevant accepted contract | AUTH modes: phone-first OTP; email/password fallback; OTP and email for one identity only after proof of both and conflict check. SMS-OTP ADR: lab stub CI-only |
| Previous scope deficiency | “email fallback works / no duplicate account on phone normalize” did not require dual proof, conflict fail-closed, or lab-vs-SMS separation as acceptance oracles |
| Corrected scope language | Corrected scope §5. Lookup match is not ownership of both identities. No silent attachment, merger, or reassignment. Lab stub never counts as SMS. SMS provider unchanged. Production unauthorized |
| Expected independent oracle | Same canonical user ID after `0912…` and `98912…`. Wrong/expired/replayed OTP rejected. Lookup without second-identity proof does not link. Collision creates no account. Stub success recorded as lab only |
| Required future execution environment | Disposable PocketBase OTP tests; email lab path; real SMS only if later witnessed and never in this documentation mission. NOT EXECUTED now |
| Remaining owner decisions | E3-D5, E3-D10, E3-D11 |
| Remaining limitations | Production SMS not accessed. Current attach-empty-phone behavior is recorded as source, not accepted linking policy |
| Closure dependency | E3-A linking/recovery claims. SYS-16 product/release remains open without real SMS if claimed |

---

## E3-S3 — Durable pending operations across transitions

| Field | Record |
| --- | --- |
| Independent review requirement | Record `clearAll` on workspace remount. Shared queue is not workspace-tagged. Switch must not erase unsettled operations. Specify durable ownership, isolation, payload/fingerprint preservation, no deletion on expiry/revoke/switch, no cross-workspace drain, stale ack/snapshot rejection, legacy fail-closed retention. Compare exact identity, not counts. Cross-package E3-A/B/C closure guard. Disposal requires owner authorization |
| Actual source file and function | `lib/features/auth/zar_cloud_shell.dart` `_remountActiveWorkspace` 63–75; `lib/data/local/zar_sync_outbox.dart` `enqueue` 17–44, `pending` 46–51, `clearAll` 85–88; `lib/data/local/zar_local_database.dart` `ZarSyncOutboxEntries` 211–226; `lib/data/pocketbase/zar_cloud_offline_repository.dart` `loadCompleteSnapshot` 238–256, `drainOutbox` 441+, fingerprint/workspace mismatch 703–714; `ZarPocketBaseWorkspaceBootstrapper.resolveFor` 299–338; `ZarPocketBaseAuthService._clear` 309–315 |
| Relevant source evidence | `_remountActiveWorkspace` writes the new pin, then `ZarSyncOutbox(...).clearAll()`. Comment: shared Drift outbox is not workspace-tagged. `clearAll` deletes pending and parked rows. Table has no workspace/account column. Logout currently clears pin/token, not the outbox. Revoke path drops pin and bootstraps a personal workspace |
| Governing requirement IDs | SYS-04, SYS-07, SYS-09, SYS-13, UX-16, UX-18, GATE-03 |
| Relevant accepted contract | Offline outbox ADR: outbox is a durable log of unconfirmed commands. AUTH/P6: lock/logout must not wipe outbox. Accepted E2 idempotency/remap/lost-ack |
| Previous scope deficiency | E3-A/C said restart preserves session/outbox but did not record current `clearAll` on switch as a material durability boundary or make it a closure condition |
| Corrected scope language | Corrected scope §6 oracles A–E. No silent deletion on switch/expiry/revoke/logout. No cross-workspace visibility or replay. Stale ack cannot mutate the new context. Ambiguous legacy rows retained fail-closed. Disposal is E3-D7, not authorized |
| Expected independent oracle | A: after A→B switch, `K`/`P`/`F` remain in A and are inaccessible from B. B: revoke denies drain and preserves `K`. C: reauth original context replays once then still once. D: late ack after switch cannot mutate B. E: logout/restart/expiry cause no silent loss or reassignment. Compare financial identity and full queue identity |
| Required future execution environment | Local persisted stores plus disposable PB after later authorized engineering. NOT EXECUTED now |
| Remaining owner decisions | E3-D7 |
| Remaining limitations | Current source still deletes on switch; this correction does not change runtime. Engineering is not authorized |
| Closure dependency | Explicit E3-A/B/C dependency and closure condition. E3-D backup of pending identity and E3-E reconnect parity also depend on it |

---

## E3-S4 — SYS-11 / SYS-12 backup and restore

| Field | Record |
| --- | --- |
| Independent review requirement | Preserve v11 and limited v10. Require independent actual live restore/drain 0→1→1 with real owner reauth. Nonempty secret, mocked UI, or in-memory demonstration is not authoritative reauth. Fail-closed negatives. Missing credentials = SKIP/BLOCKED/NOT EXECUTED, never PASS. Define SYS-12 and full E3-D closure consequence. No production. No secrets printed |
| Actual source file and function | `lib/application/zar_backup_manager.dart` restore 198–230, comment 89; `test/zar_backup_v11_owner_auth_test.dart` 50–85 and widget 87–157; `test/zar_backup_v11_live_drain_test.dart` 26–69 SKIP, 75/147 `openUnifiedMemory`, 171–174 confirmationSecret, 208–226 0→1→1; `server/pb_hooks/zar_restore.js` `zarRestoreAuthorize` 304–315, restore password 1431–1437 |
| Relevant source evidence | Local restore checks nonempty `confirmationSecret` only. Owner-auth widget test mocks `confirmPassword`. Live drain SKIP without lab email/password; uses in-memory SQLite; passes lab password as confirmation secret. Server restore validates password. Live 0→1→1 has not passed as E3 closure on the accepted baseline. SKIP remains SKIP |
| Governing requirement IDs | SYS-11, SYS-12, SYS-14, SYS-15, UX-17, SYS-06 |
| Relevant accepted contract | v11 complete roundtrip and secret scrub; SYS-12 owner password reauth even for v11 and independent live drain 0→1→1; transactional restore lineage top `1793604800_transactional_restore.js`; limited v10 compatibility |
| Previous scope deficiency | Live drain remained SKIP until executed, without binding the 10-step live oracle, independent persisted destination, or real owner reauth as a hard SYS-12/E3-D completion gate |
| Corrected scope language | Corrected scope §7. Independent persisted destination. Real owner reauth. 0 then 1 then 1. Exact financial and outbox identity. Restart/reopen. Fail-closed negatives. Narrower interim DEV evidence does not close SYS-12 or E3-D |
| Expected independent oracle | Source pending `K`; v11 export; restore to independent persisted destination after real owner reauth; remote effect 0 before drain, 1 after first drain, 1 after repeated drain; restart preserves identity; wrong owner/tamper/wrong workspace/missing key fail closed with no partial effect |
| Required future execution environment | Authorized disposable PocketBase; independent persisted client stores; lab credentials outside git. NOT EXECUTED now. Production not accessed |
| Remaining owner decisions | E3-D3, E3-D9, E3-D13 |
| Remaining limitations | Live drain remains SKIP/NOT EXECUTED. Credentials must never be requested, exposed, committed, or printed |
| Closure dependency | Full SYS-12 and full E3-D require the live oracle. Codec/widget/in-memory evidence cannot close them |

---

## E3-S5 — Actual two-device financial parity

| Field | Record |
| --- | --- |
| Independent review requirement | Preserve original SYS-10: actual PB plus independent Android and Windows devices and equal balance, carrying, revenue/COGS/profit/person/receipt, not counts. Do not leave Windows optional. Widget/simulator/HTTP-only/historical soak cannot satisfy SYS-10 |
| Actual source file and function | Registry `docs/product/TITAN-GOLD-REQUIREMENTS.csv` SYS-10 acceptance text. Coverage CSV SYS-10 row. Historical soak evidence is not current acceptance. Original E3-E positive oracle allowed “Windows hydrate if later authorized” |
| Relevant source evidence | Current Device QA for E2-TX-16 is NOT EXECUTED. Windows matrix incomplete. Historical MULTI-DEVICE soak 2026-11-27 is not current E3 acceptance |
| Governing requirement IDs | SYS-10, SYS-02, SYS-03, SYS-14, UX-07, GATE-03, GATE-08 |
| Relevant accepted contract | SYS-10 InitialStatus BASELINE; exact financial parity against actual PB; accepted E1-C5/E2 numeric contracts remain the source of independent numbers |
| Previous scope deficiency | E3-E said two clients agree on exact balances and left Windows priority/evidence ambiguous |
| Corrected scope language | Corrected scope §8. Independent persisted stores; same disposable PB workspace; SYS10-P1/G1/FX1/H1/TX16/N1 numeric oracles; both platforms mandatory; scheduling may be owner-decided; unexecuted evidence retains blocker |
| Expected independent oracle | SYS10-P1: remaining AR 60000000 confirmed and operational; revenue from collection 0. SYS10-G1: cash +1000; gold −1.000 g at 875; equal WAC/SID and managerial profit. SYS10-N1: count equality with unequal financial amounts FAIL. Both devices must report the same observed values |
| Required future execution environment | Actual Android and Windows devices; independent persisted stores; same authorized disposable PB; exact engineering SHA/build/device/data/server identities. NOT EXECUTED now |
| Remaining owner decisions | E3-D8 scheduling/priority only |
| Remaining limitations | Neither platform may be silently removed. Historical soak is not current acceptance |
| Closure dependency | E3-E and SYS-10 cannot close without both platforms and exact numeric oracles. Full E3 closure depends on E3-E |

---

## E3-S6 — Dependency, decision and closure gates

| Field | Record |
| --- | --- |
| Independent review requirement | For A–E, bind each criterion to registry ID, source/contract, independent expected result, required harness, and PASS/FAIL/SKIP/NOT EXECUTED/BLOCKED consequence. Distinguish bounded DEV vs full E3/product/release. Proposals only for SYS-17, shared settings, SMS, offline onboarding, expiry/reauth, credentials/devices. Carry E1-C5 fulfilment timestamp follow-up and GATE-06. No aggregate acceptance by CI or self-review |
| Actual source file and function | Original E3 scope §5–§8; registry; AUTH/P6; accepted E1-C5 HEAD `7e68311653c24545f5bea643696b6a63f45f71e7`; accepted E2-A HEAD `932c8d3484b6e697179c4a04b01a86a583cdc0e0`; coverage/blockers |
| Relevant source evidence | Original scope named boundaries but did not bind mandatory vs deferred evidence to acceptance verdicts or provide a full owner-decision matrix with IDs, options, recommendations, oracles, and blocking |
| Governing requirement IDs | SYS-09/10/13/14/15/16/17, UX-16/17/18, PRD-08/09/10, MIX-01, GATE-03/04/05/06/07/08, plus preserved E1/E2 IDs |
| Relevant accepted contract | E3-A–E3-E decomposition from the existing roadmap; accepted E1/E2 bounded DEV packages; one ledger/writer/reporting/sync contract |
| Previous scope deficiency | Acceptance consequences of SKIP/NOT EXECUTED not bound; owner decisions listed without full matrix; Professional mode / export / restricted reader / E2-A / PRD-10 / 404 / session / SMS / devices / E1-C5 follow-up not all explicitly gated |
| Corrected scope language | Corrected scope §10–§13 plus owner-decision package E3-D1–D13. Seven sequential gates. Dependency/closure matrix. SYS-17 remains DECISION. Professional mode is not a security role. E2-A preserved. PRD-10 historical visibility preserved. GATE-06 OPEN |
| Expected independent oracle | Each subpackage records mandatory harness and verdict. SKIP/NOT EXECUTED cannot accept. Owner decisions remain unapproved. No subpackage authorizes the next |
| Required future execution environment | Independent scope review of this correction first. Engineering, devices, live drain, and production remain unauthorized/unexecuted |
| Remaining owner decisions | E3-D1 through E3-D13; SYS-17; FX-04; ACC-20/21; C4-D6/D7/D8; GATE-06 |
| Remaining limitations | This correction prepares scope only. It does not accept scope, approve policy, or authorize engineering |
| Closure dependency | Independent design/scope acceptance, then explicit owner policy approval where required, then explicit owner engineering authorization, then independent implementation acceptance, then full E3 closure. Product acceptance and E4/E5/release remain later gates |

---

## Evidence honesty

| Item | Status in this documentation mission |
| --- | --- |
| E3 engineering tests | NOT EXECUTED |
| Actual Android/Windows device tests | NOT EXECUTED |
| Live v11 backup drain | NOT EXECUTED; historical SKIP remains not PASS |
| Production | NOT EXECUTED / not accessed |
| Proposed oracles | NOT EXECUTED; not PASS |
| Review 6575732042 on original snapshot | NOT ACCEPTED YET — preserved |

**STOP: E3 — CORRECTED DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**
