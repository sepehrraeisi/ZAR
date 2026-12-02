/// Shared implementation for `/api/zar/write/upsert` — CAS + idempotency for
/// ordinary people/deals/settlements writes.

const ZAR_WRITE_COLLECTIONS = {
  zar_people: true,
  zar_deals: true,
  zar_settlements: true,
  zar_coin_types: true,
  zar_currency_types: true,
  zar_cashboxes: true,
};

const ZAR_WRITE_ID_PATTERN = /^[A-Za-z0-9_-]{2,255}$/;
const ZAR_WRITE_KEY_PATTERN = /^[A-Za-z0-9_-]{16,128}$/;
const ZAR_WRITE_HASH_PATTERN = /^[a-f0-9]{64}$/;

function zarWriteIsObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function zarWriteCanonicalJson(value) {
  if (value === null || typeof value !== 'object') {
    return JSON.stringify(value);
  }
  if (Array.isArray(value)) {
    return '[' + value.map(zarWriteCanonicalJson).join(',') + ']';
  }
  const keys = Object.keys(value).sort();
  const parts = [];
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    parts.push(JSON.stringify(key) + ':' + zarWriteCanonicalJson(value[key]));
  }
  return '{' + parts.join(',') + '}';
}

function zarWriteRequestHash(collection, id, workspaceId, expectedRevision, data) {
  const payload = {
    collection: collection,
    id: id,
    workspaceId: workspaceId,
    expectedRevision: expectedRevision,
    data: data,
  };
  return $security.sha256(zarWriteCanonicalJson(payload));
}

function zarWriteAuthorize(app, actorId, workspaceId) {
  if (typeof actorId !== 'string' || actorId.length === 0) {
    throw new UnauthorizedError('Authentication is required.');
  }
  if (typeof workspaceId !== 'string' || !ZAR_WRITE_ID_PATTERN.test(workspaceId)) {
    throw new BadRequestError('Workspace id is invalid.');
  }
  const workspace = app.findRecordById('zar_workspaces', workspaceId);
  const members = workspace.get('members') || [];
  let allowed = false;
  for (let i = 0; i < members.length; i++) {
    if (String(members[i]) === actorId) {
      allowed = true;
      break;
    }
  }
  if (!allowed) {
    throw new ForbiddenError('Not a workspace member.');
  }
  return workspace;
}

/// Advances workspace epoch inside the same write transaction so snapshot
/// readers can detect concurrent mutation (ZAR-DATA-006).
function zarWriteBumpWorkspaceEpoch(txApp, workspaceId) {
  const workspace = txApp.findRecordById('zar_workspaces', workspaceId);
  const raw = workspace.get('epoch');
  let current = 0;
  if (raw !== null && raw !== undefined && raw !== '') {
    const parsed = Number(raw);
    if (Number.isSafeInteger(parsed) && parsed >= 0) {
      current = parsed;
    }
  }
  const next = current + 1;
  workspace.set('epoch', next);
  txApp.save(workspace);
  return next;
}

function zarWriteEnum(value, allowed, field) {
  if (typeof value !== 'string' || allowed.indexOf(value) === -1) {
    throw new BadRequestError(field + ' is invalid.');
  }
  return value;
}

function zarWriteRequiredString(value, field) {
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new BadRequestError(field + ' is invalid.');
  }
  return value;
}

function zarWriteNullableString(value, field) {
  if (value === null || value === undefined) return null;
  if (typeof value !== 'string') {
    throw new BadRequestError(field + ' is invalid.');
  }
  return value;
}

function zarWriteRequireBoolean(value, field) {
  if (typeof value !== 'boolean') {
    throw new BadRequestError(field + ' is invalid.');
  }
  return value;
}

function zarWriteRequireIsoDate(value, field) {
  if (typeof value !== 'string' || value.length < 10) {
    throw new BadRequestError(field + ' is invalid.');
  }
  const millis = Date.parse(value);
  if (!Number.isFinite(millis)) {
    throw new BadRequestError(field + ' is invalid.');
  }
  return value;
}

function zarWriteExistingStatus(existing) {
  if (!existing) return null;
  const data = zarWritePlainData(existing.get('data'));
  if (!zarWriteIsObject(data)) return null;
  return typeof data.status === 'string' ? data.status : null;
}

function zarWriteCanonicalJson(value) {
  if (value === null || typeof value !== 'object') {
    return JSON.stringify(value);
  }
  if (Array.isArray(value)) {
    const parts = [];
    for (let i = 0; i < value.length; i++) {
      parts.push(zarWriteCanonicalJson(value[i]));
    }
    return '[' + parts.join(',') + ']';
  }
  const keys = Object.keys(value).sort();
  const parts = [];
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    parts.push(JSON.stringify(key) + ':' + zarWriteCanonicalJson(value[key]));
  }
  return '{' + parts.join(',') + '}';
}

function zarWriteJsonEqual(left, right) {
  return zarWriteCanonicalJson(left) === zarWriteCanonicalJson(right);
}

function zarWriteThrowTerminalFieldLocked(collection, existing, field) {
  throw new ApiError(
    409,
    JSON.stringify({
      code: 'terminal_field_locked',
      collection: collection,
      recordId: existing.getString('id'),
      field: field,
      currentStatus: zarWriteExistingStatus(existing),
    }),
  );
}

