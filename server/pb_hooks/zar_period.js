/// Period lock — owner-only lock + helpers for write gates.

const ZAR_PERIOD_ID_PATTERN = /^[A-Za-z0-9_-]{2,255}$/;

function zarPeriodIsObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function zarPeriodPlainData(value) {
  // PocketBase JSON fields arrive as objects, JSON strings, or types.JSONRaw
  // (byte arrays). Property access on JSONRaw yields undefined — always
  // normalize through JSON.parse like zar_write.js / zar_restore.js.
  if (value === null || value === undefined) {
    return null;
  }
  if (zarPeriodIsObject(value)) {
    try {
      return JSON.parse(JSON.stringify(value));
    } catch (_) {
      return value;
    }
  }
  if (typeof value === 'string') {
    try {
      return JSON.parse(value);
    } catch (_) {
      return null;
    }
  }
  try {
    return JSON.parse(toString(value));
  } catch (_) {
    return null;
  }
}

function zarPeriodParseMs(iso) {
  if (typeof iso !== 'string' || iso.length < 10) return null;
  const ms = new Date(iso).getTime();
  if (typeof ms !== 'number' || isNaN(ms)) return null;
  return ms;
}

function zarPeriodLoadLocked(app, workspaceId) {
  const records = app.findRecordsByFilter(
    'zar_periods',
    'workspace = {:workspace}',
    'id',
    500,
    0,
    { workspace: workspaceId },
  );
  const locked = [];
  for (let i = 0; i < records.length; i++) {
    const data = zarPeriodPlainData(records[i].get('data'));
    if (!zarPeriodIsObject(data)) continue;
    if (typeof data.lockedAt !== 'string' || data.lockedAt.length === 0) {
      continue;
    }
    if (
      typeof data.startsAt !== 'string' ||
      typeof data.endsAt !== 'string' ||
      data.endsAt < data.startsAt
    ) {
      continue;
    }
    const start = zarPeriodParseMs(data.startsAt);
    const end = zarPeriodParseMs(data.endsAt);
    locked.push({
      id: records[i].getString('id'),
      label: typeof data.label === 'string' ? data.label : '',
      startsAt: data.startsAt,
      endsAt: data.endsAt,
      startsAtMs: start,
      endsAtMs: end,
      lockedAt: data.lockedAt,
      lockedBy: typeof data.lockedBy === 'string' ? data.lockedBy : null,
    });
  }
  return locked;
}

function zarPeriodFindCovering(lockedPeriods, isoTimestamp) {
  if (typeof isoTimestamp !== 'string' || isoTimestamp.length < 10) {
    return null;
  }
  const ms = zarPeriodParseMs(isoTimestamp);
  for (let i = 0; i < lockedPeriods.length; i++) {
    const period = lockedPeriods[i];
    if (
      ms !== null &&
      period.startsAtMs !== null &&
      period.endsAtMs !== null
    ) {
      if (ms >= period.startsAtMs && ms <= period.endsAtMs) {
        return period;
      }
      continue;
    }
    // ISO-8601 strings compare lexicographically when complete.
    if (isoTimestamp >= period.startsAt && isoTimestamp <= period.endsAt) {
      return period;
    }
  }
  return null;
}

function zarPeriodThrowLocked(period, collection, recordId) {
  throw new ApiError(
    409,
    JSON.stringify({
      code: 'period_locked',
      collection: collection,
      recordId: recordId,
      periodId: period.id,
      label: period.label,
    }),
  );
}

/// Returns true when an upsert only touches note/updatedAt on a terminal row.
function zarPeriodIsNoteOnlyTerminalUpdate(collection, existing, data) {
  if (!existing) return false;
  if (collection !== 'zar_deals' && collection !== 'zar_settlements') {
    return false;
  }
  const previous = zarPeriodPlainData(existing.get('data'));
  if (!zarPeriodIsObject(previous) || !zarPeriodIsObject(data)) return false;
  const status = previous.status;
  if (status !== 'completed' && status !== 'cancelled') return false;

  const keys = Object.keys(data);
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    if (key === 'note' || key === 'updatedAt' || key === 'id') continue;
    const before = Object.prototype.hasOwnProperty.call(previous, key)
      ? previous[key]
      : null;
    const after = data[key];
    const beforeJson = JSON.stringify(before);
    const afterJson = JSON.stringify(after);
    if (beforeJson !== afterJson) {
      return false;
    }
  }
  return true;
}

function zarPeriodBusinessTimestamp(collection, data) {
  if (collection === 'zar_deals') {
    return typeof data.dealAt === 'string' ? data.dealAt : null;
  }
  if (collection === 'zar_settlements') {
    return typeof data.scheduledAt === 'string' ? data.scheduledAt : null;
  }
  if (collection === 'zar_cash_entries') {
    return typeof data.occurredAt === 'string' ? data.occurredAt : null;
  }
  return null;
}

