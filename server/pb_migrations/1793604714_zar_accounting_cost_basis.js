/// P4-Final: durable cost-basis layers (moving weighted average).
/// Numbered below restore lineage top 1793604800.
/// Lab/CI only — do NOT apply to production until cutover ADR + owner OK.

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

  app.save(
    new Collection({
      name: 'zar_accounting_cost_basis',
      type: 'base',
      listRule: memberRule,
      viewRule: memberRule,
      createRule: null,
      updateRule: null,
      deleteRule: null,
      fields: [
        Object.assign({}, idField),
        {
          name: 'workspace',
          type: 'relation',
          required: true,
          collectionId: workspace.id,
          maxSelect: 1,
        },
        {
          name: 'assetIdentityKey',
          type: 'text',
          required: true,
          min: 1,
          max: 120,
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
      ],
      indexes: [
        'CREATE UNIQUE INDEX idx_zar_accounting_cost_basis_id ON zar_accounting_cost_basis (workspace, id)',
        'CREATE UNIQUE INDEX idx_zar_accounting_cost_basis_asset ON zar_accounting_cost_basis (workspace, assetIdentityKey)',
      ],
    }),
  );
}, (app) => {
  const collection = app.findCollectionByNameOrId('zar_accounting_cost_basis');
  if (collection) {
    app.delete(collection);
  }
});
