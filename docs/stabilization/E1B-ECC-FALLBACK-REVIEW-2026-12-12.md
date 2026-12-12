# E1-B — ECC FALLBACK reviews

**Mode:** Native ECC Task roles unavailable → **FALLBACK**.  
**E1-B status:** **NOT ACCEPTED**.

| Role | Finding | Resolution |
|------|---------|------------|
| planner | Invert DTO ownership only; stack on E1-A | Branch `feature/e1b-layer-boundaries` |
| architect | Domain↛application for customer/cash projections | Models moved to domain; queries keep authority |
| tdd-guide | Boundary + exact-value + deny-null fixtures first | `zar_e1b_layer_boundaries_test.dart` |
| code-reviewer | Real consumers required; no rename-only | Queries/adapters/legacy re-exports wired |
| security/database | No auth widening; denied still null | Queries unchanged deny path |
| verification | analyze + full test + five CI | Evidence |

## Explicit statements

1. ECC **FALLBACK** only.  
2. No invented native ECC activity.  
3. E1-B **NOT ACCEPTED**.  
4. E1-A remains ACCEPTED DEV-SCOPE ONLY at `d70521f`; not reopened.
