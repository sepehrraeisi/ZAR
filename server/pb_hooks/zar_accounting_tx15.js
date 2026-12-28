/// E2-TX-15 capture-only observational stocktake.
/// Never posts journals, movements, or remaining-quantity rewrites.

function zarTx15Enabled(app) {
  try {
    const disabled = String(
      $os.readFile(app.dataDir() + '/zar_tx15_stocktake_capture_dev.disabled') ||
        '',
    ).trim();
    if (disabled === '1' || disabled.toLowerCase() === 'true') {
      return false;
    }
  } catch (_) {
    // ignore
  }
  try {
    const env = String($os.getenv('ZAR_TX15_STOCKTAKE_CAPTURE_DEV') || '');
    if (env === '1' || env.toLowerCase() === 'true') {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const meta = app.settings().meta || {};
    if (meta.zarTx15StocktakeCaptureDevEnabled === true) {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const marker = app.dataDir() + '/zar_tx15_stocktake_capture_dev.enabled';
    const raw = String($os.readFile(marker) || '');
    return raw.trim() === '1' || raw.trim().toLowerCase() === 'true';
  } catch (_) {
    return false;
  }
}

function zarTx15Plain(value) {
  if (value == null) return {};
  if (typeof value === 'string') {
    try {
      const parsed = JSON.parse(value);
      return parsed && typeof parsed === 'object' && !Array.isArray(parsed)
        ? parsed
        : {};
    } catch (_) {
      return {};
    }
  }
  if (typeof value === 'object' && !Array.isArray(value)) {
    try {
      const parsed = JSON.parse(JSON.stringify(value));
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        return parsed;
      }
    } catch (_) {
      // Fall through to toString parsing for JSONRaw.
    }
  }
  try {
    const parsed = JSON.parse(String(value));
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed)
      ? parsed
      : {};
  } catch (_) {
    return {};
  }
}

function zarTx15Owners(ws) {
  const owners = ws.get('owners') || [];
  const list = Array.isArray(owners) ? owners : [];
  const out = [];
  for (const item of list) {
    if (!item) continue;
    out.push(typeof item === 'string' ? item : String(item.id || item));
  }
  return out;
}

function zarTx15AssertOwner(app, workspaceId, userId) {
  const ws = app.findRecordById('zar_workspaces', workspaceId);
  if (!ws) {
    throw new NotFoundError('workspace not found.');
  }
  const members = ws.get('members') || [];
  const memberList = Array.isArray(members) ? members : [];
  let member = false;
  for (const m of memberList) {
    if (m === userId || (m && (m === userId || m.id === userId))) {
      member = true;
      break;
    }
  }
  if (!member) {
    throw new ForbiddenError('not a workspace member.');
  }
  const owners = zarTx15Owners(ws);
  if (owners.length === 0) {
    const first = memberList[0];
    const firstId = typeof first === 'string' ? first : String(first && first.id);
    if (firstId !== userId) {
      throw new ForbiddenError('stocktake write requires workspace owner.');
    }
    return ws;
  }
  if (owners.indexOf(userId) < 0) {
    throw new ForbiddenError('stocktake write requires workspace owner.');
  }
  return ws;
}

function zarTx15RequireCashbox(app, workspaceId, cashboxId) {
  if (!cashboxId) {
    throw new BadRequestError('cashboxId required.');
  }
  let rec = null;
  try {
    rec = app.findRecordById('zar_cashboxes', cashboxId);
  } catch (_) {
    rec = null;
  }
  if (!rec || rec.get('workspace') !== workspaceId) {
    throw new BadRequestError('cashbox not found in workspace.');
  }
  const data = zarTx15Plain(rec.get('data'));
  if (data.archived === true) {
    throw new BadRequestError('cashbox is archived.');
  }
  return rec;
}

function zarTx15NormalizeDecimal(raw) {
  let s = String(raw == null ? '' : raw).trim();
  s = s.replace(/[۰-۹]/g, function (d) {
    return String('۰۱۲۳۴۵۶۷۸۹'.indexOf(d));
  });
  s = s.replace(/[٠-٩]/g, function (d) {
    return String('٠١٢٣٤٥٦٧٨٩'.indexOf(d));
  });
  s = s.replace('٫', '.');
  return s;
}

