/// Multi-cashbox slice 1 — named tills catalog + CAS revision field.
///
/// Numbered below restore lineage top `1793604800` and after catalog CAS
/// `1793604695`. Clients upsert via `/api/zar/write/upsert`.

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
      name: 'zar_cashboxes',
      type: 'base',
      listRule: memberRule,
      viewRule: memberRule,
      createRule: memberRule,
      updateRule: memberRule,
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
        { name: 'data', type: 'json', required: true },
        {
          name: 'revision',
          type: 'number',
          required: false,
          onlyInt: true,
          min: 1,
        },
      ],
      indexes: [
        'CREATE UNIQUE INDEX idx_zar_cashboxes_id ON zar_cashboxes (workspace, id)',
      ],
    }),
  );
}, (app) => {
  const collection = app.findCollectionByNameOrId('zar_cashboxes');
  if (collection) {
    app.delete(collection);
  }
});