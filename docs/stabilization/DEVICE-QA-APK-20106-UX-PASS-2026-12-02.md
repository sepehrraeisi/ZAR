# Device QA — APK 20106 invitee / multi-device UX Pass (2026-12-02)

## Scope

Close-day dual-phone check for remaining invitee UX bugs after:
- #165–#167 invitee cash/silver/attribution
- #169–#170 تومان + amount LTR
- #171 Drift silver load crash

## Devices

| Device | APK | Account / home |
|---|---|---|
| Samsung | **20106** | گالری طلای مهر loads |
| moto e13 | **20106** | گالری طلای مهر loads |

## Result

| Check | Result |
|---|---|
| Cold start / home load both phones | **Pass** |
| No white-screen / FormatException load fail after silver | **Pass** (fixed in #171) |
| Amount unit display (تومان, unit-left LTR) | **Pass** (#169/#170) |

Open product (not UX bugs): invite-token for unregistered; cashbox transfer;
period lock; SMS OTP.

## Notes

RC2 close used this APK floor (`SOAK-RC2-CLOSE-EVIDENCE-2026-12-02.md`).
