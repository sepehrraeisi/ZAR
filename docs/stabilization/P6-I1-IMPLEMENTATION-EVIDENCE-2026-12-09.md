# P6-I1 Implementation Evidence — 2026-12-09

**Branch:** `feature/p6-ui-implementation`  
**Base design HEAD:** `15362a29c519314a737d5b995c355ce67e75e152`  
**Draft base:** `feature/p6-ux-redesign` (PR #188)  
**Spec:** `docs/product/TITAN-GOLD-P6-IMPLEMENTATION-GATE-AND-PERSONALIZATION.md`  
**Status:** Limited I1 lab implementation — **not** final visual acceptance; GATE-06 remains open.

## Audit baseline (reuse, not rewrite)

| Area | Existing path | I1 action |
| --- | --- | --- |
| Auth phone/email | `login_screen.dart`, `zar_auth_gate.dart`, `zar_auth_service.dart` | Kept phone-first + email secondary; Atelier theme on gate |
| Secure session | `zar_token_store.dart` (`flutter_secure_storage`) | Reused for biometric opt-in flags; cleared on sign-out |
| Permissions | `zar_security_permissions.dart` | Home widgets filter on sensitive/pro |
| Simple/Pro prefs | mode prefs + `ZarUserExperiencePreferences` | In-page toggle widget |
| Theme | `zar_theme.dart` / DESIGN.md | Atelier/Pulse/Luminous + light/dark/system + reduce glass/motion |
| Home | `PhaseA2HomeScreen` | `customizableHome` wired to canonical projectors |
| Capital/reports | capital reports + reports hub | No engine changes; widgets inject engine values |

## Delivered in I1

1. Appearance families + prefs persistence + settings entry under تنظیمات.
2. Home widget registry/layout prefs/dashboard (add/hide/reorder + a11y arrows, save/cancel/reset).
3. Six-industry adaptive defaults + mixed; sync widget cannot be removed via sanitize.
4. Canonical cash / AR(1500) / AP(2100) / book equity / market (null when unavailable) / gold-eq on Home.
5. Biometric / local unlock service + sheet + `ZarLocalUnlockHost` in cloud shell (opt-in + resume prompt); Android `USE_BIOMETRIC`.
6. Experience mode toggle + advanced-details switch (UI-only).

## Tests run (this update)

- `flutter analyze --no-fatal-infos` on I1 touchpoints: clean (1 pre-existing info).
- `flutter test test/p6_i1_home_appearance_test.dart test/p6_i1_biometric_unlock_test.dart`: **10 PASS**.
- Full `flutter test`: **669 PASS / 2 SKIP** (HEAD `35d7dff`).
- Device biometric / Windows Hello Pass: **not run** — do not claim.
- Device UI screenshots: **moto e13** `ZY22HS8MV4`, debug APK versionCode **20142** — see `docs/stabilization/p6-i1-device-shots/` (home, settings hub, appearance Atelier/Pulse/Luminous). Widget dashboard not shown: foundation lab flag off on this install.

## Explicitly not done / blockers

| Item | Status |
| --- | --- |
| Device biometric Pass on Galaxy / Windows Hello | **Skipped — no device run this session**; unit only; do not claim device Pass |
| Production Melipayamak OTP end-to-end | Unchanged; lab may use email — no fake OTP success |
| Full five-check CI wait | Pending after push |
| Full suite + Android/Windows release artifacts | In progress / report skips honestly if blocked |
| P6-I2 / P7 | Not started |
| Logo / final Figma parity | Not accepted |
| Backup v11 codec change for appearance prefs | Not required (prefs outside backup payload) |

## Requirement Coverage Matrix

| ID | Evidence | Result |
| --- | --- | --- |
| GATE-06 / UX-01 | Limited I1 authorized; P6.2 still rejected | open / REJECTED |
| UX-05/06/08/09 | `zar_appearance.dart`, settings, theme builds | PARTIAL |
| PRD-05 | experience toggle + existing mode prefs | PARTIAL |
| UX-10 / PRD-07/08 | registry/layout/dashboard + shell wiring + tests | PARTIAL |
| UX-16 / SYS-13/14/16 | login retained; biometric host + invalidate on logout | PARTIAL — device evidence pending |
| UX-22 / ACC-23 / GATE-05 | no accounting rewrite; market unavailable UI | preserved |
| SYS-01/07/11/12 | outbox/backup paths untouched | preserved |
| UX-07/20/21 | RTL shell + theme; desktop polish limited | PARTIAL |

No requirement marked **ACCEPTED** from these commits alone.
