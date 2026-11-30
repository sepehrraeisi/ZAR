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

module.exports = {
  listMembers: zarMembersList,
  addMember: zarMembersAdd,
  removeMember: zarMembersRemove,
};