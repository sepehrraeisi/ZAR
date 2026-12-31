# E3-F0 — Owner Decision Package (proposals only)

**Status:** **NOT APPROVED.** Documentation of open owner decisions for the proposed E3-F0 shared durability and session foundation.  
**Date:** 2026-12-31  
**Owner selection already recorded:** Proposal A (narrow E3-F0) is **OWNER SELECTED**. That selection authorizes preparation of this package and the F0 scope. It does **not** approve E3-D1 through E3-D13, F0-specific architecture/policy choices, or F0 engineering.  
**Scope file:** `docs/stabilization/E3F0-SHARED-DURABILITY-AND-SESSION-FOUNDATION-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-31.md`  
**Umbrella E3 decisions:** `docs/stabilization/E3-OWNER-DECISION-PACKAGE-2026-12-31.md` — original identifiers E3-D1…E3-D13 are preserved. This package does not create conflicting decision IDs and does not silently supersede an existing E3 policy.  
**Umbrella E3 design/scope acceptance:** [`6576447458`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6576447458) — bounded design/scope only.  
**Registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**ECC:** FALLBACK.

No duration, grace period, reauthentication window, role matrix, disposal policy, SMS placement, device schedule, or F0 persistence architecture is selected by this document. Recommendations are engineering proposals only.

---

## Decision index

| ID | Topic | Blocks F0 engineering? | Blocks F0 closure? |
| --- | --- | --- | --- |
| E3-D1 | Server session duration | Yes, if F0 claims a Titan session TTL | Yes, if expiry is claimed without a selected policy |
| E3-D2 | Offline authorization grace period | Yes, if F0 claims offline writes/drain while disconnected | Yes, if offline drain is claimed |
| E3-D7 | Pending disposal and reassignment | Yes — F0 must not ship discard/reassignment | Yes — silent deletion or guessed reassignment cannot close F0 |
| E3-D9 | Lab credential availability | Yes for live HTTP drain PASS claims | Yes for live drain closure evidence |
| E3F0-D1 | Durable ownership persistence architecture | Yes | Yes |
| E3F0-D2 | Original principal stamp source | Yes | Yes |
| E3-D3 | Sensitive-operation reauthentication window | No for F0 (restore is E3-D) | No for F0; SYS-12 remains E3-D |
| E3-D4/D5/D6/D8/D10/D11/D12/D13 | Unrelated later E3 packages | No for F0 | No for F0 |

SYS-17 remains DECISION. SYS-12 retains the owner-password restore contract. This package does not decide unrelated E3-A through E3-E policies.

---

## E3-D1 — Session duration (F0-relevant portion)

- **Stable identifier:** E3-D1 (preserved).
- **Existing contract:** AUTH modes require expiry to be specified. SYS-16 session validity is required for authorized drain. Umbrella E3-S1 separates server session, offline authorization, and biometric unlock.
- **Current behavior (C):** `ZarPocketBaseAuthService.restoreSession` validates a persisted PocketBase token. 401/403 clear it. Non-401/403 and transport failures keep it. No Titan-owned session TTL is documented as approved owner policy.
- **Material gap:** F0 needs a defined rule for when drain/hydrate become unauthorized. Inventing a duration here would be an unapproved policy. Expiry must not wipe pending operations.
- **Available options:** (A) Owner-defined absolute session lifetime with fail-closed expiry. (B) Rely only on server token lifetime already issued by PocketBase, with explicit documented behavior. (C) Defer a Titan session TTL until a later security review.
- **Recommended option (not approved):** B for a first bounded F0 DEV slice, with C recorded if the owner requires a distinct Titan TTL. A requires an explicit duration this package does not invent.
- **Reason:** The AUTH contract requires expiry to be specified; inventing a duration here would be an unapproved policy.
- **Security impact:** Too-long or unspecified lifetime increases stolen-token exposure. Biometric unlock must not extend server authority.
- **Accounting and durability impact:** Expiry must retain original `K`/`P`/`F` and original ownership. Unauthorized drain after expiry is a fail.
- **Compatibility implications:** Existing Keystore restoreSession behavior can remain until the owner selects otherwise.
- **Mandatory negative cases:** After the selected expiry rule, drain/hydrate denied; biometric success does not authorize drain; pending rows retained.
- **Acceptance oracle:** F0-T04. NOT EXECUTED.
- **Blocking:** Blocks F0 engineering authorization if a Titan TTL is claimed without selection. Blocks F0 closure if expiry is claimed without a selected policy.
- **Status:** **NOT APPROVED.**

---

## E3-D2 — Offline authorization (F0-relevant portion)

