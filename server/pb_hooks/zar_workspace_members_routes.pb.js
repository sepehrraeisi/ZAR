/// Workspace membership admin routes (owner-only add/remove).

routerAdd(
  'GET',
  '/api/zar/workspace/members/list',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.listMembers(e);
  },
  $apis.requireAuth('users'),
);

routerAdd(
  'POST',
  '/api/zar/workspace/members/add',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.addMember(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/workspace/members/remove',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.removeMember(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);