/// Terminal deal/settlement statuses cannot be reopened (ZAR-DATA-008 slice).
function zarWriteEnforceTerminalLifecycle(collection, existing, data) {
  const previous = zarWriteExistingStatus(existing);
  if (previous === null) return;
  const next = typeof data.status === 'string' ? data.status : null;
  if (collection === 'zar_deals') {
    if (
      (previous === 'completed' || previous === 'cancelled') &&
      next !== previous
    ) {
      throw new ApiError(
        409,
        JSON.stringify({
          code: 'lifecycle_locked',
          collection: collection,
          recordId: existing.getString('id'),
          currentStatus: previous,
          attemptedStatus: next,
        }),
      );
    }
  }
  if (collection === 'zar_settlements') {
    if (
      (previous === 'completed' || previous === 'cancelled') &&
      next !== previous
    ) {
      throw new ApiError(
        409,
        JSON.stringify({
          code: 'lifecycle_locked',
          collection: collection,
          recordId: existing.getString('id'),
          currentStatus: previous,
          attemptedStatus: next,
        }),
      );
    }
  }
}

/// Posted/cancelled deals and settlements freeze financial identity fields.
/// Only note + updatedAt may change after terminal status (ZAR-DATA-008).
function zarWriteEnforceTerminalFieldFreeze(collection, existing, data) {
  const previousStatus = zarWriteExistingStatus(existing);
  if (
    previousStatus !== 'completed' &&
    previousStatus !== 'cancelled'
  ) {
    return;
  }
  if (collection !== 'zar_deals' && collection !== 'zar_settlements') {
    return;
  }
  const previous = zarWritePlainData(existing.get('data'));
  if (!zarWriteIsObject(previous)) {
    throw new BadRequestError('Existing record data is invalid.');
  }

  const dealKeys = [
    'type',
    'personId',
    'amount',
    'pricing',
    'dealAt',
    'status',
    'createdBy',
    'createdAt',
    'createdFromDevice',
    'reversesId',
  ];
  const settlementKeys = [
    'personId',
    'dealId',
    'direction',
    'amount',
    'scheduledAt',
    'hasTime',
    'status',
    'reminderPlan',
    'coinValuation',
    'completedAt',
    'completedBy',
    'createdBy',
    'createdAt',
    'createdFromDevice',
    'reversesId',
  ];
  const keys = collection === 'zar_deals' ? dealKeys : settlementKeys;
  for (let i = 0; i < keys.length; i++) {
    const field = keys[i];
    const before = Object.prototype.hasOwnProperty.call(previous, field)
      ? previous[field]
      : null;
    const after = Object.prototype.hasOwnProperty.call(data, field)
      ? data[field]
      : null;
    if (!zarWriteJsonEqual(before, after)) {
      zarWriteThrowTerminalFieldLocked(collection, existing, field);
    }
  }
}

function zarWriteRequirePerson(txApp, workspaceId, personId, field) {
  zarWriteRequiredString(personId, field);
  if (!ZAR_WRITE_ID_PATTERN.test(personId)) {
    throw new BadRequestError(field + ' is invalid.');
  }
  let person = null;
  try {
    person = txApp.findRecordById('zar_people', personId);
  } catch (_) {
    person = null;
  }
  if (!person || person.getString('workspace') !== workspaceId) {
    throw new BadRequestError(field + ' references a missing person.');
  }
}

/// createdAt is an identity stamp — never rewritten via upsert.
function zarWriteEnforceCreatedAtImmutable(existing, data, fieldPrefix) {
  if (!existing) return;
  const previous = zarWritePlainData(existing.get('data'));
  if (!zarWriteIsObject(previous)) return;
  if (
    typeof previous.createdAt === 'string' &&
    previous.createdAt.length > 0 &&
    data.createdAt !== previous.createdAt
  ) {
    throw new BadRequestError(fieldPrefix + ' createdAt is immutable.');
  }
}

/// Posted void: new row with reversesId must be owner-created and point at a
/// completed original that is not already reversed.
function zarWriteEnforceReversalLink(
  txApp,
  workspaceId,
  collection,
  id,
  data,
  existing,
  actorId,
) {
  const reversesId =
    typeof data.reversesId === 'string' && data.reversesId.trim().length > 0
      ? data.reversesId.trim()
      : null;
  if (existing) {
    const previous = zarWritePlainData(existing.get('data'));
    const prevReversal =
      zarWriteIsObject(previous) &&
      typeof previous.reversesId === 'string' &&
      previous.reversesId.length > 0
        ? previous.reversesId
        : null;
    if (prevReversal !== reversesId) {
      throw new BadRequestError(collection + ' reversesId is immutable.');
    }
    return;
  }
  if (reversesId === null) return;
  if (reversesId === id) {
    throw new BadRequestError('reversesId cannot reference self.');
  }
  const members = require(`${__hooks}/zar_workspace_members.js`);
  const workspace = txApp.findRecordById('zar_workspaces', workspaceId);
  members.ensureOwner(txApp, workspace, actorId);

  let original = null;
  try {
    original = txApp.findRecordById(collection, reversesId);
  } catch (_) {
    original = null;
  }
  if (!original || original.getString('workspace') !== workspaceId) {
    throw new BadRequestError('reversesId references a missing record.');
  }
  const originalData = zarWritePlainData(original.get('data'));
  if (!zarWriteIsObject(originalData) || originalData.status !== 'completed') {
    throw new BadRequestError('Only completed rows can be reversed.');
  }
  if (
    typeof originalData.reversesId === 'string' &&
    originalData.reversesId.length > 0
  ) {
    throw new BadRequestError('Cannot reverse a reversal row.');
  }
  const siblings = txApp.findRecordsByFilter(
    collection,
    'workspace = {:workspace}',
    'id',
    5000,
    0,
    { workspace: workspaceId },
  );
  for (let i = 0; i < siblings.length; i++) {
    if (siblings[i].getString('id') === id) continue;
    const siblingData = zarWritePlainData(siblings[i].get('data'));
    if (
      zarWriteIsObject(siblingData) &&
      siblingData.reversesId === reversesId
    ) {
      throw new BadRequestError('This row already has a reversal.');
    }
  }
  if (data.status !== 'completed') {
    throw new BadRequestError('Reversal rows must be completed.');
  }
}

