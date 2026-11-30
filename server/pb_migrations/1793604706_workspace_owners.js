/// Workspace `owners` relation + immutability lock extension (membership admin slice 1).
///
/// Numbered below restore lineage top `1793604800`. Fresh installs rely on
/// `1793604800_transactional_restore.js` locking `owners` too; this migration
/// backfills production rows that already passed restore lock.

const memberUpdateRule =
  '@request.auth.id != "" && members.id ?= @request.auth.id';
const lockedMemberUpdateRule =
  memberUpdateRule +
  ' && @request.body.members:changed = false && @request.body.owners:changed = false';

function zarOwnersInferPrimary(members, workspaceId) {
  const ids = [];
  for (let i = 0; i < members.length; i++) {
    ids.push(String(members[i]));
  }
  if (ids.length === 0) {
    return null;
  }
  if (
    typeof workspaceId === 'string' &&
    workspaceId.indexOf('ws') === 0 &&
    workspaceId.length > 2
  ) {
    const candidate = workspaceId.substring(2);
    for (let i = 0; i < ids.length; i++) {
      if (ids[i] === candidate) {
        return candidate;
      }
    }
  }
  return ids[0];
}

migrate((app) => {
  const workspaces = app.findCollectionByNameOrId('zar_workspaces');
  const users = app.findCollectionByNameOrId('users');

  if (!workspaces.fields.getByName('owners')) {
    workspaces.fields.add(
      new Field({
        name: 'owners',
        type: 'relation',
        required: false,
        collectionId: users.id,
        maxSelect: 1,
      }),
    );
    app.save(workspaces);
  }

  const rows = app.findRecordsByFilter('zar_workspaces', '', '-id', 5000, 0);
  for (let i = 0; i < rows.length; i++) {
    const row = rows[i];
    const owners = row.get('owners') || [];
    if (owners.length === 0) {
      const members = row.get('members') || [];
      const ownerId = zarOwnersInferPrimary(members, row.getString('id'));
      if (ownerId) {
        row.set('owners', [ownerId]);
        app.save(row);
      }
    }
  }

  const current = String(workspaces.updateRule);
  if (
    current === lockedMemberUpdateRule ||
    current ===
      memberUpdateRule + ' && @request.body.members:changed = false'
  ) {
    workspaces.updateRule = lockedMemberUpdateRule;
    app.save(workspaces);
  }
}, (app) => {
  const workspaces = app.findCollectionByNameOrId('zar_workspaces');
  const field = workspaces.fields.getByName('owners');
  if (field) {
    workspaces.fields.removeById(field.id);
    app.save(workspaces);
  }
  const current = String(workspaces.updateRule);
  const legacyLocked =
    memberUpdateRule + ' && @request.body.members:changed = false';
  if (current === lockedMemberUpdateRule) {
    workspaces.updateRule = legacyLocked;
    app.save(workspaces);
  }
});