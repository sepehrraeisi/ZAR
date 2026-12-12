# E1-A — ECC FALLBACK reviews (residual integrity)

**Mode:** Native ECC Task roles unavailable → **FALLBACK**.  
**E1-A status:** still **NOT ACCEPTED**.

## Residual integrity (vs tip `f0c3395`)

| Role | Finding | Resolution |
|------|---------|------------|
| planner | Two residual defects only | No E0/E1 Core expansion |
| tdd-guide | J1 asOf Expected incomplete; K1 deny+zero-mutation+independent buy | Fixtures before impl |
| code-reviewer | asOf skipped durable check; Quick Add Home path ungated | Scope always checks durable; commands gate balance-dependent ops |
| security/database | Deny before writer/opsWriter | `person_balance_incomplete`; journals/movements/obligations/outbox unchanged |
| verification | analyze + 701/2 + five CI | Evidence + PR #190 |

## Residual blockers

- E1 Core / E2 / GATE-06 / foundation production.  
- Snapshot SKIPs (2).  
- Broader Dart↔PB parity.  
- Full shell Quick Add widget E2E (documented limitation).  
- Independent owner acceptance.

## Explicit statements

1. ECC **FALLBACK** only — not native multi-agent.  
2. No invented native ECC activity.  
3. E1-A **NOT ACCEPTED**.
