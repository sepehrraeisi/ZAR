# P6-I1 device shots (correction gate)

**Status:** lab evidence only — P6-I1 **NOT ACCEPTED**.  
Prior `01-*.png` … `05-*.png` are **legacy / non-acceptance** (foundation lab off).

## Lab build used for redesigned Home

| Item | Value |
| --- | --- |
| Package | `com.zarplus.app.p6lab` (debug `applicationIdSuffix`) |
| versionCode | **20145** |
| dart-defines | `ZAR_ACCOUNTING_FOUNDATION_LAB=true` (no `ZAR_SERVER_URL` — local-first) |
| Device | moto e13 `ZY22HS8MV4` |
| Base git HEAD (uncommitted correction WIP) | `3eeaa1069ca94b2020f3f934941254c836dffa46` |

## Redesigned evidence (`lab-*`)

| File | What it shows |
| --- | --- |
| `lab-03-login.png` | New Atelier login (brand-first, glass form) — cloud debug APK 20143 |
| `lab-05-isolated-home.png` | Customizable Home + Simple/Pro + melted-gold industry widget |
| `lab-06-edit-mode.png` | Dashboard edit mode |
| `lab-07-hide-move.png` | Hide / reorder controls |
| `lab-08-add-sheet.png` | Add-widget sheet |
| `lab-09-after-save.png` | After save |
| `lab-10-professional.png` | Professional segment on same Home |
| `lab-12`…`lab-15` | Appearance: Atelier/Pulse/Luminous + light |
| `lab-16-home-light.png` | Home in light mode |
| `lab-17-home-after-restart.png` | Layout persisted (cash hidden; pending deliveries present) |

## Blockers (do not claim Pass)

- **Biometric opt-in / OS auth on device:** unlock host is cloud-path only; cloud mount failed (`The requested resource wasn't found`) after session restore; local-first lab has no unlock gate. Device reports `android.hardware.biometrics.face` but **no exercised Pass**.
- **Six industry profiles on device:** unit tests cover distinct defaults; device session used default mixed/gold inventory widgets — full six-profile UI walk not completed this session.
- **`com.zarplus.app` (non-suffix)** temporarily received lab APKs 20143/20144 during correction; local hydrate then failed on that package. Isolated `.p6lab` is the intended lab target going forward.
