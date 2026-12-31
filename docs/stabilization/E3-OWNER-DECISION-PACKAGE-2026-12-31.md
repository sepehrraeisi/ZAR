# E3 — Owner Decision Package (proposals only)

**Status:** **NOT APPROVED**, except the separately recorded owner selection of Proposal A as the F0 path. Documentation of open owner decisions for accepted umbrella E3 design/scope.  
**Date:** 2026-12-31  
**Acceptance context:** Independent review [`6576447458`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6576447458) accepted the umbrella E3 design/scope on docs tip `615e6a578f40991bcf5d932826ade507800b8e0a` / this package blob at that snapshot `4ccfe6ae78d07ff7f9ed00d6683c7363d07e4c5e`. The owner then selected Proposal A. That selection is not approval of E3-D1…E3-D13. Historical review [`6575994578`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575994578) remains **NOT ACCEPTED YET** for corrected docs tip `70948ee6466c9e26cd76a5330c161e7405eca383` / scope blob `251bbe2b5a16f9ae16ab4e3348a7373277a3e404` / prior package blob `972498ad58d5130e37fa64705e3928f4b9384f71`. Historical review [`6575732042`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575732042) remains **NOT ACCEPTED YET** for original docs tip `defba49312b2a26cdc8ef7b29a94ee3f479f1e2a` / scope blob `2a334f78bc44672b290659029c5b15f7ce7b9da8`. This package does **not** approve detailed security policy, authorize E3 or F0 engineering, or accept F0 scope. F0-relevant decisions are restated in `docs/stabilization/E3F0-OWNER-DECISION-PACKAGE-2026-12-31.md` without superseding these identifiers.  
**Scope file:** `docs/stabilization/E3-INFRASTRUCTURE-SECURITY-DURABILITY-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-31.md`  
**Traceability:** `docs/stabilization/E3-S1-S6-CORRECTION-MATRIX-2026-12-31.md`  
**Registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**ECC:** FALLBACK.

No duration, grace period, reauthentication window, role matrix, disposal policy, SMS placement, or device schedule is selected by this document. Recommendations are engineering proposals only.

---

## Decision index

| ID | Topic | Blocks subpackage? | Blocks full E3 closure? |
| --- | --- | --- | --- |
| E3-D1 | Server session duration | Yes — E3-A if engineering later authorized | Yes if session lifetime claimed |
| E3-D2 | Offline authorization grace period | Yes — E3-A/C offline drain | Yes if offline write/drain claimed |
| E3-D3 | Sensitive-operation reauthentication window | Yes — E3-A/D restore/security | Yes for SYS-12 product claim |
| E3-D4 | Local-only onboarding without internet | No, if explicitly deferred | No, if recorded deferred and not claimed |
| E3-D5 | Real SMS evidence placement | Yes — E3-A production-SMS claim | Yes for SYS-16 product/release claim |
| E3-D6 | SYS-17 role/capability matrix | Yes — sensitive/export claims | Yes for SYS-13/SYS-17 product claim; SYS-17 remains DECISION |
| E3-D7 | Manual discard / reassignment / irreversible disposal of pending operations | Yes — E3-C if disposal is offered | Yes if any pending operation can be destroyed |
| E3-D8 | Device scheduling and Windows priority | Scheduling only; cannot remove Windows from SYS-10 | Yes — SYS-10 requires both platforms |
| E3-D9 | Lab credential availability | Yes — live drain / biometric lab paths | Yes for SYS-12 live 0→1→1 |
| E3-D10 | Identity linking after dual proof | Yes — E3-A linking | Yes if linking is offered |
| E3-D11 | Recovery when phone and email identities conflict | Yes — E3-A recovery | Yes if recovery is offered |
| E3-D12 | Shared industry-profile write authority | Yes — E3-B shared settings | Yes if shared settings claimed |
| E3-D13 | Production cutover/rollback | No for bounded DEV E3-D; separately gated | Yes for SYS-15 product/release claim |

---

## E3-D1 — Server session duration

