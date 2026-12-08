# ADR — Industry-Adaptive Experience / Business Profiles (P1)

**Status:** Accepted for isolated development (no production dual UX)  
**Date:** 2026-12-05  
**Branch:** `feature/unified-accounting-foundation`  
**Base:** `adb6329`

## Context

Owner confirmed ZAR must feel specialized per trade (FX, melted gold, jewelry, …) without forking the app or the accounting engine. No real customer financial data exists yet — clean configuration models are preferred over preserving experimental schemas.

## Decision

1. Two independent axes:
   - **Axis A — Experience Level:** Simple / Professional (`ZarAccountingUiMode`).
   - **Axis B — Business Profile:** activities + enabled trading assets (`ZarWorkspaceCapabilities` / `ZarBusinessProfile`).
2. Central type-safe configuration (`ZarFeatureRegistry`, trade/report form resolvers). No scattered page-level hardcodes for industry branching in P1.
3. Separate concerns:
   - workspace capabilities
   - enabled trading assets (new-entry gate)
   - per-user display preferences
   - security permissions (immutable via profile toggles)
   - `ZarAccountingPolicy` (never replaced by BusinessProfile)
   - readiness (ready / undeveloped / roadmap)
4. Disabling an asset or module gates **new** quick entry only; historical balances and journals remain visible in financial reports.
5. Adaptive Quick Add is configuration-first in P1 (`ZarAdaptiveExperience`); full specialized sheets/reports come later and must not be shown as finished when undeveloped.
6. Experimental ready paths in P1: **Currency + USD**, **Melted Gold**. Jewelry/silver/coins remain roadmap/undeveloped.

## Consequences

- Onboarding draft + prefs store ship as foundation; production shell wiring deferred.
- Identical accounting commands under different UI profiles must yield identical journals under the same policy (acceptance test #12).
- Clean init / future schema changes allowed without complex test-data migrations; report before any irreversible DB wipe.
