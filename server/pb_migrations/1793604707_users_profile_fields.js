/// Auth profile fields for membership invite lookup (displayName + phone).
/// Numbered below restore lineage tip `1793604800`.

migrate((app) => {
  const users = app.findCollectionByNameOrId('users');

  if (!users.fields.getByName('displayName')) {
    users.fields.add(
      new Field({
        name: 'displayName',
        type: 'text',
        required: false,
        max: 80,
      }),
    );
  }
  if (!users.fields.getByName('phone')) {
    users.fields.add(
      new Field({
        name: 'phone',
        type: 'text',
        required: false,
        max: 20,
      }),
    );
  }
  app.save(users);
}, (app) => {
  const users = app.findCollectionByNameOrId('users');
  const displayName = users.fields.getByName('displayName');
  if (displayName) {
    users.fields.removeById(displayName.id);
  }
  const phone = users.fields.getByName('phone');
  if (phone) {
    users.fields.removeById(phone.id);
  }
  app.save(users);
});
