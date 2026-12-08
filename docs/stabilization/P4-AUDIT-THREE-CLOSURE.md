# P4 Audit Triage — Final Closure Addendum

Date: 2026-12-08  
Worktree: `ZAR-accounting-foundation`  
Published to GitHub on `feature/unified-accounting-foundation` (no merge / no prod / no P5).

## Verdict

**P4 remains CLOSED** after independent-audit remediation of three findings.

| # | Finding | Fix | Evidence | Status |
|---|---------|-----|----------|--------|
| 1 | UI-path test faked outbox ack in SQLite | Real lab PB: v11 JSON → independent restore → `ZarCloudOfflineRepository.drainOutbox` (HTTP `/api/zar/accounting/post`) twice | before=0, after1=1, after2=1 (lab evidence kept local); test `zar_backup_v11_live_drain_test.dart` (requires `ZAR_LAB_*` env) | **PASS** |
| 2 | `zar_deal_coin_lines` / `zar_settlement_coin_lines` wiped on restore but not exported | Export + restore both child tables; round-trip test | `zar_backup_coin_lines_roundtrip_test.dart` | **PASS** |
| 3 | v11 `accountingComplete` skipped owner password | UI always re-auths when signed in; manager `requireOwnerConfirmation`; cloud shell wires `confirmPassword` → `authWithPassword` | `zar_backup_v11_owner_auth_test.dart`; `backup_screen.dart` / `zar_backup_manager.dart` / `zar_cloud_shell.dart` | **PASS** |

## Live drain numbers (sanitized)

```json
{
  "idempotencyKey": "qa:n-v11-live-drain-<timestamp>",
  "beforeServer": 0,
  "afterFirstDrain": 1,
  "afterSecondDrain": 1
}
```

Owner confirmation is required even for format-complete v11; completeness ≠ authority.
