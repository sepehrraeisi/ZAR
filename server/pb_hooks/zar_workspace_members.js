/// `/api/zar/workspace/members/*` — owner-only membership admin with CAS + receipts.

const ZAR_MEMBERS_ID_PATTERN = /^[A-Za-z0-9_-]{2,255}$/;
const ZAR_MEMBERS_KEY_PATTERN = /^[A-Za-z0-9_-]{16,128}$/;
const ZAR_MEMBERS_HASH_PATTERN = /^[a-f0-9]{64}$/;
const ZAR_MEMBERS_EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function zarMembersCanonicalJson(value) {
  if (value === null || typeof value !== 'object') {
    return JSON.stringify(value);
  }
  if (Array.isArray(value)) {
    return '[' + value.map(zarMembersCanonicalJson).join(',') + ']';
  }
  const keys = Object.keys(value).sort();
  const parts = [];
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    parts.push(JSON.stringify(key) + ':' + zarMembersCanonicalJson(value[key]));
  }
  return '{' + parts.join(',') + '}';
}

function zarMembersIsObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function zarMembersStringIds(raw) {
  const out = [];
  if (raw === null || raw === undefined || raw === '') {
    return out;
  }
  if (typeof raw === 'string') {
    return [raw];
  }
  if (!Array.isArray(raw)) {
    if (typeof raw === 'object' && raw.id) {
      return [String(raw.id)];
    }
    return out;
  }
  for (let i = 0; i < raw.length; i++) {
    const item = raw[i];
    if (item !== null && typeof item === 'object' && item.id) {
      out.push(String(item.id));
    } else {
      out.push(String(item));
    }
  }
  return out;
}

function zarMembersContains(ids, value) {
  const needle = String(value);
  for (let i = 0; i < ids.length; i++) {
    if (ids[i] === needle) {
      return true;
    }
  }
  return false;
}

function zarMembersReadEpoch(workspace) {
  const raw = workspace.get('epoch');
  if (raw === null || raw === undefined || raw === '') {
    return 0;
  }
  const parsed = Number(raw);
  if (!Number.isSafeInteger(parsed) || parsed < 0) {
    return 0;
  }
  return parsed;
}

function zarMembersInferOwnerId(workspace) {
  const owners = zarMembersStringIds(workspace.get('owners'));
  if (owners.length > 0) {
    return owners[0];
  }
  const workspaceId = workspace.getString('id');
  if (typeof workspaceId === 'string' && workspaceId.indexOf('ws') === 0) {
    return workspaceId.substring(2);
  }
  const members = zarMembersStringIds(workspace.get('members'));
  return members.length > 0 ? members[0] : null;
}

function zarMembersActorIsOwner(workspace, actorId) {
  const ownerId = zarMembersInferOwnerId(workspace);
  return ownerId !== null && ownerId === actorId;
}

function zarMembersEnsureOwner(app, workspace, actorId) {
  if (!zarMembersActorIsOwner(workspace, actorId)) {
    throw new ForbiddenError('Only the workspace owner can manage members.');
  }
  const members = zarMembersStringIds(workspace.get('members'));
  if (!zarMembersContains(members, actorId)) {
    throw new ForbiddenError('Not a workspace member.');
  }
}

function zarMembersFindReceipt(app, workspaceId, idempotencyKey) {
  const matches = app.findRecordsByFilter(
    'zar_write_receipts',
    'workspace = {:workspace} && idempotencyKey = {:key}',
    'id',
    1,
    0,
    { workspace: workspaceId, key: idempotencyKey },
  );
  return matches.length === 0 ? null : matches[0];
}

function zarMembersReceiptResponse(receipt, replayed) {
  const raw = receipt.get('responseRecord');
  const record = typeof raw === 'string' ? JSON.parse(raw) : raw;
  return {
    replayed: replayed,
    collection: receipt.getString('collection'),
    record: record,
    revision: receipt.getInt('responseRevision'),
  };
}

function zarMembersRequestHash(action, workspaceId, payload) {
  return $security.sha256(
    zarMembersCanonicalJson({
      action: action,
      workspaceId: workspaceId,
      payload: payload,
    }),
  );
}