/// Cancelling a deal/settlement is owner-only (period-lock void mapping).
function zarWriteEnforceOwnerCancel(
  txApp,
  workspaceId,
  collection,
  existing,
  data,
  actorId,
) {
  if (collection !== 'zar_deals' && collection !== 'zar_settlements') {
    return;
  }
  if (!zarWriteIsObject(data) || data.status !== 'cancelled') {
    return;
  }
  const previous = zarWriteExistingStatus(existing);
  if (previous === 'cancelled') {
    return;
  }
  // Creating a brand-new row already cancelled is also owner-only.
  const members = require(`${__hooks}/zar_workspace_members.js`);
  const workspace = txApp.findRecordById('zar_workspaces', workspaceId);
  members.ensureOwner(txApp, workspace, actorId);
}

/// Structural + amount/pricing domain checks for ordinary upserts (ZAR-DATA-003).
function zarWriteValidateUpsertData(
  txApp,
  collection,
  workspaceId,
  id,
  data,
  existing,
  actorId,
  periodReadApp,
) {
  if (!zarWriteIsObject(data)) {
    throw new BadRequestError('Record data is required.');
  }
  if (data.id !== id) {
    throw new BadRequestError('Record id mismatch.');
  }
  zarWriteEnforceTerminalLifecycle(collection, existing, data);
  zarWriteEnforceTerminalFieldFreeze(collection, existing, data);
  zarWriteEnforceCreatedAtImmutable(existing, data, collection);
  zarWriteEnforceOwnerCancel(txApp, workspaceId, collection, existing, data, actorId);
  if (periodReadApp) {
    const period = require(`${__hooks}/zar_period.js`);
    period.enforceOpen(
      periodReadApp,
      workspaceId,
      collection,
      id,
      data,
      existing,
    );
  }
  const domain = require(`${__hooks}/zar_domain_validate.js`);
  let existingCreatedBy = null;
  let existingData = null;
  if (existing) {
    const previous = zarWritePlainData(existing.get('data'));
    if (zarWriteIsObject(previous)) {
      existingData = previous;
      if (typeof previous.createdBy === 'string') {
        existingCreatedBy = previous.createdBy;
      }
    }
  }

  if (collection === 'zar_people') {
    zarWriteRequiredString(data.displayName, 'person displayName');
    zarWriteNullableString(data.phone, 'person phone');
    zarWriteNullableString(data.note, 'person note');
    zarWriteRequireBoolean(data.archived, 'person archived');
    zarWriteRequireIsoDate(data.createdAt, 'person createdAt');
    zarWriteRequireIsoDate(data.updatedAt, 'person updatedAt');
    domain.validatePersonPayload(
      data,
      actorId,
      existingCreatedBy,
      existingData,
    );
    return;
  }

  if (collection === 'zar_deals') {
    zarWriteEnum(data.type, ['buy', 'sell'], 'deal type');
    zarWriteEnum(data.status, ['active', 'completed', 'cancelled'], 'deal status');
    zarWriteRequirePerson(txApp, workspaceId, data.personId, 'deal personId');
    zarWriteRequireIsoDate(data.dealAt, 'deal dealAt');
    zarWriteNullableString(data.note, 'deal note');
    zarWriteRequireIsoDate(data.createdAt, 'deal createdAt');
    zarWriteRequireIsoDate(data.updatedAt, 'deal updatedAt');
    zarWriteEnforceReversalLink(
      txApp,
      workspaceId,
      'zar_deals',
      id,
      data,
      existing,
      actorId,
    );
    domain.validateDealPayload(
      txApp,
      workspaceId,
      data,
      actorId,
      existingCreatedBy,
      existingData,
    );
    return;
  }

  if (collection === 'zar_settlements') {
    zarWriteEnum(data.direction, ['receive', 'deliver'], 'settlement direction');
    zarWriteEnum(
      data.status,
      ['open', 'completed', 'cancelled'],
      'settlement status',
    );
    zarWriteRequirePerson(txApp, workspaceId, data.personId, 'settlement personId');
    if (data.dealId !== null && data.dealId !== undefined) {
      zarWriteRequiredString(data.dealId, 'settlement dealId');
    }
    zarWriteRequireBoolean(data.hasTime, 'settlement hasTime');
    const completedAt =
      data.completedAt === null || data.completedAt === undefined
        ? null
        : zarWriteRequireIsoDate(data.completedAt, 'settlement completedAt');
    if ((data.status === 'completed') !== (completedAt !== null)) {
      throw new BadRequestError('settlement completion is inconsistent.');
    }
    zarWriteRequireIsoDate(data.scheduledAt, 'settlement scheduledAt');
    zarWriteEnforceReversalLink(
      txApp,
      workspaceId,
      'zar_settlements',
      id,
      data,
      existing,
      actorId,
    );
    zarWriteNullableString(data.note, 'settlement note');
    zarWriteRequireIsoDate(data.createdAt, 'settlement createdAt');
    zarWriteRequireIsoDate(data.updatedAt, 'settlement updatedAt');
    domain.validateSettlementPayload(
      txApp,
      workspaceId,
      data,
      actorId,
      existingCreatedBy,
      existingData,
    );
    return;
  }

  if (
    collection === 'zar_coin_types' ||
    collection === 'zar_currency_types' ||
    collection === 'zar_cashboxes'
  ) {
  const label =
    collection === 'zar_coin_types'
      ? 'coin type'
      : collection === 'zar_currency_types'
        ? 'currency type'
        : 'cashbox';
    zarWriteRequiredString(data.name, label + ' name');
    zarWriteRequireBoolean(data.archived, label + ' archived');
    zarWriteRequireIsoDate(data.createdAt, label + ' createdAt');
    zarWriteRequireIsoDate(data.updatedAt, label + ' updatedAt');
  }
}

