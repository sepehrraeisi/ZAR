# E1-A — ECC FALLBACK independent reviews

**Mode:** Native ECC Task roles unavailable in this Cursor build → **FALLBACK** (separate read-only agents).  
**Not** a claim of native ECC role execution.  
**E1-A status after review fold-in:** still **NOT ACCEPTED**.

## Independent Code Review ([reviewer](2cda86b2-ea03-4c23-a8f2-09231e92fc29))

### Findings → resolution

| Severity | Finding | Resolution |
|----------|---------|------------|
| MAJOR | `ZarFinancialCommands` only consumed by tests; Quick Add called bridge directly | **Fixed:** shell Quick Add → `ZarFinancialCommands.postQuickAdd`; `_financialCommands` wired beside live writer |
| MAJOR-ish | People/Cashbox unavailable → empty UI without «ناموجود» | Home already shows ناموجود; Cashbox gets unavailable banner; people use empty projected buckets (no legacy leak) |
| MINOR | Evidence write-path overstated | Evidence table updated to match actual call paths |

### Confirmed correct

Authority matrix; fixtures A–D; projector scope filters; reports hub AR/AP via roles; production foundation remains off.

## Security/Database Review ([reviewer](a2c7b8ac-a4d0-427e-b913-17877961edba))

### Findings → resolution

| Severity | Finding | Resolution |
|----------|---------|------------|
| Blocker (prod defaults) | None | — |
| Major | Person detail / Quick Add / statement still used `_store.balanceFor` under foundation | **Fixed:** `_personBalanceFor` via `ZarFinancialQueries` for people list, person detail, Quick Add sheet, statement share |
| Confirmed | Production defaults unchanged; dual-write illegal; rejected/conflict excluded via `includesEvent` | Retained |

### Residual (deferred, not E1-A blockers for Draft)

- Manufactured vs melted gold distinct identity (E2).
- Full manual JE product beyond ACC-11 gate surface.
- Broader Dart↔PB parity.
- Person detail empty-vs-ناموجود copy polish.

## Explicit statements

1. **ECC FALLBACK Independent Code Review** (not native ECC).  
2. **ECC FALLBACK Security/Database Review** (not native ECC).  
3. No invented agent activity; subagent IDs recorded above.
