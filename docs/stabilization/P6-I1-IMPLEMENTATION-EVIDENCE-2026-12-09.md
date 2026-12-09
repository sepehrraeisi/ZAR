# P6-I1 Implementation Evidence — 2026-12-09

**Branch:** `feature/p6-ui-implementation`  
**Base design HEAD:** `15362a29c519314a737d5b995c355ce67e75e152`  
**Draft base:** `feature/p6-ux-redesign` (PR #188)  
**Spec:** `docs/product/TITAN-GOLD-P6-IMPLEMENTATION-GATE-AND-PERSONALIZATION.md`  
**Status:** Limited I1 lab implementation — **not** final visual acceptance; GATE-06 remains open.

## Audit baseline (reuse, not rewrite)

| Area | Existing path | I1 action |
| --- | --- | --- |
| Auth phone/email | `lib/features/auth/login_screen.dart`, `zar_auth_gate.dart`, `zar_auth_service.dart` | Kept phone-first + email secondary; Atelier theme on gate |
| Secure session | `lib/features/auth/zar_token_store.dart` (`flutter_secure_storage`) | Reused for biometric opt-in flags |
| Permissions | `lib/domain/industry/zar_security_permissions.dart` | Home widgets filter on sensitive/pro |
| Simple/Pro prefs | `zar_accounting_mode_prefs.dart`, `ZarUserExperiencePreferences` | Added in-page toggle widget |
| Theme | `zar_theme.dart` / DESIGN.md | Extended with Atelier/Pulse/Luminous families |
| Home | `PhaseA2HomeScreen` | Optional `customizableHome` slot; legacy hero preserved when null |
| Capital/reports | `zar_capital_reports.dart`, reports hub | No engine changes; widgets accept injected canonical values |

## Delivered in I1

1. Appearance: `ZarVisualFamily` (atelier default, pulse, luminous), light/dark/system, reduce transparency/motion, glass tokens, settings screen.
2. Home widget registry + layout prefs + editable dashboard (add/hide/reorder + a11y arrows, save/cancel/reset).
3. Six-industry adaptive defaults + mixed; sync widget cannot be removed from sanitize.
4. Biometric / local unlock service + sheet (`local_auth`) with fail-closed outcomes; Android `USE_BIOMETRIC`.
5. Experience mode toggle + advanced-details switch (UI-only).

## Explicitly not done / blockers

| Item | Status |
| --- | --- |
| Full shell wiring of editable home + capital projectors on every boot | Partial — slot + widgets ready; production shell still defaults to legacy home until follow-up wiring commit |
| Device biometric Pass on Galaxy / Windows Hello | **Skipped pending device run** — unit/widget only; do not claim device Pass |
| Production Melipayamak OTP end-to-end | Unchanged; lab may use email — no fake OTP success |
| P6-I2 reports/desktop polish / P7 industries | Not started |
| Logo / final Figma parity | Not accepted |
| Backup v11 codec change for appearance prefs | Not required yet (prefs outside backup payload) |

## Requirement Coverage Matrix

| ID | Evidence | Result |
| --- | --- | --- |
| GATE-06 / UX-01 | Limited I1 authorized; P6.2 still rejected | open / REJECTED |
| UX-05/06/08/09 | `zar_appearance.dart`, settings screen, theme builds in tests | PARTIAL |
| PRD-05 | `zar_experience_mode_toggle.dart` + existing mode prefs | PARTIAL |
| UX-10 / PRD-07/08 | registry/layout/dashboard + tests | PARTIAL |
| UX-16 / SYS-13/14/16 | login retained; `zar_biometric_unlock.dart` | PARTIAL — device evidence pending |
| UX-22 / ACC-23 / GATE-05 | no accounting rewrite; market unavailable UI copy | preserved / must keep green CI |
| SYS-01/07/11/12 | untouched outbox/backup paths | preserved |
| UX-07/20/21 | responsive foundation via theme/shell RTL only | PARTIAL |

No requirement marked **ACCEPTED** from this commit alone.
