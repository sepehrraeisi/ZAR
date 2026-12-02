/// Period lock slice 1 — locked accounting windows per workspace.
///
/// Numbered below restore lineage tip `1793604800` and after OTP `1793604710`.
/// Lock via `/api/zar/period/lock` (owner only). Reads via snapshot.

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
      name: 'zar_periods',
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
        'CREATE UNIQUE INDEX idx_zar_periods_id ON zar_periods (workspace, id)',
      ],
    }),
  );
}, (app) => {
  const collection = app.findCollectionByNameOrId('zar_periods');
  if (collection) {
    app.delete(collection);
  }
});