function zarWriteFindReceipt(app, workspaceId, idempotencyKey) {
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

function zarWriteReceiptResponse(receipt, replayed) {
  return {
    replayed: replayed,
    collection: receipt.getString('collection'),
    record: zarWriteRecordJson(receipt, 'responseRecord'),
    revision: receipt.getInt('responseRevision'),
  };
}

function zarWriteRecordJson(record, field) {
  const raw = record.get(field);
  if (typeof raw === 'string') {
    return JSON.parse(raw);
  }
  return raw;
}

function zarWritePublicRecord(record) {
  return {
    id: record.getString('id'),
    workspace: record.getString('workspace'),
    revision: record.getInt('revision'),
    data: zarWriteRecordJson(record, 'data'),
  };
}

function zarWriteUpsert(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarWriteIsObject(body)) {
    throw new BadRequestError('Write body is required.');
  }

  const collection = body.collection;
  if (typeof collection !== 'string' || !ZAR_WRITE_COLLECTIONS[collection]) {
    throw new BadRequestError('Unsupported write collection.');
  }
  const id = body.id;
  if (typeof id !== 'string' || !ZAR_WRITE_ID_PATTERN.test(id)) {
    throw new BadRequestError('Record id is invalid.');
  }
  const workspaceId = body.workspaceId;
  const idempotencyKey = body.idempotencyKey;
  if (
    typeof idempotencyKey !== 'string' ||
    !ZAR_WRITE_KEY_PATTERN.test(idempotencyKey)
  ) {
    throw new BadRequestError('Idempotency key is invalid.');
  }
  if (!zarWriteIsObject(body.data)) {
    throw new BadRequestError('Record data is required.');
  }
  const expectedRevision = body.expectedRevision;
  if (
    expectedRevision !== 0 &&
    (!Number.isSafeInteger(expectedRevision) || expectedRevision < 0)
  ) {
    throw new BadRequestError('expectedRevision must be a non-negative integer.');
  }

  const requestHash = zarWriteRequestHash(
    collection,
    id,
    workspaceId,
    expectedRevision,
    body.data,
  );
  if (!ZAR_WRITE_HASH_PATTERN.test(requestHash)) {
    throw new BadRequestError('Request hash is invalid.');
  }

  // Period gate before the write transaction (JSONRaw decode lives in zar_period).
  zarWriteAuthorize(e.app, actorId, workspaceId);
  let existingForPeriod = null;
  try {
    existingForPeriod = e.app.findRecordById(collection, id);
  } catch (_) {
    existingForPeriod = null;
  }
  const period = require(`${__hooks}/zar_period.js`);
  period.enforceOpen(
    e.app,
    workspaceId,
    collection,
    id,
    body.data,
    existingForPeriod,
  );

  let response = null;
  e.app.runInTransaction((txApp) => {
    zarWriteAuthorize(txApp, actorId, workspaceId);

    const existingReceipt = zarWriteFindReceipt(
      txApp,
      workspaceId,
      idempotencyKey,
    );
    if (existingReceipt) {
      if (existingReceipt.getString('requestHash') !== requestHash) {
        // PocketBase serializes ApiError.data as field-validation maps; put
        // machine-readable conflict details in the message instead.
        throw new ApiError(
          409,
          JSON.stringify({
            code: 'idempotency_payload_mismatch',
            collection: collection,
            recordId: id,
          }),
        );
      }
      response = zarWriteReceiptResponse(existingReceipt, true);
      return;
    }

    let existing = null;
    try {
      existing = txApp.findRecordById(collection, id);
    } catch (_) {
      existing = null;
    }

    if (existing && existing.getString('workspace') !== workspaceId) {
      throw new ForbiddenError('Record belongs to another workspace.');
    }

    const currentRevision = existing ? existing.getInt('revision') : 0;
    if (currentRevision !== expectedRevision) {
      throw new ApiError(
        409,
        JSON.stringify({
          code: 'stale_revision',
          collection: collection,
          recordId: id,
          expectedRevision: expectedRevision,
          currentRevision: currentRevision,
        }),
      );
    }

    zarWriteValidateUpsertData(
      txApp,
      collection,
      workspaceId,
      id,
      body.data,
      existing,
      actorId,
      null,
    );

    const nextRevision = currentRevision + 1;
    const collectionModel = txApp.findCollectionByNameOrId(collection);
    const record = existing || new Record(collectionModel);
    if (!existing) {
      record.set('id', id);
      record.set('workspace', workspaceId);
    }
    record.set('data', body.data);
    record.set('revision', nextRevision);
    txApp.save(record);

    const publicRecord = zarWritePublicRecord(record);
    const receipts = txApp.findCollectionByNameOrId('zar_write_receipts');
    const receipt = new Record(receipts);
    receipt.set('workspace', workspaceId);
    receipt.set('actor', actorId);
    receipt.set('idempotencyKey', idempotencyKey);
    receipt.set('collection', collection);
    receipt.set('recordId', id);
    receipt.set('requestHash', requestHash);
    receipt.set('responseRevision', nextRevision);
    receipt.set('responseRecord', publicRecord);
    txApp.save(receipt);
    zarWriteBumpWorkspaceEpoch(txApp, workspaceId);

    response = {
      replayed: false,
      collection: collection,
      record: publicRecord,
      revision: nextRevision,
    };
  });

  return e.json(200, response);
}

function zarWriteAllocationId(settlementId, targetType, targetId) {
  return 'alloc-' + settlementId + '-' + targetType + '-' + targetId;
}

function zarWriteAllocationData(record) {
  return zarWriteRecordJson(record, 'data');
}

