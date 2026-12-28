/// E2-TX-15: capture-only observational stocktake records.
/// Numbered below restore lineage top 1793604800.
/// Lab/CI only — do NOT apply to production until cutover ADR + owner OK.
/// These rows are not financial events, journals, or physical movements.

migrate((app) => {
  const memberRule =
    '@request.auth.id != "" && workspace.members.id ?= @request.auth.id';
  const workspace = app.findCollectionByNameOrId('zar_workspaces');

  app.save(
    new Collection({
      name: 'zar_accounting_stocktake_observations',
      type: 'base',
      listRule: memberRule,
      viewRule: memberRule,
      createRule: null,
      updateRule: null,
      deleteRule: null,
      fields: [
        {
          name: 'id',
          type: 'text',
          required: true,
          primaryKey: true,
          autogeneratePattern: '[a-z0-9]{15}',
          hidden: false,
          pattern: '^[A-Za-z0-9_-]+$',
          min: 2,
          max: 255,
        },
        {
          name: 'workspace',
          type: 'relation',
          required: true,
          collectionId: workspace.id,
          maxSelect: 1,
        },
        {
          name: 'idempotencyKey',
          type: 'text',
          required: true,
          min: 1,
          max: 180,
        },
        {
          name: 'payloadFingerprint',
          type: 'text',
          required: true,
          min: 16,
          max: 128,
        },
        { name: 'data', type: 'json', required: true },
        { name: 'created', type: 'autodate', onCreate: true, onUpdate: false },
        { name: 'updated', type: 'autodate', onCreate: true, onUpdate: true },
      ],
      indexes: [
        'CREATE UNIQUE INDEX idx_zar_acct_stocktake_id ON zar_accounting_stocktake_observations (workspace, id)',
        'CREATE UNIQUE INDEX idx_zar_acct_stocktake_idem ON zar_accounting_stocktake_observations (workspace, idempotencyKey)',
      ],
    }),
  );
}, (app) => {
  try {
    const col = app.findCollectionByNameOrId(
      'zar_accounting_stocktake_observations',
    );
    if (col) app.delete(col);
  } catch (_) {
    // ignore
  }
});
