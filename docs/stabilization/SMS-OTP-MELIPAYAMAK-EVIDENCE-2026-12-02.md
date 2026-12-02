# SMS OTP (Melipayamak) — implementation evidence (2026-12-02)

## Product

- Phone: passwordless OTP (request → 4-digit code → session / signup)
- Email: unchanged email + password
- ADR: `SMS-OTP-MELIPAYAMAK-ADR-2026-12-02.md` (Accepted)
- Ops: `SMS-OTP-OPS-CHECKLIST-2026-12-02.md` (bodyId + VPS env before prod)

## Server

- Migration `1793604710_zar_otp_challenges.js` (below tip `1793604800`)
- Hooks: `zar_otp.js`, `zar_otp_routes.pb.js`
  - `POST /api/zar/auth/otp/request`
  - `POST /api/zar/auth/otp/verify` → `$apis.recordAuthResponse`
- Melipayamak pattern REST via env only; `ZAR_OTP_STUB=1` for disposable tests
- No secrets in git

## Flutter

- `LoginScreen` branches phone → OTP vs email → password
- `ZarPocketBaseAuthService.requestPhoneOtp` / `verifyPhoneOtp`

## Tests

| Suite | Result |
|---|---|
| `ZAR_OTP_STUB=1 python server/tests/pocketbase_otp_auth_test.py` | Pass |
| `python server/tests/pocketbase_migration_lineage_test.py` | Pass |
| `flutter test test/login_screen_test.dart test/zar_auth_gate_test.dart` | Pass |
| `flutter analyze --no-fatal-infos lib/features/auth` | No issues |

## Deploy gate (not done in this PR)

1. Owner approves Melipayamak pattern → `bodyId`
2. VPS `EnvironmentFile` with username / API key / bodyId + IP allowlist
3. Fresh backup → guarded deploy migration+hooks
4. Real-phone smoke + APK Device QA

Until then, production OTP returns 503 (gateway not configured) unless stub is wrongly enabled (must never be on prod).
