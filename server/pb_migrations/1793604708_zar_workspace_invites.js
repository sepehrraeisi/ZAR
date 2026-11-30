/// Pending workspace invites (membership invite v2).
/// Numbered below restore lineage tip `1793604800`.
/// Record API locked — mutations only via dedicated `/api/zar/workspace/invites/*`.

migrate((app) => {
  const workspace = app.findCollectionByNameOrId('zar_workspaces');
  const users = app.findCollectionByNameOrId('users');

  app.save(
    new Collection({
      name: 'zar_workspace_invites',
      type: 'base',
      listRule: null,
      viewRule: null,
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
          name: 'invitee',
          type: 'relation',
          required: true,
          collectionId: users.id,
          maxSelect: 1,
        },
        {
          name: 'invitedBy',
          type: 'relation',
          required: true,
          collectionId: users.id,
          maxSelect: 1,
        },
        {
          name: 'status',
          type: 'select',
          required: true,
          maxSelect: 1,
          values: ['pending', 'accepted', 'cancelled', 'declined'],
        },
        {
          name: 'respondedAt',
          type: 'date',
          required: false,
        },
      ],
      indexes: [
        'CREATE INDEX idx_zar_invites_workspace_status ON zar_workspace_invites (workspace, status)',
        'CREATE INDEX idx_zar_invites_invitee_status ON zar_workspace_invites (invitee, status)',
      ],
    }),
  );
}, (app) => {
  const collection = app.findCollectionByNameOrId('zar_workspace_invites');
  if (collection) {
    app.delete(collection);
  }
});