function zarMembersSaveReceipt(
  txApp,
  workspaceId,
  actorId,
  idempotencyKey,
  action,
  requestHash,
  publicRecord,
) {
  const receipts = txApp.findCollectionByNameOrId('zar_write_receipts');
  const receipt = new Record(receipts);
  receipt.set('workspace', workspaceId);
  receipt.set('actor', actorId);
  receipt.set('idempotencyKey', idempotencyKey);
  receipt.set('collection', 'zar_workspaces');
  receipt.set('recordId', workspaceId);
  receipt.set('requestHash', requestHash);
  receipt.set('responseRevision', publicRecord.epoch);
  receipt.set('responseRecord', publicRecord);
  txApp.save(receipt);
}

function zarMembersPublicWorkspace(workspace) {
  return {
    id: workspace.getString('id'),
    members: zarMembersStringIds(workspace.get('members')),
    owners: zarMembersStringIds(workspace.get('owners')),
    epoch: zarMembersReadEpoch(workspace),
  };
}

function zarMembersFindUserByEmail(app, email) {
  const matches = app.findRecordsByFilter(
    'users',
    'email = {:email}',
    'id',
    2,
    0,
    { email: email },
  );
  if (matches.length === 0) {
    return null;
  }
  if (matches.length > 1) {
    throw new BadRequestError('Email is ambiguous.');
  }
  return matches[0];
}

/// First-time pin only (bootstrap / legacy add). Rejects switching away.
function zarMembersPinUser(txApp, user, workspaceId) {
  const current = user.getString('workspace');
  if (current && current !== workspaceId) {
    throw new ApiError(
      409,
      JSON.stringify({
        code: 'workspace_already_pinned',
        recordId: user.getString('id'),
        currentWorkspaceId: current,
        requestedWorkspaceId: workspaceId,
      }),
    );
  }
  if (current !== workspaceId) {
    user.set('workspace', workspaceId);
    txApp.save(user);
  }
}

/// Active-pin switch: membership may span many workspaces; pin is the open one.
function zarMembersSwitchPin(txApp, user, workspaceId) {
  const current = user.getString('workspace');
  if (current === workspaceId) {
    return;
  }
  user.set('workspace', workspaceId);
  txApp.save(user);
}

function zarMembersMaskEmail(email) {
  if (typeof email !== 'string' || !email) return null;
  const at = email.indexOf('@');
  if (at <= 0) return '***';
  const local = email.substring(0, at);
  const domain = email.substring(at + 1);
  if (local.length <= 2) {
    return local.charAt(0) + '***@' + domain;
  }
  return local.substring(0, 3) + '***@' + domain;
}

function zarMembersMaskPhone(phone) {
  const digits = zarMembersNormalizePhone(phone || '');
  if (digits.length < 4) return null;
  return '******' + digits.substring(digits.length - 4);
}

function zarMembersIsSyntheticPhoneEmail(email) {
  return (
    typeof email === 'string' &&
    email.toLowerCase().endsWith('@phone.zar.local')
  );
}

function zarMembersUnpinUser(txApp, user, workspaceId) {
  const current = user.getString('workspace');
  if (current === workspaceId) {
    user.set('workspace', '');
    txApp.save(user);
  }
}

function zarMembersList(e) {
  const actorId = e.auth.id;
  const workspaceId = e.requestInfo().query.workspaceId;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }

  const workspace = e.app.findRecordById('zar_workspaces', workspaceId);
  const members = zarMembersStringIds(workspace.get('members'));
  if (!zarMembersContains(members, actorId)) {
    throw new ForbiddenError('Not a workspace member.');
  }

  const owners = zarMembersStringIds(workspace.get('owners'));
  const actorIsOwner = zarMembersActorIsOwner(workspace, actorId);
  const ownerId = zarMembersInferOwnerId(workspace);
  const rows = [];
  for (let i = 0; i < members.length; i++) {
    const userId = members[i];
    const user = e.app.findRecordById('users', userId);
    const email = user.getString('email');
    rows.push({
      userId: userId,
      email: actorIsOwner ? email : null,
      displayName: user.getString('displayName') || null,
      role: ownerId === userId ? 'owner' : 'member',
    });
  }
  return e.json(200, {
    workspaceId: workspaceId,
    actorIsOwner: actorIsOwner,
    members: rows,
    epoch: zarMembersReadEpoch(workspace),
  });
}