function zarTx15ParseNonNegative(raw, field) {
  const s = zarTx15NormalizeDecimal(raw);
  if (!s || s.charAt(0) === '-' || !/^(0|[1-9]\d*)(\.\d+)?$/.test(s)) {
    throw new BadRequestError(field + ' must be a non-negative exact decimal.');
  }
  return s.replace(/(\.\d*?)0+$/, '$1').replace(/\.$/, '') || '0';
}

function zarTx15ParseSigned(raw, field) {
  const s = zarTx15NormalizeDecimal(raw);
  const neg = s.charAt(0) === '-';
  const mag = zarTx15ParseNonNegative(neg ? s.substring(1) : s, field);
  if (mag === '0') return '0';
  return neg ? '-' + mag : mag;
}

function zarTx15CmpDecimal(a, b) {
  const as = zarTx15ParseSigned(a, 'cmp');
  const bs = zarTx15ParseSigned(b, 'cmp');
  if (as === bs) return 0;
  const an = as.charAt(0) === '-';
  const bn = bs.charAt(0) === '-';
  if (an !== bn) return an ? -1 : 1;
  const aa = an ? as.substring(1) : as;
  const bb = bn ? bs.substring(1) : bs;
  const ap = aa.split('.');
  const bp = bb.split('.');
  const ai = ap[0];
  const bi = bp[0];
  if (ai.length !== bi.length) {
    const mag = ai.length < bi.length ? -1 : 1;
    return an ? -mag : mag;
  }
  if (ai !== bi) {
    const mag = ai < bi ? -1 : 1;
    return an ? -mag : mag;
  }
  const af = ap[1] || '';
  const bf = bp[1] || '';
  const scale = Math.max(af.length, bf.length);
  const apad = af + '0'.repeat(scale - af.length);
  const bpad = bf + '0'.repeat(scale - bf.length);
  if (apad === bpad) return 0;
  const mag = apad < bpad ? -1 : 1;
  return an ? -mag : mag;
}

function zarTx15AddSigned(a, b) {
  function parts(v) {
    const s = zarTx15ParseSigned(v, 'add');
    const neg = s.charAt(0) === '-';
    const mag = neg ? s.substring(1) : s;
    const p = mag.split('.');
    return { neg: neg, whole: p[0], frac: p[1] || '' };
  }
  const left = parts(a);
  const right = parts(b);
  const scale = Math.max(left.frac.length, right.frac.length);
  function scaled(p) {
    const frac = p.frac + '0'.repeat(scale - p.frac.length);
    const digits = p.whole + frac;
    const n = BigInt(digits || '0');
    return p.neg ? -n : n;
  }
  let sum = scaled(left) + scaled(right);
  const neg = sum < 0n;
  if (neg) sum = -sum;
  let digits = sum.toString();
  if (scale > 0) {
    digits = digits.padStart(scale + 1, '0');
    const whole = digits.substring(0, digits.length - scale);
    let frac = digits.substring(digits.length - scale).replace(/0+$/, '');
    const out = frac ? whole + '.' + frac : whole;
    if (out === '0') return '0';
    return neg ? '-' + out : out;
  }
  const out = digits;
  if (out === '0') return '0';
  return neg ? '-' + out : out;
}

function zarTx15Sub(observed, book) {
  const b = zarTx15ParseNonNegative(book, 'bookQuantity');
  return zarTx15AddSigned(observed, b === '0' ? '0' : '-' + b);
}

function zarTx15CanonicalJson(map) {
  const keys = Object.keys(map).sort();
  const out = {};
  for (const k of keys) {
    if (map[k] == null) continue;
    out[k] = map[k];
  }
  return JSON.stringify(out);
}

function zarTx15Fingerprint(payload) {
  return $security.sha256(zarTx15CanonicalJson(payload));
}