- **Stable identifier:** E3-D2 (preserved).
- **Existing contract:** Offline-outbox ADR accepted offline-capable writes with durable outbox, not read-only-only. AUTH modes require cached-authorization limits. Remote revoke cannot be discovered while disconnected.
- **Current behavior (C):** Transport failure keeps the Keystore session and hydrates a cached user. Workspace pin may mount `startedOffline`. Biometric lease TTL in source is 15 minutes; that lease is local unlock, not offline authorization.
- **Material gap:** F0 must distinguish previously authenticated offline access, read-only versus permitted offline writes, bound offline authorization period, expired offline authorization, and remote revocation discovered upon reconnect. Any restriction of accepted offline behavior must be disclosed and separately reviewed.
- **Available options:** (A) No offline authorization beyond last successful online validation; writes denied while disconnected. (B) Bounded grace after last successful online membership validation, owner-specified. (C) Offline read-only with writes disabled until reconnect.
- **Recommended option (not approved):** B only after the owner states the grace bound; until then C is the conservative fail-closed proposal for a later engineering slice. A matches the offline-outbox ADR product intent poorly. No minute/hour value is proposed as approved. Option C would restrict the accepted offline-write direction and must be disclosed as a restriction if selected.
- **Reason:** AUTH modes require cached-authorization limits. F0 must not silently disable accepted offline writes.
- **Security impact:** Grace allows disconnected work and also delays revoke discovery. After reconnect, membership validation must precede authorized drain.
- **Accounting and durability impact:** Pending operations must remain durable under every option. Offline writes, if later permitted, must stamp original owner at enqueue.
- **Compatibility implications:** Current cold-start pin + cached session is existing source behavior, not an approved grace duration.
- **Acceptance oracle:** Inside a later owner-selected grace, previously authenticated bound context may open; after grace, hydrate/drain denied and pending data retained. F0-T01/T04/T12. NOT EXECUTED.
- **Blocking:** Blocks F0 if offline drain/writes are claimed without a selected D2 policy.
- **Status:** **NOT APPROVED.**

---

## E3-D7 — Pending disposal and reassignment (F0-relevant portion)

- **Stable identifier:** E3-D7 (preserved).
- **Existing contract:** AUTH/P6: lock/logout must not wipe the outbox. Umbrella E3-S3 forbids silent deletion or reassignment. Manual discard/reassignment requires separate owner approval.
- **Current behavior (C):** Workspace switch currently `clearAll()` deletes pending and parked rows. That is current source, not an approved disposal policy. Logout currently does not call `clearAll`, but rows remain unscoped.
- **Material gap:** F0 must preserve operations and fail-closed isolate them. Ambiguous legacy records must not be guessed.
- **Available options:** (A) No manual discard; pending operations remain until authorized drain or a later owner-approved recovery tool. (B) Owner later authorizes a specific discard/reassignment/admin recovery procedure. (C) Keep current silent `clearAll` on switch — incompatible with AUTH/P6 and E3-S3.
- **Recommended option (not approved):** A. B only by separate explicit owner authorization. C is not recommended.
- **Reason:** Silent deletion is a durability defect. Disposal is a policy choice.
- **Security impact:** Cross-account transfer or guessed reassignment can expose or post another party’s books.
- **Accounting and durability impact:** Discard can destroy unsettled financial intent. Reassignment can post into the wrong workspace.
- **Compatibility implications:** Legacy unscoped rows remain retained and undispatchable until ownership can be proven or a later owner-approved recovery exists (F0-T10).
- **Safe proposed recovery of ambiguous legacy records:** retain; block dispatch; prevent cross-context exposure; mark unresolved; no guessed scope. No discard in F0 without D7-B.
- **Acceptance oracle:** Switch/revoke/logout/expiry: `K`/`P`/`F` retained; no cross-workspace drain. F0-T02/T03/T04/T10/T11. NOT EXECUTED.
- **Blocking:** Blocks F0 closure while silent deletion remains. Any new disposal policy blocks until separately authorized.
- **Status:** **NOT APPROVED.** This package does not authorize manual discard, cross-account transfer, or administrative reassignment.

---

## E3-D9 — Authorized laboratory access (F0-relevant portion)

- **Stable identifier:** E3-D9 (preserved).
- **Existing contract:** Live drain requires authorized disposable PocketBase credentials outside git. Missing credentials cannot become PASS. Secrets must never be requested, exposed, committed, or printed.
- **Current behavior (G):** Live v11 drain SKIP when lab credentials are unset. SKIP is not PASS.
- **Material gap:** Future F0 HTTP witnesses need a disposable server and authorized lab access. This documentation mission does not acquire credentials.
- **Available options:** (A) Owner/ops provides authorized disposable lab credentials outside git. (B) Leave live paths SKIP/BLOCKED/NOT EXECUTED. (C) Print or commit credentials — forbidden.
- **Recommended option (not approved):** A before any live-drain PASS claim; otherwise B, recorded honestly.
- **Reason:** Absence of credentials cannot become PASS.
- **Security impact:** Credential leakage is a hard fail.
- **Accounting and durability impact:** Live drain is required to prove authorized replay against canonical server identity. In-memory-only proof is insufficient for F0 closure.
- **Compatibility implications:** Production access remains forbidden.
- **Acceptance oracle:** Without credentials: SKIP/BLOCKED/NOT EXECUTED. With credentials: authorized drain/replay and isolation negatives. NOT EXECUTED in this mission.
- **Blocking:** Blocks F0 live HTTP closure evidence. Does not authorize production.
- **Status:** **NOT APPROVED.**