function zarMembersAdd(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }

  const workspaceId = body.workspaceId;
  const expectedEpoch = body.expectedEpoch;
  const idempotencyKey = body.idempotencyKey;
  const email = body.email;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }
  if (!Number.isSafeInteger(expectedEpoch) || expectedEpoch < 0) {
    throw new BadRequestError('expectedEpoch is invalid.');
  }
  if (
    typeof idempotencyKey !== 'string' ||
    !ZAR_MEMBERS_KEY_PATTERN.test(idempotencyKey)
  ) {
    throw new BadRequestError('Idempotency key is invalid.');
  }
  if (typeof email !== 'string' || !ZAR_MEMBERS_EMAIL_PATTERN.test(email)) {
    throw new BadRequestError('email is invalid.');
  }

  let response = null;
  e.app.runInTransaction((txApp) => {
    const workspace = txApp.findRecordById('zar_workspaces', workspaceId);
    zarMembersEnsureOwner(txApp, workspace, actorId);

    const currentEpoch = zarMembersReadEpoch(workspace);
    if (currentEpoch !== expectedEpoch) {
      throw new ApiError(
        409,
        JSON.stringify({
          code: 'stale_epoch',
          workspaceId: workspaceId,
          expectedEpoch: expectedEpoch,
          currentEpoch: currentEpoch,
        }),
      );
    }

    const targetUser = zarMembersFindUserByEmail(txApp, email);
    if (!targetUser) {
      throw new NotFoundError('No registered user exists for that email.');
    }
    const targetId = targetUser.getString('id');

    const members = zarMembersStringIds(workspace.get('members'));
    const owners = zarMembersStringIds(workspace.get('owners'));
    const alreadyMember = zarMembersContains(members, targetId);

    const requestHash = zarMembersRequestHash('add', workspaceId, {
      email: email,
      targetUserId: targetId,
      expectedEpoch: expectedEpoch,
    });
    if (!ZAR_MEMBERS_HASH_PATTERN.test(requestHash)) {
      throw new BadRequestError('Request hash is invalid.');
    }

    const existingReceipt = zarMembersFindReceipt(
      txApp,
      workspaceId,
      idempotencyKey,
    );
    if (existingReceipt) {
      if (existingReceipt.getString('requestHash') !== requestHash) {
        throw new ApiError(
          409,
          JSON.stringify({
            code: 'idempotency_payload_mismatch',
            workspaceId: workspaceId,
          }),
        );
      }
      response = zarMembersReceiptResponse(existingReceipt, true);
      return;
    }

    if (!alreadyMember) {
      members.push(targetId);
      workspace.set('members', members);
    }
    if (owners.length === 0) {
      workspace.set('owners', [zarMembersInferOwnerId(workspace) || actorId]);
    }
    const nextEpoch = currentEpoch + 1;
    workspace.set('epoch', nextEpoch);
    txApp.save(workspace);
    zarMembersPinUser(txApp, targetUser, workspaceId);

    const publicRecord = zarMembersPublicWorkspace(workspace);
    zarMembersSaveReceipt(
      txApp,
      workspaceId,
      actorId,
      idempotencyKey,
      'add',
      requestHash,
      publicRecord,
    );
    response = {
      replayed: false,
      collection: 'zar_workspaces',
      record: publicRecord,
      revision: nextEpoch,
      addedUserId: alreadyMember ? null : targetId,
    };
  });

  return e.json(200, response);
}

