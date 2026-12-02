# RC2 soak — close checklist (earliest 2026-12-02 UTC)

Do **not** close before `2026-12-02T00:00:00Z`. Optional extend to 14d.

## Pre-close gates (must all be true)

- [x] Calendar ≥7d since 2026-11-25 UTC start — **2026-12-02**
- [x] No P0/P1 attributed to ZAR+ in HANDOFF §0 during the window
- [x] `zar-health-check` exit 0; `NRestarts=0`; listener loopback-only
- [x] External probe OK (health 200, TLS >14d, offsite age <50h)
- [x] Fresh off-site pull SUCCESS for latest `zar-*` (`zar-20261202T030159Z`)
- [x] Dual-phone APK ≥20092: cold start / force-stop reopen home loads (APK **20106**)
- [x] PocketBase invariant suites green on disposable PB 0.40.4
  (authz, hard-delete, lineage, transactional restore, multi-device CAS soak
  at minimum) — EXIT=0 close day

Evidence: `SOAK-RC2-CLOSE-EVIDENCE-2026-12-02.md`

## Close actions

1. Add HANDOFF §0 line:
   `YYYY-MM-DD — RC2 soak close: Pass; start 2026-11-25; end <UTC>; APK ≥20092; no P0/P1.`
2. Mark `SOAK-RC2-START-2026-11-25.md` closed with end UTC + Pass
3. Check LAUNCH row «RC soak ≥7d no P0/P1»
4. Owner may then check «public advertise cloud multi-device»
5. Leave period lock open until accountant accept/defer

## Explicitly not required for close

- Period lock implementation
- Workspace membership invite-unregistered / ownership transfer (admin slices
  1–2 + prod `1793604706` already deployed 2026-11-30)
- Multi-cashbox till-to-till transfer (not day-1; `1793604705` deployed)
- Second-operator drills (already Pass 2026-11-29)
