/// P2.2: fulfilment history + policy/account catalog collections (lab).
/// Numbered below restore lineage top 1793604800.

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

  function makeCollection(name, extraIndexes) {
    app.save(
      new Collection({
        name: name,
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
          { name: 'created', type: 'autodate', onCreate: true, onUpdate: false },
          { name: 'updated', type: 'autodate', onCreate: true, onUpdate: true },
        ],
        indexes: [
          'CREATE UNIQUE INDEX idx_' + name + '_id ON ' + name + ' (workspace, id)',
        ].concat(extraIndexes || []),
      }),
    );
  }

  makeCollection('zar_accounting_fulfilments');
  makeCollection('zar_accounting_accounts');
  makeCollection('zar_accounting_policies');
}, (app) => {
  for (const name of [
    'zar_accounting_policies',
    'zar_accounting_accounts',
    'zar_accounting_fulfilments',
  ]) {
    const collection = app.findCollectionByNameOrId(name);
    if (collection) {
      app.delete(collection);
    }
  }
});
