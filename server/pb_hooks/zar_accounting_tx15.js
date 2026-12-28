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
  // PocketBase JSON fields may be objects, JSON strings, or types.JSONRaw
  // (byte arrays). JSON.stringify(JSONRaw) can yield a byte array, so prefer
  // object round-trip only when the parsed value is a non-array object.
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
    // Bootstrap workspaces without an owners list treat the first member as owner.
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
  const af = (ap[1] || '') + '000000000000';
  const bf = (bp[1] || '') + '000000000000';
  if (af === bf) return 0;
  const mag = af < bf ? -1 : 1;
  return an ? -mag : mag;
}

function zarTx15AddSigned(a, b) {
  // Exact decimal add via scaled integers.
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
    const frac = (p.frac + '000000000000').substring(0, scale);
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
    const fineness = key.split(':')[1] || '';
    if (!/^\d{3,4}$/.test(fineness)) {
      throw new BadRequestError('unsupported or invalid asset identity: ' + key);
    }
    const finenessValue = Number(fineness);
    if (finenessValue < 1 || finenessValue > 1000) {
      throw new BadRequestError('unsupported or invalid asset identity: ' + key);
    }
    return key;
  }
  if (
    key.indexOf('coin:') === 0 ||
    key.indexOf('jewelry:piece:') === 0 ||
    key.indexOf('mgold:piece:') === 0
  ) {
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
    assetKey.indexOf('jewelry:piece:') === 0 ||
    assetKey.indexOf('mgold:piece:') === 0
  ) {
    if (qty.indexOf('.') >= 0) {
      throw new BadRequestError('piece count must be a whole number.');
    }
    if (
      (assetKey.indexOf('jewelry:piece:') === 0 ||
        assetKey.indexOf('mgold:piece:') === 0) &&
      qty !== '0' &&
      qty !== '1'
    ) {
      throw new BadRequestError('unique piece count must be 0 or 1.');
    }
  }
  return qty;
}

function zarTx15EventAcknowledged(row) {
  const data = zarTx15Plain(row.get('data'));
  const status = String(data.syncStatus || data.status || 'acknowledged');
  return status !== 'rejected' && status !== 'conflict';
}

function zarTx15BookQuantity(app, workspaceId, cashboxId, assetKey, ownership, cutoffAt, scope) {
  const cutoff = new Date(cutoffAt).getTime();
  if (!cutoff) {
    throw new BadRequestError('cutoff time invalid.');
  }
  const movements = app.findRecordsByFilter(
    'zar_accounting_movements',
    'workspace = {:ws}',
    '',
    5000,
    0,
    { ws: workspaceId },
  );
  let sum = '0';
  for (const row of movements) {
    const data = zarTx15Plain(row.get('data'));
    if (String(data.cashboxId || '') !== cashboxId) continue;
    const ident = String(data.assetIdentity || data.assetIdentityKey || '');
    if (ident !== assetKey) continue;
    if (String(data.ownership || 'owned') !== ownership) continue;
    const effective = new Date(String(data.effectiveAt || '')).getTime();
    if (!effective || effective > cutoff) continue;
    if (scope === 'confirmed') {
      const eventId = String(data.eventId || '');
      if (eventId) {
        try {
          const ev = app.findRecordById('zar_accounting_events', eventId);
          const evData = zarTx15Plain(ev.get('data'));
          const st = String(evData.syncStatus || 'acknowledged');
          if (st && st !== 'acknowledged') continue;
        } catch (_) {
          continue;
        }
      }
    }
    const delta = String(data.quantityDelta || '0');
    sum = zarTx15AddSigned(sum, delta);
  }
  if (sum.charAt(0) === '-') {
    throw new BadRequestError('authoritative book quantity is inconsistent.');
  }
  return zarTx15ParseNonNegative(sum, 'bookQuantity');
}

function zarTx15FindByIdempotency(app, workspaceId, key) {
  try {
    const rows = app.findRecordsByFilter(
      'zar_accounting_stocktake_observations',
      'workspace = {:ws} && idempotencyKey = {:k}',
      '',
      1,
      0,
      { ws: workspaceId, k: key },
    );
    return rows.length ? rows[0] : null;
  } catch (_) {
    return null;
  }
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
  zarTx15AssertOwner(app, workspaceId, auth.id);

  const cashboxId = String(body.cashboxId || '').trim();
  zarTx15RequireCashbox(app, workspaceId, cashboxId);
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
  const observed = zarTx15RequireObserved(assetKey, body.observedQuantity, unit);
  const actorId = String(auth.id);
  if (body.actorId && String(body.actorId) !== actorId) {
    throw new ForbiddenError('client actor is not authoritative.');
  }
  const scope = String(body.effectScope || 'confirmed') === 'operational'
    ? 'operational'
    : 'confirmed';
  const book = zarTx15BookQuantity(
    app,
    workspaceId,
    cashboxId,
    assetKey,
    ownership,
    cutoffAt,
    scope,
  );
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
  const fingerprintPayload = {
    workspaceId: workspaceId,
    cashboxId: cashboxId,
    assetIdentityKey: assetKey,
    unit: String(body.unit || '').trim(),
    ownership: ownership,
    cutoffAt: cutoffAt,
    observedQuantity: observed,
    reason: reason,
    actorId: actorId,
    idempotencyKey: idempotencyKey,
  };
  const fingerprint = zarTx15Fingerprint(fingerprintPayload);
  const existing = zarTx15FindByIdempotency(app, workspaceId, idempotencyKey);
  if (existing) {
    if (String(existing.get('payloadFingerprint')) === fingerprint) {
      return e.json(200, {
        replayed: true,
        observation: zarTx15Plain(existing.get('data')),
      });
    }
    throw new BadRequestError('idempotency key reused with different payload.');
  }

  const recordedAt = new Date().toISOString();
  const observationId = String(body.observationId || ('stk' + idempotencyKey))
    .replace(/[^A-Za-z0-9_-]/g, '')
    .substring(0, 64);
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
    payloadFingerprint: fingerprint,
    lineage: lineage,
    syncStatus: 'acknowledged',
    effectScope: scope,
  };

  app.runInTransaction((txApp) => {
    const col = txApp.findCollectionByNameOrId(
      'zar_accounting_stocktake_observations',
    );
    const rec = new Record(col);
    rec.id = observationId;
    rec.set('workspace', workspaceId);
    rec.set('idempotencyKey', idempotencyKey);
    rec.set('payloadFingerprint', fingerprint);
    rec.set('data', data);
    txApp.save(rec);
  });

  return e.json(200, { replayed: false, observation: data });
}

function zarTx15List(app, workspaceId) {
  try {
    const rows = app.findRecordsByFilter(
      'zar_accounting_stocktake_observations',
      'workspace = {:ws}',
      'created',
      2000,
      0,
      { ws: workspaceId },
    );
    return {
      truncated: rows.length >= 2000,
      total: rows.length,
      rows: rows.map(function (row) {
        return {
          id: row.id,
          workspace: row.get('workspace'),
          idempotencyKey: row.get('idempotencyKey'),
          payloadFingerprint: row.get('payloadFingerprint'),
          data: zarTx15Plain(row.get('data')),
        };
      }),
    };
  } catch (_) {
    return { truncated: false, total: 0, rows: [] };
  }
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
