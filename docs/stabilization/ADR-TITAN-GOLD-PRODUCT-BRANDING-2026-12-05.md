# ADR — Titan Gold product identity (branding centralization)

**Status:** Proposed (no broad UI rewrite in P2.1)  
**Date:** 2026-12-05  
**Product:** Titan Gold / تایتان گلد (repo codename remains ZAR)

## Decision

1. User-facing official names:
   - FA: `تایتان گلد`
   - EN: `Titan Gold`
2. Keep internal identifiers (`zar_*`, package names, applicationIds) unchanged unless a dedicated rename program is approved.
3. Centralize display strings through `lib/features/theme/zar_brand.dart` (already has `zarProductBrandName = 'تایتان گلد'`).
4. Add (later P3+) `zarProductBrandNameEn = 'Titan Gold'` and migrate scattered UI copy (`ZAR+` in notification_center, backup codec `app: 'ZAR+'`, error strings) behind getters — do **not** change backup magic `app` field without a versioned migration.

## Inventory (P2.1 scan)

| Area | Current | Action |
|------|---------|--------|
| `zar_brand.dart` | تایتان گلد | Keep as FA SoT |
| Notifications | mix تایتان گلد / ZAR+ | Later unify to brand getters |
| Backup codec | `app: 'ZAR+'` | Keep for compatibility; document as internal format id |
| Docs/AGENTS | ZAR+ | Repo docs OK; product docs say Titan Gold |

## Non-goal

No launcher/icon/theme redesign in P2.1.
