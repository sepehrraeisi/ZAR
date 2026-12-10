# P6-I1 device shots (correction / stabilization)

**Status:** lab evidence only — P6-I1 **NOT ACCEPTED**.  
Prior `01-*.png` … `05-*.png` are **legacy / non-acceptance** (foundation lab off).

## Lab build

| Item | Value |
| --- | --- |
| Package | `com.zarplus.app.p6lab` |
| versionCode | **20146** |
| dart-defines | `ZAR_ACCOUNTING_FOUNDATION_LAB=true` (local-first for Home walk) |
| Device | moto e13 `ZY22HS8MV4` |
| Commits | `cbe360a` (redesign) · `f9241a3` (industry walk + auth test) |

## Key shots for owner review

| File | Content |
| --- | --- |
| `lab-compare-home-old-vs-new.png` | Old vs new Home |
| `lab-03-login.png` | New login |
| `lab-05-isolated-home.png` | New Home + nav + Simple/Pro |
| `lab-06`…`lab-09`, `lab-17` | Editor / add-hide-move / save / restart |
| `lab-12`…`lab-16` | Themes + light |
| `lab-industry-*.png` | Six industries + mixed |

## Blockers

- Biometric E2E on disposable PB lab: **open**
- Prefer `.p6lab` only; non-suffix hydrate fail documented in evidence
