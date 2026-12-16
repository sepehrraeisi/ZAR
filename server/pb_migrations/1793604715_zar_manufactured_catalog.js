/// E2-B5.2: durable manufactured unique-piece catalog + pricing snapshots.
/// Numbered below restore lineage top 1793604800.
/// Lab/CI only — do NOT apply to production until cutover ADR + owner OK.
/// Shared industry configuration remains E3; this is workspace-scoped storage.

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
      name: 'zar_manufactured_catalog',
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
        'CREATE UNIQUE INDEX idx_zar_manufactured_catalog_id ON zar_manufactured_catalog (workspace, id)',
        'CREATE UNIQUE INDEX idx_zar_manufactured_catalog_asset ON zar_manufactured_catalog (workspace, assetIdentityKey)',
      ],
    }),
  );

  app.save(
    new Collection({
      name: 'zar_manufactured_pricing_snapshots',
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
        'CREATE UNIQUE INDEX idx_zar_manufactured_pricing_snapshots_id ON zar_manufactured_pricing_snapshots (workspace, id)',
        'CREATE INDEX idx_zar_manufactured_pricing_snapshots_asset ON zar_manufactured_pricing_snapshots (workspace, assetIdentityKey)',
      ],
    }),
  );
}, (app) => {
  try {
    const snaps = app.findCollectionByNameOrId(
      'zar_manufactured_pricing_snapshots',
    );
    if (snaps) app.delete(snaps);
  } catch (_) {
    // ignore
  }
  try {
    const catalog = app.findCollectionByNameOrId('zar_manufactured_catalog');
    if (catalog) app.delete(catalog);
  } catch (_) {
    // ignore
  }
});