function zarWritePlainData(value) {
  // PocketBase JSON fields can arrive as plain objects, JSON strings, or
  // raw byte arrays (types.JSONRaw). Match zar_restore.js decoding so
  // settlementId filtering does not silently drop live rows.
  if (value === null || value === undefined) {
    return null;
  }
  if (zarWriteIsObject(value)) {
    try {
      return JSON.parse(JSON.stringify(value));
    } catch (_) {
      return value;
    }
  }
  if (typeof value === 'string') {
    return JSON.parse(value);
  }
  if (Array.isArray(value)) {
    return JSON.parse(toString(value));
  }
  return JSON.parse(toString(value));
}

function zarWriteAllocationSnapshot(app, workspaceId, settlementId) {
  const matches = app.findRecordsByFilter(
    'zar_allocations',
    'workspace = {:workspace}',
    'id',
    5000,
    0,
    { workspace: workspaceId },
  );
  const rows = [];
  for (let i = 0; i < matches.length; i++) {
    const record = matches[i];
    const data = zarWritePlainData(record.get('data'));
    if (!data || String(data.settlementId) !== String(settlementId)) {
      continue;
    }
    rows.push({
      id: record.getString('id'),
      data: data,
    });
  }
  rows.sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  return rows;
}

function zarWriteAllocationSetHash(rows) {
  return $security.sha256(zarWriteCanonicalJson(rows));
}

function zarWriteNormalizeAllocationRows(settlementId, rawRows) {
  if (!Array.isArray(rawRows)) {
    throw new BadRequestError('allocations must be an array.');
  }
  if (rawRows.length > 500) {
    throw new BadRequestError('Too many allocations in one replace.');
  }
  const seen = {};
  const rows = [];
  for (let i = 0; i < rawRows.length; i++) {
    const item = rawRows[i];
    if (!zarWriteIsObject(item)) {
      throw new BadRequestError('Each allocation must be an object.');
    }
    if (item.settlementId !== settlementId) {
      throw new BadRequestError('Allocation source mismatch.');
    }
    const targetType = item.targetType;
    if (targetType !== 'deal' && targetType !== 'settlement') {
      throw new BadRequestError('Allocation targetType is invalid.');
    }
    const targetId = item.targetId;
    if (typeof targetId !== 'string' || !ZAR_WRITE_ID_PATTERN.test(targetId)) {
      throw new BadRequestError('Allocation targetId is invalid.');
    }
    if (targetType === 'settlement' && targetId === settlementId) {
      throw new BadRequestError('A payment cannot allocate to itself.');
    }
    const amountToman = item.amountToman;
    if (!Number.isSafeInteger(amountToman) || amountToman <= 0) {
      throw new BadRequestError('Allocation amountToman must be a positive integer.');
    }
    const key = targetType + ':' + targetId;
    if (seen[key]) {
      throw new BadRequestError('Duplicate allocation.');
    }
    seen[key] = true;
    const data = {
      settlementId: settlementId,
      targetType: targetType,
      targetId: targetId,
      amountToman: amountToman,
    };
    rows.push({
      id: zarWriteAllocationId(settlementId, targetType, targetId),
      data: data,
    });
  }
  rows.sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  return rows;
}

function zarWriteNormalizeExpectedBefore(settlementId, rawRows) {
  if (rawRows === undefined || rawRows === null) {
    return [];
  }
  if (!Array.isArray(rawRows)) {
    throw new BadRequestError('expectedBefore must be an array.');
  }
  if (rawRows.length > 500) {
    throw new BadRequestError('expectedBefore is too large.');
  }
  const rows = [];
  for (let i = 0; i < rawRows.length; i++) {
    const item = rawRows[i];
    if (!zarWriteIsObject(item) || typeof item.id !== 'string') {
      throw new BadRequestError('expectedBefore rows are invalid.');
    }
    if (!zarWriteIsObject(item.data) || item.data.settlementId !== settlementId) {
      throw new BadRequestError('expectedBefore settlement mismatch.');
    }
    rows.push({ id: item.id, data: item.data });
  }
  rows.sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  return rows;
}

function zarWriteAllocationRequestHash(
  workspaceId,
  settlementId,
  expectedBefore,
  rows,
) {
  return $security.sha256(
    zarWriteCanonicalJson({
      workspaceId: workspaceId,
      settlementId: settlementId,
      expectedBefore: expectedBefore,
      allocations: rows,
    }),
  );
}

