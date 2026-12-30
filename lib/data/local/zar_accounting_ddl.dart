/// Shared DDL for zar_acct_* tables (Drift schema 12 + sqlite3 lab openers).
/// Schema 3 adds declarative FOREIGN KEY relationships (PRAGMA foreign_keys=ON).
/// Schema 4 adds managerial market-rate quotes (no auto journals).
/// Schema 5 adds manufactured gold piece/SKU catalog (E2-B1 foundation).
/// Schema 6 adds manufactured commercial pricing snapshots (E2-B2).
/// Schema 7 adds melted-gold lot + assay provenance overlay (E2-C1; non-financial).
/// Schema 8 adds C3 movement-bound melted lot allocations (remaining derived).
/// Schema 9 adds C4 isolated lab authorization + no-loss policy provenance.
/// Schema 10 adds capture-only observational stocktake records (non-financial).
abstract final class ZarAccountingDdl {
  static const schemaVersion = 10;

  static const statements = <String>[
    '''
CREATE TABLE IF NOT EXISTS zar_acct_meta (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_policies (
  workspace_id TEXT NOT NULL,
  version TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  PRIMARY KEY (workspace_id, version)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_periods (
  period_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  label TEXT NOT NULL,
  starts_at TEXT NOT NULL,
  ends_at TEXT NOT NULL,
  locked INTEGER NOT NULL DEFAULT 0
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_accounts (
  account_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  account_type TEXT NOT NULL,
  parent_account_id TEXT,
  normal_balance TEXT NOT NULL,
  control_account INTEGER NOT NULL DEFAULT 0,
  system_role TEXT,
  posting_allowed INTEGER NOT NULL DEFAULT 1,
  active INTEGER NOT NULL DEFAULT 1,
  UNIQUE (workspace_id, code)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_events (
  event_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  payload_fingerprint TEXT NOT NULL,
  economic_type TEXT NOT NULL,
  effective_at TEXT NOT NULL,
  created_at TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'acknowledged',
  posting_seq INTEGER,
  UNIQUE (workspace_id, idempotency_key)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_journals (
  journal_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  document_number TEXT NOT NULL,
  effective_at TEXT NOT NULL,
  created_at TEXT NOT NULL,
  period_id TEXT NOT NULL,
  status TEXT NOT NULL,
  policy_version TEXT NOT NULL,
  engine_version TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  reverses_journal_id TEXT,
  memo TEXT,
  UNIQUE (workspace_id, period_id, document_number),
  FOREIGN KEY (event_id) REFERENCES zar_acct_events(event_id),
  FOREIGN KEY (reverses_journal_id) REFERENCES zar_acct_journals(journal_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_journal_lines (
  line_id TEXT PRIMARY KEY NOT NULL,
  journal_id TEXT NOT NULL,
  workspace_id TEXT NOT NULL,
  account_id TEXT NOT NULL,
  debit_toman TEXT NOT NULL,
  credit_toman TEXT NOT NULL,
  person_id TEXT,
  cashbox_id TEXT,
  branch_id TEXT,
  asset_identity_key TEXT,
  quantity_json TEXT,
  original_currency_code TEXT,
  valuation_rate TEXT,
  valuation_date TEXT,
  valuation_basis TEXT,
  source_document_id TEXT,
  memo TEXT,
  position INTEGER NOT NULL,
  FOREIGN KEY (journal_id) REFERENCES zar_acct_journals(journal_id),
  FOREIGN KEY (account_id) REFERENCES zar_acct_accounts(account_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_movements (
  movement_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  cashbox_id TEXT NOT NULL,
  asset_identity_key TEXT NOT NULL,
  quantity_delta TEXT NOT NULL,
  ownership TEXT NOT NULL,
  effective_at TEXT NOT NULL,
  cost_basis_ref TEXT,
  transfer_group_id TEXT,
  FOREIGN KEY (event_id) REFERENCES zar_acct_events(event_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_obligations (
  obligation_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  person_id TEXT NOT NULL,
  direction TEXT NOT NULL,
  asset_identity_key TEXT NOT NULL,
  opened_quantity TEXT NOT NULL,
  remaining_quantity TEXT NOT NULL,
  opened_at TEXT NOT NULL,
  is_open INTEGER NOT NULL,
  payload_json TEXT NOT NULL,
  FOREIGN KEY (event_id) REFERENCES zar_acct_events(event_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_obligation_fulfilments (
  fulfilment_id TEXT PRIMARY KEY NOT NULL,
  obligation_id TEXT NOT NULL,
  workspace_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  quantity TEXT NOT NULL,
  at TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  FOREIGN KEY (obligation_id) REFERENCES zar_acct_obligations(obligation_id),
  FOREIGN KEY (event_id) REFERENCES zar_acct_events(event_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_receipts (
  receipt_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  payload_fingerprint TEXT NOT NULL,
  posted_at TEXT NOT NULL,
  replayed INTEGER NOT NULL,
  payload_json TEXT NOT NULL,
  UNIQUE (workspace_id, idempotency_key),
  FOREIGN KEY (event_id) REFERENCES zar_acct_events(event_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_audits (
  audit_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  action TEXT NOT NULL,
  at TEXT NOT NULL,
  detail TEXT,
  FOREIGN KEY (event_id) REFERENCES zar_acct_events(event_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_cost_basis (
  basis_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  asset_identity_key TEXT NOT NULL,
  quantity TEXT NOT NULL,
  unit_cost_toman TEXT NOT NULL,
  method TEXT NOT NULL,
  payload_json TEXT NOT NULL
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_industry_config (
  workspace_id TEXT PRIMARY KEY NOT NULL,
  payload_json TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_user_prefs (
  workspace_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (workspace_id, user_id)
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_market_rates (
  quote_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  asset_identity_key TEXT NOT NULL,
  unit_price_toman TEXT NOT NULL,
  quoted_at TEXT NOT NULL,
  source_kind TEXT NOT NULL,
  fineness TEXT,
  unit_label TEXT NOT NULL DEFAULT 'g',
  source_label TEXT,
  actor_id TEXT
)''',
    'CREATE INDEX IF NOT EXISTS idx_acct_journals_ws_eff ON zar_acct_journals (workspace_id, effective_at)',
    'CREATE INDEX IF NOT EXISTS idx_acct_lines_account ON zar_acct_journal_lines (workspace_id, account_id)',
    'CREATE INDEX IF NOT EXISTS idx_acct_movements_cashbox ON zar_acct_movements (workspace_id, cashbox_id, asset_identity_key)',
    'CREATE INDEX IF NOT EXISTS idx_acct_events_idem ON zar_acct_events (workspace_id, idempotency_key)',
    'CREATE INDEX IF NOT EXISTS idx_acct_obl_person ON zar_acct_obligations (workspace_id, person_id, direction)',
    'CREATE INDEX IF NOT EXISTS idx_acct_market_rates_ws_asset ON zar_acct_market_rates (workspace_id, asset_identity_key, quoted_at)',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_mgold_catalog (
  workspace_id TEXT NOT NULL,
  identity_key TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  sealed_at TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  PRIMARY KEY (workspace_id, identity_key)
)''',
    'CREATE INDEX IF NOT EXISTS idx_acct_mgold_catalog_ws ON zar_acct_mgold_catalog (workspace_id)',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_mgold_pricing_snapshots (
  workspace_id TEXT NOT NULL,
  snapshot_id TEXT NOT NULL,
  identity_key TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  content_fingerprint TEXT NOT NULL,
  captured_at TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  PRIMARY KEY (workspace_id, snapshot_id)
)''',
    'CREATE INDEX IF NOT EXISTS idx_acct_mgold_pricing_ws ON zar_acct_mgold_pricing_snapshots (workspace_id)',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_melted_lots (
  workspace_id TEXT NOT NULL,
  lot_id TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  PRIMARY KEY (workspace_id, lot_id)
)''',
    'CREATE INDEX IF NOT EXISTS idx_acct_melted_lots_ws ON zar_acct_melted_lots (workspace_id)',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_melted_assays (
  workspace_id TEXT NOT NULL,
  assay_id TEXT NOT NULL,
  lot_id TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  recorded_at TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  content_fingerprint TEXT NOT NULL,
  PRIMARY KEY (workspace_id, assay_id)
)''',
    'CREATE INDEX IF NOT EXISTS idx_acct_melted_assays_lot ON zar_acct_melted_assays (workspace_id, lot_id, recorded_at)',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_melted_lot_bindings (
  workspace_id TEXT NOT NULL,
  binding_id TEXT NOT NULL,
  lot_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  movement_id TEXT NOT NULL,
  economic_asset_key TEXT NOT NULL,
  cashbox_id TEXT NOT NULL,
  ownership TEXT NOT NULL,
  quantity_grams TEXT NOT NULL,
  kind TEXT NOT NULL,
  bound_at TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  PRIMARY KEY (workspace_id, binding_id),
  UNIQUE (workspace_id, event_id, movement_id, lot_id)
)''',
    'CREATE INDEX IF NOT EXISTS idx_acct_melted_bindings_lot ON zar_acct_melted_lot_bindings (workspace_id, lot_id)',
    'CREATE INDEX IF NOT EXISTS idx_acct_melted_bindings_event ON zar_acct_melted_lot_bindings (workspace_id, event_id)',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_c4_lab_authorization (
  workspace_id TEXT PRIMARY KEY NOT NULL,
  lab_workspace_id TEXT NOT NULL,
  policy_id TEXT NOT NULL,
  policy_version TEXT NOT NULL,
  authorized_at TEXT NOT NULL,
  disposable INTEGER NOT NULL DEFAULT 1
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_c4_policy_provenance (
  workspace_id TEXT NOT NULL,
  event_id TEXT NOT NULL,
  policy_id TEXT NOT NULL,
  policy_version TEXT NOT NULL,
  kind TEXT NOT NULL,
  source_lot_id TEXT NOT NULL,
  dest_lot_id TEXT NOT NULL,
  source_asset_key TEXT NOT NULL,
  dest_asset_key TEXT NOT NULL,
  source_alloy_grams TEXT NOT NULL,
  dest_alloy_grams TEXT NOT NULL,
  allocated_carrying_toman TEXT NOT NULL,
  source_qty_after TEXT NOT NULL,
  source_carrying_after TEXT NOT NULL,
  dest_qty_after TEXT NOT NULL,
  dest_carrying_after TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  recorded_at TEXT NOT NULL,
  original_event_id TEXT,
  reversed_by_event_id TEXT,
  PRIMARY KEY (workspace_id, event_id)
)''',
    'CREATE INDEX IF NOT EXISTS idx_acct_c4_prov_ws ON zar_acct_c4_policy_provenance (workspace_id)',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_c4_lab_fixture_seal (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL
)''',
    '''
CREATE TABLE IF NOT EXISTS zar_acct_stocktake_observations (
  observation_id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL,
  cashbox_id TEXT NOT NULL,
  asset_identity_key TEXT NOT NULL,
  unit TEXT NOT NULL,
  ownership TEXT NOT NULL,
  cutoff_at TEXT NOT NULL,
  book_quantity TEXT NOT NULL,
  observed_quantity TEXT NOT NULL,
  difference TEXT NOT NULL,
  reason TEXT NOT NULL,
  actor_id TEXT NOT NULL,
  permission TEXT NOT NULL,
  recorded_at TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  payload_fingerprint TEXT NOT NULL,
  lineage TEXT NOT NULL,
  sync_status TEXT NOT NULL,
  effect_scope TEXT NOT NULL,
  capture_basis_json TEXT,
  authority_seal TEXT
)''',
    'CREATE UNIQUE INDEX IF NOT EXISTS idx_acct_stocktake_idem ON zar_acct_stocktake_observations (workspace_id, idempotency_key)',
    'CREATE INDEX IF NOT EXISTS idx_acct_stocktake_ws ON zar_acct_stocktake_observations (workspace_id)',
    "INSERT OR IGNORE INTO zar_acct_meta(key, value) VALUES ('schema_version', '10')",
    "INSERT OR REPLACE INTO zar_acct_meta(key, value) VALUES ('schema_version', '10')",
  ];
}