function zarTx15SameCaptureBasis(left, right) {
  if (left.length !== right.length) return false;
  for (let i = 0; i < left.length; i++) {
    if (left[i] !== right[i]) return false;
  }
  return true;
}

function zarTx15SuppliedCaptureBasis(body) {
  if (body.captureBasis == null) return null;
  if (
    typeof body.captureBasis === 'string' &&
    String(body.captureBasis).trim() === ''
  ) {
    return null;
  }
  return zarTx15ParseCaptureBasis(body.captureBasis);
}

function zarTx15AuthoritySeal(data) {
  const ms = new Date(String(data.recordedAt || '')).getTime();
  if (isNaN(ms) || ms <= 0) {
    throw new BadRequestError('stocktake recording time invalid.');
  }
  return zarTx15Fingerprint({
    observationId: String(data.observationId || ''),
    payloadFingerprint: String(data.payloadFingerprint || ''),
    recordedAtMs: ms,
  });
}

function zarTx15RequireAuthoritySeal(data) {
  const expected = zarTx15AuthoritySeal(data);
  if (String(data.authoritySeal || '') !== expected) {
    throw new BadRequestError(
      'stocktake authority seal does not match recording time.',
    );
  }
}

function zarTx15PieceId(raw, label) {
  const id = String(raw || '');
  if (!id || id !== id.trim() || /\s/.test(id) || id.indexOf(':') >= 0) {
    throw new BadRequestError('unsupported or invalid asset identity: ' + label);
  }
  return id;
}

function zarTx15EligibleIdentity(assetKey) {
  const key = String(assetKey || '').trim();
  if (!key) throw new BadRequestError('asset identity required.');
  if (key.indexOf('currency:') === 0) {
    throw new BadRequestError(
      'FX count is not authorized in the capture-only first slice.',
    );
  }
  if (key.indexOf('mgold:sku:') === 0) {
    throw new BadRequestError('manufactured SKU-WAC count remains deferred.');
  }
  if (key.indexOf('gold:') === 0 || key.indexOf('silver:') === 0) {
    const parts = key.split(':');
    if (parts.length !== 2) {
      throw new BadRequestError('unsupported or invalid asset identity: ' + key);
    }
    const fineness = parts[1] || '';
    if (!/^\d{3,4}$/.test(fineness)) {
      throw new BadRequestError('unsupported or invalid asset identity: ' + key);
    }
    const finenessValue = Number(fineness);
    if (finenessValue < 1 || finenessValue > 1000) {
      throw new BadRequestError('unsupported or invalid asset identity: ' + key);
    }
    return key;
  }
  if (key.indexOf('coin:') === 0) {
    const parts = key.split(':');
    if (parts.length !== 2 || !parts[1]) {
      throw new BadRequestError('unsupported or invalid asset identity: ' + key);
    }
    return key;
  }
  if (key.indexOf('jewelry:piece:') === 0) {
    zarTx15PieceId(key.substring('jewelry:piece:'.length), key);
    return key;
  }
  if (key.indexOf('mgold:piece:') === 0) {
    zarTx15PieceId(key.substring('mgold:piece:'.length), key);
    return key;
  }
  throw new BadRequestError('unsupported or invalid asset identity: ' + key);
}

function zarTx15NativeUnit(assetKey) {
  if (assetKey.indexOf('gold:') === 0 || assetKey.indexOf('silver:') === 0) {
    return 'gram';
  }
  return 'piece';
}

function zarTx15IsUniquePiece(assetKey) {
  return (
    assetKey.indexOf('jewelry:piece:') === 0 ||
    assetKey.indexOf('mgold:piece:') === 0
  );
}

function zarTx15RequireUnit(assetKey, unit) {
  const expected = zarTx15NativeUnit(assetKey);
  const u = String(unit || '')
    .trim()
    .toLowerCase();
  if (expected === 'gram') {
    if (u === 'gram' || u === 'g' || u === 'grams' || u === 'گرم') return 'gram';
  } else if (
    u === 'piece' ||
    u === 'pieces' ||
    u === 'count' ||
    u === 'عدد' ||
    u === 'قطعه'
  ) {
    return 'piece';
  }
  throw new BadRequestError('incompatible native unit.');
}