function zarWriteReplaceAllocations(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarWriteIsObject(body)) {
    throw new BadRequestError('Write body is required.');
  }

  const workspaceId = body.workspaceId;
  const settlementId = body.settlementId;
  if (typeof settlementId !== 'string' || !ZAR_WRITE_ID_PATTERN.test(settlementId)) {
    throw new BadRequestError('Settlement id is invalid.');
  }
  const idempotencyKey = body.idempotencyKey;
  if (
    typeof idempotencyKey !== 'string' ||
    !ZAR_WRITE_KEY_PATTERN.test(idempotencyKey)
  ) {
    throw new BadRequestError('Idempotency key is invalid.');
  }

  const expectedBefore = zarWriteNormalizeExpectedBefore(
    settlementId,
    body.expectedBefore,
  );
  const nextRows = zarWriteNormalizeAllocationRows(settlementId, body.allocations);
  const requestHash = zarWriteAllocationRequestHash(
    workspaceId,
    settlementId,
    expectedBefore,
    nextRows,
  );
  if (!ZAR_WRITE_HASH_PATTERN.test(requestHash)) {
    throw new BadRequestError('Request hash is invalid.');
  }

  let response = null;
  e.app.runInTransaction((txApp) => {
    zarWriteAuthorize(txApp, actorId, workspaceId);

    const existingReceipt = zarWriteFindReceipt(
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
            collection: 'zar_allocations',
            recordId: settlementId,
          }),
        );
      }
      response = zarWriteReceiptResponse(existingReceipt, true);
      return;
    }

    let settlement = null;
    try {
      settlement = txApp.findRecordById('zar_settlements', settlementId);
    } catch (_) {
      settlement = null;
    }
    if (!settlement || settlement.getString('workspace') !== workspaceId) {
      throw new BadRequestError('Allocation source settlement was not found.');
    }

    const beforeRows = zarWriteAllocationSnapshot(
      txApp,
      workspaceId,
      settlementId,
    );
    const beforeHash = zarWriteAllocationSetHash(beforeRows);
    const expectedHash = zarWriteAllocationSetHash(expectedBefore);
    if (beforeHash !== expectedHash) {
      throw new ApiError(
        409,
        JSON.stringify({
          code: 'stale_allocation_set',
          collection: 'zar_allocations',
          recordId: settlementId,
          expectedBeforeHash: expectedHash,
          currentBeforeHash: beforeHash,
        }),
      );
    }

    for (let i = 0; i < beforeRows.length; i++) {
      txApp.delete(txApp.findRecordById('zar_allocations', beforeRows[i].id));
    }

    const collectionModel = txApp.findCollectionByNameOrId('zar_allocations');
    const afterRows = [];
    for (let i = 0; i < nextRows.length; i++) {
      const row = nextRows[i];
      const record = new Record(collectionModel);
      record.set('id', row.id);
      record.set('workspace', workspaceId);
      record.set('data', row.data);
      txApp.save(record);
      afterRows.push({ id: row.id, data: row.data });
    }
    const afterHash = zarWriteAllocationSetHash(afterRows);

    const audit = {
      settlementId: settlementId,
      beforeHash: beforeHash,
      afterHash: afterHash,
      before: beforeRows,
      after: afterRows,
    };
    const receipts = txApp.findCollectionByNameOrId('zar_write_receipts');
    const receipt = new Record(receipts);
    receipt.set('workspace', workspaceId);
    receipt.set('actor', actorId);
    receipt.set('idempotencyKey', idempotencyKey);
    receipt.set('collection', 'zar_allocations');
    receipt.set('recordId', settlementId);
    receipt.set('requestHash', requestHash);
    receipt.set('responseRevision', 1);
    receipt.set('responseRecord', audit);
    txApp.save(receipt);
    zarWriteBumpWorkspaceEpoch(txApp, workspaceId);

    response = {
      replayed: false,
      collection: 'zar_allocations',
      record: audit,
      revision: 1,
      beforeHash: beforeHash,
      afterHash: afterHash,
    };
  });

  return e.json(200, response);
}

const ZAR_CASH_KINDS = {
  opening: true,
  adjustment: true,
  contribution: true,
  withdrawal: true,
  expense: true,
  delivery: true,
  reversal: true,
  transfer: true,
};

function zarWriteNormalizeCashData(workspaceId, id, raw) {
  if (!zarWriteIsObject(raw)) {
    throw new BadRequestError('Cash entry data is required.');
  }
  if (raw.id !== id) {
    throw new BadRequestError('Cash entry id mismatch.');
  }
  if (raw.businessId !== workspaceId) {
    throw new BadRequestError('Cash entry businessId mismatch.');
  }
  const kind = raw.kind;
  if (typeof kind !== 'string' || !ZAR_CASH_KINDS[kind]) {
    throw new BadRequestError('Cash entry kind is invalid.');
  }
  const direction = raw.direction;
  if (direction !== 'receive' && direction !== 'deliver') {
    throw new BadRequestError('Cash entry direction is invalid.');
  }
  if (
    (kind === 'opening' || kind === 'contribution') &&
    direction !== 'receive'
  ) {
    throw new BadRequestError('Opening and contribution must be incoming.');
  }
  if (
    (kind === 'withdrawal' || kind === 'expense') &&
    direction !== 'deliver'
  ) {
    throw new BadRequestError('Withdrawal and expense must be outgoing.');
  }
  if ((kind === 'delivery') !== (typeof raw.dealId === 'string' && raw.dealId.length > 0)) {
    throw new BadRequestError('Delivery entries require dealId.');
  }
  if (
    (kind === 'reversal') !==
    (typeof raw.reversesId === 'string' && raw.reversesId.length > 0)
  ) {
    throw new BadRequestError('Reversal entries require reversesId.');
  }
  const transferId =
    raw.transferId === null || raw.transferId === undefined
      ? null
      : raw.transferId;
  if (kind === 'transfer') {
    if (typeof transferId !== 'string' || !ZAR_WRITE_ID_PATTERN.test(transferId)) {
      throw new BadRequestError('Cash transfer id is invalid.');
    }
    if (
      (typeof raw.dealId === 'string' && raw.dealId.length > 0) ||
      (typeof raw.reversesId === 'string' && raw.reversesId.length > 0) ||
      raw.countedQuantity !== null && raw.countedQuantity !== undefined ||
      raw.expectedQuantity !== null && raw.expectedQuantity !== undefined
    ) {
      throw new BadRequestError('Transfer entries cannot reference deals or counts.');
    }
    raw.transferId = transferId;
  } else if (transferId !== null && transferId !== undefined && transferId !== '') {
    throw new BadRequestError('Only transfer entries may carry transferId.');
  } else {
    raw.transferId = null;
  }
  if (typeof raw.note !== 'string' || raw.note.trim().length === 0) {
    throw new BadRequestError('Cash entry note is required.');
  }
  if (typeof raw.occurredAt !== 'string' || raw.occurredAt.length < 10) {
    throw new BadRequestError('Cash entry occurredAt is invalid.');
  }
  if (!zarWriteIsObject(raw.amount)) {
    throw new BadRequestError('Cash entry amount is required.');
  }
  if (
    typeof raw.cashboxId !== 'string' ||
    !ZAR_WRITE_ID_PATTERN.test(raw.cashboxId)
  ) {
    throw new BadRequestError('Cash entry cashboxId is invalid.');
  }
  return raw;
}

