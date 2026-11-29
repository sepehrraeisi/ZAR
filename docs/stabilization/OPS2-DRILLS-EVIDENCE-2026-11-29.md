# Ops2 drills — Evidence (owner-authorized agent as second operator)

تاریخ UTC: 2026-11-29 ~20:10–20:40Z  
مرجع: `OPERATORS-DRILL-TRACKER-2026-11-25.md` + runbook checklists  
اپراتور: Cursor agent under owner product authorization (no separate human deferred)

## 1) Restore (off-site pull + isolated recovery verifier) — Pass

- Off-site pull: `server/tools/pull-offsite-backups.ps1` → SUCCESS  
  latest local snapshot **`zar-20261129T030019Z`**
- SHA-256 `data.db`:
  `bdef4f11c98897f4ae448e744dc086c26c1bf3a54aa40db72aea7340d4123b25`
  (matches `SHA256SUMS`; METADATA `quick_check=ok` / `integrity_check=ok`)
- Windows-equivalent clone rehearsal (not production):
  `python server/tools/verify_recovery_set.py` with PocketBase **0.40.4**,
  repo `pb_migrations` + `pb_hooks`, quarantined copy of the off-site DB
- Report: `status=pass`, `failures=[]`, `service_health=pass`,
  `expected_sha256_matched=true`, `hash_unchanged=true`, all
  `record_reconciliation=true`, domain_errors empty, FK violations 0
- Production untouched (no migrate down / no live restore)

## 2) Incident (tabletop + live health) — Pass

- Manual `sudo -n /usr/local/sbin/zar-health-check` → exit **0**
- Services active: `zar-server`, `caddy`, `zar-backup.timer`,
  `zar-health-check.timer`; `NRestarts=0`
- Public health `http://127.0.0.1:8090/api/health` → **200**; listener
  loopback-only `127.0.0.1:8090`
- Disk `/` ~23% used
- Walked fictitious `health-endpoint` path against `INCIDENT-RUNBOOK.md`
  matrix → evidence first, then start/contain; confirmed
  `RESTORE-RUNBOOK.md` is the only recovery authority (no prod execute)
- External probe OK: health=200, tlsDays=55,
  offsite=`zar-20261129T030019Z` ageHours≈17.4 (<50h)

## 3) Release (analyze / test / signed APK / dual-phone) — Pass

- `flutter analyze --no-fatal-infos` clean (1 info only)
- `flutter test` → **416** All tests passed
- Build:
  `flutter build apk --release --split-per-abi --target-platform android-arm64`
  `--dart-define=ZAR_SERVER_URL=https://app.titangold.ir --build-number=18092`
- versionCode **20092**
- APK SHA-256:
  `19D69DB2A57D883DAD08A4288117AD8457DB373D9571C1DAD1CC4C227CC391A3`
- `apksigner verify --print-certs` →
  `d19ad1127403b0f97ca43b0db6a94d5e6a0a1fd06e94466485922c20a57a2667`
- `adb install -r` Success on Samsung `R5CN70SG2BF` + moto e13 `ZY22HS8MV4`
- Force-stop / reopen: both phones load workspace «گالری طلای مهر»
- Real write: Samsung created person **`Ops2Rel20092`** (people count 6→7;
  search shows the row)

## Out of scope

- Period lock / reversal (accountant)
- Public advertise (RC2 calendar soak close ≥2026-12-02 UTC)
- Workspace owner/admin membership (post-launch backlog)