function zarTx15RequireObserved(assetKey, observed, unit) {
  zarTx15RequireUnit(assetKey, unit);
  const qty = zarTx15ParseNonNegative(observed, 'observedQuantity');
  if (
    assetKey.indexOf('coin:') === 0 ||
    zarTx15IsUniquePiece(assetKey)
  ) {
    if (qty.indexOf('.') >= 0) {
      throw new BadRequestError('piece count must be a whole number.');
    }
    if (zarTx15IsUniquePiece(assetKey) && qty !== '0' && qty !== '1') {
      throw new BadRequestError('unique piece count must be 0 or 1.');
    }
  }
  return qty;
}

function zarTx15FindAll(app, collection, filter, params) {
  const pageSize = 200;
  let offset = 0;
  const all = [];
  while (true) {
    const rows = app.findRecordsByFilter(
      collection,
      filter,
      'created',
      pageSize,
      offset,
      params,
    );
    for (let i = 0; i < rows.length; i++) {
      all.push(rows[i]);
    }
    if (rows.length < pageSize) {
      return all;
    }
    offset += pageSize;
    if (offset > 200000) {
      throw new BadRequestError(
        'authoritative movement history completeness cannot be proved.',
      );
    }
  }
}

function zarTx15CanonicalEventStatus(evData) {
  const raw = evData && evData.syncStatus;
  if (raw == null || String(raw).trim() === '') {
    // Server-posted accounting events are acknowledged unless a canonical
    // status is explicitly stored. Missing status is not treated as zero qty.
    return 'acknowledged';
  }
  const st = String(raw).trim();
  if (
    st !== 'acknowledged' &&
    st !== 'provisional' &&
    st !== 'rejected' &&
    st !== 'conflict'
  ) {
    throw new BadRequestError('movement event status is invalid.');
  }
  return st;
}

function zarTx15CutoffBasis(
  app,
  workspaceId,
  cashboxId,
  assetKey,
  ownership,
  cutoffAt,
  scope,
  sealedCaptureBasis,
) {
  const cutoff = new Date(cutoffAt).getTime();
  if (!cutoff) {
    throw new BadRequestError('cutoff time invalid.');
  }
  const movements = zarTx15FindAll(
    app,
    'zar_accounting_movements',
    'workspace = {:ws}',
    { ws: workspaceId },
  );
  const sealed = sealedCaptureBasis
    ? zarTx15ParseCaptureBasis(sealedCaptureBasis)
    : null;
  let sum = '0';
  const basis = {};
  for (const row of movements) {
    const data = zarTx15Plain(row.get('data'));
    if (String(row.get('workspace') || '') !== workspaceId) {
      throw new BadRequestError('movement workspace identity mismatch.');
    }
    if (data.workspaceId && String(data.workspaceId) !== workspaceId) {
      throw new BadRequestError('movement inner workspace identity mismatch.');
    }
    const movementId = String(row.id || data.movementId || '').trim();
    if (!movementId) {
      throw new BadRequestError('movement identity is incomplete.');
    }
    if (String(data.cashboxId || '') !== cashboxId) continue;
    const ident = String(data.assetIdentity || data.assetIdentityKey || '');
    if (ident !== assetKey) continue;
    if (String(data.ownership || 'owned') !== ownership) continue;
    const effective = new Date(String(data.effectiveAt || '')).getTime();
    if (!effective) {
      throw new BadRequestError('movement effective time is incomplete.');
    }
    if (effective > cutoff) continue;
    const eventId = String(data.eventId || '').trim();
    if (!eventId) {
      throw new BadRequestError('movement provenance is incomplete.');
    }
    let ev = null;
    try {
      ev = app.findRecordById('zar_accounting_events', eventId);
    } catch (_) {
      ev = null;
    }
    if (!ev || ev.get('workspace') !== workspaceId) {
      throw new BadRequestError('movement provenance is incomplete.');
    }
    const evData = zarTx15Plain(ev.get('data'));
    const st = zarTx15CanonicalEventStatus(evData);
    const eventKey = String(
      ev.get('idempotencyKey') || evData.idempotencyKey || '',
    ).trim();
    if (!eventKey) {
      throw new BadRequestError('movement event identity is incomplete.');
    }
    if (sealed) {
      if (sealed.indexOf(eventKey) < 0) continue;
    } else if (scope === 'confirmed') {
      if (st !== 'acknowledged') continue;
    } else if (st !== 'acknowledged' && st !== 'provisional') {
      continue;
    }
    if (
      data.quantityDelta == null ||
      String(data.quantityDelta).trim() === ''
    ) {
      throw new BadRequestError(
        'movement quantityDelta is required and cannot default to zero.',
      );
    }
    const delta = zarTx15ParseSigned(data.quantityDelta, 'quantityDelta');
    sum = zarTx15AddSigned(sum, delta);
    basis[eventKey] = true;
  }
  if (sealed) {
    for (let i = 0; i < sealed.length; i++) {
      if (!basis[sealed[i]]) {
        throw new BadRequestError(
          'committed observation capture basis is incomplete.',
        );
      }
    }
  }
  if (sum.charAt(0) === '-') {
    throw new BadRequestError('authoritative book quantity is inconsistent.');
  }
  const book = zarTx15IsUniquePiece(assetKey)
    ? zarTx15CmpDecimal(sum, '0') > 0
      ? '1'
      : '0'
    : zarTx15ParseNonNegative(sum, 'bookQuantity');
  const captureBasis = Object.keys(basis).sort();
  return { book: book, captureBasis: captureBasis };
}