- **Existing behavior (C):** `ZarPocketBaseAuthService.restoreSession` validates a persisted PocketBase token. 401/403 clear it. Non-401/403 and transport failures keep it. No Titan-owned session TTL is documented as an approved owner policy. PocketBase token lifetime is not treated here as an E3 owner selection.
- **Applicable requirements:** SYS-16, UX-16, SYS-13, SYS-14, GATE-03.
- **Options:** (A) Owner-defined absolute session lifetime with fail-closed expiry. (B) Rely only on server token lifetime already issued by PocketBase, with explicit documented behavior. (C) Defer a Titan session TTL until a later security review.
- **Recommended option (not approved):** B for a first bounded DEV slice, with C recorded if the owner requires a distinct Titan TTL. A requires an explicit duration this package does not invent.
- **Reason:** The AUTH contract requires expiry to be specified; inventing a duration here would be an unapproved policy.
- **Security and accounting consequences:** Too-long or unspecified lifetime increases stolen-token exposure. Expiry must not wipe pending financial operations.
- **Dependencies:** E3-D2, E3-D3, E3-S1, E3-S3.
- **Oracle:** After owner-selected expiry, hydrate/drain denied; pending `K`/`P`/`F` retained. This oracle is NOT EXECUTED.
- **Blocking:** Blocks E3-A engineering authorization until the owner selects an option. Blocks full E3 if session expiry is claimed without a selected policy.

## E3-D2 — Offline authorization grace period

- **Existing behavior (C):** Transport failure keeps the Keystore session and hydrates a cached user. Workspace pin may mount `startedOffline`. Biometric lease TTL in source is 15 minutes; that lease is local unlock, not offline authorization.
- **Applicable requirements:** UX-16, UX-18, SYS-09, SYS-16, SYS-13.
- **Options:** (A) No offline authorization beyond last successful online validation; writes denied while disconnected. (B) Bounded grace after last successful online membership validation, owner-specified. (C) Offline read-only with writes disabled until reconnect.
- **Recommended option (not approved):** B only after the owner states the grace bound; until then C is the conservative fail-closed proposal for a later engineering slice. A matches the offline-outbox ADR product intent poorly. No minute/hour value is proposed as approved.
- **Reason:** AUTH modes require cached-authorization limits to be specified in security review. Remote revoke cannot be discovered while disconnected.
- **Security and accounting consequences:** Grace allows disconnected work and also delays revoke discovery. Pending operations must remain durable either way.
- **Dependencies:** E3-D1, E3-A, E3-C, E3-S1, E3-S3.
- **Oracle:** Inside owner-selected grace, previously authenticated bound context may open; after grace, hydrate/drain denied and pending data retained. NOT EXECUTED.
- **Blocking:** Blocks E3-A/C if offline drain is in the later authorized slice.

## E3-D3 — Sensitive-operation reauthentication window

- **Existing behavior (C):** Local backup restore currently accepts a nonempty confirmation secret. Cloud restore requires confirmation password. Local unlock does not satisfy SYS-12. Widget test uses a mocked confirmPassword callback.
- **Applicable requirements:** SYS-12, UX-17, SYS-14, SYS-13.
- **Options:** (A) Fresh **owner password** required immediately before each sensitive restore/security operation. OTP is not interchangeable proof. Local biometric unlock is not restore reauthentication. (B) Owner-defined short recent-auth window **after a successful owner-password reauth**. A window must not replace or weaken owner-password proof. (C) Local unlock sufficient — **rejected as incompatible** with AUTH/P6/SYS-12.
- **Recommended option (not approved):** A. B only if the owner later states the window **and** the window still requires a prior real owner-password reauth. C is not recommended.
- **Reason:** Registry SYS-12 requires owner password reauth even for v11 (“Restore owner password”; “مالک reauth حتی v11”). A nonempty string or mock callback is not authoritative proof. OTP for phone-only accounts is not established by SYS-12 and is not approved here.
- **Phone-only limitation:** If a phone-only account cannot satisfy the existing owner-password contract, restore remains blocked. Any alternative proof requires a separate compatible design, requirement/policy decision, independent review, and explicit owner authorization. This package does not approve such an alternative.
- **Security and accounting consequences:** Weak reauth can replace books. Failed reauth must leave prior identity intact.
- **Dependencies:** E3-D1, E3-D, E3-S4, E3-S4a.
- **Oracle:** Wrong owner / missing owner-password reauth / OTP or biometric offered as restore reauth / phone-only account without owner password: restore denied; remote effect count unchanged. NOT EXECUTED.
- **Blocking:** Blocks full E3-D / SYS-12 if restore is claimed without real owner-password reauthentication.

