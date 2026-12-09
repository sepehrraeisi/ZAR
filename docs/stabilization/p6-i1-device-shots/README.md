# P6-I1 device shots — moto e13

**Device:** `ZY22HS8MV4` (moto e13)  
**APK:** debug `com.zarplus.app` versionCode **20142** / versionName 1.0.0  
**Branch HEAD at install:** `6c418a3` (rebuild with `--build-number=20142`)  
**Date:** 2026-12-09  

| File | What |
| --- | --- |
| `01-launch.png` | Home (legacy shell; foundation lab flag off → customizable widget home not mounted) |
| `02-settings-hub.png` | Settings hub with Appearance + Backup entries |
| `03-appearance.png` | Appearance: Atelier / Pulse / Luminous + light/dark/system |
| `04-appearance-pulse-dark.png` | Pulse + dark selected |
| `05-home-after-theme.png` | Home after theme change |

## Explicit skips

- Biometric / Windows Hello Pass: **not exercised** on this run (local unlock host is cloud-shell path).
- Widget dashboard vertical slice: requires `ZAR_ACCOUNTING_FOUNDATION_LAB` (or foundation-enabled production path) — not enabled in this debug install.
- No customer / production data; empty local shop.