function zarTx15ParseCaptureBasis(raw) {
  let value = raw;
  if (typeof raw === 'string') {
    try {
      value = JSON.parse(raw);
    } catch (_) {
      throw new BadRequestError('capture basis is invalid.');
    }
  }
  if (!value || !Array.isArray(value)) {
    throw new BadRequestError('capture basis is invalid.');
  }
  const out = [];
  for (let i = 0; i < value.length; i++) {
    const key = String(value[i] || '').trim();
    if (!key) throw new BadRequestError('capture basis is incomplete.');
    out.push(key);
  }
  out.sort();
  return out;
}

function zarTx15BookQuantity(
  app,
  workspaceId,
  cashboxId,
  assetKey,
  ownership,
  cutoffAt,
  scope,
) {
  return zarTx15CutoffBasis(
    app,
    workspaceId,
    cashboxId,
    assetKey,
    ownership,
    cutoffAt,
    scope,
    null,
  ).book;
}

function zarTx15RequireScope(raw) {
  if (raw == null || String(raw).trim() === '') return 'confirmed';
  const scope = String(raw).trim();
  if (scope === 'operational' || scope === 'confirmed') return scope;
  throw new BadRequestError('invalid effectScope.');
}

function zarTx15FindByIdempotency(app, workspaceId, key) {
  const rows = app.findRecordsByFilter(
    'zar_accounting_stocktake_observations',
    'workspace = {:ws} && idempotencyKey = {:k}',
    '',
    1,
    0,
    { ws: workspaceId, k: key },
  );
  return rows.length ? rows[0] : null;
}

function zarTx15ObservationId(workspaceId, idempotencyKey) {
  return (
    'stk' +
    $security.sha256(String(workspaceId) + '|' + String(idempotencyKey)).substring(
      0,
      28,
    )
  );
}

function zarTx15SealedFingerprintPayload(data) {
  return {
    workspaceId: data.workspaceId,
    cashboxId: data.cashboxId,
    assetIdentityKey: data.assetIdentityKey,
    unit: data.unit,
    ownership: data.ownership,
    cutoffAt: data.cutoffAt,
    bookQuantity: data.bookQuantity,
    observedQuantity: data.observedQuantity,
    difference: data.difference,
    reason: data.reason,
    actorId: data.actorId,
    permission: data.permission,
    idempotencyKey: data.idempotencyKey,
    effectScope: data.effectScope,
    lineage: data.lineage,
    captureBasis: data.captureBasis || [],
  };
}