## E3-D4 — Local-only onboarding without internet

- **Existing behavior (C):** First cloud mount without pin/cache requires network. AUTH modes treat local-only onboarding as a separate owner decision. No fake cloud login.
- **Applicable requirements:** UX-16, SYS-16.
- **Options:** (A) Remain forbidden; internet required for first account/workspace. (B) Later local-only onboarding with no cloud identity until sync. (C) Defer.
- **Recommended option (not approved):** A for E3 bounded DEV; C if the owner wants the product option later.
- **Reason:** AUTH modes forbid fabricating cloud login. Local-only onboarding would be a new product path.
- **Security and accounting consequences:** B needs a later migration/reconciliation design; it must not create a second ledger.
- **Dependencies:** E3-A.
- **Oracle:** Fresh install offline: no session, no workspace books fabricated. NOT EXECUTED.
- **Blocking:** Does not block E3 if A/C is recorded and local-only onboarding is not claimed.

## E3-D5 — Real SMS evidence placement

- **Existing behavior (C):** Lab stub `ZAR_OTP_STUB=1` / code `4242` is CI-only. Historical Melipayamak ADR exists. Lab stub is not real SMS evidence.
- **Applicable requirements:** SYS-16, UX-16, GATE-03, GATE-08.
- **Options:** (A) First E3 engineering slice includes independently witnessed real SMS on a disposable lab phone. (B) Bounded DEV may proceed on stub/email lab paths, with real SMS remaining a later release gate, honestly SKIP/NOT EXECUTED. (C) Production SMS required before any E3-A acceptance.
- **Recommended option (not approved):** B for bounded DEV E3-A, provided lab stub is never counted as SMS and SYS-16 product/release remains open. C blocks DEV on production access, which E3 must not take.
- **Reason:** Lab and production must stay distinct. E3 must not access production.
- **Security and accounting consequences:** Claiming SMS from stub is an evidence defect, not an accounting defect.
- **Dependencies:** E3-A, E3-D9.
- **Oracle:** Evidence record must state stub vs real SMS. Stub PASS cannot become SYS-16 product PASS. NOT EXECUTED.
- **Blocking:** Blocks SYS-16 product/release claim. May block E3-A only if the later scope claims production SMS.

## E3-D6 — SYS-17 role/capability matrix

- **Existing behavior (C):** Membership slice 1 has owner/member. SYS-17 remains DECISION. Professional mode is not a security role. Sensitive export must be independently gated.
- **Applicable requirements:** SYS-13, SYS-17, PRD-08, UX-17.
- **Options:** (A) Owner selects the SYS-17 matrix (owner/member/restricted/revoked; sensitive ≠ Professional). (B) E3 bounded DEV preserves current owner/member plus fail-closed deny for unauth/revoked/cross-workspace, and leaves SYS-17 DECISION. (C) Treat Professional mode as a role — incompatible with PRD-08 / AUTH modes.
- **Recommended option (not approved):** B until the owner selects A. C is not recommended.
- **Reason:** SYS-17 is an open owner decision. This correction must not approve it.
- **Security and accounting consequences:** Hardcoded true permissions leak profit/capital/export. Restricted reader access and independent sensitive/export permissions remain required product questions.
- **Dependencies:** E3-B, E3-A.
- **Oracle:** Unauth/revoked/cross-workspace denied. Professional toggle must not grant export. NOT EXECUTED as E3 acceptance.
- **Blocking:** Blocks SYS-17 product claim. Blocks E3-B only if the later slice claims a full role matrix.

