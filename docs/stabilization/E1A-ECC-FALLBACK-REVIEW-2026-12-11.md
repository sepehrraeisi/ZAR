# E1-A — ECC FALLBACK independent reviews

**Mode:** Native ECC Task roles unavailable in this Cursor build → **FALLBACK** (separate read-only agents).  
**Not** a claim of native ECC role execution.  
**E1-A status after review fold-in:** still **NOT ACCEPTED**.

## Independent Code Review ([reviewer](2cda86b2-ea03-4c23-a8f2-09231e92fc29))

### Findings → resolution

| Severity | Finding | Resolution |
|----------|---------|------------|
| MAJOR | `ZarFinancialCommands` test-only; Quick Add → bridge | **Fixed:** `cmds.postQuickAdd`; p3c source-wiring test updated |
| MAJOR | People/Cashbox empty looked settled | **Fixed:** Cashbox ناموجود copy; People `financialUnavailable` banner + not counted settled |
| MAJOR | Person detail / Quick Add / statement `_store.balanceFor` | **Fixed:** `_personBalanceFor` via queries |
| MINOR | Reports hub bypasses `ZarFinancialQueries` | **Deferred** (roles used; full port envelope later) |
| MINOR | Evidence write-path overstated | Corrected in evidence + this fold-in |

### Confirmed correct

Authority matrix; fixtures A–D; projector scope filters; reports hub AR/AP via roles; production foundation remains off.

## Security/Database Review ([reviewer](a2c7b8ac-a4d0-427e-b913-17877961edba))

### Findings → resolution

| Severity | Finding | Resolution |
|----------|---------|------------|
| Blocker (prod defaults) | None | — |
| Major | Person detail / Quick Add / statement `_store.balanceFor` under foundation | **Fixed:** `_personBalanceFor` on list, detail, Quick Add, statement |
| Major | Thin application write gates on trade/collection | **Documented:** domain `assertFinancialPoster` + owner grant; ACC-11 surface only for manual JE |
| Confirmed | Production defaults unchanged; dual-write illegal; rejected/conflict excluded via `includesEvent` | Retained |

### Residual (deferred — E1-A remains NOT ACCEPTED)

- Manufactured vs melted gold distinct identity (E2).
- Full manual JE product beyond ACC-11 gate surface.
- Broader Dart↔PB parity; reports hub full query envelope.
- CI: p3c source-wiring assertion updated after write-path indirection ([CI investigator](88bab856-6fd7-40d6-8b32-8cdb25948fa4)).

## Explicit statements

1. **ECC FALLBACK Independent Code Review** (not native ECC).  
2. **ECC FALLBACK Security/Database Review** (not native ECC).  
3. No invented agent activity; subagent IDs recorded above.