function zarTx15ClientReplayMatches(existingData, incoming) {
  return (
    String(existingData.workspaceId) === incoming.workspaceId &&
    String(existingData.cashboxId) === incoming.cashboxId &&
    String(existingData.assetIdentityKey) === incoming.assetIdentityKey &&
    String(existingData.unit) === incoming.unit &&
    String(existingData.ownership) === incoming.ownership &&
    String(existingData.cutoffAt) === incoming.cutoffAt &&
    zarTx15CmpDecimal(existingData.observedQuantity, incoming.observedQuantity) ===
      0 &&
    String(existingData.reason) === incoming.reason &&
    String(existingData.actorId) === incoming.actorId &&
    String(existingData.idempotencyKey) === incoming.idempotencyKey &&
    String(existingData.effectScope) === incoming.effectScope
  );
}

function zarTx15ReplayClaimedFieldsMatch(existingData, body) {
  if (
    body.bookQuantity != null &&
    String(body.bookQuantity).trim() !== '' &&
    zarTx15CmpDecimal(body.bookQuantity, existingData.bookQuantity) !== 0
  ) {
    return false;
  }
  if (
    body.difference != null &&
    String(body.difference).trim() !== '' &&
    zarTx15CmpDecimal(body.difference, existingData.difference) !== 0
  ) {
    return false;
  }
  if (
    body.observationId != null &&
    String(body.observationId).trim() !== '' &&
    String(body.observationId) !== String(existingData.observationId)
  ) {
    return false;
  }
  if (
    body.payloadFingerprint != null &&
    String(body.payloadFingerprint).trim() !== '' &&
    String(body.payloadFingerprint) !== String(existingData.payloadFingerprint)
  ) {
    return false;
  }
  if (
    body.lineage != null &&
    String(body.lineage).trim() !== '' &&
    String(body.lineage) !== String(existingData.lineage)
  ) {
    return false;
  }
  const suppliedBasis = zarTx15SuppliedCaptureBasis(body);
  if (suppliedBasis != null) {
    const committedBasis = zarTx15ParseCaptureBasis(
      existingData.captureBasis || [],
    );
    if (!zarTx15SameCaptureBasis(suppliedBasis, committedBasis)) {
      return false;
    }
  }
  if (
    body.authoritySeal != null &&
    String(body.authoritySeal).trim() !== '' &&
    String(body.authoritySeal) !== String(existingData.authoritySeal || '')
  ) {
    return false;
  }
  return true;
}