function zarMembersRemove(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }

  const workspaceId = body.workspaceId;
  const expectedEpoch = body.expectedEpoch;
  const idempotencyKey = body.idempotencyKey;
  const userId = body.userId;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }
  if (!Number.isSafeInteger(expectedEpoch) || expectedEpoch < 0) {
    throw new BadRequestError('expectedEpoch is invalid.');
  }
  if (
    typeof idempotencyKey !== 'string' ||
    !ZAR_MEMBERS_KEY_PATTERN.test(idempotencyKey)
  ) {
    throw new BadRequestError('Idempotency key is invalid.');
  }
  if (typeof userId !== 'string' || !ZAR_MEMBERS_ID_PATTERN.test(userId)) {
    throw new BadRequestError('userId is invalid.');
  }

  let response = null;
  e.app.runInTransaction((txApp) => {
    const workspace = txApp.findRecordById('zar_workspaces', workspaceId);
    zarMembersEnsureOwner(txApp, workspace, actorId);

    const currentEpoch = zarMembersReadEpoch(workspace);
    if (currentEpoch !== expectedEpoch) {
      throw new ApiError(
        409,
        JSON.stringify({
          code: 'stale_epoch',
          workspaceId: workspaceId,
          expectedEpoch: expectedEpoch,
          currentEpoch: currentEpoch,
        }),
      );
    }

    const members = zarMembersStringIds(workspace.get('members'));
    const owners = zarMembersStringIds(workspace.get('owners'));
    if (!zarMembersContains(members, userId)) {
      throw new NotFoundError('That user is not a workspace member.');
    }
    const ownerId = zarMembersInferOwnerId(workspace);
    if (ownerId === userId) {
      throw new ForbiddenError('Cannot remove the last workspace owner.');
    }

    const requestHash = zarMembersRequestHash('remove', workspaceId, {
      userId: userId,
      expectedEpoch: expectedEpoch,
    });
    if (!ZAR_MEMBERS_HASH_PATTERN.test(requestHash)) {
      throw new BadRequestError('Request hash is invalid.');
    }

    const existingReceipt = zarMembersFindReceipt(
      txApp,
      workspaceId,
      idempotencyKey,
    );
    if (existingReceipt) {
      if (existingReceipt.getString('requestHash') !== requestHash) {
        throw new ApiError(
          409,
          JSON.stringify({
            code: 'idempotency_payload_mismatch',
            workspaceId: workspaceId,
          }),
        );
      }
      response = zarMembersReceiptResponse(existingReceipt, true);
      return;
    }

    const nextMembers = [];
    for (let i = 0; i < members.length; i++) {
      if (members[i] !== userId) {
        nextMembers.push(members[i]);
      }
    }
    workspace.set('members', nextMembers);
    const nextEpoch = currentEpoch + 1;
    workspace.set('epoch', nextEpoch);
    txApp.save(workspace);

    let targetUser = null;
    try {
      targetUser = txApp.findRecordById('users', userId);
    } catch (_) {
      targetUser = null;
    }
    if (targetUser) {
      zarMembersUnpinUser(txApp, targetUser, workspaceId);
    }

    const publicRecord = zarMembersPublicWorkspace(workspace);
    zarMembersSaveReceipt(
      txApp,
      workspaceId,
      actorId,
      idempotencyKey,
      'remove',
      requestHash,
      publicRecord,
    );
    response = {
      replayed: false,
      collection: 'zar_workspaces',
      record: publicRecord,
      revision: nextEpoch,
      removedUserId: userId,
    };
  });

  return e.json(200, response);
}

/// --- Membership invite v2: lookup + pending invites + profile ---

const zarLookupRecent = {};

function zarMembersNormalizePhone(raw) {
  if (typeof raw !== 'string') return '';
  return raw.replace(/[^\d+]/g, '').trim();
}

function zarMembersNormalizeDisplayName(raw) {
  if (typeof raw !== 'string') return '';
  return raw.trim().slice(0, 80);
}

function zarMembersPublicUser(user) {
  const phone = user.getString('phone');
  const displayName = user.getString('displayName');
  const email = user.getString('email');
  return {
    userId: user.getString('id'),
    email: zarMembersIsSyntheticPhoneEmail(email) ? null : email,
    displayName: displayName || null,
    phone: phone || null,
  };
}

function zarMembersLookupMaskedUser(user) {
  const phone = user.getString('phone');
  const email = user.getString('email');
  const displayName = user.getString('displayName');
  return {
    userId: user.getString('id'),
    displayName: displayName || null,
    email: zarMembersIsSyntheticPhoneEmail(email)
      ? null
      : zarMembersMaskEmail(email),
    phone: zarMembersMaskPhone(phone),
  };
}