function zarWriteCashRequestHash(workspaceId, id, data) {
  return $security.sha256(
    zarWriteCanonicalJson({
      workspaceId: workspaceId,
      id: id,
      data: data,
    }),
  );
}

function zarWriteAppendCash(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarWriteIsObject(body)) {
    throw new BadRequestError('Write body is required.');
  }

  const id = body.id;
  if (typeof id !== 'string' || !ZAR_WRITE_ID_PATTERN.test(id)) {
    throw new BadRequestError('Cash entry id is invalid.');
  }
  const workspaceId = body.workspaceId;
  const idempotencyKey = body.idempotencyKey;
  if (
    typeof idempotencyKey !== 'string' ||
    !ZAR_WRITE_KEY_PATTERN.test(idempotencyKey)
  ) {
    throw new BadRequestError('Idempotency key is invalid.');
  }

  const data = zarWriteNormalizeCashData(workspaceId, id, body.data);
  const requestHash = zarWriteCashRequestHash(workspaceId, id, data);
  if (!ZAR_WRITE_HASH_PATTERN.test(requestHash)) {
    throw new BadRequestError('Request hash is invalid.');
  }

  let response = null;
  zarWriteAuthorize(e.app, actorId, workspaceId);
  const periodGate = require(`${__hooks}/zar_period.js`);
  periodGate.enforceOpen(e.app, workspaceId, 'zar_cash_entries', id, data, null);

  e.app.runInTransaction((txApp) => {
    zarWriteAuthorize(txApp, actorId, workspaceId);

    const existingReceipt = zarWriteFindReceipt(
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
            collection: 'zar_cash_entries',
            recordId: id,
          }),
        );
      }
      response = zarWriteReceiptResponse(existingReceipt, true);
      return;
    }

    let existing = null;
    try {
      existing = txApp.findRecordById('zar_cash_entries', id);
    } catch (_) {
      existing = null;
    }

    if (existing) {
      if (existing.getString('workspace') !== workspaceId) {
        throw new ForbiddenError('Record belongs to another workspace.');
      }
      const existingData = zarWritePlainData(existing.get('data'));
      const existingHash = zarWriteCashRequestHash(
        workspaceId,
        id,
        existingData,
      );
      if (existingHash !== requestHash) {
        throw new ApiError(
          409,
          JSON.stringify({
            code: 'cash_entry_immutable',
            collection: 'zar_cash_entries',
            recordId: id,
          }),
        );
      }
      // Same payload already present: issue a receipt so later replays are cheap.
      const publicRecord = {
        id: id,
        workspace: workspaceId,
        data: existingData,
      };
      const receipts = txApp.findCollectionByNameOrId('zar_write_receipts');
      const receipt = new Record(receipts);
      receipt.set('workspace', workspaceId);
      receipt.set('actor', actorId);
      receipt.set('idempotencyKey', idempotencyKey);
      receipt.set('collection', 'zar_cash_entries');
      receipt.set('recordId', id);
      receipt.set('requestHash', requestHash);
      receipt.set('responseRevision', 1);
      receipt.set('responseRecord', publicRecord);
      txApp.save(receipt);
      response = {
        replayed: true,
        collection: 'zar_cash_entries',
        record: publicRecord,
        revision: 1,
      };
      return;
    }

    const collectionModel = txApp.findCollectionByNameOrId('zar_cash_entries');
    const record = new Record(collectionModel);
    record.set('id', id);
    record.set('workspace', workspaceId);
    record.set('data', data);
    txApp.save(record);

    const publicRecord = {
      id: id,
      workspace: workspaceId,
      data: data,
    };
    const receipts = txApp.findCollectionByNameOrId('zar_write_receipts');
    const receipt = new Record(receipts);
    receipt.set('workspace', workspaceId);
    receipt.set('actor', actorId);
    receipt.set('idempotencyKey', idempotencyKey);
    receipt.set('collection', 'zar_cash_entries');
    receipt.set('recordId', id);
    receipt.set('requestHash', requestHash);
    receipt.set('responseRevision', 1);
    receipt.set('responseRecord', publicRecord);
    txApp.save(receipt);
    zarWriteBumpWorkspaceEpoch(txApp, workspaceId);

    response = {
      replayed: false,
      collection: 'zar_cash_entries',
      record: publicRecord,
      revision: 1,
    };
  });

  return e.json(200, response);
}

function zarWriteCashTransferRequestHash(workspaceId, transferId, outRow, inRow) {
  return $security.sha256(
    zarWriteCanonicalJson({
      workspaceId: workspaceId,
      transferId: transferId,
      out: outRow,
      in: inRow,
    }),
  );
}

function zarWriteCashRowsEqual(workspaceId, id, data, record) {
  if (record.getString('workspace') !== workspaceId) {
    throw new ForbiddenError('Record belongs to another workspace.');
  }
  const existingData = zarWritePlainData(record.get('data'));
  const existingHash = zarWriteCashRequestHash(workspaceId, id, existingData);
  const expectedHash = zarWriteCashRequestHash(workspaceId, id, data);
  return existingHash === expectedHash;
}