function zarTx15Observe(e) {
  const app = e.app;
  if (!zarTx15Enabled(app)) {
    throw new ForbiddenError('stocktake capture route disabled.');
  }
  const auth = e.auth;
  if (!auth || !auth.id) {
    throw new UnauthorizedError('authentication required.');
  }
  const body = e.requestInfo().body || {};
  const workspaceId = String(body.workspaceId || '').trim();
  if (!workspaceId) throw new BadRequestError('workspaceId required.');
  const actorId = String(auth.id);
  if (body.actorId && String(body.actorId) !== actorId) {
    throw new ForbiddenError('client actor is not authoritative.');
  }

  let response = null;
  app.runInTransaction((txApp) => {
    zarTx15AssertOwner(txApp, workspaceId, actorId);
    const cashboxId = String(body.cashboxId || '').trim();
    zarTx15RequireCashbox(txApp, workspaceId, cashboxId);
    const assetKey = zarTx15EligibleIdentity(body.assetIdentityKey);
    const unit = zarTx15RequireUnit(assetKey, body.unit);
    const ownership = String(body.ownership || '').trim();
    if (ownership !== 'owned' && ownership !== 'consignment') {
      throw new BadRequestError('ownership/custody classification required.');
    }
    const cutoffAt = String(body.cutoffAt || '').trim();
    if (!cutoffAt) throw new BadRequestError('cutoff required.');
    const reason = String(body.reason || '').trim();
    if (!reason) throw new BadRequestError('reason required.');
    const idempotencyKey = String(body.idempotencyKey || '').trim();
    if (!idempotencyKey) throw new BadRequestError('idempotencyKey required.');
    const observed = zarTx15RequireObserved(
      assetKey,
      body.observedQuantity,
      unit,
    );
    const scope = zarTx15RequireScope(body.effectScope);
    const incoming = {
      workspaceId: workspaceId,
      cashboxId: cashboxId,
      assetIdentityKey: assetKey,
      unit: unit,
      ownership: ownership,
      cutoffAt: cutoffAt,
      observedQuantity: observed,
      reason: reason,
      actorId: actorId,
      idempotencyKey: idempotencyKey,
      effectScope: scope,
    };
    const existing = zarTx15FindByIdempotency(txApp, workspaceId, idempotencyKey);
    if (existing) {
      const existingData = zarTx15Plain(existing.get('data'));
      if (
        String(existing.get('workspace')) !== workspaceId ||
        String(existingData.workspaceId || '') !== workspaceId
      ) {
        throw new BadRequestError('observation workspace identity mismatch.');
      }
      if (
        String(existing.id) !==
          zarTx15ObservationId(workspaceId, idempotencyKey) ||
        String(existingData.observationId || '') !==
          zarTx15ObservationId(workspaceId, idempotencyKey)
      ) {
        throw new BadRequestError('observation identity mismatch.');
      }
      zarTx15RequireAuthoritySeal(existingData);
      if (
        zarTx15ClientReplayMatches(existingData, incoming) &&
        zarTx15ReplayClaimedFieldsMatch(existingData, body)
      ) {
        response = {
          replayed: true,
          observation: existingData,
        };
        return;
      }
      throw new BadRequestError('idempotency key reused with different payload.');
    }

    const basis = zarTx15CutoffBasis(
      txApp,
      workspaceId,
      cashboxId,
      assetKey,
      ownership,
      cutoffAt,
      scope,
      null,
    );
    const book = basis.book;
    const suppliedBasis = zarTx15SuppliedCaptureBasis(body);
    if (
      suppliedBasis != null &&
      !zarTx15SameCaptureBasis(suppliedBasis, basis.captureBasis)
    ) {
      throw new BadRequestError(
        'supplied capture basis does not match authoritative cutoff basis.',
      );
    }
    if (body.bookQuantity != null && String(body.bookQuantity).trim() !== '') {
      if (zarTx15CmpDecimal(body.bookQuantity, book) !== 0) {
        throw new BadRequestError('forged or stale book quantity rejected.');
      }
    }
    const difference = zarTx15Sub(observed, book);
    if (body.difference != null && String(body.difference).trim() !== '') {
      if (zarTx15CmpDecimal(body.difference, difference) !== 0) {
        throw new BadRequestError('forged computed difference rejected.');
      }
    }
    const recordedAt = new Date().toISOString();
    const observationId = zarTx15ObservationId(workspaceId, idempotencyKey);
    const lineage =
      'tx15-capture-v1:' +
      workspaceId +
      ':' +
      cashboxId +
      ':' +
      assetKey +
      ':' +
      cutoffAt;
    const data = {
      observationId: observationId,
      workspaceId: workspaceId,
      cashboxId: cashboxId,
      assetIdentityKey: assetKey,
      unit: unit,
      ownership: ownership,
      cutoffAt: cutoffAt,
      bookQuantity: book,
      observedQuantity: observed,
      difference: difference,
      reason: reason,
      actorId: actorId,
      permission: 'owner',
      recordedAt: recordedAt,
      idempotencyKey: idempotencyKey,
      lineage: lineage,
      syncStatus: 'acknowledged',
      effectScope: scope,
      captureBasis: basis.captureBasis,
    };
    data.payloadFingerprint = zarTx15Fingerprint(
      zarTx15SealedFingerprintPayload(data),
    );
    if (
      body.payloadFingerprint != null &&
      String(body.payloadFingerprint).trim() !== '' &&
      String(body.payloadFingerprint) !== String(data.payloadFingerprint)
    ) {
      throw new BadRequestError(
        'supplied payload fingerprint does not match authoritative seal.',
      );
    }
    data.authoritySeal = zarTx15AuthoritySeal(data);
    const col = txApp.findCollectionByNameOrId(
      'zar_accounting_stocktake_observations',
    );
    const rec = new Record(col);
    rec.id = observationId;
    rec.set('workspace', workspaceId);
    rec.set('idempotencyKey', idempotencyKey);
    rec.set('payloadFingerprint', data.payloadFingerprint);
    rec.set('data', data);
    txApp.save(rec);
    response = { replayed: false, observation: data };
  });
  return e.json(200, response);
}

