# RC soak window — start log (post-v1.0.0 hardening)

تاریخ شروع (UTC): 2026-11-25  
هدف: ۷–۱۴ روز بدون P0/P1 قبل از تبلیغ cloud multi-device / لانچ عمومی

## Build under soak

- Started on APK versionCode **20084** (SHA-256 `6464fa70…d909`, cert
  `d19ad112…2667`); upgraded mid-window through **20091** (labels +
  attribution dual-USB smoke; `DEVICE-QA-APK-20091-EVIDENCE-2026-11-29.md`)
- Master tip at soak start: after PR #75 (`77d8520` era; confirm at close)
- Server: signup **reopened** 2026-11-28 (`1793604704`); CAS + epoch/SSE +
  Caddy flush + attribution hooks in prod

## Daily watch (owner / ops)

- `zar-health-check` / external probe green
- No unexplained `zar-server` restart loops
- Off-site backup pull continues nightly

## Mid-window (2026-11-29, day ~5–6)

- No P0/P1 attributed to ZAR+ in HANDOFF since soak start
- Technical multi-device advertise prerequisites **Pass** (owner); public
  advertise still gated on this soak’s close criteria
- Ops2 restore/release/incident drills **Pass** (APK 20092;
  `OPS2-DRILLS-EVIDENCE-2026-11-29.md`)
- External probe OK; on-VPS health-check exit 0; off-site
  `zar-20261129T030019Z`
- Full disposable PB invariant suite Pass + dual-phone 20092 reopen
  (`SOAK-RC2-MIDWINDOW-2026-11-29.md`); close checklist
  `SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`

## Gates closed during this soak

- Physical **two-device** soak — **Pass** 2026-11-27
- Device-attribution ADR #80 Option B + APK 20091 dual-USB stamp — **Pass**
- Signup reopen — **deployed** 2026-11-28
- Local DB encryption Option A — spike + APK 20090 enc QA
- Second-operator drills — **Pass** 2026-11-29

## Gates still outside this soak

- Period lock (accountant)
- Workspace owner/admin membership (post-launch backlog)

## Close criteria

- ≥7 days, zero P0/P1 attributed to ZAR+ (earliest close **2026-12-02** UTC)
- HANDOFF §0 line with Pass + end UTC
- Optional: extend to 14 days before public advertising

## Closed — Pass

- End UTC: **2026-12-02T09:31:00Z**
- Result: **Pass** (no P0/P1; health/TLS/off-site/dual-phone/PB suites green)
- Close APK floor: **20106**
- Evidence: `SOAK-RC2-CLOSE-EVIDENCE-2026-12-02.md`
- Public multi-device advertise: **unlocked for owner** (LAUNCH product row)
