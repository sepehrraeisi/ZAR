/// Workspace membership admin + invite v2 + profile routes.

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

routerAdd(
  'GET',
  '/api/zar/users/lookup',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.lookupUsers(e);
  },
  $apis.requireAuth('users'),
);

routerAdd(
  'GET',
  '/api/zar/users/profile',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.getProfile(e);
  },
  $apis.requireAuth('users'),
);

routerAdd(
  'POST',
  '/api/zar/users/profile',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.updateProfile(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(16 * 1024),
);

routerAdd(
  'GET',
  '/api/zar/workspace/invites/list',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.listWorkspaceInvites(e);
  },
  $apis.requireAuth('users'),
);

routerAdd(
  'GET',
  '/api/zar/workspace/invites/mine',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.listMyInvites(e);
  },
  $apis.requireAuth('users'),
);

routerAdd(
  'POST',
  '/api/zar/workspace/invites/create',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.createInvite(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/workspace/invites/cancel',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.cancelInvite(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/workspace/invites/accept',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.acceptInvite(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/workspace/invites/decline',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.declineInvite(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

routerAdd(
  'GET',
  '/api/zar/workspace/mine',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.listMyWorkspaces(e);
  },
  $apis.requireAuth('users'),
);

routerAdd(
  'POST',
  '/api/zar/workspace/switch',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.switchWorkspace(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(16 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/workspace/rename',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.renameWorkspace(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(16 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/auth/resolve-identity',
  (e) => {
    const members = require(`${__hooks}/zar_workspace_members.js`);
    return members.resolveIdentity(e);
  },
  $apis.bodyLimit(8 * 1024),
);