## E3-D7 — Pending-operation disposal / reassignment

- **Existing behavior (C):** Workspace switch currently `clearAll()` deletes pending and parked rows. That is current source, not an approved disposal policy.
- **Applicable requirements:** SYS-07, SYS-09, SYS-13, UX-18, SYS-12.
- **Options:** (A) No manual discard; pending operations remain until authorized drain or a later owner-approved recovery tool. (B) Owner later authorizes a specific discard/reassignment/admin recovery procedure. (C) Keep current silent `clearAll` on switch — incompatible with AUTH/P6 “lock/logout must not wipe outbox” and with E3-S3.
- **Recommended option (not approved):** A. B only by separate explicit owner authorization. C is not recommended.
- **Reason:** Silent deletion is a durability defect. Disposal is a policy choice.
- **Security and accounting consequences:** Discard can destroy unsettled financial intent. Reassignment can post into the wrong workspace.
- **Dependencies:** E3-S3, E3-A/B/C.
- **Oracle:** Switch/revoke/logout/expiry: `K`/`P`/`F` retained; no cross-workspace drain. NOT EXECUTED.
- **Blocking:** Blocks E3-A/B/C closure while silent deletion remains. Any new disposal policy blocks until separately authorized.

## E3-D8 — Device scheduling and Windows priority

- **Existing behavior (C):** Historical Android soak exists. Current E2-TX-16 Device QA is NOT EXECUTED. Windows acceptance is incomplete. SYS-10 text requires independent Android and Windows devices.
- **Applicable requirements:** SYS-10, UX-07, GATE-08.
- **Options:** (A) Android first, Windows immediately after, both required before E3-E/SYS-10 closure. (B) Both scheduled as a pair. (C) Drop Windows — incompatible with SYS-10.
- **Recommended option (not approved):** A or B as scheduling. C is not recommended.
- **Reason:** Scheduling may be an owner decision; removing a platform may not.
- **Security and accounting consequences:** One-platform evidence cannot prove two-device financial parity.
- **Dependencies:** E3-E.
- **Oracle:** Both devices report SYS10-* numeric values. NOT EXECUTED.
- **Blocking:** Full E3-E/SYS-10 requires both platforms. Scheduling does not.

## E3-D9 — Lab credential availability

- **Existing behavior (G):** Live v11 drain SKIP when `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` unset. SKIP is not PASS.
- **Applicable requirements:** SYS-07, SYS-12, SYS-16, GATE-03.
- **Options:** (A) Owner/ops provides authorized disposable lab credentials outside git. (B) Leave live paths SKIP/BLOCKED/NOT EXECUTED. (C) Print or commit credentials — forbidden.
- **Recommended option (not approved):** A before any SYS-12 or live-drain PASS claim; otherwise B, recorded honestly.
- **Reason:** Absence of credentials cannot become PASS.
- **Security and accounting consequences:** Credential leakage is a hard fail. Live drain is required for SYS-12 closure.
- **Dependencies:** E3-C, E3-D, E3-S4.
- **Oracle:** Without credentials: SKIP/BLOCKED/NOT EXECUTED. With credentials: live 0→1→1. NOT EXECUTED in this mission.
- **Blocking:** Blocks SYS-12 and full E3-D closure.

## E3-D10 — Identity linking after dual proof

- **Existing behavior (C):** AUTH modes require proof of both identities and a conflict check. Current OTP verify may attach an empty `phone` after a phone lookup match. Lookup is not dual proof.
- **Applicable requirements:** UX-16, SYS-16, SYS-13.
- **Options:** (A) Linking only after the signed-in user proves the second identity, then conflict check. (B) Linking forbidden until a later package. (C) Link on lookup match — incompatible with AUTH modes.
- **Recommended option (not approved):** A if linking is in the later E3-A slice; otherwise B.
- **Reason:** AUTH modes already require dual proof. This package does not invent a weaker policy.
- **Security and accounting consequences:** Silent link can reassign workspace membership and books access.
- **Dependencies:** E3-A, E3-D11.
- **Oracle:** Lookup match without second-identity proof: no link, same original user IDs and workspaces. NOT EXECUTED.
- **Blocking:** Blocks E3-A if linking is offered.