function zarWriteTransferCash(e) {
  const actorId = e.auth.id;
  const body = e.requestInfo().body;
  if (!zarWriteIsObject(body)) {
    throw new BadRequestError('Write body is required.');
  }

  const workspaceId = body.workspaceId;
  const transferId = body.transferId;
  if (typeof transferId !== 'string' || !ZAR_WRITE_ID_PATTERN.test(transferId)) {
    throw new BadRequestError('Transfer id is invalid.');
  }
  const idempotencyKey = body.idempotencyKey;
  if (
    typeof idempotencyKey !== 'string' ||
    !ZAR_WRITE_KEY_PATTERN.test(idempotencyKey)
  ) {
    throw new BadRequestError('Idempotency key is invalid.');
  }
  if (!zarWriteIsObject(body.out) || !zarWriteIsObject(body.in)) {
    throw new BadRequestError('Transfer legs are required.');
  }
  const outId = body.out.id;
  const inId = body.in.id;
  if (
    typeof outId !== 'string' ||
    typeof inId !== 'string' ||
    !ZAR_WRITE_ID_PATTERN.test(outId) ||
    !ZAR_WRITE_ID_PATTERN.test(inId) ||
    outId === inId
  ) {
    throw new BadRequestError('Transfer entry ids are invalid.');
  }

  const outData = zarWriteNormalizeCashData(workspaceId, outId, body.out.data);
  const inData = zarWriteNormalizeCashData(workspaceId, inId, body.in.data);
  if (
    outData.kind !== 'transfer' ||
    inData.kind !== 'transfer' ||
    outData.transferId !== transferId ||
    inData.transferId !== transferId ||
    outData.direction !== 'deliver' ||
    inData.direction !== 'receive' ||
    outData.cashboxId === inData.cashboxId ||
    zarWriteCanonicalJson(outData.amount) !== zarWriteCanonicalJson(inData.amount) ||
    outData.occurredAt !== inData.occurredAt ||
    outData.note !== inData.note
  ) {
    throw new BadRequestError('Transfer legs are inconsistent.');
  }

  const outRow = { id: outId, data: outData };
  const inRow = { id: inId, data: inData };
  const requestHash = zarWriteCashTransferRequestHash(
    workspaceId,
    transferId,
    outRow,
    inRow,
  );
  if (!ZAR_WRITE_HASH_PATTERN.test(requestHash)) {
    throw new BadRequestError('Request hash is invalid.');
  }

  zarWriteAuthorize(e.app, actorId, workspaceId);
  const periodXfer = require(`${__hooks}/zar_period.js`);
  periodXfer.enforceOpen(e.app, workspaceId, 'zar_cash_entries', outId, outData, null);
  periodXfer.enforceOpen(e.app, workspaceId, 'zar_cash_entries', inId, inData, null);

  let response = null;
  e.app.runInTransaction((txApp) => {
    zarWriteAuthorize(txApp, actorId, workspaceId);

    const existingReceipt = zarWriteFindReceipt(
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
            collection: 'zar_cash_entries',
            recordId: transferId,
          }),
        );
      }
      response = zarWriteReceiptResponse(existingReceipt, true);
      return;
    }

    let outRecord = null;
  let inRecord = null;
    try {
      outRecord = txApp.findRecordById('zar_cash_entries', outId);
    } catch (_) {
      outRecord = null;
    }
    try {
      inRecord = txApp.findRecordById('zar_cash_entries', inId);
    } catch (_) {
      inRecord = null;
    }

    if (outRecord || inRecord) {
      if (
        !outRecord ||
        !inRecord ||
        !zarWriteCashRowsEqual(workspaceId, outId, outData, outRecord) ||
        !zarWriteCashRowsEqual(workspaceId, inId, inData, inRecord)
      ) {
        throw new ApiError(
          409,
          JSON.stringify({
            code: 'cash_transfer_immutable',
            collection: 'zar_cash_entries',
            recordId: transferId,
          }),
        );
      }
      const audit = {
        transferId: transferId,
        out: { id: outId, workspace: workspaceId, data: outData },
        in: { id: inId, workspace: workspaceId, data: inData },
      };
      const receipts = txApp.findCollectionByNameOrId('zar_write_receipts');
      const receipt = new Record(receipts);
      receipt.set('workspace', workspaceId);
      receipt.set('actor', actorId);
      receipt.set('idempotencyKey', idempotencyKey);
      receipt.set('collection', 'zar_cash_entries');
      receipt.set('recordId', transferId);
      receipt.set('requestHash', requestHash);
      receipt.set('responseRevision', 1);
      receipt.set('responseRecord', audit);
      txApp.save(receipt);
      response = {
        replayed: true,
        collection: 'zar_cash_entries',
        record: audit,
        revision: 1,
      };
      return;
    }

    const collectionModel = txApp.findCollectionByNameOrId('zar_cash_entries');
    const out = new Record(collectionModel);
    out.set('id', outId);
    out.set('workspace', workspaceId);
    out.set('data', outData);
    txApp.save(out);

    const inn = new Record(collectionModel);
    inn.set('id', inId);
    inn.set('workspace', workspaceId);
    inn.set('data', inData);
    txApp.save(inn);

    const audit = {
      transferId: transferId,
      out: { id: outId, workspace: workspaceId, data: outData },
      in: { id: inId, workspace: workspaceId, data: inData },
    };
    const receipts = txApp.findCollectionByNameOrId('zar_write_receipts');
    const receipt = new Record(receipts);
    receipt.set('workspace', workspaceId);
    receipt.set('actor', actorId);
    receipt.set('idempotencyKey', idempotencyKey);
    receipt.set('collection', 'zar_cash_entries');
    receipt.set('recordId', transferId);
    receipt.set('requestHash', requestHash);
    receipt.set('responseRevision', 1);
    receipt.set('responseRecord', audit);
    txApp.save(receipt);
    zarWriteBumpWorkspaceEpoch(txApp, workspaceId);

    response = {
      replayed: false,
      collection: 'zar_cash_entries',
      record: audit,
      revision: 1,
    };
  });

  return e.json(200, response);
}

module.exports = {
  upsert: zarWriteUpsert,
  replaceAllocations: zarWriteReplaceAllocations,
  appendCash: zarWriteAppendCash,
  transferCash: zarWriteTransferCash,
  allocationSetHash: zarWriteAllocationSetHash,
  bumpWorkspaceEpoch: zarWriteBumpWorkspaceEpoch,
};