function zarMembersLookupUsers(e) {
  const actorId = e.auth.id;
  const query = e.requestInfo().query;
  const workspaceId = query.workspaceId;
  let q = query.q;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }
  if (typeof q !== 'string') {
    throw new BadRequestError('q is required.');
  }
  q = q.trim();
  if (q.length > 80) {
    throw new BadRequestError('q is too long.');
  }

  const now = Date.now();
  const last = zarLookupRecent[actorId] || 0;
  if (now - last < 250) {
    throw new ApiError(429, 'Lookup limited.');
  }
  zarLookupRecent[actorId] = now;

  const workspace = e.app.findRecordById('zar_workspaces', workspaceId);
  zarMembersEnsureOwner(e.app, workspace, actorId);

  const phoneQ = zarMembersNormalizePhone(q);
  const looksEmail = q.indexOf('@') > 0 && q.indexOf('.') > 0;
  let matches = [];
  if (looksEmail) {
    matches = e.app.findRecordsByFilter(
      'users',
      'email = {:email}',
      'id',
      2,
      0,
      { email: q.toLowerCase() },
    );
  } else if (phoneQ.length >= 10) {
    matches = e.app.findRecordsByFilter(
      'users',
      'phone = {:phone}',
      'id',
      2,
      0,
      { phone: phoneQ },
    );
    if (matches.length === 0) {
      // Also try common local form 0********** when stored that way.
      const localForm =
        phoneQ.indexOf('98') === 0 && phoneQ.length >= 12
          ? '0' + phoneQ.substring(2)
          : '';
      if (localForm) {
        matches = e.app.findRecordsByFilter(
          'users',
          'phone = {:phone}',
          'id',
          2,
          0,
          { phone: localForm },
        );
      }
    }
  } else {
    return e.json(200, {
      matches: [],
      hint: 'ایمیل کامل یا شماره موبایل کامل (حداقل ۱۰ رقم) لازم است.',
    });
  }

  const rows = [];
  for (let i = 0; i < matches.length && rows.length < 5; i++) {
    rows.push(zarMembersLookupMaskedUser(matches[i]));
  }
  return e.json(200, { matches: rows });
}

function zarMembersEnrichInvite(app, invite, actorIsOwner) {
  const row = {
    id: invite.getString('id'),
    workspaceId: invite.getString('workspace'),
    inviteeUserId: invite.getString('invitee'),
    invitedByUserId: invite.getString('invitedBy'),
    status: invite.getString('status'),
    created: invite.get('created'),
    respondedAt: invite.get('respondedAt') || null,
    inviteeEmail: null,
    inviteeDisplayName: null,
    workspaceDisplayName: null,
  };
  try {
    const invitee = app.findRecordById('users', row.inviteeUserId);
    if (actorIsOwner) {
      row.inviteeEmail = invitee.getString('email');
    }
    row.inviteeDisplayName = invitee.getString('displayName') || null;
  } catch (_) {}
  try {
    const ws = app.findRecordById('zar_workspaces', row.workspaceId);
    row.workspaceDisplayName = ws.getString('displayName') || null;
    row.workspaceEpoch = zarMembersReadEpoch(ws);
  } catch (_) {
    row.workspaceEpoch = 0;
  }
  return row;
}

function zarMembersListWorkspaceInvites(e) {
  const actorId = e.auth.id;
  const workspaceId = e.requestInfo().query.workspaceId;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }
  const workspace = e.app.findRecordById('zar_workspaces', workspaceId);
  zarMembersEnsureOwner(e.app, workspace, actorId);
  const rows = e.app.findRecordsByFilter(
    'zar_workspace_invites',
    'workspace = {:workspace} && status = "pending"',
    '-created',
    50,
    0,
    { workspace: workspaceId },
  );
  const out = [];
  for (let i = 0; i < rows.length; i++) {
    out.push(zarMembersEnrichInvite(e.app, rows[i], true));
  }
  return e.json(200, { invites: out, epoch: zarMembersReadEpoch(workspace) });
}

function zarMembersListMyInvites(e) {
  const actorId = e.auth.id;
  const rows = e.app.findRecordsByFilter(
    'zar_workspace_invites',
    'invitee = {:invitee} && status = "pending"',
    '-created',
    20,
    0,
    { invitee: actorId },
  );
  const out = [];
  for (let i = 0; i < rows.length; i++) {
    out.push(zarMembersEnrichInvite(e.app, rows[i], false));
  }
  return e.json(200, { invites: out });
}

