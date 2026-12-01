/// Add PocketBase autodate created/updated on zar_workspace_invites.
/// Numbered below restore lineage tip `1793604800`.
/// Day-1 invite list sorted by `-created` needed these system fields.

migrate((app) => {
  const collection = app.findCollectionByNameOrId('zar_workspace_invites');
  if (!collection.fields.getByName('created')) {
    collection.fields.add(
      new Field({
        name: 'created',
        type: 'autodate',
        onCreate: true,
        onUpdate: false,
      }),
    );
  }
  if (!collection.fields.getByName('updated')) {
    collection.fields.add(
      new Field({
        name: 'updated',
        type: 'autodate',
        onCreate: true,
        onUpdate: true,
      }),
    );
  }
  app.save(collection);
}, (app) => {
  const collection = app.findCollectionByNameOrId('zar_workspace_invites');
  const created = collection.fields.getByName('created');
  if (created) {
    collection.fields.removeById(created.id);
  }
  const updated = collection.fields.getByName('updated');
  if (updated) {
    collection.fields.removeById(updated.id);
  }
  app.save(collection);
});