function zarPeriodEnforceOpen(
  app,
  workspaceId,
  collection,
  recordId,
  data,
  existing,
) {
  if (
    collection !== 'zar_deals' &&
    collection !== 'zar_settlements' &&
    collection !== 'zar_cash_entries'
  ) {
    return;
  }
  if (zarPeriodIsNoteOnlyTerminalUpdate(collection, existing, data)) {
    return;
  }
  // Posted-history void: reversal rows may land inside a locked window.
  if (
    zarPeriodIsObject(data) &&
    typeof data.reversesId === 'string' &&
    data.reversesId.length > 0
  ) {
    return;
  }
  if (
    collection === 'zar_cash_entries' &&
    zarPeriodIsObject(data) &&
    data.kind === 'reversal'
  ) {
    return;
  }
  const ts = zarPeriodBusinessTimestamp(collection, data);
  if (ts === null) return;
  const locked = zarPeriodLoadLocked(app, workspaceId);
  const hit = zarPeriodFindCovering(locked, ts);
  if (hit) {
    zarPeriodThrowLocked(hit, collection, recordId);
  }
}

function zarPeriodLock(e) {
  const members = require(`${__hooks}/zar_workspace_members.js`);
  const write = require(`${__hooks}/zar_write.js`);
  const actorId = e.auth.id;
  const body = e.requestInfo().body || {};
  if (!zarPeriodIsObject(body)) {
    throw new BadRequestError('Period lock body is required.');
  }

  const workspaceId = body.workspaceId;
  if (typeof workspaceId !== 'string' || !ZAR_PERIOD_ID_PATTERN.test(workspaceId)) {
    throw new BadRequestError('Workspace id is invalid.');
  }
  const label =
    typeof body.label === 'string' && body.label.trim().length > 0
      ? body.label.trim()
      : 'دوره قفل‌شده';
  const startsAt = body.startsAt;
  const endsAt = body.endsAt;
  const startMs = zarPeriodParseMs(startsAt);
  const endMs = zarPeriodParseMs(endsAt);
  if (startMs === null || endMs === null || endMs < startMs) {
    throw new BadRequestError('Period range is invalid.');
  }

  let id =
    typeof body.id === 'string' && ZAR_PERIOD_ID_PATTERN.test(body.id)
      ? body.id
      : null;
  if (!id) {
    id = 'period' + $security.randomString(12).toLowerCase();
  }

  const workspace = e.app.findRecordById('zar_workspaces', workspaceId);
  members.ensureOwner(e.app, workspace, actorId);

  // Default remains lock. Lab-only open covering windows: body.locked === false
  // when accounting foundation is enabled (P3-A fail-closed period tests).
  let wantLocked = body.locked !== false;
  if (body.locked === false) {
    let foundation = false;
    try {
      const env = String($os.getenv('ZAR_ACCOUNTING_FOUNDATION') || '');
      foundation = env === '1' || env.toLowerCase() === 'true';
    } catch (_) {}
    if (!foundation) {
      try {
        const marker = e.app.dataDir() + '/zar_accounting_foundation.enabled';
        const raw = String($os.readFile(marker) || '');
        foundation = raw.trim() === '1' || raw.trim().toLowerCase() === 'true';
      } catch (_) {}
    }
    if (!foundation) {
      throw new BadRequestError('open period seed requires accounting foundation lab.');
    }
    wantLocked = false;
  }
  const lockedAt = wantLocked ? new Date().toISOString() : null;
  const data = {
    id: id,
    label: label,
    startsAt: startsAt,
    endsAt: endsAt,
    locked: wantLocked,
  };
  if (wantLocked) {
    data.lockedAt = lockedAt;
    data.lockedBy = actorId;
  }

  let response = null;
  e.app.runInTransaction((txApp) => {
    members.ensureOwner(txApp, txApp.findRecordById('zar_workspaces', workspaceId), actorId);

    let existing = null;
    try {
      existing = txApp.findRecordById('zar_periods', id);
    } catch (_) {
      existing = null;
    }
    if (existing) {
      if (existing.getString('workspace') !== workspaceId) {
        throw new ForbiddenError('Period belongs to another workspace.');
      }
      const prior = zarPeriodPlainData(existing.get('data')) || {};
      if (
        !wantLocked ||
        prior.startsAt !== startsAt ||
        prior.endsAt !== endsAt
      ) {
        throw new BadRequestError('Period id already exists.');
      }
      const next = Object.assign({}, prior, data);
      existing.set('data', next);
      const revision = Number(existing.get('revision') || 1) + 1;
      existing.set('revision', revision);
      txApp.save(existing);
      const epoch = write.bumpWorkspaceEpoch(txApp, workspaceId);
      response = {
        period: {
          id: id,
          workspace: workspaceId,
          data: next,
          revision: revision,
        },
        epoch: epoch,
      };
      return;
    }

    const collection = txApp.findCollectionByNameOrId('zar_periods');
    const record = new Record(collection);
    record.set('id', id);
    record.set('workspace', workspaceId);
    record.set('data', data);
    record.set('revision', 1);
    txApp.save(record);

    const epoch = write.bumpWorkspaceEpoch(txApp, workspaceId);
    response = {
      period: {
        id: id,
        workspace: workspaceId,
        data: data,
        revision: 1,
      },
      epoch: epoch,
    };
  });

  return e.json(200, response);
}

module.exports = {
  lock: zarPeriodLock,
  enforceOpen: zarPeriodEnforceOpen,
  loadLocked: zarPeriodLoadLocked,
  findCovering: zarPeriodFindCovering,
  isNoteOnlyTerminalUpdate: zarPeriodIsNoteOnlyTerminalUpdate,
};
