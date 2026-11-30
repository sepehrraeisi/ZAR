# RC2 close-prep snapshot — 2026-11-30 overnight

Pre-fill only. **Do not close** before `2026-12-02T00:00:00Z`.

| Gate | Snapshot (~20:00 UTC) |
|---|---|
| Calendar ≥7d | Not yet (start 2026-11-25; earliest 2026-12-02) |
| P0/P1 in window | none |
| Health / NRestarts / loopback | exit 0 / 0 / `127.0.0.1:8090` |
| External probe | health 200, tlsDays **54**, offsite age **≈1.6h** |
| Off-site latest | `zar-20261130T182446Z` (local pull ok) |
| Dual-phone ≥20092 | mid-window Pass; re-verify on close day |
| Disposable PB min suites | Pass overnight (`SOAK-RC2-PB-SUITES-2026-11-30-overnight.md`) |

Draft packet: `SOAK-RC2-CLOSE-DRAFT-2026-12-02.md`.
