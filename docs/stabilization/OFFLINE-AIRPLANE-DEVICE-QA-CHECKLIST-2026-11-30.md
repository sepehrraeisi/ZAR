# Offline airplane device QA — checklist (ADR slice 4)

Status: **Pass** (2026-11-30) — evidence `OFFLINE-AIRPLANE-DEVICE-QA-EVIDENCE-2026-11-30.md`.  
Devices: Samsung + moto e13 · APK versionCode ≥ **20095** (build-number + 2000)  
Server: `https://app.titangold.ir` · account: UX campaign user (not production customer data)

## Preconditions

- [ ] Fresh release-signed APK installed (cert matches RELEASE-SIGNING-EVIDENCE)
- [ ] Workspace already hydrated once online (pin + local snapshot present)
- [ ] Second device optional for conflict step
- [ ] Screencap available (`adb exec-out screencap`); Persian via UI only (`input text` cannot type Persian)

## A — Cold-start while offline

1. Sign in online; open people/deals once; force-stop app.
2. Enable Airplane mode; launch app.
3. Expect: home/workspace loads from local snapshot (not blank auth loop); Persian offline banner visible.
4. Record: versionCode ____ · Pass/Fail ____ · screencap path ____

## B — Offline write → outbox

1. Stay offline. Create or edit a person; create a deal; open/complete a settlement if feasible.
2. Expect: local UI updates; outbox not empty (no crash); banner remains.
3. Optional: catalog coin/currency edit + cash append (slice 3).
4. Record: outbox kinds exercised ____ · Pass/Fail ____

## C — Drain when online

1. Disable Airplane; wait for sync/drain (or trigger app resume/refresh).
2. Expect: banner clears; cloud reflects offline writes; no duplicate rows after refresh.
3. Force-stop + relaunch online; data still present.
4. Record: Pass/Fail ____ · notes ____

## D — Conflict (two devices, optional)

1. Device A online edits person X; Device B was offline with stale edit of same person; B comes online.
2. Expect: 409/conflict UX (not silent overwrite); operator can resolve without crash.
3. Record: Pass/Fail ____ · N/A if single device ____

## E — Negatives

- [ ] No secrets in screencaps/logs
- [ ] No production mutate beyond UX campaign workspace
- [ ] Cash append remains append-only (no edit of prior cash rows)

## Verdict

| Area | Result |
|---|---|
| Cold-start offline | |
| Outbox writes | |
| Online drain | |
| Conflict UX | |
| Overall slice 4 | |

Operator: ________ · Date (UTC): ________ · Evidence folder: ________