function zarTx15List(app, workspaceId) {
  const rows = zarTx15FindAll(
    app,
    'zar_accounting_stocktake_observations',
    'workspace = {:ws}',
    { ws: workspaceId },
  );
  return {
    truncated: false,
    total: rows.length,
    rows: rows.map(function (row) {
      const data = zarTx15Plain(row.get('data'));
      if (String(row.get('workspace')) !== workspaceId) {
        throw new BadRequestError('stocktake snapshot workspace mismatch.');
      }
      if (String(data.workspaceId || '') !== workspaceId) {
        throw new BadRequestError('stocktake snapshot inner workspace mismatch.');
      }
      if (String(row.id) !== String(data.observationId || row.id)) {
        throw new BadRequestError('stocktake snapshot identity mismatch.');
      }
      const canonicalId = zarTx15ObservationId(
        workspaceId,
        String(data.idempotencyKey || row.get('idempotencyKey') || ''),
      );
      if (String(row.id) !== canonicalId || String(data.observationId) !== canonicalId) {
        throw new BadRequestError(
          'stocktake snapshot observation identity is not canonical.',
        );
      }
      if (!data.recordedAt || isNaN(new Date(String(data.recordedAt)).getTime())) {
        throw new BadRequestError('stocktake snapshot recording time invalid.');
      }
      const expectedLineage =
        'tx15-capture-v1:' +
        workspaceId +
        ':' +
        String(data.cashboxId || '') +
        ':' +
        String(data.assetIdentityKey || '') +
        ':' +
        String(data.cutoffAt || '');
      if (String(data.lineage || '') !== expectedLineage) {
        throw new BadRequestError('stocktake snapshot lineage mismatch.');
      }
      if (String(data.syncStatus || '') !== 'acknowledged') {
        throw new BadRequestError(
          'stocktake snapshot acknowledgement status invalid.',
        );
      }
      zarTx15ParseCaptureBasis(data.captureBasis);
      const expectedFp = zarTx15Fingerprint(
        zarTx15SealedFingerprintPayload(data),
      );
      if (String(data.payloadFingerprint || '') !== expectedFp) {
        throw new BadRequestError(
          'stocktake snapshot fingerprint does not match sealed content.',
        );
      }
      zarTx15RequireAuthoritySeal(data);
      if (
        String(row.get('idempotencyKey') || '') !==
        String(data.idempotencyKey || '')
      ) {
        throw new BadRequestError('stocktake snapshot key mismatch.');
      }
      if (
        String(row.get('payloadFingerprint') || '') !==
        String(data.payloadFingerprint || '')
      ) {
        throw new BadRequestError('stocktake snapshot fingerprint mismatch.');
      }
      return {
        id: row.id,
        workspace: row.get('workspace'),
        idempotencyKey: row.get('idempotencyKey'),
        payloadFingerprint: row.get('payloadFingerprint'),
        data: data,
      };
    }),
  };
}

function zarTx15RejectAdjustment(e) {
  throw new ForbiddenError(
    'shortage/surplus/process-loss posting remains blocked (C4-D6/C4-D7 unresolved).',
  );
}

module.exports = {
  zarTx15Enabled,
  zarTx15Observe,
  zarTx15List,
  zarTx15RejectAdjustment,
};