## E3-D11 — Recovery when phone and email identities conflict

- **Existing behavior (C):** Sequential phone lookups can find different representations. Collision currently throws “Phone is ambiguous” only when one query returns more than one row.
- **Applicable requirements:** UX-16, SYS-16, SYS-13.
- **Options:** (A) Fail closed; require owner-assisted recovery after both proofs. (B) Automatic merge — incompatible with “no silent merger”. (C) Defer recovery UX; fail closed remains.
- **Recommended option (not approved):** A or C. B is not recommended.
- **Reason:** Silent merge can move workspace access and financial history.
- **Security and accounting consequences:** Wrong merge is an authorization and audit defect.
- **Dependencies:** E3-D10, E3-A.
- **Oracle:** Conflicting identities: no session issued to a merged account; original IDs unchanged. NOT EXECUTED.
- **Blocking:** Blocks E3-A recovery claims if conflict handling is unspecified.

## E3-D12 — Shared industry-profile write authority

- **Existing behavior (C):** E2-A local industry selection is accepted DEV. Shared PocketBase industry profile CAS is missing. PRD-10 requires historical visibility after disable.
- **Applicable requirements:** PRD-08, PRD-09, PRD-10, MIX-01, SYS-13.
- **Options:** (A) Workspace owner only may change shared profile, with CAS. (B) Any member may change. (C) Keep device-local until a later package.
- **Recommended option (not approved):** A if shared settings enter the later E3-B slice; C if deferred honestly.
- **Reason:** Unauthorized profile writes can hide assets or change trading capability without being a financial posting.
- **Security and accounting consequences:** Profile change must have zero financial mutation. Disabled assets remain historically visible.
- **Dependencies:** E3-B, E2-A, PRD-10.
- **Oracle:** Stale CAS rejected; prior profile intact; EUR 1000 remains visible after disable. NOT EXECUTED as E3 acceptance.
- **Blocking:** Blocks E3-B shared-settings claim.

## E3-D13 — Production cutover / rollback

- **Existing behavior (C/G):** Migration lineage CI exists. Product cutover/rollback proof remains open. Production access is forbidden in this mission.
- **Applicable requirements:** SYS-15, GATE-02, GATE-08.
- **Options:** (A) Keep production cutover separately gated after E3 bounded DEV. (B) Include a disposable-lab upgrade/rollback witness in E3-D without production. (C) Access production now — forbidden.
- **Recommended option (not approved):** B for E3-D lab witness plus A for production.
- **Reason:** SYS-15 requires real cutover/rollback without fabricated history; production needs owner ok, backup, and rollback path.
- **Security and accounting consequences:** Unsafe cutover can lose events.
- **Dependencies:** E3-D.
- **Oracle:** Ambiguous data quarantined; rollback preserves events; no production access in unauthorized missions. NOT EXECUTED.
- **Blocking:** Does not block bounded DEV E3-D if production remains separately gated and unclaimed. Blocks SYS-15 product/release.

---

## Preserved unresolved matters

- SYS-17 remains DECISION.
- FX-04 and ACC-20/21 remain DECISION.
- C4-D6/D7/D8 remain UNRESOLVED.
- GATE-06 remains OPEN.
- E1-C5 fulfilment `at` vs event `effectiveAt` remains open.
- Phone-only restore remains blocked if the owner-password contract cannot be satisfied.
- Proposal A is **OWNER SELECTED** as the F0 path. That selection is not F0 engineering authorization and is not approval of E3-D1…E3-D13. Proposal B was not selected.
- ECC remains FALLBACK.

No decision in this package is owner-approved.

**STOP: E3 DESIGN/SCOPE — ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.**  
**STOP: PROPOSAL A — OWNER SELECTED.**  
**STOP: E3-F0 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: SYS-17 — DECISION.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**