function zarMembersCreateInvite(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const workspaceId = body.workspaceId;
  const inviteeUserId = body.inviteeUserId;
  const idempotencyKey = body.idempotencyKey;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }
  if (
    typeof inviteeUserId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(inviteeUserId)
  ) {
    throw new BadRequestError('inviteeUserId is invalid.');
  }
  if (
    typeof idempotencyKey !== 'string' ||
    !ZAR_MEMBERS_KEY_PATTERN.test(idempotencyKey)
  ) {
    throw new BadRequestError('Idempotency key is invalid.');
  }
  if (inviteeUserId === actorId) {
    throw new BadRequestError('Cannot invite yourself.');
  }

  const workspace = e.app.findRecordById('zar_workspaces', workspaceId);
  zarMembersEnsureOwner(e.app, workspace, actorId);
  const members = zarMembersStringIds(workspace.get('members'));
  if (zarMembersContains(members, inviteeUserId)) {
    throw new BadRequestError('User is already a workspace member.');
  }

  let invitee = null;
  try {
    invitee = e.app.findRecordById('users', inviteeUserId);
  } catch (_) {
    invitee = null;
  }
  if (!invitee) {
    throw new NotFoundError('Invitee user was not found.');
  }

  const pending = e.app.findRecordsByFilter(
    'zar_workspace_invites',
    'workspace = {:workspace} && invitee = {:invitee} && status = "pending"',
    'id',
    1,
    0,
    { workspace: workspaceId, invitee: inviteeUserId },
  );
  if (pending.length > 0) {
    return e.json(200, {
      invite: zarMembersEnrichInvite(e.app, pending[0], true),
      alreadyPending: true,
    });
  }

  const collection = e.app.findCollectionByNameOrId('zar_workspace_invites');
  const invite = new Record(collection);
  invite.set('workspace', workspaceId);
  invite.set('invitee', inviteeUserId);
  invite.set('invitedBy', actorId);
  invite.set('status', 'pending');
  e.app.save(invite);

  try {
    const mail = require(`${__hooks}/zar_mail.js`);
    const inviteeEmail = invitee.getString('email');
    const inviter = e.app.findRecordById('users', actorId);
    const inviterLabel =
      inviter.getString('displayName') ||
      (zarMembersIsSyntheticPhoneEmail(inviter.getString('email'))
        ? 'یک کاربر'
        : inviter.getString('email'));
    mail.invite(
      inviteeEmail,
      workspace.getString('displayName') || 'فضای کاری',
      inviterLabel,
    );
  } catch (_) {}

  return e.json(200, {
    invite: zarMembersEnrichInvite(e.app, invite, true),
    alreadyPending: false,
  });
}

function zarMembersCancelInvite(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const inviteId = body.inviteId;
  if (typeof inviteId !== 'string' || !ZAR_MEMBERS_ID_PATTERN.test(inviteId)) {
    throw new BadRequestError('inviteId is invalid.');
  }
  const invite = e.app.findRecordById('zar_workspace_invites', inviteId);
  const workspace = e.app.findRecordById(
    'zar_workspaces',
    invite.getString('workspace'),
  );
  zarMembersEnsureOwner(e.app, workspace, actorId);
  if (invite.getString('status') !== 'pending') {
    throw new BadRequestError('Only pending invites can be cancelled.');
  }
  invite.set('status', 'cancelled');
  invite.set('respondedAt', new Date().toISOString());
  e.app.save(invite);
  return e.json(200, {
    invite: zarMembersEnrichInvite(e.app, invite, true),
  });
}

