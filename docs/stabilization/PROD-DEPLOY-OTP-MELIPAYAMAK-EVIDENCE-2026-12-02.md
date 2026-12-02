# Production deploy — Melipayamak SMS OTP

Date: 2026-12-02  
Authorization: owner — الگوی ملی‌پیامک تأیید شد + «این کارو تو بکن»  
Backup: `zar-20261202T175644Z` (`data.db` SHA-256 `0fbae4a2deb6173b436b304f55c2ac311b31341508d302bfddd3952eed2a1d1f`, quick_check=ok)  
Off-site: `Documents\ZAR-OffsiteBackups\zar-20261202T175644Z` — **OFFSITE_HASH_MATCH** + quick_check ok  
Rollback: `/var/tmp/zar-prod-pending-rollback-20261202T1756Z/{pb_hooks,pb_migrations}/`

## Scope (additive only — ZAR-OPS-001)

| Item | Artifact |
|---|---|
| Challenges collection | `1793604710_zar_otp_challenges.js` |
| OTP impl | `zar_otp.js` |
| OTP routes | `zar_otp_routes.pb.js` |

No shared hooks (`zar_read` / `zar_write` / `zar_restore` / members) were overwritten.  
Env already wired: `EnvironmentFile=/etc/zar/melipayamak.env` via `30-melipayamak.conf` (`ZAR_OTP_STUB` not set).

## Deploy

1. stop `zar-server`
2. install three files as `zarapp:zarapp` mode `640`
3. `pocketbase migrate up` → Applied `1793604710_zar_otp_challenges.js`
4. start + postflight
5. Hotfix: PocketBase `$http.send` body may be bytes — parse bytes→string before JSON; require `RetStatus=1` and Value recId ≥15 digits

### Host SHA-256 (final)

| File | SHA-256 |
|---|---|
| `1793604710_zar_otp_challenges.js` | `bf5c58ad151f128ddc567815f8c39f1a69d4cbe3f9865ad83afcb929c5014cca` |
| `zar_otp.js` | `100ac57e522554196bf0280d584d6433c3770a3f9fe4787a1138dfa42b7fdba1` |
| `zar_otp_routes.pb.js` | `d8e6cadaaefd1c95dafeda617eb52264d26774c820270f0325b3bff8cb6478cc` |

## Postflight

| Check | Result |
|---|---|
| `zar-server` / `caddy` | `active` |
| `NRestarts` | `0` |
| Listener | `127.0.0.1:8090` only |
| Loopback / external health | HTTP `200` |
| `_migrations` includes `4710` + `4711` + tip `4800` | Pass |
| `POST /api/zar/auth/otp/request` (after body-parse fix) | HTTP `200` `{"ok":true,"stub":false,...}` |

## Follow-up

- Merge phone-first LoginScreen ([#180](https://github.com/sepehrraeisi/ZAR/pull/180) / [#179](https://github.com/sepehrraeisi/ZAR/pull/179)) — Actions currently not queuing checks
- Device QA: real owner phone → SMS arrives → verify → home; APK with phone-first UI
- Push `zar_otp.js` body-parse fix via the same PR once CI unblocks
