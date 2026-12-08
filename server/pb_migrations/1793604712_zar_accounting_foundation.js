/// Experimental accounting collections (P2/P2.1). Numbered below restore lineage
/// top 1793604800. Record API writes denied by hooks; use /api/zar/accounting/post.
/// Do NOT apply to production until cutover ADR + owner OK.
///
/// P2.1: dedicated idempotencyKey field + unique index for concurrent safety.

migrate((app) => {
  const memberRule =
    '@request.auth.id != "" && workspace.members.id ?= @request.auth.id';
  const workspace = app.findCollectionByNameOrId('zar_workspaces');

  const idField = {
    name: 'id',
    type: 'text',
    required: true,
    primaryKey: true,
    autogeneratePattern: '[a-z0-9]{15}',
    hidden: false,
    pattern: '^[A-Za-z0-9_-]+$',
    min: 2,
    max: 255,
  };

  function makeCollection(name, extraFields, extraIndexes) {
    const fields = [
      Object.assign({}, idField),
      {
        name: 'workspace',
        type: 'relation',
        required: true,
        collectionId: workspace.id,
        maxSelect: 1,
      },
      { name: 'data', type: 'json', required: true },
      {
        name: 'revision',
        type: 'number',
        required: false,
        onlyInt: true,
        min: 1,
      },
      { name: 'created', type: 'autodate', onCreate: true, onUpdate: false },
      { name: 'updated', type: 'autodate', onCreate: true, onUpdate: true },
    ].concat(extraFields || []);
    const indexes = [
      'CREATE UNIQUE INDEX idx_' + name + '_id ON ' + name + ' (workspace, id)',
    ].concat(extraIndexes || []);
    app.save(
      new Collection({
        name: name,
        type: 'base',
        listRule: memberRule,
        viewRule: memberRule,
        createRule: null,
        updateRule: null,
        deleteRule: null,
        fields: fields,
        indexes: indexes,
      }),
    );
  }

  makeCollection(
    'zar_accounting_events',
    [
      {
        name: 'idempotencyKey',
        type: 'text',
        required: true,
        min: 1,
        max: 200,
      },
      {
        name: 'payloadFingerprint',
        type: 'text',
        required: true,
        min: 16,
        max: 128,
      },
    ],
    [
      'CREATE UNIQUE INDEX idx_zar_accounting_events_idem ON zar_accounting_events (workspace, idempotencyKey)',
    ],
  );
  makeCollection('zar_accounting_journals');
  makeCollection('zar_accounting_movements');
  makeCollection('zar_accounting_receipts');
  makeCollection('zar_accounting_obligations');
  makeCollection('zar_accounting_audits');
}, (app) => {
  for (const name of [
    'zar_accounting_audits',
    'zar_accounting_obligations',
    'zar_accounting_receipts',
    'zar_accounting_movements',
    'zar_accounting_journals',
    'zar_accounting_events',
  ]) {
    const collection = app.findCollectionByNameOrId(name);
    if (collection) {
      app.delete(collection);
    }
  }
});