---

## E3F0-D1 — Durable ownership persistence architecture

- **Stable identifier:** E3F0-D1 (new F0-specific; does not replace any E3-D identifier).
- **Existing contract:** SYS-01/SYS-07 require real SQLite/Drift and same-commit outbox. Umbrella E3-S3 requires durable original ownership. One ledger and one canonical outbox must be preserved.
- **Current behavior (C):** `zar_sync_outbox_entries` has no account/workspace columns. Drift ops tables are unscoped. Accounting events are workspace-scoped. Switch calls `clearAll`.
- **Material gap:** Original ownership cannot be proven from the current queue schema. Unscoped ops snapshot replace can cross workspaces.
- **Available options:** (A) F0-ARCH-1: keep the single canonical outbox; add durable original-account and original-workspace ownership; filter list/drain/ACK/snapshot; isolate unscoped ops visibility. (B) F0-ARCH-2: per-account/workspace outbox tables or files. (C) Infer ownership from current pin/user — rejected. (D) Rely only on accounting envelope `workspaceId` — insufficient.
- **Recommended option (not approved):** A.
- **Reason:** Smallest adaptation of the existing canonical path; avoids a second engine; envelope-only tagging misses ops/cash/stocktake rows.
- **Security impact:** Wrong architecture can expose or drain another account/workspace’s operations.
- **Accounting and durability impact:** Must preserve fingerprints, remap lineage, and same-commit enqueue. Must not rewrite historical financial payloads for tagging convenience.
- **Compatibility implications:** Legacy unscoped rows remain under F0-T10 fail-closed retention. A later authorized migration contract is required; this package does not write a migration.
- **Acceptance oracle:** F0-T01/T02/T03/T07/T10. NOT EXECUTED.
- **Blocking:** Yes — blocks F0 engineering authorization and F0 closure.
- **Status:** **NOT APPROVED.**

---

## E3F0-D2 — Original principal stamp source

- **Stable identifier:** E3F0-D2 (new F0-specific).
- **Existing contract:** Authenticated `users.id` is the canonical account identity. Command `actorId` is an accounting attribution field and is not by itself session proof. Workspace pin is a cold-start convenience, not ownership.
- **Current behavior (C):** Accounting envelope stores `actorId` and `workspaceId`. Outbox table does not store original account. Drain uses the currently mounted remote workspace.
- **Material gap:** If enqueue stamps actorId or current pin, ownership can be wrong after account or workspace change.
- **Available options:** (A) Stamp the authenticated session principal and the authorized posting workspace at enqueue; drain requires current session principal to equal original account and current authorized workspace to equal original workspace. (B) Stamp command actorId as owner. (C) Stamp current pin at drain time.
- **Recommended option (not approved):** A. B and C are not recommended.
- **Reason:** Mutable current context and attribution fields are not original ownership.
- **Security impact:** Wrong stamp source enables cross-account drain or exposure.
- **Accounting and durability impact:** Financial payload remains unchanged; ownership is metadata beside the existing key/payload/fingerprint.
- **Compatibility implications:** Legacy rows without a stamp remain unresolved (F0-T10).
- **Acceptance oracle:** F0-T03/T10. NOT EXECUTED.
- **Blocking:** Yes — blocks F0 engineering authorization and F0 closure.
- **Status:** **NOT APPROVED.**

---

## Preserved unresolved matters

- E3-D3 through E3-D6, E3-D8, E3-D10 through E3-D13 remain unapproved and are not decided here.
- SYS-17 remains DECISION.
- SYS-12 owner-password restore contract remains in force; OTP is not interchangeable restore proof.
- FX-04 and ACC-20/21 remain DECISION.
- C4-D6/D7/D8 remain UNRESOLVED.
- GATE-06 remains OPEN.
- Phone-only restore remains blocked if the owner-password contract cannot be satisfied.
- ECC remains FALLBACK.

No decision in this package is owner-approved.

**STOP: E3 DESIGN/SCOPE — ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.**  
**STOP: PROPOSAL A — OWNER SELECTED.**  
**STOP: E3-F0 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3-F0 OWNER POLICIES — PENDING EXPLICIT OWNER DECISIONS.**  
**STOP: E3-F0 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: E3-A THROUGH E3-E ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: SYS-17 — DECISION.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**