function zarMembersRespondInvite(e, accept) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const inviteId = body.inviteId;
  const expectedEpoch = body.expectedEpoch;
  const idempotencyKey = body.idempotencyKey;
  if (typeof inviteId !== 'string' || !ZAR_MEMBERS_ID_PATTERN.test(inviteId)) {
    throw new BadRequestError('inviteId is invalid.');
  }
  if (accept) {
    if (!Number.isSafeInteger(expectedEpoch) || expectedEpoch < 0) {
      throw new BadRequestError('expectedEpoch is invalid.');
    }
    if (
      typeof idempotencyKey !== 'string' ||
      !ZAR_MEMBERS_KEY_PATTERN.test(idempotencyKey)
    ) {
      throw new BadRequestError('Idempotency key is invalid.');
    }
  }

  let response = null;
  e.app.runInTransaction((txApp) => {
    const invite = txApp.findRecordById('zar_workspace_invites', inviteId);
    if (invite.getString('invitee') !== actorId) {
      throw new ForbiddenError('Only the invitee can respond.');
    }
    if (invite.getString('status') !== 'pending') {
      throw new BadRequestError('Invite is not pending.');
    }
    const workspaceId = invite.getString('workspace');
    const workspace = txApp.findRecordById('zar_workspaces', workspaceId);

    if (!accept) {
      invite.set('status', 'declined');
      invite.set('respondedAt', new Date().toISOString());
      txApp.save(invite);
      response = {
        invite: zarMembersEnrichInvite(txApp, invite, false),
        declined: true,
      };
      return;
    }

    const currentEpoch = zarMembersReadEpoch(workspace);
    if (currentEpoch !== expectedEpoch) {
      throw new ApiError(
        409,
        JSON.stringify({
          code: 'stale_epoch',
          workspaceId: workspaceId,
          expectedEpoch: expectedEpoch,
          currentEpoch: currentEpoch,
        }),
      );
    }

    const requestHash = zarMembersRequestHash('invite_accept', workspaceId, {
      inviteId: inviteId,
      expectedEpoch: expectedEpoch,
    });
    const existingReceipt = zarMembersFindReceipt(
      txApp,
      workspaceId,
      idempotencyKey,
    );
    if (existingReceipt) {
      if (existingReceipt.getString('requestHash') !== requestHash) {
        throw new ApiError(
          409,
          JSON.stringify({
            code: 'idempotency_payload_mismatch',
            workspaceId: workspaceId,
          }),
        );
      }
      response = zarMembersReceiptResponse(existingReceipt, true);
      return;
    }

    const members = zarMembersStringIds(workspace.get('members'));
    const owners = zarMembersStringIds(workspace.get('owners'));
    if (!zarMembersContains(members, actorId)) {
      members.push(actorId);
      workspace.set('members', members);
    }
    if (owners.length === 0) {
      workspace.set('owners', [zarMembersInferOwnerId(workspace) || actorId]);
    }
    const nextEpoch = currentEpoch + 1;
    workspace.set('epoch', nextEpoch);
    txApp.save(workspace);

    const targetUser = txApp.findRecordById('users', actorId);
    zarMembersSwitchPin(txApp, targetUser, workspaceId);

    invite.set('status', 'accepted');
    invite.set('respondedAt', new Date().toISOString());
    txApp.save(invite);

    const publicRecord = zarMembersPublicWorkspace(workspace);
    zarMembersSaveReceipt(
      txApp,
      workspaceId,
      actorId,
      idempotencyKey,
      'invite_accept',
      requestHash,
      publicRecord,
    );
    response = {
      replayed: false,
      collection: 'zar_workspaces',
      record: publicRecord,
      revision: nextEpoch,
      invite: zarMembersEnrichInvite(txApp, invite, false),
      activeWorkspaceId: workspaceId,
    };
  });

  return e.json(200, response);
}

function zarMembersListMyWorkspaces(e) {
  const actorId = e.auth.id;
  const user = e.app.findRecordById('users', actorId);
  const active = user.getString('workspace') || '';
  const rows = e.app.findRecordsByFilter(
    'zar_workspaces',
    'members.id ?= {:uid}',
    'displayName',
    50,
    0,
    { uid: actorId },
  );
  const out = [];
  for (let i = 0; i < rows.length; i++) {
    const ws = rows[i];
    const owners = zarMembersStringIds(ws.get('owners'));
    const ownerId = zarMembersInferOwnerId(ws);
    out.push({
      id: ws.getString('id'),
      displayName: ws.getString('displayName') || 'فضای کاری',
      role: ownerId === actorId || zarMembersContains(owners, actorId)
        ? 'owner'
        : 'member',
      isActive: ws.getString('id') === active,
    });
  }
  return e.json(200, { workspaces: out, activeWorkspaceId: active || null });
}

function zarMembersRenameWorkspace(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const workspaceId = body.workspaceId;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }
  const displayName = zarMembersNormalizeDisplayName(
    body.displayName === undefined || body.displayName === null
      ? ''
      : String(body.displayName),
  );
  if (!displayName || displayName.length < 1 || displayName.length > 80) {
    throw new BadRequestError('displayName is invalid.');
  }
  const workspace = e.app.findRecordById('zar_workspaces', workspaceId);
  zarMembersEnsureOwner(e.app, workspace, actorId);
  workspace.set('displayName', displayName);
  const epoch = zarMembersReadEpoch(workspace) + 1;
  workspace.set('epoch', epoch);
  e.app.save(workspace);
  return e.json(200, {
    workspaceId: workspaceId,
    displayName: displayName,
    revision: epoch,
  });
}

function zarMembersSwitchWorkspace(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const workspaceId = body.workspaceId;
  if (
    typeof workspaceId !== 'string' ||
    !ZAR_MEMBERS_ID_PATTERN.test(workspaceId)
  ) {
    throw new BadRequestError('workspaceId is invalid.');
  }
  const workspace = e.app.findRecordById('zar_workspaces', workspaceId);
  const members = zarMembersStringIds(workspace.get('members'));
  if (!zarMembersContains(members, actorId)) {
    throw new ForbiddenError('Not a workspace member.');
  }
  const user = e.app.findRecordById('users', actorId);
  zarMembersSwitchPin(e.app, user, workspaceId);
  return e.json(200, {
    activeWorkspaceId: workspaceId,
    displayName: workspace.getString('displayName') || 'فضای کاری',
  });
}

