# E1-A — ECC FALLBACK independent reviews (incl. correction gate)

**Mode:** Native ECC Task roles unavailable in this Cursor build → **FALLBACK** (role prompts / separate contexts).  
**Not** a claim of native ECC role execution.  
**E1-A status:** still **NOT ACCEPTED**.

## Correction-gate planning / TDD / verification (FALLBACK)

| Role | Activity | Result |
|------|----------|--------|
| planner | Read SoT + Engineering First ADR + independent review defects | Bounded correction plan; preserve architecture |
| tdd-guide | Independent fixtures E/F + p3c behavioral outbox before/with implementation | Red→green on obligation scope & permissions |
| code-reviewer | Diff vs write path, unavailable UX, mixed inventory authority | See findings below |
| security/database-reviewer | Command/query gates, zero-mutation denials, outbox atomicity | See findings below |
| verification-loop | `flutter analyze --no-fatal-infos`; full `flutter test`; five CI on tip | Recorded in evidence |

## Correction-gate code review findings

| Severity | Finding | Resolution |
|----------|---------|------------|
| MAJOR | p3c asserted obsolete direct bridge | Commands path + behavioral SQLite+outbox |
| MAJOR | Obligation remaining used present nets | `ZarObligationScope` shared; confirmed vs operational |
| MAJOR | Unavailable empty balance looked settled/zero | Nullable + `financialUnavailable` through People/detail/Quick Add/statement/Cashbox/Home |
| MAJOR | FX/coin/silver from operational projector under foundation | Canonical FX/silver/gold; coin+manufactured `ناموجود` |
| MAJOR | Thin permission contracts | `ZarFinancialPermissionGate` on commands + summary/person |
| MINOR | Carrying cost vs cashbox qty scope mismatch | Documented WAC current-layer note; E1 Core gap |
| MINOR | Reports hub still direct store consumer | Deferred (roles already used) |

## Security/database findings (correction)

| Severity | Finding | Resolution |
|----------|---------|------------|
| Major | Denied commands must not mutate ledger/outbox | D fixture: journals/movements/obligations unchanged |
| Major | Cross-workspace / revoked / missing workspace | Gate denial codes |
| Confirmed | Production foundation remains off; dual-write illegal | Retained |
| Confirmed | Quick Add with unified DB enqueues outbox | p3c behavioral |

## Residual blockers (E1-A NOT ACCEPTED)

- Manufactured vs melted gold distinct identity (E2).  
- Full manual JE product beyond ACC-11 surface.  
- Broader Dart↔PB parity.  
- Snapshot-dependent SKIPs.  
- Independent owner review of correction tip.

## Explicit statements

1. **ECC FALLBACK** planning, TDD, code review, security/database review, verification (not native ECC).  
2. No invented native agent activity.  
3. E1-A remains subject to independent review — **NOT ACCEPTED**.