const zarAuthResolveRecent = {};

function zarAuthResolveIdentity(e) {
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  let raw = body.identity;
  if (typeof raw !== 'string') {
    throw new BadRequestError('identity is required.');
  }
  raw = raw.trim();
  if (!raw || raw.length > 80) {
    throw new BadRequestError('identity is invalid.');
  }

  const ip =
    (e.requestInfo().headers || {})['x-zar-client-ip'] ||
    e.realIP ||
    'unknown';
  const now = Date.now();
  const last = zarAuthResolveRecent[ip] || 0;
  if (now - last < 400) {
    throw new ApiError(429, 'Lookup limited.');
  }
  zarAuthResolveRecent[ip] = now;

  const looksEmail = raw.indexOf('@') > 0 && raw.indexOf('.') > 0;
  if (looksEmail) {
    return e.json(200, { identity: raw.toLowerCase(), usedPhone: false });
  }

  const phoneQ = zarMembersNormalizePhone(raw);
  if (phoneQ.length < 10) {
    throw new BadRequestError('Enter a full email or phone number.');
  }

  let matches = e.app.findRecordsByFilter(
    'users',
    'phone = {:phone}',
    'id',
    2,
    0,
    { phone: phoneQ },
  );
  if (matches.length === 0) {
    const localForm =
      phoneQ.indexOf('98') === 0 && phoneQ.length >= 12
        ? '0' + phoneQ.substring(2)
        : '';
    if (localForm) {
      matches = e.app.findRecordsByFilter(
        'users',
        'phone = {:phone}',
        'id',
        2,
        0,
        { phone: localForm },
      );
    }
  }
  if (matches.length === 0) {
    const synthetic = 'p' + phoneQ + '@phone.zar.local';
    matches = e.app.findRecordsByFilter(
      'users',
      'email = {:email}',
      'id',
      2,
      0,
      { email: synthetic },
    );
  }
  if (matches.length === 0) {
    throw new NotFoundError('No account found for that phone.');
  }
  if (matches.length > 1) {
    throw new BadRequestError('Phone is ambiguous.');
  }
  return e.json(200, {
    identity: matches[0].getString('email'),
    usedPhone: true,
  });
}

function zarMembersUpdateProfile(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarMembersIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const displayName = zarMembersNormalizeDisplayName(
    body.displayName === undefined || body.displayName === null
      ? ''
      : String(body.displayName),
  );
  const phone = zarMembersNormalizePhone(
    body.phone === undefined || body.phone === null
      ? ''
      : String(body.phone),
  );
  if (phone.length > 20) {
    throw new BadRequestError('phone is too long.');
  }
  const user = e.app.findRecordById('users', actorId);
  user.set('displayName', displayName);
  user.set('phone', phone);
  e.app.save(user);
  return e.json(200, { profile: zarMembersPublicUser(user) });
}

function zarMembersGetProfile(e) {
  const actorId = e.auth.id;
  const user = e.app.findRecordById('users', actorId);
  return e.json(200, { profile: zarMembersPublicUser(user) });
}

module.exports = {
  listMembers: zarMembersList,
  addMember: zarMembersAdd,
  removeMember: zarMembersRemove,
  lookupUsers: zarMembersLookupUsers,
  listWorkspaceInvites: zarMembersListWorkspaceInvites,
  listMyInvites: zarMembersListMyInvites,
  createInvite: zarMembersCreateInvite,
  cancelInvite: zarMembersCancelInvite,
  acceptInvite: (e) => zarMembersRespondInvite(e, true),
  declineInvite: (e) => zarMembersRespondInvite(e, false),
  updateProfile: zarMembersUpdateProfile,
  getProfile: zarMembersGetProfile,
  listMyWorkspaces: zarMembersListMyWorkspaces,
  switchWorkspace: zarMembersSwitchWorkspace,
  renameWorkspace: zarMembersRenameWorkspace,
  resolveIdentity: zarAuthResolveIdentity,
  ensureOwner: zarMembersEnsureOwner,
  actorIsOwner: zarMembersActorIsOwner,
};
