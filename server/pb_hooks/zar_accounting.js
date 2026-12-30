/// Authoritative experimental accounting posting (P2.1 / Titan Gold).
/// Economic commands only — never trusts client journal lines / fingerprints.
/// Enabled only when app.settings().meta.zarAccountingFoundation === true.

let zarAcctMath;
try {
  zarAcctMath = require(`${__hooks}/zar_accounting_math.js`);
} catch (_) {
  zarAcctMath = require('./zar_accounting_math.js');
}

let zarAcctCorrections;
try {
  zarAcctCorrections = require(`${__hooks}/zar_accounting_corrections.js`);
} catch (_) {
  zarAcctCorrections = require('./zar_accounting_corrections.js');
}

let zarAcctManufactured;
try {
  zarAcctManufactured = require(`${__hooks}/zar_accounting_manufactured.js`);
} catch (_) {
  zarAcctManufactured = require('./zar_accounting_manufactured.js');
}

let zarAcctE2h;
try {
  zarAcctE2h = require(`${__hooks}/zar_accounting_e2h.js`);
} catch (_) {
  zarAcctE2h = require('./zar_accounting_e2h.js');
}

let zarAcctTx14;
try {
  zarAcctTx14 = require(`${__hooks}/zar_accounting_tx14.js`);
} catch (_) {
  zarAcctTx14 = require('./zar_accounting_tx14.js');
}

let zarAcctTx15;
try {
  zarAcctTx15 = require(`${__hooks}/zar_accounting_tx15.js`);
} catch (_) {
  zarAcctTx15 = require('./zar_accounting_tx15.js');
}

let zarAcctTx16;
try {
  zarAcctTx16 = require(`${__hooks}/zar_accounting_tx16.js`);
} catch (_) {
  zarAcctTx16 = require('./zar_accounting_tx16.js');
}

const ZAR_TRUSTED_CURRENCY_SCALE = {
  TOMAN: 0,
  IRR: 0,
  USD: 2,
  EUR: 2,
  AED: 2,
  TRY: 2,
  GBP: 2,
  CAD: 2,
};

/// E2-B3/B5: manufactured financial posting fail-closed unless DEV-enabled.
/// Never coerce `mgold:` into melted `gold:<fineness>`.
function zarAccountingRejectManufacturedFinancial(
  app,
  assetKey,
  finenessHint,
  assetTypeHint,
  opts,
) {
  zarAcctManufactured.zarAccountingRejectManufacturedFinancial(
    app,
    assetKey,
    finenessHint,
    assetTypeHint,
    opts,
  );
}

function zarAccountingCanonicalQuantity(app, assetKey, quantity, unit, opts) {
  let qty = String(quantity == null ? '' : quantity).trim();
  const unitName = String(unit == null ? '' : unit).trim().toLowerCase();
  if (unitName === 'mithqal' || unitName === 'mesghal' || unitName === 'مثقال') {
    qty = zarAcctMath.zarAcctMulDecimal(qty, '4.6083');
  }
  const key = String(assetKey || '');
  zarAccountingRejectManufacturedFinancial(app, key, '', null, opts);
  if (key.indexOf('currency:') === 0) {
    const code = key.substring('currency:'.length).trim().toUpperCase();
    if (!Object.prototype.hasOwnProperty.call(ZAR_TRUSTED_CURRENCY_SCALE, code)) {
      throw new BadRequestError('unsupported currency identity: ' + code);
    }
    const scale = ZAR_TRUSTED_CURRENCY_SCALE[code];
    const fraction = qty.indexOf('.') === -1 ? '' : qty.split('.')[1];
    if (fraction.length > scale && /[1-9]/.test(fraction.substring(scale))) {
      throw new BadRequestError(code + ' exceeds trusted minor-unit scale ' + scale + '.');
    }
  }
  if (key.indexOf('coin:') === 0) {
    const catalogId = key.substring('coin:'.length).trim();
    if (
      !catalogId ||
      catalogId.indexOf('|') >= 0 ||
      catalogId.indexOf('gold:') === 0 ||
      catalogId.indexOf('silver:') === 0 ||
      catalogId.indexOf('currency:') === 0 ||
      catalogId.indexOf('bar:') === 0 ||
      catalogId.indexOf('bullion:') === 0
    ) {
      throw new BadRequestError('coin identity must be a workspace catalog id.');
    }
    qty = zarAcctMath.zarAcctRequirePositiveDecimal(qty, 'quantity');
    if (!/^[1-9][0-9]*$/.test(String(qty))) {
      throw new BadRequestError('coin quantity must be a positive integer.');
    }
    return qty;
  }
  if (key.indexOf('jewelry:piece:') === 0) {
    zarAccountingAssertJewelryFullIdentity(key);
    const jewelryUnit = String(unit == null ? '' : unit).trim().toLowerCase();
    if (
      jewelryUnit &&
      jewelryUnit !== 'piece' &&
      jewelryUnit !== 'pieces' &&
      jewelryUnit !== 'count' &&
      jewelryUnit !== 'عدد' &&
      jewelryUnit !== 'قطعه'
    ) {
      throw new BadRequestError('jewelry native unit must be piece.');
    }
    qty = zarAcctMath.zarAcctRequirePositiveDecimal(qty, 'quantity');
    if (String(qty) !== '1') {
      throw new BadRequestError('jewelry unique piece quantity must be exactly 1.');
    }
    return qty;
  }
  if (key.indexOf('jewelry:') === 0) {
    throw new BadRequestError('jewelry identity must be jewelry:piece:<pieceId>.');
  }
  if (key.indexOf('silver:') === 0) {
    zarAccountingAssertSilverFullIdentity(key);
    const silverUnit = String(unit == null ? '' : unit).trim().toLowerCase();
    if (
      silverUnit &&
      silverUnit !== 'gram' &&
      silverUnit !== 'g' &&
      silverUnit !== 'گرم' &&
      silverUnit !== 'mithqal' &&
      silverUnit !== 'mesghal' &&
      silverUnit !== 'مثقال'
    ) {
      throw new BadRequestError('silver native unit must be gram or mithqal.');
    }
  }
  if (key.indexOf('gold:') === 0 || key.indexOf('silver:') === 0) {
    const fineness = key.split(':')[1] || '';
    if (!/^\d{3,4}$/.test(fineness)) {
      throw new BadRequestError('metal fineness is invalid.');
    }
    const finenessValue = Number(fineness);
    if (finenessValue < 1 || finenessValue > 1000) {
      throw new BadRequestError('metal fineness is out of range.');
    }
  }
  return zarAcctMath.zarAcctRequirePositiveDecimal(qty, 'quantity');
}

function zarAccountingAssertJewelryFullIdentity(assetKey) {
  const raw = String(assetKey || '');
  const key = raw.trim();
  if (key.indexOf('jewelry:') !== 0 && raw.indexOf('jewelry:') < 0) return;
  if (raw !== key) {
    throw new BadRequestError('jewelry identity must be jewelry:piece:<pieceId>.');
  }
  if (!/^jewelry:piece:[^:\s]+$/.test(key)) {
    throw new BadRequestError('jewelry identity must be jewelry:piece:<pieceId>.');
  }
}

function zarAccountingAssertJewelryIntentParity(payload, assetKey) {
  const raw = payload && payload.assetIdentityKey != null
    ? String(payload.assetIdentityKey)
    : '';
  const type = String((payload && payload.assetType) || '')
    .trim()
    .toLowerCase();
  if (
    raw &&
    raw !== raw.trim() &&
    (raw.indexOf('jewelry') >= 0 || type === 'jewelry')
  ) {
    throw new BadRequestError('jewelry identity must be jewelry:piece:<pieceId>.');
  }
  const key = String(assetKey || '');
  if (type === 'jewelry') {
    if (!key) {
      throw new BadRequestError('jewelry identity must be jewelry:piece:<pieceId>.');
    }
    if (key.indexOf('jewelry:piece:') !== 0) {
      throw new BadRequestError(
        'jewelry intent does not match explicit non-jewelry identity.',
      );
    }
    zarAccountingAssertJewelryFullIdentity(raw || key);
  }
  if (key.indexOf('jewelry:') === 0 && type && type !== 'jewelry') {
    throw new BadRequestError(
      'jewelry identity does not match non-jewelry assetType.',
    );
  }
}

function zarAccountingAssertSilverFullIdentity(assetKey) {
  const key = String(assetKey || '').trim();
  if (key.indexOf('silver:') !== 0) return;
  if (!/^silver:\d{3,4}$/.test(key)) {
    throw new BadRequestError('silver identity must be silver:<fineness>.');
  }
  const finenessValue = Number(key.substring('silver:'.length));
  if (finenessValue < 1 || finenessValue > 1000) {
    throw new BadRequestError('metal fineness is out of range.');
  }
}

function zarAccountingReadMarkerText(path) {
  const raw = $os.readFile(path);
  if (raw == null) return '';
  if (typeof raw === 'string') return raw;
  try {
    return String(toString(raw) || '');
  } catch (_) {
    if (typeof raw.length === 'number') {
      let out = '';
      for (let i = 0; i < raw.length; i++) {
        out += String.fromCharCode(raw[i]);
      }
      return out;
    }
    return String(raw || '');
  }
}

function zarAccountingForcedHistoryTruncation(app) {
  // Disposable-lab marker only. Production never sets this file.
  try {
    const marker = app.dataDir() + '/zar_accounting_test_truncate_history';
    const raw = zarAccountingReadMarkerText(marker);
    return raw.trim() === '1' || raw.trim().toLowerCase() === 'true';
  } catch (_) {
    return false;
  }
}

function zarAccountingRequireCompleteSilverHistoryScan(app, workspaceId) {
  const movements = zarAccountingListCollection(
    app,
    'zar_accounting_movements',
    workspaceId,
  );
  const journals = zarAccountingListCollection(
    app,
    'zar_accounting_journals',
    workspaceId,
  );
  if (
    movements.truncated ||
    journals.truncated ||
    zarAccountingForcedHistoryTruncation(app)
  ) {
    throw new BadRequestError(
      'تاریخچه حسابداری ناقص/truncated است؛ ثبت موجودی نقره مسدود است.',
    );
  }
  return { movements: movements.rows, journals: journals.rows };
}

function zarAccountingHistoricalSilverOnGoldUnproven(app, workspaceId) {
  const complete = zarAccountingRequireCompleteSilverHistoryScan(
    app,
    workspaceId,
  );
  const movements = complete.movements;
  const silverEvents = {};
  for (const row of movements) {
    const data = zarAccountingPlainData(row.data);
    const key = String(data.assetIdentityKey || '');
    if (key.indexOf('silver:') !== 0) continue;
    const eventId = String(data.eventId || '').trim();
    if (eventId) silverEvents[eventId] = true;
  }
  if (Object.keys(silverEvents).length === 0) return false;
  const journals = complete.journals;
  for (const row of journals) {
    const data = zarAccountingPlainData(row.data);
    const eventId = String(data.eventId || '').trim();
    if (!silverEvents[eventId]) continue;
    const lines = Array.isArray(data.lines) ? data.lines : [];
    for (const raw of lines) {
      const line = zarAccountingIsObject(raw) ? raw : {};
      const role = String(line.accountRole || line.account_role || '');
      let accountId = String(line.accountId || line.account_id || '');
      if (!accountId && role) {
        accountId = String(zarAccountingRoleToAccountId(role) || '');
      }
      if (accountId !== 'acct-1400' && role !== 'inventory_gold') continue;
      const debit = String(line.debitToman || line.debit_toman || '0');
      const credit = String(line.creditToman || line.credit_toman || '0');
      if (debit !== '0' || credit !== '0') return true;
    }
  }
  return false;
}

function zarAccountingHistoricalJewelryOnGoldUnproven(app, workspaceId) {
  const complete = zarAccountingRequireCompleteJewelryHistoryScan(app, workspaceId);
  const jewelryEvents = {};
  for (const row of complete.movements) {
    const data = zarAccountingPlainData(row.data);
    const key = String(data.assetIdentityKey || '');
    if (key.indexOf('jewelry:') !== 0) continue;
    const eventId = String(data.eventId || '').trim();
    if (eventId) jewelryEvents[eventId] = true;
  }
  if (Object.keys(jewelryEvents).length === 0) return false;
  for (const row of complete.journals) {
    const data = zarAccountingPlainData(row.data);
    const eventId = String(data.eventId || '').trim();
    if (!jewelryEvents[eventId]) continue;
    const lines = Array.isArray(data.lines) ? data.lines : [];
    for (const raw of lines) {
      const line = zarAccountingIsObject(raw) ? raw : {};
      const role = String(line.accountRole || line.account_role || '');
      let accountId = String(line.accountId || line.account_id || '');
      if (!accountId && role) {
        accountId = String(zarAccountingRoleToAccountId(role) || '');
      }
      if (accountId !== 'acct-1400' && role !== 'inventory_gold') continue;
      const debit = String(line.debitToman || line.debit_toman || '0');
      const credit = String(line.creditToman || line.credit_toman || '0');
      if (debit !== '0' || credit !== '0') return true;
    }
  }
  return false;
}

function zarAccountingAssertNewJewelryInventoryAllowed(app, workspaceId, assetKey) {
  const key = String(assetKey || '').trim();
  if (key.indexOf('jewelry:') !== 0) return;
  zarAccountingAssertJewelryFullIdentity(key);
  if (zarAccountingHistoricalJewelryOnGoldUnproven(app, workspaceId)) {
    throw new BadRequestError(
      'بهای تاریخی جواهر روی حساب ۱۴۰۰ قابل اثبات نیست؛ ثبت موجودی جواهر جدید مسدود است.',
    );
  }
}

function zarAccountingAssertNewSilverInventoryAllowed(app, workspaceId, assetKey) {
  const key = String(assetKey || '').trim();
  if (key.indexOf('silver:') !== 0) return;
  zarAccountingAssertSilverFullIdentity(key);
  if (zarAccountingHistoricalSilverOnGoldUnproven(app, workspaceId)) {
    throw new BadRequestError(
      'بهای تاریخی نقره روی حساب ۱۴۰۰ قابل اثبات نیست؛ ثبت موجودی نقره جدید مسدود است.',
    );
  }
}

function zarAccountingCorrectionHelpers() {
  return {
    plain: zarAccountingPlainData,
    list: zarAccountingListCollection,
    math: zarAcctMath,
    acquire: zarAccountingAcquireCostLayerEffect,
    acquireJewelrySid: zarAccountingAcquireJewelrySidCostLayerEffect,
    restoreJewelrySid: zarAccountingRestoreJewelrySidCostLayerEffect,
    findLayer: zarAccountingFindCostLayer,
    ownedQty: zarAccountingOwnedQuantity,
    jewelryOwnedQty: zarAccountingJewelryOwnedQuantity,
    jewelryPhysicalQty: zarAccountingJewelryPhysicalQuantity,
    roleToAccountId: zarAccountingRoleToAccountId,
    assertNewSilverInventoryAllowed: zarAccountingAssertNewSilverInventoryAllowed,
    assertNewJewelryInventoryAllowed: zarAccountingAssertNewJewelryInventoryAllowed,
    assertJewelryMapping: zarAccountingAssertJewelryMapping,
    isJewelryAssetKey: zarAccountingIsJewelryAssetKey,
  };
}

function zarAccountingIsObject(v) {
  return v !== null && typeof v === 'object' && !Array.isArray(v);
}

function zarAccountingPlainData(value) {
  // PocketBase JSON fields may be objects, JSON strings, or types.JSONRaw
  // (byte arrays). Property access on JSONRaw yields undefined.
  if (value === null || value === undefined) {
    return {};
  }
  if (zarAccountingIsObject(value)) {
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
      return {};
    }
  }
  try {
    return JSON.parse(toString(value));
  } catch (_) {
    return {};
  }
}

function zarAccountingCanonical(value) {
  if (Array.isArray(value)) {
    return value.map(zarAccountingCanonical);
  }
  if (zarAccountingIsObject(value)) {
    const keys = Object.keys(value).sort();
    const out = {};
    for (const k of keys) {
      // Strip client-only / non-economic keys from fingerprint envelope payload.
      if (
        k === '_debugFailAfterJournal' ||
        k === 'clientFingerprint' ||
        k === 'journals' ||
        k === 'tx14Booking'
      ) {
        continue;
      }
      const v = value[k];
      if (v === null || v === undefined) continue;
      out[k] = zarAccountingCanonical(v);
    }
    return out;
  }
  return value;
}

function zarAccountingFingerprint(envelope) {
  const canonical = JSON.stringify(zarAccountingCanonical(envelope));
  // Node self-tests may inject a hasher; PocketBase uses $security.sha256.
  if (globalThis.__zarNodeSha256) {
    return globalThis.__zarNodeSha256(canonical);
  }
  return $security.sha256(canonical);
}

function zarAccountingRequirePositiveToman(raw, field) {
  // Returns decimal digit string for exact arithmetic.
  return zarAcctMath.zarAcctRequirePositiveIntString(raw, field);
}

function zarAccountingAssertBalanced(lines) {
  if (!Array.isArray(lines) || lines.length < 2) {
    throw new BadRequestError('journal requires at least two lines.');
  }
  let debit = '0';
  let credit = '0';
  for (const line of lines) {
    const d = zarAcctMath.zarAcctNormalizeIntString(line.debitToman || 0, 'debit');
    const c = zarAcctMath.zarAcctNormalizeIntString(line.creditToman || 0, 'credit');
    if ((d !== '0' && c !== '0') || (d === '0' && c === '0')) {
      throw new BadRequestError('journal line must be debit XOR credit.');
    }
    debit = zarAcctMath.zarAcctAddIntString(debit, d);
    credit = zarAcctMath.zarAcctAddIntString(credit, c);
  }
  if (zarAcctMath.zarAcctCmpIntString(debit, credit) !== 0) {
    throw new BadRequestError('journal is unbalanced.');
  }
}

function zarAccountingFoundationEnabled(app) {
  // Lab/CI only: process env (production must leave unset).
  try {
    const env = String($os.getenv('ZAR_ACCOUNTING_FOUNDATION') || '');
    if (env === '1' || env.toLowerCase() === 'true') {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const meta = app.settings().meta || {};
    if (meta.zarAccountingFoundation === true) {
      return true;
    }
  } catch (_) {
    // ignore
  }
  // Disposable lab marker file inside --dir data root.
  try {
    const marker = app.dataDir() + '/zar_accounting_foundation.enabled';
    const raw = String($os.readFile(marker) || '');
    return raw.trim() === '1' || raw.trim().toLowerCase() === 'true';
  } catch (_) {
    return false;
  }
}

function zarAccountingAssertMember(app, workspaceId, userId) {
  const ws = app.findRecordById('zar_workspaces', workspaceId);
  if (!ws) {
    throw new NotFoundError('workspace not found.');
  }
  const members = ws.get('members') || [];
  const list = Array.isArray(members) ? members : [];
  let ok = false;
  for (const m of list) {
    if (m === userId || (m && (m === userId || m.id === userId))) {
      ok = true;
      break;
    }
  }
  if (!ok) {
    throw new ForbiddenError('not a workspace member.');
  }
  return ws;
}

function zarAccountingAssertPeriodOpen(app, workspaceId, effectiveAt) {
  // Fail-closed: missing / uncovered / locked / invalid / overlapping → reject.
  if (typeof effectiveAt !== 'string' || effectiveAt.length < 10) {
    throw new BadRequestError('effectiveAt invalid.');
  }
  const t = new Date(effectiveAt).getTime();
  if (typeof t !== 'number' || isNaN(t)) {
    throw new BadRequestError('effectiveAt invalid.');
  }
  const catalog = [];
  let page = 0;
  const perPage = 200;
  try {
    while (true) {
      const periods = app.findRecordsByFilter(
        'zar_periods',
        'workspace = {:ws}',
        'id',
        perPage,
        page * perPage,
        { ws: workspaceId },
      );
      if (!periods || periods.length === 0) break;
      for (const p of periods) {
        const data = zarAccountingPlainData(p.get('data'));
        if (!data.startsAt || !data.endsAt) {
          throw new BadRequestError('period data invalid.');
        }
        const locked =
          data.locked === true ||
          p.get('locked') === true ||
          (typeof data.lockedAt === 'string' && data.lockedAt.length > 0);
        const start = new Date(data.startsAt).getTime();
        const end = new Date(data.endsAt).getTime();
        if (isNaN(start) || isNaN(end) || end < start) {
          throw new BadRequestError('period data invalid.');
        }
        catalog.push({ id: p.id, start: start, end: end, locked: locked });
      }
      if (periods.length < perPage) break;
      page += 1;
    }
  } catch (err) {
    if (err instanceof BadRequestError) throw err;
    throw new BadRequestError('period validation failed.');
  }
  if (catalog.length === 0) {
    throw new BadRequestError('accounting period missing.');
  }
  for (let i = 0; i < catalog.length; i++) {
    for (let j = i + 1; j < catalog.length; j++) {
      const a = catalog[i];
      const b = catalog[j];
      if (a.start <= b.end && b.start <= a.end) {
        throw new BadRequestError('overlapping accounting periods.');
      }
    }
  }
  let covering = null;
  for (const p of catalog) {
    if (t >= p.start && t <= p.end) {
      covering = p;
      break;
    }
  }
  if (!covering) {
    throw new BadRequestError('effectiveAt outside open accounting period.');
  }
  if (covering.locked) {
    throw new BadRequestError('accounting period is locked.');
  }
}

function zarAccountingResolvePolicyVersion(app, workspaceId) {
  // Authoritative: missing/invalid policy rejects new posts (no silent draft).
  let rows = null;
  try {
    rows = app.findRecordsByFilter(
      'zar_accounting_policies',
      'workspace = {:ws}',
      '-updated',
      1,
      0,
      { ws: workspaceId },
    );
  } catch (err) {
    throw new BadRequestError('accounting policy lookup failed.');
  }
  if (!rows || rows.length === 0) {
    throw new BadRequestError('accounting policy missing.');
  }
  const data = zarAccountingPlainData(rows[0].get('data'));
  const version = data.version ? String(data.version) : String(rows[0].id || '');
  if (!version || version.trim().length === 0) {
    throw new BadRequestError('accounting policy invalid.');
  }
  return version;
}

function zarAccountingEnsureLabPolicy(txApp, workspaceId) {
  // Disposable lab only: seed a policy row inside the posting transaction when
  // foundation marker is on and none exists yet (first post after migrate).
  try {
    const existing = txApp.findRecordsByFilter(
      'zar_accounting_policies',
      'workspace = {:ws}',
      'id',
      1,
      0,
      { ws: workspaceId },
    );
    if (existing && existing.length > 0) return;
  } catch (_) {
    // fall through to create
  }
  if (!zarAccountingFoundationEnabled(txApp)) {
    throw new BadRequestError('accounting policy missing.');
  }
  const col = txApp.findCollectionByNameOrId('zar_accounting_policies');
  const id = $security.randomStringWithAlphabet(
    15,
    'abcdefghijklmnopqrstuvwxyz0123456789',
  );
  const rec = new Record(col);
  rec.set('id', id);
  rec.set('workspace', workspaceId);
  rec.set('data', {
    version: 'policy-lab-v1',
    engine: 'acct-engine-p3b',
  });
  rec.set('revision', 1);
  txApp.save(rec);
}

function zarAccountingHeaderValue(headers, name) {
  if (!headers || typeof headers !== 'object') return '';
  const want = String(name).toLowerCase();
  for (const key of Object.keys(headers)) {
    if (String(key).toLowerCase() !== want) continue;
    const raw = headers[key];
    if (Array.isArray(raw)) return String(raw[0] || '');
    return String(raw || '');
  }
  return '';
}

function zarAccountingTestInjectLabGate(app) {
  // Server-side disposable-lab control. NEVER set on production.
  // Client header / body flag alone must never enable injection.
  if (!zarAccountingFoundationEnabled(app)) {
    return false;
  }
  try {
    const meta = app.settings().meta || {};
    if (meta.zarAccountingTestInject === true) {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const marker = app.dataDir() + '/zar_accounting_test_inject.enabled';
    const raw = String($os.readFile(marker) || '');
    if (raw.trim() === '1' || raw.trim().toLowerCase() === 'true') {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const env = String($os.getenv('ZAR_ACCOUNTING_TEST_INJECT') || '');
    if (env === '1' || env.toLowerCase() === 'true') {
      return true;
    }
  } catch (_) {
    // ignore
  }
  return false;
}

function zarAccountingTestInjectAuthorized(e, app, payload) {
  // Authorization = lab gate only. Trigger = explicit fail flag and/or header.
  if (!zarAccountingTestInjectLabGate(app)) {
    return false;
  }
  const bodyFlag =
    payload &&
    (payload._debugFailAfterJournal === true ||
      payload._debugFailAfterJournal === 1 ||
      String(payload._debugFailAfterJournal || '') === '1');
  let headerFlag = false;
  try {
    const info = e.requestInfo ? e.requestInfo() : null;
    const headers = (info && info.headers) || {};
    const h = zarAccountingHeaderValue(headers, 'X-Zar-Accounting-Test-Inject');
    headerFlag = h.trim() === '1';
  } catch (_) {
    headerFlag = false;
  }
  // Either trigger is enough once the server lab gate is open.
  return bodyFlag || headerFlag;
}

function zarAccountingBuildOpening(amount, cashboxId) {
  const n = zarAccountingRequirePositiveToman(amount, 'amountToman');
  if (!cashboxId) throw new BadRequestError('cashboxId required.');
  return {
    journals: [
      {
        documentNumberPrefix: 'OPEN',
        lines: [
          { accountRole: 'cashbox:' + cashboxId, debitToman: n, creditToman: '0', cashboxId: cashboxId },
          { accountRole: 'capital', debitToman: '0', creditToman: n },
        ],
      },
    ],
    movements: [
      {
        cashboxId: cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: n,
        ownership: 'owned',
      },
    ],
    obligations: [],
  };
}

function zarAccountingBuildExpense(amount, cashboxId) {
  const n = zarAccountingRequirePositiveToman(amount, 'amountToman');
  if (!cashboxId) throw new BadRequestError('cashboxId required.');
  return {
    journals: [
      {
        documentNumberPrefix: 'EXP',
        lines: [
          { accountRole: 'expense_operating', debitToman: n, creditToman: '0' },
          { accountRole: 'cashbox:' + cashboxId, debitToman: '0', creditToman: n, cashboxId: cashboxId },
        ],
      },
    ],
    movements: [
      {
        cashboxId: cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: '-' + n,
        ownership: 'owned',
      },
    ],
    obligations: [],
  };
}

/// Owner cash contribution — increases capital, never revenue.
function zarAccountingBuildContribution(amount, cashboxId) {
  const n = zarAccountingRequirePositiveToman(amount, 'amountToman');
  if (!cashboxId) throw new BadRequestError('cashboxId required.');
  return {
    journals: [
      {
        documentNumberPrefix: 'CONT',
        lines: [
          { accountRole: 'cashbox:' + cashboxId, debitToman: n, creditToman: '0', cashboxId: cashboxId },
          { accountRole: 'capital', debitToman: '0', creditToman: n },
        ],
      },
    ],
    movements: [
      {
        cashboxId: cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: n,
        ownership: 'owned',
      },
    ],
    obligations: [],
  };
}

/// Owner cash withdrawal — drawings, never operating expense.
function zarAccountingBuildWithdrawal(amount, cashboxId) {
  const n = zarAccountingRequirePositiveToman(amount, 'amountToman');
  if (!cashboxId) throw new BadRequestError('cashboxId required.');
  return {
    journals: [
      {
        documentNumberPrefix: 'DRAW',
        lines: [
          { accountRole: 'drawings', debitToman: n, creditToman: '0' },
          { accountRole: 'cashbox:' + cashboxId, debitToman: '0', creditToman: n, cashboxId: cashboxId },
        ],
      },
    ],
    movements: [
      {
        cashboxId: cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: '-' + n,
        ownership: 'owned',
      },
    ],
    obligations: [],
  };
}

/// Revenue CoA by asset identity key (parity with Dart _revenueAccountForAsset).
function zarAccountingRevenueAccountIdForAssetKey(assetKey) {
  const key = String(assetKey || '').trim();
  if (key.indexOf('currency:') === 0) return 'acct-4400';
  if (key.indexOf('silver:') === 0) return 'acct-4200';
  if (key.indexOf('coin:') === 0) return 'acct-4300';
  if (key.indexOf('jewelry:') === 0) return 'acct-4600';
  return 'acct-4100';
}

function zarAccountingBuildTransfer(app, workspaceId, payload) {
  const fromId = payload.fromCashboxId;
  const toId = payload.toCashboxId;
  if (!fromId || !toId || fromId === toId) {
    throw new BadRequestError('transfer cashboxes invalid.');
  }
  const assetKey = String(payload.assetIdentityKey || 'currency:TOMAN').trim();
  const qtyRaw = payload.quantity != null ? String(payload.quantity).trim() : '';
  zarAccountingRejectManufacturedFinancial(
    app,
    assetKey,
    payload.fineness,
    payload.assetType,
    { economicType: 'transfer', forceRejectTransfer: true },
  );

  // Multi-asset physical transfer (gold/USD) — custody move only, no P&L.
  if (assetKey && assetKey !== 'currency:TOMAN' && qtyRaw) {
    let qty = zarAcctMath.zarAcctRequirePositiveDecimal(qtyRaw, 'quantity');
    if (zarAccountingIsJewelryAssetKey(assetKey) || String(assetKey).indexOf('jewelry:') === 0) {
      zarAccountingAssertJewelryFullIdentity(assetKey);
      zarAccountingAssertJewelryMapping(app, workspaceId, assetKey);
      qty = zarAccountingCanonicalQuantity(
        app,
        assetKey,
        qtyRaw,
        payload.unit || payload.unitLabel || 'piece',
        { economicType: 'transfer' },
      );
      const ownedSource = zarAccountingOwnedQuantity(
        app,
        workspaceId,
        fromId,
        assetKey,
      );
      if (ownedSource !== '1') {
        throw new BadRequestError(
          'jewelry transfer requires the exact owned piece in the source cashbox.',
        );
      }
      const destOwned = zarAccountingOwnedQuantity(
        app,
        workspaceId,
        toId,
        assetKey,
      );
      if (destOwned !== '0') {
        throw new BadRequestError(
          'jewelry transfer destination already holds a conflicting piece.',
        );
      }
    }
    const available = zarAccountingOwnedQuantity(
      app,
      workspaceId,
      fromId,
      assetKey,
    );
    try {
      zarAcctMath.zarAcctSubDecimal(available, qty);
    } catch (_) {
      throw new BadRequestError(
        'insufficient owned quantity in source cashbox (' + available + ').',
      );
    }
    return {
      journals: [],
      movements: [
        {
          cashboxId: fromId,
          assetIdentityKey: assetKey,
          quantityDelta: '-' + qty,
          ownership: 'owned',
          transferGroupId: 'xfer',
        },
        {
          cashboxId: toId,
          assetIdentityKey: assetKey,
          quantityDelta: qty,
          ownership: 'owned',
          transferGroupId: 'xfer',
        },
      ],
      obligations: [],
      costLayers: [],
    };
  }

  const n = zarAccountingRequirePositiveToman(
    payload.amountToman,
    'amountToman',
  );
  const availableToman = zarAccountingOwnedQuantity(
    app,
    workspaceId,
    fromId,
    'currency:TOMAN',
  );
  try {
    zarAcctMath.zarAcctSubDecimal(availableToman, n);
  } catch (_) {
    throw new BadRequestError(
      'insufficient owned TOMAN in source cashbox (' + availableToman + ').',
    );
  }
  return {
    journals: [
      {
        documentNumberPrefix: 'XFER',
        lines: [
          { accountRole: 'cashbox:' + toId, debitToman: n, creditToman: '0', cashboxId: toId },
          { accountRole: 'cashbox:' + fromId, debitToman: '0', creditToman: n, cashboxId: fromId },
        ],
      },
    ],
    movements: [
      {
        cashboxId: fromId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: '-' + n,
        ownership: 'owned',
        transferGroupId: 'xfer',
      },
      {
        cashboxId: toId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: n,
        ownership: 'owned',
        transferGroupId: 'xfer',
      },
    ],
    obligations: [],
    costLayers: [],
  };
}

function zarAccountingBuildDeposit(amount, cashboxId, personId) {
  const n = zarAccountingRequirePositiveToman(amount, 'amountToman');
  if (!cashboxId || !personId) {
    throw new BadRequestError('deposit requires cashboxId and personId.');
  }
  return {
    journals: [
      {
        documentNumberPrefix: 'DEP',
        lines: [
          {
            accountRole: 'cashbox:' + cashboxId,
            debitToman: n,
            creditToman: '0',
            cashboxId: cashboxId,
            personId: personId,
          },
          { accountRole: 'customer_deposits', debitToman: '0', creditToman: n, personId: personId },
        ],
      },
    ],
    movements: [
      {
        cashboxId: cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: n,
        ownership: 'owned',
      },
    ],
    obligations: [
      {
        personId: personId,
        direction: 'deliver',
        assetIdentityKey: 'currency:TOMAN',
        quantity: n,
        economicKind: 'customerDeposit',
      },
    ],
  };
}

function zarAccountingBuildOpeningReceivable(amount, personId) {
  const n = zarAccountingRequirePositiveToman(amount, 'amountToman');
  if (!personId) throw new BadRequestError('personId required.');
  return {
    journals: [
      {
        documentNumberPrefix: 'OAR',
        lines: [
          { accountRole: 'ar_control', debitToman: n, creditToman: '0', personId: personId },
          { accountRole: 'opening_equity', debitToman: '0', creditToman: n },
        ],
      },
    ],
    movements: [],
    obligations: [
      {
        personId: personId,
        direction: 'receive',
        assetIdentityKey: 'currency:TOMAN',
        quantity: n,
        economicKind: 'recognizedReceivable',
      },
    ],
  };
}

function zarAccountingListObligationsForPerson(app, workspaceId, personId) {
  const out = [];
  let page = 0;
  const perPage = 200;
  while (true) {
    const rows = app.findRecordsByFilter(
      'zar_accounting_obligations',
      'workspace = {:ws}',
      'id',
      perPage,
      page * perPage,
      { ws: workspaceId },
    );
    if (!rows || rows.length === 0) break;
    for (const row of rows) {
      const data = zarAccountingPlainData(row.get('data'));
      if (data.personId !== personId) continue;
      out.push({ row: row, data: data });
    }
    if (rows.length < perPage) break;
    page += 1;
  }
  return out;
}

function zarAccountingListWorkspaceObligations(app, workspaceId) {
  const out = [];
  let page = 0;
  const perPage = 200;
  while (true) {
    const rows = app.findRecordsByFilter(
      'zar_accounting_obligations',
      'workspace = {:ws}',
      'id',
      perPage,
      page * perPage,
      { ws: workspaceId },
    );
    if (!rows || rows.length === 0) break;
    for (const row of rows) {
      out.push({ row: row, data: zarAccountingPlainData(row.get('data')) });
    }
    if (rows.length < perPage) break;
    page += 1;
  }
  return out;
}

function zarAccountingObligationOpen(data) {
  const rem = String(data.remainingQuantity || '0');
  return !zarAcctMath.zarAcctIsZeroDecimal(rem);
}

function zarAccountingFindCostLayer(app, workspaceId, assetIdentityKey) {
  try {
    const rows = app.findRecordsByFilter(
      'zar_accounting_cost_basis',
      'workspace = {:ws} && assetIdentityKey = {:key}',
      'id',
      1,
      0,
      { ws: workspaceId, key: assetIdentityKey },
    );
    if (rows && rows.length > 0) {
      return {
        row: rows[0],
        data: zarAccountingPlainData(rows[0].get('data')),
      };
    }
  } catch (_) {
    // Collection may be absent on older lab DBs.
  }
  return null;
}

function zarAccountingOwnedQuantity(app, workspaceId, cashboxId, assetIdentityKey) {
  // Signed common-scale accumulation (order-independent).
  let unscaled = 0n;
  let scale = 0;
  let page = 0;
  const perPage = 200;
  const bump = (raw) => {
    const s = String(raw || '0');
    const neg = s.startsWith('-');
    const body = neg ? s.slice(1) : s;
    const parts = body.split('.');
    const sc = parts[1] ? parts[1].length : 0;
    if (sc > scale) {
      unscaled = unscaled * BigInt(10) ** BigInt(sc - scale);
      scale = sc;
    }
    const pad = scale - sc;
    const u =
      BigInt(
        ((parts[0] || '0') + (parts[1] || '') + '0'.repeat(pad)).replace(
          /^0+(?=\d)/,
          '',
        ) || '0',
      ) * (neg ? -1n : 1n);
    unscaled += u;
  };
  while (true) {
    const rows = app.findRecordsByFilter(
      'zar_accounting_movements',
      'workspace = {:ws}',
      'id',
      perPage,
      page * perPage,
      { ws: workspaceId },
    );
    if (!rows || rows.length === 0) break;
    for (const row of rows) {
      const data = zarAccountingPlainData(row.get('data'));
      if (data.cashboxId !== cashboxId) continue;
      if (data.assetIdentityKey !== assetIdentityKey) continue;
      if ((data.ownership || 'owned') !== 'owned') continue;
      bump(data.quantityDelta);
    }
    if (rows.length < perPage) break;
    page += 1;
  }
  if (unscaled < 0n) {
    throw new BadRequestError('owned physical quantity went negative.');
  }
  if (scale <= 0) return unscaled.toString();
  let s = unscaled.toString();
  while (s.length <= scale) s = '0' + s;
  const whole = s.slice(0, s.length - scale).replace(/^0+(?=\d)/, '') || '0';
  const frac = s.slice(s.length - scale).replace(/0+$/, '');
  return frac ? whole + '.' + frac : whole;
}

function zarAccountingAssertJewelryExpectedSidCogsBeforeEffects(
  app,
  workspaceId,
  economicType,
  payload,
  expectedCogsToman,
) {
  if (expectedCogsToman == null || expectedCogsToman === '') return;
  if (economicType !== 'delivery') return;
  const obligationId = String(payload.obligationId || '').trim();
  if (!obligationId) return;
  let obl = null;
  try {
    obl = app.findRecordById('zar_accounting_obligations', obligationId);
  } catch (_) {
    obl = null;
  }
  if (!obl || String(obl.get('workspace') || '') !== String(workspaceId)) {
    return;
  }
  const odata = zarAccountingPlainData(obl.get('data'));
  const assetKey = String(odata.assetIdentityKey || '');
  if (!zarAccountingIsJewelryAssetKey(assetKey)) return;
  if ((odata.direction || 'receive') !== 'deliver') return;
  const expected = zarAcctMath.zarAcctNormalizeIntString(
    expectedCogsToman,
    'expectedCogsToman',
  );
  const layer = zarAccountingFindCostLayer(app, workspaceId, assetKey);
  const remaining = layer ? String(layer.data.remainingQuantity || '0') : '0';
  const actual =
    remaining === '1'
      ? zarAcctMath.zarAcctNormalizeIntString(
          layer.data.carryingCostToman || '0',
          'carryingCostToman',
        )
      : '0';
  if (actual !== expected) {
    throw new BadRequestError(
      'jewelry sale COGS precondition failed; pending sale retained.',
    );
  }
}

function zarAccountingAcquireJewelrySidCostLayerEffect(
  app,
  workspaceId,
  assetIdentityKey,
  acquiredQty,
  acquisitionCost,
  eventIdHint,
  effectiveAt,
) {
  const cost = zarAcctMath.zarAcctNormalizeIntString(
    acquisitionCost,
    'acquisitionCost',
  );
  if (zarAcctMath.zarAcctCmpIntString(cost, '0') <= 0) {
    throw new BadRequestError('jewelry acquisition cost must be positive.');
  }
  const qty = zarAcctMath.zarAcctRequirePositiveDecimal(
    acquiredQty,
    'acquiredQuantity',
  );
  if (String(qty) !== '1') {
    throw new BadRequestError('jewelry unique piece quantity must be exactly 1.');
  }
  const existing = zarAccountingFindCostLayer(app, workspaceId, assetIdentityKey);
  if (existing) {
    throw new BadRequestError('conflicting jewelry unique-piece acquisition.');
  }
  return {
    assetIdentityKey: assetIdentityKey,
    create: true,
    data: {
      assetIdentityKey: assetIdentityKey,
      originalQuantity: '1',
      remainingQuantity: '1',
      carryingCostToman: cost,
      method: 'specific_identification',
      policyVersion: 'lab-default',
      acquisitionEventId: eventIdHint || null,
      effectiveAt: effectiveAt,
      originalCurrencyCode: 'TOMAN',
    },
  };
}

function zarAccountingRestoreJewelrySidCostLayerEffect(
  app,
  workspaceId,
  assetIdentityKey,
  acquiredQty,
  acquisitionCost,
  eventIdHint,
  effectiveAt,
) {
  const cost = zarAcctMath.zarAcctNormalizeIntString(
    acquisitionCost,
    'acquisitionCost',
  );
  if (zarAcctMath.zarAcctCmpIntString(cost, '0') <= 0) {
    throw new BadRequestError(
      'jewelry sale return requires the original positive proven SID cost.',
    );
  }
  if (String(acquiredQty) !== '1') {
    throw new BadRequestError('jewelry unique piece quantity must be exactly 1.');
  }
  const existing = zarAccountingFindCostLayer(app, workspaceId, assetIdentityKey);
  if (existing && String(existing.data.remainingQuantity || '0') !== '0') {
    throw new BadRequestError(
      'jewelry sale return cannot restore onto an active SID layer.',
    );
  }
  if (existing && String(existing.data.method || '') !== 'specific_identification') {
    throw new BadRequestError(
      'jewelry sale return requires specific_identification SID restore.',
    );
  }
  return {
    assetIdentityKey: assetIdentityKey,
    create: !existing,
    layerId: existing ? existing.row.id : null,
    data: {
      assetIdentityKey: assetIdentityKey,
      originalQuantity: '1',
      remainingQuantity: '1',
      carryingCostToman: cost,
      method: 'specific_identification',
      policyVersion: 'lab-default',
      acquisitionEventId: existing
        ? existing.data.acquisitionEventId || eventIdHint || null
        : eventIdHint || null,
      effectiveAt: effectiveAt,
      originalCurrencyCode: 'TOMAN',
    },
  };
}

function zarAccountingAcquireCostLayerEffect(
  app,
  workspaceId,
  assetIdentityKey,
  acquiredQty,
  acquisitionCost,
  eventIdHint,
  effectiveAt,
) {
  const cost = zarAcctMath.zarAcctNormalizeIntString(
    acquisitionCost,
    'acquisitionCost',
  );
  const qty = zarAcctMath.zarAcctRequirePositiveDecimal(
    acquiredQty,
    'acquiredQuantity',
  );
  const existing = zarAccountingFindCostLayer(app, workspaceId, assetIdentityKey);
  if (!existing) {
    return {
      assetIdentityKey: assetIdentityKey,
      create: true,
      data: {
        assetIdentityKey: assetIdentityKey,
        originalQuantity: qty,
        remainingQuantity: qty,
        carryingCostToman: cost,
        method: 'movingWeightedAverage',
        policyVersion: 'lab-default',
        acquisitionEventId: eventIdHint || null,
        effectiveAt: effectiveAt,
        originalCurrencyCode: 'TOMAN',
      },
    };
  }
  const rem = String(existing.data.remainingQuantity || '0');
  const carrying = zarAcctCorrections.requireCarryingCost(
    zarAcctMath,
    existing.data.carryingCostToman,
  );
  return {
    assetIdentityKey: assetIdentityKey,
    layerId: existing.row.id,
    create: false,
    data: {
      remainingQuantity: zarAcctMath.zarAcctAddDecimal(rem, qty),
      carryingCostToman: zarAcctMath.zarAcctAddIntString(carrying, cost),
      lastAcquisitionEventId: eventIdHint || null,
      lastEffectiveAt: effectiveAt,
    },
  };
}

function zarAccountingRemainingReceivable(app, workspaceId, personId) {
  let remaining = '0';
  const rows = zarAccountingListObligationsForPerson(app, workspaceId, personId);
  for (const item of rows) {
    const data = item.data;
    if (data.direction !== 'receive') continue;
    if (data.assetIdentityKey !== 'currency:TOMAN') continue;
    const rem = zarAcctMath.zarAcctNormalizeIntString(
      data.remainingQuantity || data.quantity || 0,
      'remaining',
    );
    remaining = zarAcctMath.zarAcctAddIntString(remaining, rem);
  }
  return remaining;
}

function zarAccountingAssertCollectionTarget(data, workspaceId, personId, effectiveAt) {
  if (data.personId !== personId) {
    throw new BadRequestError('obligation belongs to another person.');
  }
  if (data.direction !== 'receive') {
    throw new BadRequestError('only receive obligations can be collected.');
  }
  if (data.assetIdentityKey !== 'currency:TOMAN') {
    throw new BadRequestError('obligation asset identity mismatch.');
  }
  if (data.economicKind !== 'recognizedReceivable') {
    throw new BadRequestError('collection requires recognizedReceivable.');
  }
  const rem = zarAcctMath.zarAcctNormalizeIntString(
    data.remainingQuantity || 0,
    'remaining',
  );
  if (rem === '0') {
    throw new BadRequestError('obligation is closed.');
  }
  if (data.openedAt) {
    const opened = new Date(data.openedAt).getTime();
    const eff = new Date(effectiveAt).getTime();
    if (!isNaN(opened) && !isNaN(eff) && eff < opened) {
      throw new BadRequestError('collection before obligation openedAt.');
    }
  }
}

function zarAccountingBuildCollection(
  app,
  workspaceId,
  amount,
  cashboxId,
  personId,
  obligationId,
  effectiveAt,
) {
  const n = zarAccountingRequirePositiveToman(amount, 'amountToman');
  if (!cashboxId || !personId) {
    throw new BadRequestError('collection requires cashboxId and personId.');
  }
  let targetId = obligationId || null;
  if (targetId) {
    let rec = null;
    try {
      rec = app.findRecordById('zar_accounting_obligations', targetId);
    } catch (_) {
      rec = null;
    }
    if (!rec || rec.get('workspace') !== workspaceId) {
      throw new BadRequestError('obligation not found in workspace.');
    }
    const data = zarAccountingPlainData(rec.get('data'));
    zarAccountingAssertCollectionTarget(data, workspaceId, personId, effectiveAt);
    const rem = zarAcctMath.zarAcctNormalizeIntString(
      data.remainingQuantity || 0,
      'remaining',
    );
    if (zarAcctMath.zarAcctCmpIntString(n, rem) > 0) {
      throw new BadRequestError(
        'collection exceeds remaining receivable (' + rem + ').',
      );
    }
  } else {
    const open = zarAccountingListObligationsForPerson(app, workspaceId, personId).filter(
      (item) =>
        item.data.direction === 'receive' &&
        item.data.assetIdentityKey === 'currency:TOMAN' &&
        item.data.economicKind === 'recognizedReceivable' &&
        zarAcctMath.zarAcctNormalizeIntString(
          item.data.remainingQuantity || 0,
          'remaining',
        ) !== '0',
    );
    if (open.length === 0) {
      throw new BadRequestError('obligation not found for collection.');
    }
    if (open.length > 1) {
      throw new BadRequestError('multiple open obligations; obligationId required.');
    }
    targetId = open[0].row.id;
    const rem = zarAcctMath.zarAcctNormalizeIntString(
      open[0].data.remainingQuantity || 0,
      'remaining',
    );
    if (zarAcctMath.zarAcctCmpIntString(n, rem) > 0) {
      throw new BadRequestError(
        'collection exceeds remaining receivable (' + rem + ').',
      );
    }
  }
  if (targetId) {
    const helpers = zarAccountingTx16Helpers();
    if (
      zarAcctTx16.zarTx16ObligationTouchedByConversion(
        app,
        workspaceId,
        helpers,
        targetId,
      )
    ) {
      zarAcctTx16.zarTx16AssertCurrentObligationState(
        app,
        workspaceId,
        helpers,
        targetId,
      );
    }
  }
  return {
    journals: [
      {
        documentNumberPrefix: 'COL',
        lines: [
          {
            accountRole: 'cashbox:' + cashboxId,
            debitToman: n,
            creditToman: '0',
            cashboxId: cashboxId,
            personId: personId,
          },
          { accountRole: 'ar_control', debitToman: '0', creditToman: n, personId: personId },
        ],
      },
    ],
    movements: [
      {
        cashboxId: cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: n,
        ownership: 'owned',
      },
    ],
    obligations: [
      {
        obligationId: targetId,
        personId: personId,
        direction: 'receive',
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: '-' + n,
      },
    ],
  };
}

function zarAccountingBuildPayablePayment(app, workspaceId, payload, effectiveAt) {
  const n = zarAccountingRequirePositiveToman(payload.amountToman, 'amountToman');
  if (!payload.personId || !payload.cashboxId) {
    throw new BadRequestError('personId and cashboxId required.');
  }
  let target = null;
  if (payload.obligationId) {
    try {
      target = app.findRecordById('zar_accounting_obligations', payload.obligationId);
    } catch (_) {
      target = null;
    }
  }
  if (!target || target.get('workspace') !== workspaceId) {
    throw new BadRequestError('recognized payable obligation not found.');
  }
  const data = zarAccountingPlainData(target.get('data'));
  if (data.economicKind && data.economicKind !== 'recognizedPayable') {
    throw new BadRequestError(
      'payablePayment requires recognizedPayable; use supplierPrepayment for advances.',
    );
  }
  // Legacy rows without economicKind: treat deliver-TOMAN as recognized if direction matches.
  if (!data.economicKind && data.direction !== 'deliver') {
    throw new BadRequestError('payable obligation direction invalid.');
  }
  return {
    journals: [
      {
        documentNumberPrefix: 'PAY',
        lines: [
          {
            accountRole: 'ap_control',
            debitToman: n,
            creditToman: '0',
            personId: payload.personId,
          },
          {
            accountRole: 'cashbox:' + payload.cashboxId,
            debitToman: '0',
            creditToman: n,
            cashboxId: payload.cashboxId,
            personId: payload.personId,
          },
        ],
      },
    ],
    movements: [
      {
        cashboxId: payload.cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: '-' + n,
        ownership: 'owned',
      },
    ],
    obligations: [
      {
        obligationId: target.id,
        quantityDelta: '-' + n,
      },
    ],
  };
}

function zarAccountingIsNativeFxAssetKey(assetKey) {
  const key = String(assetKey || '');
  return (
    key.indexOf('currency:') === 0 &&
    key !== 'currency:TOMAN' &&
    key !== 'currency:IRR'
  );
}

function zarAccountingIsCoinAssetKey(assetKey) {
  return String(assetKey || '').indexOf('coin:') === 0;
}

function zarAccountingIsSilverAssetKey(assetKey) {
  return String(assetKey || '').indexOf('silver:') === 0;
}

function zarAccountingIsJewelryAssetKey(assetKey) {
  return String(assetKey || '').indexOf('jewelry:piece:') === 0;
}

function zarAccountingJewelryOwnedQuantity(app, workspaceId, assetIdentityKey) {
  let unscaled = 0n;
  let page = 0;
  const perPage = 200;
  while (true) {
    const rows = app.findRecordsByFilter(
      'zar_accounting_movements',
      'workspace = {:ws}',
      'id',
      perPage,
      page * perPage,
      { ws: workspaceId },
    );
    if (!rows || rows.length === 0) break;
    for (const row of rows) {
      const data = zarAccountingPlainData(row.get('data'));
      if (data.assetIdentityKey !== assetIdentityKey) continue;
      if ((data.ownership || 'owned') !== 'owned') continue;
      const delta = String(data.quantityDelta || '0');
      if (delta.startsWith('-')) {
        unscaled -= BigInt(delta.substring(1) || '0');
      } else {
        unscaled += BigInt(delta || '0');
      }
    }
    if (rows.length < perPage) break;
    page += 1;
  }
  if (unscaled < 0n) {
    throw new BadRequestError('jewelry owned quantity went negative.');
  }
  return unscaled.toString();
}

function zarAccountingJewelryPhysicalQuantity(app, workspaceId, assetIdentityKey) {
  let unscaled = 0n;
  let page = 0;
  const perPage = 200;
  while (true) {
    const rows = app.findRecordsByFilter(
      'zar_accounting_movements',
      'workspace = {:ws}',
      'id',
      perPage,
      page * perPage,
      { ws: workspaceId },
    );
    if (!rows || rows.length === 0) break;
    for (const row of rows) {
      const data = zarAccountingPlainData(row.get('data'));
      if (data.assetIdentityKey !== assetIdentityKey) continue;
      const delta = String(data.quantityDelta || '0');
      if (delta.startsWith('-')) {
        unscaled -= BigInt(delta.substring(1) || '0');
      } else {
        unscaled += BigInt(delta || '0');
      }
    }
    if (rows.length < perPage) break;
    page += 1;
  }
  if (unscaled < 0n) {
    throw new BadRequestError('jewelry physical quantity went negative.');
  }
  return unscaled.toString();
}

function zarAccountingRequireCompleteJewelryHistoryScan(app, workspaceId) {
  const movements = zarAccountingListCollection(
    app,
    'zar_accounting_movements',
    workspaceId,
  );
  const journals = zarAccountingListCollection(
    app,
    'zar_accounting_journals',
    workspaceId,
  );
  const events = zarAccountingListCollection(
    app,
    'zar_accounting_events',
    workspaceId,
  );
  const obligations = zarAccountingListCollection(
    app,
    'zar_accounting_obligations',
    workspaceId,
  );
  if (
    movements.truncated ||
    journals.truncated ||
    events.truncated ||
    obligations.truncated ||
    zarAccountingForcedHistoryTruncation(app)
  ) {
    throw new BadRequestError(
      'تاریخچه حسابداری ناقص/truncated است؛ ثبت موجودی جواهر مسدود است.',
    );
  }
  return {
    movements: movements.rows,
    journals: journals.rows,
    events: events.rows,
    obligations: obligations.rows,
  };
}

function zarAccountingAssertJewelryUniqueIdentifiers(app, workspaceId, payload, pieceKey) {
  const serial = zarAccountingNormalizeOptionalJewelryId(payload.serial);
  const certificate = zarAccountingNormalizeOptionalJewelryId(payload.certificate);
  if (!serial && !certificate) return;
  const complete = zarAccountingRequireCompleteJewelryHistoryScan(app, workspaceId);
  const events = complete.events;
  for (const row of events) {
    const data = zarAccountingPlainData(
      app.findRecordById('zar_accounting_events', row.id).get('data'),
    );
    const payloadData = zarAccountingPlainData(data.payload || data);
    const key = String(
      payloadData.assetIdentityKey || data.assetIdentityKey || '',
    ).trim();
    if (!zarAccountingIsJewelryAssetKey(key) || key === pieceKey) continue;
    const otherSerial = zarAccountingNormalizeOptionalJewelryId(payloadData.serial);
    const otherCert = zarAccountingNormalizeOptionalJewelryId(
      payloadData.certificate,
    );
    if (serial && otherSerial && serial === otherSerial) {
      throw new BadRequestError('jewelry serial already used in this workspace.');
    }
    if (certificate && otherCert && certificate === otherCert) {
      throw new BadRequestError(
        'jewelry certificate already used in this workspace.',
      );
    }
  }
}

function zarAccountingRequireJewelryAttributes(payload) {
  const metal = String(payload.metalNetGrams || '').trim();
  const stone = String(payload.stoneCarats || '').trim();
  const fineness = String(payload.metalFineness || payload.fineness || '').trim();
  if (!metal || !stone || !fineness) {
    throw new BadRequestError(
      'jewelry catalog metal grams, stone carats and fineness are required.',
    );
  }
  zarAcctMath.zarAcctRequirePositiveDecimal(metal, 'metalNetGrams');
  const stoneNorm = zarAcctMath.zarAcctRequirePositiveDecimal
    ? String(stone)
    : String(stone);
  if (stoneNorm.startsWith('-')) {
    throw new BadRequestError('jewelry stone carats cannot be negative.');
  }
  if (!/^\d+(\.\d+)?$/.test(stoneNorm)) {
    throw new BadRequestError('jewelry stone carats must be an exact decimal.');
  }
  if (!/^\d{3,4}$/.test(fineness)) {
    throw new BadRequestError('jewelry metal fineness is invalid.');
  }
  const finenessValue = Number(fineness);
  if (finenessValue < 1 || finenessValue > 1000) {
    throw new BadRequestError('jewelry metal fineness is out of range.');
  }
}

function zarAccountingAssertJewelryNewAcquisitionAllowed(
  app,
  workspaceId,
  assetKey,
  excludeObligationId,
) {
  const complete = zarAccountingRequireCompleteJewelryHistoryScan(app, workspaceId);
  for (const row of complete.obligations) {
    const data = zarAccountingPlainData(row.data);
    if (String(data.assetIdentityKey || '') !== assetKey) continue;
    const obligationId = String(row.id || data.obligationId || '');
    if (excludeObligationId && obligationId === String(excludeObligationId)) {
      continue;
    }
    const rem = String(data.remainingQuantity || '0');
    if (rem !== '0' && rem !== '0.0') {
      throw new BadRequestError(
        'conflicting pending jewelry unique-piece agreement.',
      );
    }
  }
  for (const row of complete.movements) {
    const data = zarAccountingPlainData(row.data);
    if (String(data.assetIdentityKey || '') === assetKey) {
      throw new BadRequestError(
        'jewelry unique-piece reacquisition after a completed lifecycle is rejected.',
      );
    }
  }
  const layer = zarAccountingFindCostLayer(app, workspaceId, assetKey);
  if (layer) {
    throw new BadRequestError(
      'jewelry unique-piece reacquisition after a completed lifecycle is rejected.',
    );
  }
}

function zarAccountingJewelryAccountField(data, camel, snake) {
  if (data[camel] !== undefined && data[camel] !== null && data[camel] !== '') {
    return data[camel];
  }
  return data[snake];
}

function zarAccountingFindWorkspaceJewelryAccountRecord(
  app,
  workspaceId,
  logicalAccountId,
) {
  const listed = zarAccountingListCollection(
    app,
    'zar_accounting_accounts',
    workspaceId,
  );
  if (listed.truncated || zarAccountingForcedHistoryTruncation(app)) {
    throw new BadRequestError(
      'jewelry account mapping history is incomplete; posting blocked.',
    );
  }
  const wanted = String(logicalAccountId || '');
  for (const row of listed.rows) {
    const data = zarAccountingPlainData(row.data);
    const accountId = String(
      zarAccountingJewelryAccountField(data, 'accountId', 'account_id') || '',
    );
    if (accountId === wanted) {
      return row;
    }
  }
  return null;
}

function zarAccountingSaveJewelryAccount(app, workspaceId, data) {
  const col = app.findCollectionByNameOrId('zar_accounting_accounts');
  if (!col) {
    throw new BadRequestError('zar_accounting_accounts collection missing.');
  }
  const logicalId = String(data.accountId);
  const existing = zarAccountingFindWorkspaceJewelryAccountRecord(
    app,
    workspaceId,
    logicalId,
  );
  let rec = null;
  if (existing) {
    rec = app.findRecordById('zar_accounting_accounts', existing.id);
    if (String(rec.get('workspace') || '') !== String(workspaceId)) {
      throw new BadRequestError(
        'jewelry account identity is occupied; overwrite is forbidden.',
      );
    }
  } else {
    rec = new Record(col);
    rec.set('workspace', workspaceId);
    rec.set('revision', 1);
  }
  rec.set('data', data);
  app.save(rec);
}

function zarAccountingNormalizeOptionalJewelryId(raw) {
  const collapsed = String(raw == null ? '' : raw)
    .trim()
    .replace(/\s+/g, ' ');
  if (!collapsed) return '';
  return collapsed.toLowerCase();
}

function zarAccountingAssertJewelryMapping(app, workspaceId, assetKey) {
  if (!zarAccountingIsJewelryAssetKey(assetKey)) return;
  const marker = app.dataDir() + '/zar_accounting_test_jewelry_mapping_conflict';
  try {
    const text = zarAccountingReadMarkerText(marker);
    if (String(text).trim() === '1') {
      throw new BadRequestError(
        'jewelry inventory or sales mapping is incompatible; posting blocked.',
      );
    }
  } catch (err) {
    if (err instanceof BadRequestError) throw err;
  }
  const listed = zarAccountingListCollection(
    app,
    'zar_accounting_accounts',
    workspaceId,
  );
  if (listed.truncated || zarAccountingForcedHistoryTruncation(app)) {
    throw new BadRequestError(
      'jewelry account mapping history is incomplete; posting blocked.',
    );
  }
  const rows = listed.rows;
  function scan(code, role, expectedId) {
    const byCode = [];
    const byRole = [];
    const byId = [];
    for (const row of rows) {
      const data = zarAccountingPlainData(row.data);
      const accountId = String(
        zarAccountingJewelryAccountField(data, 'accountId', 'account_id') || '',
      );
      const accountCode = String(
        zarAccountingJewelryAccountField(data, 'code', 'code') || '',
      );
      const systemRole = String(
        zarAccountingJewelryAccountField(data, 'systemRole', 'system_role') ||
          '',
      ).trim();
      const item = {
        row: row,
        data: data,
        accountId: accountId,
        code: accountCode,
        systemRole: systemRole,
      };
      if (accountCode === code) byCode.push(item);
      if (systemRole === role) byRole.push(item);
      if (accountId === expectedId) byId.push(item);
    }
    if (byCode.length > 1 || byRole.length > 1 || byId.length > 1) {
      throw new BadRequestError(
        'jewelry account or role binding is not unique; posting blocked.',
      );
    }
    if (byRole.length === 1 && byRole[0].code !== code) {
      throw new BadRequestError(
        'jewelry role is bound to an incompatible account; posting blocked.',
      );
    }
    return { byCode: byCode[0] || null, byRole: byRole[0] || null, byId: byId[0] || null };
  }
  function compatible(item, spec) {
    const data = item.data;
    const name = String(zarAccountingJewelryAccountField(data, 'name', 'name') || '').trim();
    const type = String(
      zarAccountingJewelryAccountField(data, 'accountType', 'account_type') || '',
    );
    const normal = String(
      zarAccountingJewelryAccountField(data, 'normalBalance', 'normal_balance') ||
        '',
    );
    const parent = String(
      zarAccountingJewelryAccountField(data, 'parentAccountId', 'parent_account_id') ||
        '',
    );
    const active = zarAccountingJewelryAccountField(data, 'active', 'active');
    const posting = zarAccountingJewelryAccountField(
      data,
      'postingAllowed',
      'posting_allowed',
    );
    const role = String(item.systemRole || '').trim();
    if (
      name !== spec.name ||
      type !== spec.type ||
      normal !== spec.normal ||
      parent !== spec.parent
    ) {
      throw new BadRequestError(
        'jewelry inventory or sales mapping is incompatible; posting blocked.',
      );
    }
    if (active === false || active === 0 || posting === false || posting === 0) {
      throw new BadRequestError(
        'jewelry account is inactive or not postable; posting blocked.',
      );
    }
    if (role && role !== spec.role) {
      throw new BadRequestError(
        'jewelry account role is incompatible; overwrite is forbidden.',
      );
    }
  }
  const inv = scan('1430', 'inventory_jewelry', 'acct-1430');
  if (inv.byCode) {
    compatible(inv.byCode, {
      name: 'موجودی جواهر',
      type: 'asset',
      normal: 'debit',
      parent: 'acct-1000',
      role: 'inventory_jewelry',
    });
    if (inv.byCode.accountId !== 'acct-1430') {
      throw new BadRequestError(
        'jewelry inventory account identity does not match the validated mapping; posting blocked.',
      );
    }
    if (!inv.byCode.systemRole) {
      const next = Object.assign({}, inv.byCode.data, {
        accountId: inv.byCode.accountId,
        systemRole: 'inventory_jewelry',
      });
      zarAccountingSaveJewelryAccount(app, workspaceId, next);
    }
  } else if (inv.byId && inv.byId.code !== '1430') {
    throw new BadRequestError(
      'jewelry account identity acct-1430 is occupied; overwrite is forbidden.',
    );
  } else if (!inv.byCode) {
    zarAccountingSaveJewelryAccount(app, workspaceId, {
      accountId: 'acct-1430',
      workspaceId: workspaceId,
      code: '1430',
      name: 'موجودی جواهر',
      accountType: 'asset',
      normalBalance: 'debit',
      parentAccountId: 'acct-1000',
      controlAccount: false,
      systemRole: 'inventory_jewelry',
      postingAllowed: true,
      active: true,
    });
  }
  const rev = scan('4600', 'revenue_jewelry', 'acct-4600');
  if (rev.byCode) {
    compatible(rev.byCode, {
      name: 'فروش جواهر',
      type: 'revenue',
      normal: 'credit',
      parent: 'acct-4000',
      role: 'revenue_jewelry',
    });
    if (rev.byCode.accountId !== 'acct-4600') {
      throw new BadRequestError(
        'jewelry sales account identity does not match the validated mapping; posting blocked.',
      );
    }
    if (!rev.byCode.systemRole) {
      const next = Object.assign({}, rev.byCode.data, {
        accountId: rev.byCode.accountId,
        systemRole: 'revenue_jewelry',
      });
      zarAccountingSaveJewelryAccount(app, workspaceId, next);
    }
  } else if (rev.byId && rev.byId.code !== '4600') {
    throw new BadRequestError(
      'jewelry account identity acct-4600 is occupied; overwrite is forbidden.',
    );
  } else {
    zarAccountingSaveJewelryAccount(app, workspaceId, {
      accountId: 'acct-4600',
      workspaceId: workspaceId,
      code: '4600',
      name: 'فروش جواهر',
      accountType: 'revenue',
      normalBalance: 'credit',
      parentAccountId: 'acct-4000',
      controlAccount: false,
      systemRole: 'revenue_jewelry',
      postingAllowed: true,
      active: true,
    });
  }
}

function zarAccountingInventoryRoleForAssetKey(assetKey) {
  const key = String(assetKey || '');
  if (key.indexOf('currency:') === 0) return 'inventory_fx';
  if (key.indexOf('coin:') === 0) return 'inventory_coin';
  if (key.indexOf('silver:') === 0) return 'inventory_silver';
  if (key.indexOf('jewelry:') === 0) return 'inventory_jewelry';
  return 'inventory_gold';
}

function zarAccountingListWorkspaceCoinTypes(app, workspaceId) {
  const out = [];
  let page = 0;
  const perPage = 200;
  while (true) {
    let rows;
    try {
      rows = app.findRecordsByFilter(
        'zar_coin_types',
        'workspace = {:ws}',
        'id',
        perPage,
        page * perPage,
        { ws: workspaceId },
      );
    } catch (_) {
      throw new BadRequestError('coin catalog authority is unavailable.');
    }
    if (!rows || rows.length === 0) break;
    for (const row of rows) {
      out.push(row);
    }
    if (rows.length < perPage) break;
    page += 1;
  }
  return out;
}

function zarAccountingAssertCoinCatalog(app, workspaceId, assetKey, forNewTrade) {
  const key = String(assetKey || '');
  if (key.indexOf('coin:') !== 0) return;
  const catalogId = key.substring('coin:'.length).trim();
  if (!catalogId) {
    throw new BadRequestError('coin catalog identity required.');
  }
  const rows = zarAccountingListWorkspaceCoinTypes(app, workspaceId);
  const matches = [];
  for (const row of rows) {
    const data = zarAccountingPlainData(row.get('data'));
    const id = String(data.id || '').trim();
    if (id === catalogId || String(row.id) === catalogId) {
      matches.push({ row: row, data: data });
    }
  }
  if (matches.length === 0) {
    throw new BadRequestError('unknown coin catalog identity: ' + catalogId);
  }
  if (matches.length > 1) {
    throw new BadRequestError('ambiguous coin catalog identity: ' + catalogId);
  }
  const found = matches[0].data;
  const foundWorkspace = String(matches[0].row.get('workspace') || '');
  if (!foundWorkspace || foundWorkspace !== String(workspaceId)) {
    throw new BadRequestError('coin catalog identity belongs to another workspace.');
  }
  if (!forNewTrade) return;
  if (found.archived) {
    throw new BadRequestError('archived coin identity cannot be used for a new trade.');
  }
  const method = String(found.defaultPricingMethod || '');
  const category = String(found.category || '');
  const weight = String(found.defaultWeightGrams || '').trim();
  const fineness = String(found.defaultFineness || '').trim();
  if (method === 'perGram') {
    throw new BadRequestError(
      'unsupported gram-based Parsian coin posting is blocked.',
    );
  }
  if (category === 'parsian') {
    if (method !== 'perPiece' || !weight || !fineness) {
      throw new BadRequestError(
        'fixed-piece Parsian identity requires catalog weight and fineness.',
      );
    }
    zarAccountingRequireParsianPositiveDecimal(weight, 'parsian catalog weight');
    zarAccountingRequireParsianSupportedFineness(fineness);
  }
}

function zarAccountingRequireParsianPositiveDecimal(raw, field) {
  const s = String(raw == null ? '' : raw).trim();
  if (!/^\d+(\.\d+)?$/.test(s) || /^0+(\.0+)?$/.test(s)) {
    throw new BadRequestError(field + ' must be a positive exact decimal.');
  }
  return s;
}

function zarAccountingRequireParsianSupportedFineness(raw) {
  const s = zarAccountingRequireParsianPositiveDecimal(
    raw,
    'parsian catalog fineness',
  );
  const parts = s.split('.');
  const integer = parts[0].replace(/^0+(?=\d)/, '') || '0';
  if (zarAcctMath.zarAcctCmpIntString(integer, '1000') > 0) {
    throw new BadRequestError(
      'parsian catalog fineness must be a supported value from 1 to 1000.',
    );
  }
  if (
    integer === '1000' &&
    parts.length > 1 &&
    /[1-9]/.test(parts[1])
  ) {
    throw new BadRequestError(
      'parsian catalog fineness must be a supported value from 1 to 1000.',
    );
  }
  return s;
}

function zarAccountingNativeFxSaleCogsFromEffects(effects) {
  let cogs = '0';
  let saw = false;
  for (const journal of effects.journals || []) {
    for (const line of journal.lines || []) {
      if (line.accountRole === 'cogs') {
        cogs = zarAcctMath.zarAcctAddIntString(
          cogs,
          String(line.debitToman || '0'),
        );
        saw = true;
      }
    }
  }
  return saw ? cogs : null;
}

function zarAccountingAssertExpectedNativeFxSaleCogs(
  app,
  workspaceId,
  economicType,
  payload,
  effects,
  expectedCogsToman,
) {
  if (expectedCogsToman == null || expectedCogsToman === '') {
    return;
  }
  if (economicType !== 'delivery') {
    throw new BadRequestError(
      'expectedCogsToman is only accepted for native FX, coin, or silver sale delivery.',
    );
  }
  const obligationId = String(payload.obligationId || '').trim();
  if (!obligationId) {
    throw new BadRequestError(
      'sale COGS precondition requires obligationId.',
    );
  }
  let obl = null;
  try {
    obl = app.findRecordById('zar_accounting_obligations', obligationId);
  } catch (_) {
    obl = null;
  }
  if (!obl || String(obl.get('workspace') || '') !== String(workspaceId)) {
    throw new BadRequestError(
      'sale COGS precondition obligation is missing.',
    );
  }
  const odata = zarAccountingPlainData(obl.get('data'));
  const assetKey = String(odata.assetIdentityKey || '');
  const dir = odata.direction || 'receive';
  const nativeFx = zarAccountingIsNativeFxAssetKey(assetKey);
  const coinSale = zarAccountingIsCoinAssetKey(assetKey);
  const silverSale = zarAccountingIsSilverAssetKey(assetKey);
  const jewelrySale = zarAccountingIsJewelryAssetKey(assetKey);
  if ((!nativeFx && !coinSale && !silverSale && !jewelrySale) || dir !== 'deliver') {
    throw new BadRequestError(
      'expectedCogsToman is only accepted for native FX, coin, silver, or jewelry sale delivery.',
    );
  }
  const expected = zarAcctMath.zarAcctNormalizeIntString(
    expectedCogsToman,
    'expectedCogsToman',
  );
  const actual = zarAccountingNativeFxSaleCogsFromEffects(effects) || '0';
  if (actual !== expected) {
    throw new BadRequestError(
      nativeFx
        ? 'native FX sale COGS precondition failed; pending sale retained.'
        : silverSale
          ? 'silver sale COGS precondition failed; pending sale retained.'
          : jewelrySale
            ? 'jewelry sale COGS precondition failed; pending sale retained.'
            : 'coin sale COGS precondition failed; pending sale retained.',
    );
  }
}

function zarAccountingTx16Helpers() {
  return {
    plain: zarAccountingPlainData,
    list: zarAccountingListCollection,
    math: zarAcctMath,
    requirePerson: zarAccountingRequirePerson,
    requireCashbox: zarAccountingRequireCashbox,
    acquireCostLayer: zarAccountingAcquireCostLayerEffect,
    findCostLayer: zarAccountingFindCostLayer,
    canonicalQuantity: zarAccountingCanonicalQuantity,
    fingerprint: zarAccountingFingerprint,
    roleToAccountId: zarAccountingRoleToAccountId,
  };
}

function zarAccountingBuildEffects(app, workspaceId, economicType, payload, effectiveAt) {
  if (zarAcctTx16.zarTx16IsType(economicType)) {
    return zarAcctTx16.zarTx16BuildEffects(
      app,
      workspaceId,
      economicType,
      payload,
      effectiveAt,
      zarAccountingTx16Helpers(),
    );
  }
  if (zarAcctE2h.zarE2hIsType(economicType)) {
    return zarAcctE2h.zarE2hBuildEffects(
      app,
      workspaceId,
      economicType,
      payload,
      effectiveAt,
      {
        plain: zarAccountingPlainData,
        list: zarAccountingListCollection,
        math: zarAcctMath,
        requirePositiveToman: zarAccountingRequirePositiveToman,
        requireCashbox: zarAccountingRequireCashbox,
        requirePerson: zarAccountingRequirePerson,
      },
    );
  }
  switch (economicType) {
    case 'opening':
      return zarAccountingBuildOpening(payload.amountToman, payload.cashboxId);
    case 'openingInventory': {
      if (!payload.cashboxId || !payload.quantity || !payload.carryingCostToman) {
        throw new BadRequestError(
          'openingInventory requires cashboxId, quantity, carryingCostToman.',
        );
      }
      let assetKey = String(payload.assetIdentityKey || '').trim();
      zarAccountingAssertJewelryIntentParity(payload, assetKey);
      const finenessHint = String(payload.fineness || '').trim();
      const mgOpts = {
        economicType: 'openingInventory',
        forceRejectOpening: true,
      };
      // B3-F2 / B5: reject manufactured intent before gold:fineness fallback.
      zarAccountingRejectManufacturedFinancial(
        app,
        assetKey,
        finenessHint,
        payload.assetType,
        mgOpts,
      );
      if (!assetKey) {
        if (String(payload.assetType || '') === 'silver') {
          throw new BadRequestError('silver assetIdentityKey required.');
        }
        if (
          String(payload.assetType || '') === 'jewelry' ||
          payload.jewelryPieceId ||
          payload.metalNetGrams
        ) {
          throw new BadRequestError(
            'jewelry identity must be jewelry:piece:<pieceId>.',
          );
        }
        if (finenessHint) assetKey = 'gold:' + finenessHint;
      }
      if (!assetKey) throw new BadRequestError('assetIdentityKey required.');
      zarAccountingRejectManufacturedFinancial(
        app,
        assetKey,
        finenessHint,
        payload.assetType,
        mgOpts,
      );
      zarAccountingAssertNewSilverInventoryAllowed(app, workspaceId, assetKey);
      zarAccountingAssertNewJewelryInventoryAllowed(app, workspaceId, assetKey);
      if (String(assetKey).indexOf('jewelry:') === 0) {
        throw new BadRequestError(
          'jewelry opening inventory is not supported; acquire through purchase.',
        );
      }
      const qty = zarAccountingCanonicalQuantity(
        app,
        assetKey,
        payload.quantity,
        payload.unit || payload.unitLabel,
        mgOpts,
      );
      zarAccountingAssertCoinCatalog(app, workspaceId, assetKey, true);
      const cost = zarAccountingRequirePositiveToman(
        payload.carryingCostToman,
        'carryingCostToman',
      );
      const invRole = zarAccountingInventoryRoleForAssetKey(assetKey);
      const costEffect = zarAccountingAcquireCostLayerEffect(
        app,
        workspaceId,
        assetKey,
        qty,
        cost,
        null,
        effectiveAt,
      );
      return {
        journals: [
          {
            documentNumberPrefix: 'OINV',
            lines: [
              { accountRole: invRole, debitToman: cost, creditToman: '0' },
              { accountRole: 'opening_equity', debitToman: '0', creditToman: cost },
            ],
          },
        ],
        movements: [
          {
            cashboxId: payload.cashboxId,
            assetIdentityKey: assetKey,
            quantityDelta: qty,
            ownership: 'owned',
          },
        ],
        obligations: [],
        costLayers: [costEffect],
      };
    }
    case 'expense':
      return zarAccountingBuildExpense(payload.amountToman, payload.cashboxId);
    case 'contribution':
      return zarAccountingBuildContribution(payload.amountToman, payload.cashboxId);
    case 'withdrawal':
      return zarAccountingBuildWithdrawal(payload.amountToman, payload.cashboxId);
    case 'transfer':
      return zarAccountingBuildTransfer(app, workspaceId, payload);
    case 'deposit':
      return zarAccountingBuildDeposit(
        payload.amountToman,
        payload.cashboxId,
        payload.personId,
      );
    case 'openingReceivable':
      return zarAccountingBuildOpeningReceivable(payload.amountToman, payload.personId);
    case 'collection':
      return zarAccountingBuildCollection(
        app,
        workspaceId,
        payload.amountToman,
        payload.cashboxId,
        payload.personId,
        payload.obligationId,
        effectiveAt,
      );
    case 'tradeAgreement': {
      if (!payload.personId) throw new BadRequestError('personId required.');
      const side = String(payload.side || 'buy');
      if (side !== 'buy' && side !== 'sell') {
        throw new BadRequestError('side must be buy or sell.');
      }
      let assetKey = String(payload.assetIdentityKey || '').trim();
      zarAccountingAssertJewelryIntentParity(payload, assetKey);
      let qty = String(payload.quantity || payload.goldGrams || '').trim();
      const finenessHint = String(payload.fineness || '').trim();
      const mgOpts = { economicType: 'tradeAgreement' };
      // B3-F2 / B5: reject manufactured intent before gold:fineness fallback.
      zarAccountingRejectManufacturedFinancial(
        app,
        assetKey,
        finenessHint,
        payload.assetType,
        mgOpts,
      );
      if (!assetKey) {
        if (String(payload.assetType || '') === 'silver') {
          throw new BadRequestError('silver assetIdentityKey required.');
        }
        if (
          String(payload.assetType || '') === 'jewelry' ||
          payload.jewelryPieceId ||
          payload.metalNetGrams
        ) {
          throw new BadRequestError(
            'jewelry identity must be jewelry:piece:<pieceId>.',
          );
        }
        if (finenessHint) assetKey = 'gold:' + finenessHint;
      }
      if (!assetKey) throw new BadRequestError('assetIdentityKey required.');
      zarAccountingRejectManufacturedFinancial(
        app,
        assetKey,
        finenessHint,
        payload.assetType,
        mgOpts,
      );
      zarAccountingAssertJewelryMapping(app, workspaceId, assetKey);
      let manufacturedBind = null;
      if (zarAcctManufactured.zarManufacturedIsPieceKey(assetKey)) {
        manufacturedBind = zarAcctManufactured.zarManufacturedBindAgreement(
          app,
          workspaceId,
          Object.assign({}, payload, { assetIdentityKey: assetKey }),
          side,
        );
        assetKey = manufacturedBind.identityKey;
        qty = manufacturedBind.sealedNetAlloyGrams;
        if (zarAcctTx14.zarTx14Enabled(app)) {
          zarAcctTx14.zarTx14RejectDeferredCost(payload);
          const snapData = zarAcctTx14.zarTx14RequireSnapshot(
            app,
            workspaceId,
            manufacturedBind.snapshotId,
            assetKey,
          );
          const components =
            zarAcctTx14.zarTx14ComponentsFromSnapshotData(snapData);
          zarAcctTx14.zarTx14AssertClientSplitMatches(payload, components);
          zarAcctTx14.zarTx14AssertAgreed(payload, components);
        }
      } else {
        qty = zarAccountingCanonicalQuantity(
          app,
          assetKey,
          qty,
          payload.unit || payload.unitLabel,
          mgOpts,
        );
      }
      zarAccountingAssertCoinCatalog(app, workspaceId, assetKey, true);
      if (zarAccountingIsJewelryAssetKey(assetKey)) {
        if (String(qty) !== '1') {
          throw new BadRequestError(
            'jewelry unique piece quantity must be exactly 1.',
          );
        }
        const physical = zarAccountingJewelryPhysicalQuantity(
          app,
          workspaceId,
          assetKey,
        );
        if (side === 'buy') {
          zarAccountingRequireJewelryAttributes(payload);
          zarAccountingAssertJewelryUniqueIdentifiers(
            app,
            workspaceId,
            payload,
            assetKey,
          );
          zarAccountingAssertJewelryNewAcquisitionAllowed(
            app,
            workspaceId,
            assetKey,
          );
          zarAccountingAssertNewJewelryInventoryAllowed(app, workspaceId, assetKey);
          if (physical !== '0') {
            throw new BadRequestError(
              'conflicting jewelry unique-piece acquisition.',
            );
          }
        } else {
          const owned = zarAccountingOwnedQuantity(
            app,
            workspaceId,
            String(payload.cashboxId || payload.intendedCashboxId || ''),
            assetKey,
          );
          const physicalOwned = zarAccountingJewelryOwnedQuantity(
            app,
            workspaceId,
            assetKey,
          );
          if (physicalOwned !== '1') {
            throw new BadRequestError(
              'jewelry sale requires the exact active owned piece.',
            );
          }
          if (
            String(payload.cashboxId || '').trim() &&
            owned !== '1'
          ) {
            throw new BadRequestError(
              'jewelry sale cashbox does not hold the owned piece.',
            );
          }
        }
      }
      const consideration = zarAccountingRequirePositiveToman(
        payload.amountToman,
        'amountToman',
      );
      if (manufacturedBind && zarAcctTx14.zarTx14Enabled(app)) {
        if (side === 'sell') {
          zarAcctTx14.zarTx14EnsureWageAccount(app, workspaceId);
        }
        const components = zarAcctTx14.zarTx14ComponentsFromSnapshotData(
          zarAcctTx14.zarTx14RequireSnapshot(
            app,
            workspaceId,
            manufacturedBind.snapshotId,
            assetKey,
          ),
        );
        zarAcctTx14.zarTx14AssertClientSplitMatches(payload, components);
        if (consideration !== components.agreedConsiderationToman) {
          throw new BadRequestError(
            'agreed amount must equal the sealed pre-tax commercial total.',
          );
        }
      }
      const assetDir = side === 'buy' ? 'receive' : 'deliver';
      const moneyDir = side === 'buy' ? 'deliver' : 'receive';
      // Unfulfilled trade: obligations only — no AR/AP recognition.
      const assetObl = {
        personId: payload.personId,
        direction: assetDir,
        assetIdentityKey: assetKey,
        quantity: qty,
        economicKind: 'executoryTrade',
        linkedTradeId: payload.tradeId || payload.dealId || null,
        totalConsiderationToman: consideration,
        totalAssetQuantity: qty,
      };
      if (manufacturedBind) {
        assetObl.intendedCashboxId = manufacturedBind.intendedCashboxId;
        assetObl.pricingSnapshotId = manufacturedBind.snapshotId;
        assetObl.unitLabel = 'g';
        if (side === 'sell' && zarAcctTx14.zarTx14Enabled(app)) {
          assetObl.tx14Version = 'tx14-dev-v1';
        }
      } else if (payload.unit || payload.unitLabel) {
        assetObl.unitLabel = String(payload.unit || payload.unitLabel);
      }
      return {
        journals: [],
        movements: [],
        obligations: [
          assetObl,
          {
            personId: payload.personId,
            direction: moneyDir,
            assetIdentityKey: 'currency:TOMAN',
            quantity: consideration,
            economicKind: 'executoryTrade',
            linkedTradeId: payload.tradeId || payload.dealId || null,
            totalConsiderationToman: consideration,
            totalAssetQuantity: qty,
            unitLabel: 'TOMAN',
          },
        ],
      };
    }
    case 'openingPayable': {
      const n = zarAccountingRequirePositiveToman(payload.amountToman, 'amountToman');
      if (!payload.personId) throw new BadRequestError('personId required.');
      return {
        journals: [
          {
            documentNumberPrefix: 'OAP',
            lines: [
              { accountRole: 'opening_equity', debitToman: n, creditToman: '0' },
              {
                accountRole: 'ap_control',
                debitToman: '0',
                creditToman: n,
                personId: payload.personId,
              },
            ],
          },
        ],
        movements: [],
        obligations: [
          {
            personId: payload.personId,
            direction: 'deliver',
            assetIdentityKey: 'currency:TOMAN',
            quantity: n,
            economicKind: 'recognizedPayable',
          },
        ],
      };
    }
    case 'payablePayment': {
      return zarAccountingBuildPayablePayment(
        app,
        workspaceId,
        payload,
        effectiveAt,
      );
    }
    case 'supplierPrepayment': {
      const n = zarAccountingRequirePositiveToman(payload.amountToman, 'amountToman');
      if (!payload.personId || !payload.cashboxId) {
        throw new BadRequestError('personId and cashboxId required.');
      }
      if (payload.tradeId) {
        const linked = zarAccountingListCollection(
          app,
          'zar_accounting_obligations',
          workspaceId,
        ).rows;
        let foundTrade = false;
        for (const row of linked) {
          const data = zarAccountingPlainData(row.data);
          const remaining = String(data.remainingQuantity || '0');
          if (
            data.linkedTradeId === payload.tradeId &&
            data.personId === payload.personId &&
            remaining !== '0'
          ) {
            foundTrade = true;
            break;
          }
        }
        if (!foundTrade) {
          throw new BadRequestError(
            'supplier prepayment requires an open trade for that person.',
          );
        }
      }
      return {
        journals: [
          {
            documentNumberPrefix: 'SPP',
            lines: [
              {
                accountRole: 'supplier_advances',
                debitToman: n,
                creditToman: '0',
                personId: payload.personId,
              },
              {
                accountRole: 'cashbox:' + payload.cashboxId,
                debitToman: '0',
                creditToman: n,
                cashboxId: payload.cashboxId,
                personId: payload.personId,
              },
            ],
          },
        ],
        movements: [
          {
            cashboxId: payload.cashboxId,
            assetIdentityKey: 'currency:TOMAN',
            quantityDelta: '-' + n,
            ownership: 'owned',
          },
        ],
        obligations: [
          {
            personId: payload.personId,
            direction: 'receive',
            assetIdentityKey: 'currency:TOMAN',
            quantity: n,
            economicKind: 'supplierPrepayment',
            linkedTradeId: payload.tradeId || null,
          },
        ],
      };
    }
    case 'customerAdvance': {
      const n = zarAccountingRequirePositiveToman(payload.amountToman, 'amountToman');
      if (!payload.personId || !payload.cashboxId) {
        throw new BadRequestError('personId and cashboxId required.');
      }
      return {
        journals: [
          {
            documentNumberPrefix: 'CAD',
            lines: [
              {
                accountRole: 'cashbox:' + payload.cashboxId,
                debitToman: n,
                creditToman: '0',
                cashboxId: payload.cashboxId,
                personId: payload.personId,
              },
              {
                accountRole: 'customer_advances',
                debitToman: '0',
                creditToman: n,
                personId: payload.personId,
              },
            ],
          },
        ],
        movements: [
          {
            cashboxId: payload.cashboxId,
            assetIdentityKey: 'currency:TOMAN',
            quantityDelta: n,
            ownership: 'owned',
          },
        ],
        obligations: [
          {
            personId: payload.personId,
            direction: 'deliver',
            assetIdentityKey: 'currency:TOMAN',
            quantity: n,
            economicKind: 'customerAdvance',
            linkedTradeId: payload.tradeId || null,
          },
        ],
      };
    }
    case 'depositRefund': {
      const n = zarAccountingRequirePositiveToman(payload.amountToman, 'amountToman');
      if (!payload.personId || !payload.cashboxId) {
        throw new BadRequestError('personId and cashboxId required.');
      }
      return {
        journals: [
          {
            documentNumberPrefix: 'DRF',
            lines: [
              {
                accountRole: 'customer_deposits',
                debitToman: n,
                creditToman: '0',
                personId: payload.personId,
              },
              {
                accountRole: 'cashbox:' + payload.cashboxId,
                debitToman: '0',
                creditToman: n,
                cashboxId: payload.cashboxId,
                personId: payload.personId,
              },
            ],
          },
        ],
        movements: [
          {
            cashboxId: payload.cashboxId,
            assetIdentityKey: 'currency:TOMAN',
            quantityDelta: '-' + n,
            ownership: 'owned',
          },
        ],
        obligations: payload.obligationId
          ? [
              {
                obligationId: payload.obligationId,
                quantityDelta: '-' + n,
              },
            ]
          : [],
      };
    }
    case 'delivery':
    case 'physicalDelivery': {
      // Authoritative recognition (P4-Final): buy + sell with advances, executory
      // cut, durable cost layers, COGS, and settle excess → advance.
      if (!payload.obligationId || !payload.quantity || !payload.cashboxId) {
        throw new BadRequestError('obligationId, quantity, cashboxId required.');
      }
      let target = null;
      try {
        target = app.findRecordById('zar_accounting_obligations', payload.obligationId);
      } catch (_) {
        target = null;
      }
      if (!target || target.get('workspace') !== workspaceId) {
        throw new BadRequestError('delivery obligation not found.');
      }
      const odata = zarAccountingPlainData(target.get('data'));
      const assetKeyEarly = String(odata.assetIdentityKey || '');
      if (zarAccountingIsJewelryAssetKey(assetKeyEarly)) {
        const requestedKey = payload.assetIdentityKey == null
          ? ''
          : String(payload.assetIdentityKey);
        if (requestedKey && requestedKey !== requestedKey.trim()) {
          throw new BadRequestError(
            'jewelry identity must be jewelry:piece:<pieceId>.',
          );
        }
        if (
          requestedKey.trim() &&
          requestedKey.trim() !== assetKeyEarly
        ) {
          throw new BadRequestError(
            'jewelry delivery piece does not match the original obligation.',
          );
        }
      }
      const isManufacturedPiece =
        zarAcctManufactured.zarManufacturedIsPieceKey(assetKeyEarly);
      if (isManufacturedPiece) {
        zarAccountingRejectManufacturedFinancial(
          app,
          assetKeyEarly,
          '',
          null,
          { economicType: 'delivery' },
        );
      }
      let qty = zarAccountingCanonicalQuantity(
        app,
        assetKeyEarly,
        payload.quantity,
        payload.unit || payload.unitLabel,
        { economicType: 'delivery' },
      );
      let owned = payload.transferControl !== false;
      if (zarAccountingIsJewelryAssetKey(assetKeyEarly)) {
        const custodyObligation = String(odata.economicKind || '') === 'custody';
        const jewelryReceive = String(odata.direction || 'receive') === 'receive';
        if (custodyObligation && payload.transferControl === true) {
          throw new BadRequestError(
            'jewelry custody cannot be converted to owned inventory by transferControl.',
          );
        }
        if (
          !custodyObligation &&
          !jewelryReceive &&
          payload.transferControl === false
        ) {
          throw new BadRequestError(
            'jewelry owned delivery cannot be converted to custody by transferControl.',
          );
        }
        owned =
          !custodyObligation &&
          payload.transferControl !== false;
      }
      if (isManufacturedPiece && !owned) {
        throw new BadRequestError(
          'manufactured custody acquisition is not supported; transferControl required.',
        );
      }
      if (!owned) {
        const dir = odata.direction || 'receive';
        const delta = dir === 'deliver' ? '-' + qty : qty;
        if (zarAccountingIsJewelryAssetKey(assetKeyEarly)) {
          if (String(qty) !== '1') {
            throw new BadRequestError(
              'jewelry unique piece quantity must be exactly 1.',
            );
          }
          zarAccountingAssertJewelryMapping(app, workspaceId, assetKeyEarly);
          const physical = zarAccountingJewelryPhysicalQuantity(
            app,
            workspaceId,
            assetKeyEarly,
          );
          const ownedQty = zarAccountingJewelryOwnedQuantity(
            app,
            workspaceId,
            assetKeyEarly,
          );
          if (ownedQty !== '0') {
            throw new BadRequestError(
              'jewelry custody cannot move an owned unique piece.',
            );
          }
          if (dir === 'receive') {
            zarAccountingRequireJewelryAttributes(payload);
            zarAccountingAssertJewelryUniqueIdentifiers(
              app,
              workspaceId,
              payload,
              assetKeyEarly,
            );
            zarAccountingAssertJewelryNewAcquisitionAllowed(
              app,
              workspaceId,
              assetKeyEarly,
              payload.obligationId,
            );
            if (physical !== '0') {
              throw new BadRequestError(
                'conflicting jewelry unique-piece physical instance.',
              );
            }
          }
          if (dir === 'deliver') {
            zarAccountingRequireCompleteJewelryHistoryScan(app, workspaceId);
            if (String(odata.economicKind || '') !== 'custody') {
              throw new BadRequestError(
                'jewelry custody return must attach to the original custody obligation.',
              );
            }
            if (physical !== '1') {
              throw new BadRequestError(
                'jewelry custody return requires the exact active consigned piece.',
              );
            }
            const boxPhysical = (function () {
              let unscaled = 0n;
              let consigned = 0n;
              const listed = zarAccountingListCollection(
                app,
                'zar_accounting_movements',
                workspaceId,
              );
              if (listed.truncated || zarAccountingForcedHistoryTruncation(app)) {
                throw new BadRequestError(
                  'تاریخچه حسابداری ناقص/truncated است؛ ثبت موجودی جواهر مسدود است.',
                );
              }
              for (const row of listed.rows) {
                const data = zarAccountingPlainData(row.data);
                if (data.assetIdentityKey !== assetKeyEarly) continue;
                if (String(data.cashboxId || '') !== String(payload.cashboxId)) {
                  continue;
                }
                const d = String(data.quantityDelta || '0');
                const signed = d.startsWith('-')
                  ? -BigInt(d.substring(1) || '0')
                  : BigInt(d || '0');
                unscaled += signed;
                if (String(data.ownership || '') === 'consignment') {
                  consigned += signed;
                }
              }
              if (consigned.toString() !== '1') return '0';
              return unscaled.toString();
            })();
            if (boxPhysical !== '1') {
              throw new BadRequestError(
                'jewelry custody return cashbox does not hold the consigned piece.',
              );
            }
            if (
              payload.personId &&
              String(odata.personId || '') !== String(payload.personId)
            ) {
              throw new BadRequestError(
                'jewelry custody return person does not match the original owner.',
              );
            }
          }
          const effects = {
            journals: [],
            movements: [
              {
                cashboxId: payload.cashboxId,
                assetIdentityKey: odata.assetIdentityKey,
                quantityDelta: delta,
                ownership: 'consignment',
              },
            ],
            obligations: [
              {
                obligationId: payload.obligationId,
                quantityDelta: '-' + qty,
              },
            ],
            costLayers: [],
          };
          if (dir === 'receive') {
            effects.obligations.push({
              personId: odata.personId,
              direction: 'deliver',
              assetIdentityKey: odata.assetIdentityKey,
              quantity: '1',
              economicKind: 'custody',
              linkedTradeId: odata.linkedTradeId || null,
              unitLabel: 'piece',
            });
          }
          return effects;
        }
        return {
          journals: [],
          movements: [
            {
              cashboxId: payload.cashboxId,
              assetIdentityKey: odata.assetIdentityKey,
              quantityDelta: delta,
              ownership: 'consignment',
            },
          ],
          obligations: [
            {
              obligationId: payload.obligationId,
              quantityDelta: '-' + qty,
            },
          ],
          costLayers: [],
        };
      }

      const totalQty = String(
        odata.totalAssetQuantity || odata.openedQuantity || odata.originalQuantity || '',
      );
      const totalMoney = odata.totalConsiderationToman;
      if (!totalQty || !totalMoney) {
        throw new BadRequestError(
          'owned delivery requires totalAssetQuantity and totalConsiderationToman on obligation.',
        );
      }
      const remBefore = String(odata.remainingQuantity || totalQty);
      if (isManufacturedPiece) {
        qty = zarAcctManufactured.zarManufacturedAssertCompletePieceQty(
          qty,
          remBefore,
        );
        const intended = String(odata.intendedCashboxId || '').trim();
        if (!intended) {
          throw new BadRequestError(
            'manufactured delivery requires sealed intendedCashboxId on obligation.',
          );
        }
        if (intended !== String(payload.cashboxId || '').trim()) {
          throw new BadRequestError(
            'manufactured delivery cashbox does not match sealed catalog location.',
          );
        }
      }
      let remAfter;
      try {
        remAfter = zarAcctMath.zarAcctSubDecimal(remBefore, qty);
      } catch (_) {
        throw new BadRequestError('delivery quantity exceeds remaining obligation.');
      }

      const already = zarAcctMath.zarAcctNormalizeIntString(
        odata.allocatedConsiderationToman || '0',
        'allocatedConsideration',
      );
      const portion = zarAcctMath.zarAcctProportionalConsideration(
        totalQty,
        qty,
        totalMoney,
        already,
        remAfter,
      );
      const assetKey = String(odata.assetIdentityKey || '');
      zarAccountingAssertNewSilverInventoryAllowed(app, workspaceId, assetKey);
      zarAccountingAssertNewJewelryInventoryAllowed(app, workspaceId, assetKey);
      zarAccountingAssertJewelryMapping(app, workspaceId, assetKey);
      const invRole = zarAccountingInventoryRoleForAssetKey(assetKey);
      const dir = odata.direction || 'receive';
      const isBuy = dir === 'receive';
      const tradeId = odata.linkedTradeId || null;
      const personId = odata.personId;
      if (isManufacturedPiece && !isBuy) {
        const marked = String(odata.tx14Version || '').trim();
        if (marked && marked !== 'tx14-dev-v1') {
          throw new BadRequestError(
            'TX-14 obligation lineage version is invalid.',
          );
        }
        const tx14Marked = marked === 'tx14-dev-v1';
        if (tx14Marked !== zarAcctTx14.zarTx14Enabled(app)) {
          throw new BadRequestError(
            'TX-14 obligation lineage conflicts with current feature gate.',
          );
        }
      }
      if (isManufacturedPiece && isBuy && payload.settleAmountToman != null) {
        throw new BadRequestError(
          'simultaneous settle on manufactured purchase receipt is not supported.',
        );
      }
      if (isManufacturedPiece && zarAcctTx14.zarTx14Enabled(app)) {
        zarAcctTx14.zarTx14RejectDeferredCost(payload);
        const snapshotId = String(odata.pricingSnapshotId || '').trim();
        if (!snapshotId) {
          throw new BadRequestError(
            'TX-14 manufactured delivery requires pricingSnapshotId lineage.',
          );
        }
        const snapData = zarAcctTx14.zarTx14RequireSnapshot(
          app,
          workspaceId,
          snapshotId,
          assetKey,
        );
        const buyOrSaleComponents =
          zarAcctTx14.zarTx14ComponentsFromSnapshotData(snapData);
        zarAcctTx14.zarTx14AssertClientSplitMatches(payload, buyOrSaleComponents);
        if (String(totalMoney) !== buyOrSaleComponents.agreedConsiderationToman) {
          throw new BadRequestError(
            'TX-14 consideration must equal sealed agreed amount.',
          );
        }
      }

      const allObl = zarAccountingListWorkspaceObligations(app, workspaceId);
      const tradeOpen = allObl.filter(
        (item) =>
          item.data.linkedTradeId &&
          tradeId &&
          item.data.linkedTradeId === tradeId &&
          item.data.personId === personId &&
          zarAccountingObligationOpen(item.data),
      );

      if (isBuy) {
        const lines = [
          { accountRole: invRole, debitToman: portion, creditToman: '0' },
          {
            accountRole: 'ap_control',
            debitToman: '0',
            creditToman: portion,
            personId: personId,
          },
        ];
        const movements = [
          {
            cashboxId: payload.cashboxId,
            assetIdentityKey: assetKey,
            quantityDelta: qty,
            ownership: 'owned',
          },
        ];
        const obligations = [
          {
            obligationId: payload.obligationId,
            quantityDelta: '-' + qty,
            allocatedConsiderationToman: zarAcctMath.zarAcctAddIntString(
              already,
              portion,
            ),
          },
        ];

        let apRemaining = portion;
        // Apply supplier prepayments against recognized AP (same person/trade).
        for (const item of tradeOpen) {
          if (apRemaining === '0') break;
          if (item.data.economicKind !== 'supplierPrepayment') continue;
          if (item.data.assetIdentityKey !== 'currency:TOMAN') continue;
          const avail = zarAcctMath.zarAcctNormalizeIntString(
            item.data.remainingQuantity || '0',
            'advanceRemaining',
          );
          if (avail === '0') continue;
          const apply =
            zarAcctMath.zarAcctCmpIntString(avail, apRemaining) < 0
              ? avail
              : apRemaining;
          lines.push({
            accountRole: 'ap_control',
            debitToman: apply,
            creditToman: '0',
            personId: personId,
          });
          lines.push({
            accountRole: 'supplier_advances',
            debitToman: '0',
            creditToman: apply,
            personId: personId,
          });
          obligations.push({
            obligationId: item.row.id,
            quantityDelta: '-' + apply,
          });
          apRemaining = zarAcctMath.zarAcctSubIntString(apRemaining, apply);
        }

        // Reduce executory monetary deliver leg by recognized portion only.
        for (const item of tradeOpen) {
          if (
            item.data.economicKind === 'executoryTrade' &&
            item.data.direction === 'deliver' &&
            item.data.assetIdentityKey === 'currency:TOMAN'
          ) {
            const remMoney = zarAcctMath.zarAcctNormalizeIntString(
              item.data.remainingQuantity || '0',
              'executoryMoney',
            );
            const cut =
              zarAcctMath.zarAcctCmpIntString(portion, remMoney) < 0
                ? portion
                : remMoney;
            if (cut !== '0') {
              obligations.push({
                obligationId: item.row.id,
                quantityDelta: '-' + cut,
              });
            }
            break;
          }
        }

        // Simultaneous settle: prior open AP + newly recognized AP + remaining
        // executory. Excess beyond that → supplier advance (undelivered).
        let execRemAfter = '0';
        for (const item of tradeOpen) {
          if (
            item.data.economicKind === 'executoryTrade' &&
            item.data.direction === 'deliver' &&
            item.data.assetIdentityKey === 'currency:TOMAN'
          ) {
            const remMoney = zarAcctMath.zarAcctNormalizeIntString(
              item.data.remainingQuantity || '0',
              'executoryMoney',
            );
            const cut =
              zarAcctMath.zarAcctCmpIntString(portion, remMoney) < 0
                ? portion
                : remMoney;
            execRemAfter = zarAcctMath.zarAcctSubIntString(remMoney, cut);
            break;
          }
        }
        let priorApOpen = '0';
        const priorApItems = [];
        for (const item of tradeOpen) {
          if (item.data.economicKind !== 'recognizedPayable') continue;
          if (item.data.assetIdentityKey !== 'currency:TOMAN') continue;
          const rem = zarAcctMath.zarAcctNormalizeIntString(
            item.data.remainingQuantity || '0',
            'priorAp',
          );
          if (rem === '0') continue;
          priorApOpen = zarAcctMath.zarAcctAddIntString(priorApOpen, rem);
          priorApItems.push({ id: item.row.id, rem: rem });
        }

        const recognizedAp = apRemaining;
        if (payload.settleAmountToman != null) {
          const pay = zarAccountingRequirePositiveToman(
            payload.settleAmountToman,
            'settleAmountToman',
          );
          const maxPayable = zarAcctMath.zarAcctAddIntString(
            zarAcctMath.zarAcctAddIntString(priorApOpen, apRemaining),
            execRemAfter,
          );
          if (zarAcctMath.zarAcctCmpIntString(pay, maxPayable) > 0) {
            throw new BadRequestError(
              'settleAmountToman exceeds remaining contractual payment (' +
                maxPayable +
                ').',
            );
          }
          const settleCashbox = payload.settleCashboxId || payload.cashboxId;
          let payLeft = pay;
          // 1) Settle prior open AP obligations for this trade.
          for (const prior of priorApItems) {
            if (payLeft === '0') break;
            const take =
              zarAcctMath.zarAcctCmpIntString(payLeft, prior.rem) < 0
                ? payLeft
                : prior.rem;
            lines.push({
              accountRole: 'ap_control',
              debitToman: take,
              creditToman: '0',
              personId: personId,
            });
            lines.push({
              accountRole: 'cashbox:' + settleCashbox,
              debitToman: '0',
              creditToman: take,
              cashboxId: settleCashbox,
            });
            obligations.push({
              obligationId: prior.id,
              quantityDelta: '-' + take,
            });
            payLeft = zarAcctMath.zarAcctSubIntString(payLeft, take);
          }
          // 2) Settle newly recognized AP (this delivery).
          const againstNew =
            zarAcctMath.zarAcctCmpIntString(payLeft, apRemaining) < 0
              ? payLeft
              : apRemaining;
          if (againstNew !== '0') {
            lines.push({
              accountRole: 'ap_control',
              debitToman: againstNew,
              creditToman: '0',
              personId: personId,
            });
            lines.push({
              accountRole: 'cashbox:' + settleCashbox,
              debitToman: '0',
              creditToman: againstNew,
              cashboxId: settleCashbox,
            });
            apRemaining = zarAcctMath.zarAcctSubIntString(
              apRemaining,
              againstNew,
            );
            payLeft = zarAcctMath.zarAcctSubIntString(payLeft, againstNew);
          }
          // 3) Excess vs remaining executory → supplier advance.
          if (payLeft !== '0') {
            lines.push({
              accountRole: 'supplier_advances',
              debitToman: payLeft,
              creditToman: '0',
              personId: personId,
            });
            lines.push({
              accountRole: 'cashbox:' + settleCashbox,
              debitToman: '0',
              creditToman: payLeft,
              cashboxId: settleCashbox,
            });
            obligations.push({
              personId: personId,
              direction: 'receive',
              assetIdentityKey: 'currency:TOMAN',
              quantity: payLeft,
              economicKind: 'supplierPrepayment',
              linkedTradeId: tradeId,
            });
          }
          if (pay !== '0') {
            movements.push({
              cashboxId: settleCashbox,
              assetIdentityKey: 'currency:TOMAN',
              quantityDelta: '-' + pay,
              ownership: 'owned',
            });
          }
        }

        if (recognizedAp !== '0') {
          obligations.push({
            personId: personId,
            direction: 'deliver',
            assetIdentityKey: 'currency:TOMAN',
            quantity: recognizedAp,
            economicKind: 'recognizedPayable',
            linkedTradeId: tradeId,
            immediateFulfilment: zarAcctMath.zarAcctSubIntString(
              recognizedAp,
              apRemaining,
            ),
          });
        }

        const costLayers = [
          isManufacturedPiece
            ? zarAcctManufactured.zarManufacturedAcquireSidCostLayerEffect(
                app,
                workspaceId,
                assetKey,
                qty,
                portion,
                null,
                effectiveAt,
              )
            : zarAccountingIsJewelryAssetKey(assetKey)
            ? zarAccountingAcquireJewelrySidCostLayerEffect(
                app,
                workspaceId,
                assetKey,
                qty,
                portion,
                null,
                effectiveAt,
              )
            : zarAccountingAcquireCostLayerEffect(
                app,
                workspaceId,
                assetKey,
                qty,
                portion,
                null,
                effectiveAt,
              ),
        ];
        zarAccountingAssertBalanced(lines);
        return {
          journals: [{ documentNumberPrefix: 'DLV-BUY', lines: lines }],
          movements: movements,
          obligations: obligations,
          costLayers: costLayers,
        };
      }

      // —— Owned sale recognition ——
      const ownedQty = zarAccountingOwnedQuantity(
        app,
        workspaceId,
        payload.cashboxId,
        assetKey,
      );
      try {
        zarAcctMath.zarAcctSubDecimal(ownedQty, qty);
      } catch (_) {
        throw new BadRequestError(
          'sale exceeds owned physical inventory in cashbox (' + ownedQty + ').',
        );
      }
      const layer = zarAccountingFindCostLayer(app, workspaceId, assetKey);
      if (!layer) {
        throw new BadRequestError(
          'owned sale delivery without authoritative cost basis is rejected.',
        );
      }
      const isJewelryPiece = zarAccountingIsJewelryAssetKey(assetKey);
      if (isManufacturedPiece || isJewelryPiece) {
        if (String(layer.data.method || '') !== 'specific_identification') {
          throw new BadRequestError(
            isJewelryPiece
              ? 'jewelry sale delivery requires specific_identification SID layer.'
              : 'manufactured sale delivery requires specific_identification SID layer.',
          );
        }
        zarAcctManufactured.zarManufacturedAssertCompletePieceQty(
          qty,
          String(layer.data.remainingQuantity || '0'),
        );
      }
      // Accepted C2 boundary: workspace-owned quantity must reconcile to the
      // cost layer before ordinary COGS allocation. Shared with corrections.
      zarAcctCorrections.requireLayerReconciled(
        zarAcctMath,
        zarAccountingCorrectionHelpers(),
        app,
        workspaceId,
        assetKey,
      );
      const layerRem = String(layer.data.remainingQuantity || '0');
      const layerCost = zarAcctCorrections.requireCarryingCost(
        zarAcctMath,
        layer.data.carryingCostToman,
      );
      let cogsResult;
      try {
        cogsResult = zarAcctMath.zarAcctAllocateCogs(layerRem, qty, layerCost);
      } catch (_) {
        throw new BadRequestError(
          'sale exceeds cost-basis quantity (' + layerRem + ').',
        );
      }
      const revenue = portion;
      const cogs = cogsResult.cogs;
      const lines = [];
      if (cogs !== '0') {
        lines.push({ accountRole: 'cogs', debitToman: cogs, creditToman: '0' });
        lines.push({
          accountRole: invRole,
          debitToman: '0',
          creditToman: cogs,
        });
      }
      lines.push({
        accountRole: 'ar_control',
        debitToman: revenue,
        creditToman: '0',
        personId: personId,
      });
      let tx14Components = null;
      if (isManufacturedPiece && zarAcctTx14.zarTx14Enabled(app)) {
        zarAcctTx14.zarTx14RejectDeferredCost(payload);
        const wageAccountId = zarAcctTx14.zarTx14EnsureWageAccount(
          app,
          workspaceId,
        );
        const snapshotId = String(odata.pricingSnapshotId || '').trim();
        if (!snapshotId) {
          throw new BadRequestError(
            'TX-14 manufactured sale delivery requires pricingSnapshotId lineage.',
          );
        }
        const snapData = zarAcctTx14.zarTx14RequireSnapshot(
          app,
          workspaceId,
          snapshotId,
          assetKey,
        );
        tx14Components = zarAcctTx14.zarTx14ComponentsFromSnapshotData(snapData);
        zarAcctTx14.zarTx14AssertClientSplitMatches(payload, tx14Components);
        if (revenue !== tx14Components.agreedConsiderationToman) {
          throw new BadRequestError(
            'TX-14 sale recognition must equal sealed agreed consideration.',
          );
        }
        if (tx14Components.goodsNetToman !== '0') {
          lines.push({
            accountId: 'acct-4100',
            accountRole: 'revenue_sales',
            debitToman: '0',
            creditToman: tx14Components.goodsNetToman,
          });
        }
        if (tx14Components.labourToman !== '0') {
          lines.push({
            accountId: wageAccountId,
            accountRole: 'revenue_wage',
            debitToman: '0',
            creditToman: tx14Components.labourToman,
          });
        }
      } else {
        lines.push({
          accountId: zarAccountingRevenueAccountIdForAssetKey(assetKey),
          accountRole: 'revenue_sales',
          debitToman: '0',
          creditToman: revenue,
        });
      }

      const movements = [
        {
          cashboxId: payload.cashboxId,
          assetIdentityKey: assetKey,
          quantityDelta: '-' + qty,
          ownership: 'owned',
        },
      ];
      const obligations = [
        {
          obligationId: payload.obligationId,
          quantityDelta: '-' + qty,
          allocatedConsiderationToman: zarAcctMath.zarAcctAddIntString(
            already,
            revenue,
          ),
        },
      ];

      let arRemaining = revenue;
      for (const item of tradeOpen) {
        if (arRemaining === '0') break;
        if (item.data.economicKind !== 'customerAdvance') continue;
        if (item.data.assetIdentityKey !== 'currency:TOMAN') continue;
        const avail = zarAcctMath.zarAcctNormalizeIntString(
          item.data.remainingQuantity || '0',
          'advanceRemaining',
        );
        if (avail === '0') continue;
        const apply =
          zarAcctMath.zarAcctCmpIntString(avail, arRemaining) < 0
            ? avail
            : arRemaining;
        lines.push({
          accountRole: 'customer_advances',
          debitToman: apply,
          creditToman: '0',
          personId: personId,
        });
        lines.push({
          accountRole: 'ar_control',
          debitToman: '0',
          creditToman: apply,
          personId: personId,
        });
        obligations.push({
          obligationId: item.row.id,
          quantityDelta: '-' + apply,
        });
        arRemaining = zarAcctMath.zarAcctSubIntString(arRemaining, apply);
      }

      let execRemAfter = '0';
      for (const item of tradeOpen) {
        if (
          item.data.economicKind === 'executoryTrade' &&
          item.data.direction === 'receive' &&
          item.data.assetIdentityKey === 'currency:TOMAN'
        ) {
          const remMoney = zarAcctMath.zarAcctNormalizeIntString(
            item.data.remainingQuantity || '0',
            'executoryMoney',
          );
          const cut =
            zarAcctMath.zarAcctCmpIntString(revenue, remMoney) < 0
              ? revenue
              : remMoney;
          if (cut !== '0') {
            obligations.push({
              obligationId: item.row.id,
              quantityDelta: '-' + cut,
            });
          }
          execRemAfter = zarAcctMath.zarAcctSubIntString(remMoney, cut);
          break;
        }
      }

      const recognizedAr = arRemaining;
      if (payload.settleAmountToman != null) {
        const pay = zarAccountingRequirePositiveToman(
          payload.settleAmountToman,
          'settleAmountToman',
        );
        const maxCollectable = zarAcctMath.zarAcctAddIntString(
          arRemaining,
          execRemAfter,
        );
        if (zarAcctMath.zarAcctCmpIntString(pay, maxCollectable) > 0) {
          throw new BadRequestError(
            'settleAmountToman exceeds remaining contractual receipt (' +
              maxCollectable +
              ').',
          );
        }
        const settleCashbox = payload.settleCashboxId || payload.cashboxId;
        const againstAr =
          zarAcctMath.zarAcctCmpIntString(pay, arRemaining) < 0
            ? pay
            : arRemaining;
        const excess = zarAcctMath.zarAcctSubIntString(pay, againstAr);
        if (againstAr !== '0') {
          lines.push({
            accountRole: 'cashbox:' + settleCashbox,
            debitToman: againstAr,
            creditToman: '0',
            cashboxId: settleCashbox,
          });
          lines.push({
            accountRole: 'ar_control',
            debitToman: '0',
            creditToman: againstAr,
            personId: personId,
          });
          arRemaining = zarAcctMath.zarAcctSubIntString(arRemaining, againstAr);
        }
        if (excess !== '0') {
          lines.push({
            accountRole: 'cashbox:' + settleCashbox,
            debitToman: excess,
            creditToman: '0',
            cashboxId: settleCashbox,
          });
          lines.push({
            accountRole: 'customer_advances',
            debitToman: '0',
            creditToman: excess,
            personId: personId,
          });
          obligations.push({
            personId: personId,
            direction: 'deliver',
            assetIdentityKey: 'currency:TOMAN',
            quantity: excess,
            economicKind: 'customerAdvance',
            linkedTradeId: tradeId,
          });
        }
        if (againstAr !== '0' || excess !== '0') {
          movements.push({
            cashboxId: settleCashbox,
            assetIdentityKey: 'currency:TOMAN',
            quantityDelta: pay,
            ownership: 'owned',
          });
        }
      }

      if (recognizedAr !== '0') {
        obligations.push({
          personId: personId,
          direction: 'receive',
          assetIdentityKey: 'currency:TOMAN',
          quantity: recognizedAr,
          economicKind: 'recognizedReceivable',
          linkedTradeId: tradeId,
          immediateFulfilment: zarAcctMath.zarAcctSubIntString(
            recognizedAr,
            arRemaining,
          ),
        });
      }

      zarAccountingAssertBalanced(lines);
      return {
        journals: [
          {
            documentNumberPrefix: 'DLV-SELL',
            lines: lines,
            memo: tx14Components
              ? 'tx14:1;goodsNet=' +
                tx14Components.goodsNetToman +
                ';labour=' +
                tx14Components.labourToman +
                ';discount=' +
                tx14Components.discountToman +
                ';agreed=' +
                tx14Components.agreedConsiderationToman +
                ';snapshot=' +
                String(odata.pricingSnapshotId || '')
              : null,
          },
        ],
        movements: movements,
        obligations: obligations,
        costLayers: [
          {
            assetIdentityKey: assetKey,
            layerId: layer.row.id,
            create: false,
            data: {
              remainingQuantity: cogsResult.remainingQuantity,
              carryingCostToman: cogsResult.carryingCostToman,
              lastDisposalEventId: null,
              lastEffectiveAt: effectiveAt,
            },
          },
        ],
      };
    }
    case 'saleReturn':
      return zarAcctCorrections.buildSaleReturn(
        zarAccountingCorrectionHelpers(),
        app,
        workspaceId,
        payload,
        effectiveAt,
      );
    case 'purchaseReturn':
      return zarAcctCorrections.buildPurchaseReturn(
        zarAccountingCorrectionHelpers(),
        app,
        workspaceId,
        payload,
        effectiveAt,
      );
    case 'agreementCancellation':
      return zarAcctCorrections.buildAgreementCancellation(
        zarAccountingCorrectionHelpers(),
        app,
        workspaceId,
        payload,
        effectiveAt,
      );
    case 'manualJournal':
      return zarAcctCorrections.buildManualJournal(
        zarAccountingCorrectionHelpers(),
        payload,
      );
    case 'reversal':
    case 'adjustment': {
      if (payload.kind !== 'journal_reversal') {
        throw new BadRequestError('adjustment kind not supported.');
      }
      const reversesId = payload.reversesJournalId;
      if (!reversesId) throw new BadRequestError('reversesJournalId required.');
      let original = null;
      try {
        original = app.findRecordById('zar_accounting_journals', reversesId);
      } catch (_) {
        original = null;
      }
      if (!original || original.get('workspace') !== workspaceId) {
        throw new BadRequestError('original journal not found.');
      }
      const odata = zarAccountingPlainData(original.get('data'));
      const olines = Array.isArray(odata.lines) ? odata.lines : [];
      if (olines.length < 2) {
        throw new BadRequestError('original journal has no lines.');
      }
      if (payload.lines) {
        throw new BadRequestError(
          'reversal lines must be derived from the original journal.',
        );
      }
      const reversalReason = String(payload.reason || '').trim();
      if (!reversalReason) throw new BadRequestError('reversal reason required.');
      const sourceEventId = odata.eventId;
      if (!sourceEventId) throw new BadRequestError('original journal has no event.');
      let sourceEvent = null;
      try {
        sourceEvent = app.findRecordById('zar_accounting_events', sourceEventId);
      } catch (_) {
        sourceEvent = null;
      }
      if (!sourceEvent || sourceEvent.get('workspace') !== workspaceId) {
        throw new BadRequestError('original event not found.');
      }
      const sourceData = zarAccountingPlainData(sourceEvent.get('data'));
      const sourceMs = new Date(sourceData.effectiveAt).getTime();
      const reversalMs = new Date(effectiveAt).getTime();
      if (!isNaN(sourceMs) && !isNaN(reversalMs) && reversalMs < sourceMs) {
        throw new BadRequestError('reversal cannot precede the original effective date.');
      }
      if (sourceData.economicType !== 'manualJournal') {
        throw new BadRequestError(
          'operational journal-only reversal is rejected; use the economic return or correction.',
        );
      }
      const reversalTouches = [
        'zar_accounting_movements',
        'zar_accounting_obligations',
        'zar_accounting_fulfilments',
      ];
      for (const collectionName of reversalTouches) {
        const rows = zarAccountingListCollection(app, collectionName, workspaceId).rows;
        for (const row of rows) {
          const rowData = zarAccountingPlainData(row.data);
          if (rowData.eventId === sourceEventId) {
            throw new BadRequestError(
              'manual journal with subledger effects cannot be reversed by journal alone.',
            );
          }
        }
      }
      const costRows = zarAccountingListCollection(
        app,
        'zar_accounting_cost_basis',
        workspaceId,
      ).rows;
      for (const row of costRows) {
        const rowData = zarAccountingPlainData(row.data);
        if (rowData.acquisitionEventId === sourceEventId) {
          throw new BadRequestError(
            'manual journal with cost evidence cannot be reversed by journal alone.',
          );
        }
      }
      const priorReversals = zarAccountingListCollection(
        app,
        'zar_accounting_journals',
        workspaceId,
      ).rows;
      for (const row of priorReversals) {
        const rowData = zarAccountingPlainData(row.data);
        if (rowData.reversesJournalId === reversesId) {
          throw new BadRequestError('journal was already reversed.');
        }
      }
      const revLines = [];
      for (const line of olines) {
        revLines.push({
          accountRole: line.accountRole,
          accountId: line.accountId,
          debitToman: line.creditToman || '0',
          creditToman: line.debitToman || '0',
          personId: line.personId,
          cashboxId: line.cashboxId,
        });
      }
      zarAccountingAssertBalanced(revLines);
      return {
        journals: [
          {
            documentNumberPrefix: 'REV',
            reversesJournalId: reversesId,
            lines: revLines,
          },
        ],
        movements: [],
        obligations: [],
      };
    }
    default:
      throw new BadRequestError('economicType not supported: ' + economicType);
  }
}

function zarAccountingFindByIdempotency(appRef, ws, key) {
  // Indexed exact lookup — never scan a capped page of history.
  const rows = appRef.findRecordsByFilter(
    'zar_accounting_events',
    'workspace = {:ws} && idempotencyKey = {:key}',
    'id',
    1,
    0,
    { ws: ws, key: key },
  );
  if (rows && rows.length > 0) return rows[0];
  return null;
}

function zarAccountingRequirePerson(app, workspaceId, personId) {
  if (!personId) throw new BadRequestError('personId required.');
  let rec = null;
  try {
    rec = app.findRecordById('zar_people', personId);
  } catch (_) {
    rec = null;
  }
  if (!rec || rec.get('workspace') !== workspaceId) {
    throw new BadRequestError('person not found in workspace.');
  }
  const data = zarAccountingPlainData(rec.get('data'));
  if (data.archived === true) {
    throw new BadRequestError('person is archived.');
  }
  return rec;
}

function zarAccountingRequireCashbox(app, workspaceId, cashboxId) {
  if (!cashboxId) throw new BadRequestError('cashboxId required.');
  let rec = null;
  try {
    rec = app.findRecordById('zar_cashboxes', cashboxId);
  } catch (_) {
    rec = null;
  }
  if (!rec || rec.get('workspace') !== workspaceId) {
    throw new BadRequestError('cashbox not found in workspace.');
  }
  const data = zarAccountingPlainData(rec.get('data'));
  if (data.archived === true) {
    throw new BadRequestError('cashbox is archived.');
  }
  return rec;
}

function zarAccountingValidateRefs(app, workspaceId, economicType, payload) {
  if (zarAcctTx14.zarTx14Enabled(app)) {
    zarAcctTx14.zarTx14RejectDeferredCost(payload);
  }
  if (
    economicType === 'opening' ||
    economicType === 'openingInventory' ||
    economicType === 'expense' ||
    economicType === 'contribution' ||
    economicType === 'withdrawal'
  ) {
    zarAccountingRequireCashbox(app, workspaceId, payload.cashboxId);
  }
  if (economicType === 'transfer') {
    zarAccountingRequireCashbox(app, workspaceId, payload.fromCashboxId);
    zarAccountingRequireCashbox(app, workspaceId, payload.toCashboxId);
  }
  if (
    economicType === 'deposit' ||
    economicType === 'collection' ||
    economicType === 'payablePayment' ||
    economicType === 'supplierPrepayment' ||
    economicType === 'customerAdvance' ||
    economicType === 'depositRefund' ||
    economicType === 'delivery' ||
    economicType === 'physicalDelivery'
  ) {
    zarAccountingRequireCashbox(app, workspaceId, payload.cashboxId);
    if (payload.personId) {
      zarAccountingRequirePerson(app, workspaceId, payload.personId);
    }
  }
  if (
    economicType === 'openingReceivable' ||
    economicType === 'openingPayable' ||
    economicType === 'tradeAgreement'
  ) {
    zarAccountingRequirePerson(app, workspaceId, payload.personId);
  }
  if (economicType === 'saleReturn' || economicType === 'purchaseReturn') {
    zarAccountingRequireCashbox(app, workspaceId, payload.cashboxId);
    zarAccountingRequirePerson(app, workspaceId, payload.personId);
  }
  if (
    zarAcctTx16.zarTx16IsType(economicType) &&
    economicType !== 'fxArConversionReceiptReversal'
  ) {
    zarAccountingRequireCashbox(app, workspaceId, payload.cashboxId);
    zarAccountingRequirePerson(app, workspaceId, payload.personId);
  }
}

function zarAccountingApplyCostLayer(txApp, workspaceId, eventId, layerEff, effectiveAt) {
  if (!layerEff || !layerEff.assetIdentityKey) {
    throw new BadRequestError('cost layer effect requires assetIdentityKey.');
  }
  let col = null;
  try {
    col = txApp.findCollectionByNameOrId('zar_accounting_cost_basis');
  } catch (_) {
    col = null;
  }
  if (!col) {
    throw new BadRequestError(
      'zar_accounting_cost_basis collection missing; run migration 1793604714.',
    );
  }
  if (layerEff.create) {
    const lid = $security.randomStringWithAlphabet(
      15,
      'abcdefghijklmnopqrstuvwxyz0123456789',
    );
    const rec = new Record(col);
    rec.set('id', lid);
    rec.set('workspace', workspaceId);
    rec.set('assetIdentityKey', layerEff.assetIdentityKey);
    const data = Object.assign({}, layerEff.data || {});
    data.acquisitionEventId = data.acquisitionEventId || eventId;
    data.effectiveAt = data.effectiveAt || effectiveAt;
    data.workspaceId = workspaceId;
    rec.set('data', data);
    rec.set('revision', 1);
    txApp.save(rec);
    return;
  }
  let target = null;
  if (layerEff.layerId) {
    try {
      target = txApp.findRecordById('zar_accounting_cost_basis', layerEff.layerId);
    } catch (_) {
      target = null;
    }
  }
  if (!target || target.get('workspace') !== workspaceId) {
    throw new BadRequestError('cost layer not found for update.');
  }
  const data = zarAccountingPlainData(target.get('data'));
  Object.assign(data, layerEff.data || {});
  if (layerEff.data && layerEff.data.lastDisposalEventId === null) {
    data.lastDisposalEventId = eventId;
  }
  if (layerEff.data && layerEff.data.lastAcquisitionEventId === null) {
    data.lastAcquisitionEventId = eventId;
  }
  target.set('data', data);
  const rev = Number(target.get('revision') || 1);
  target.set('revision', rev + 1);
  txApp.save(target);
}

function zarAccountingApplyObligationDelta(txApp, workspaceId, eventId, obl, effectiveAt) {
  const col = txApp.findCollectionByNameOrId('zar_accounting_obligations');
  const at =
    typeof effectiveAt === 'string' && effectiveAt.length >= 10
      ? effectiveAt
      : null;
  if (!at) {
    throw new BadRequestError('effectiveAt required for obligation effects.');
  }
  if (obl.quantityDelta) {
    let target = null;
    if (obl.obligationId) {
      try {
        target = txApp.findRecordById('zar_accounting_obligations', obl.obligationId);
      } catch (_) {
        target = null;
      }
      if (!target || target.get('workspace') !== workspaceId) {
        throw new BadRequestError('obligation not found for collection.');
      }
    } else {
      const listed = zarAccountingListObligationsForPerson(
        txApp,
        workspaceId,
        obl.personId,
      );
      for (const item of listed) {
        const data = item.data;
        if (
          data.direction === obl.direction &&
          data.assetIdentityKey === obl.assetIdentityKey &&
          !zarAcctMath.zarAcctIsZeroDecimal(data.remainingQuantity || '0')
        ) {
          target = item.row;
          break;
        }
      }
    }
    if (!target) {
      throw new BadRequestError('obligation not found for collection.');
    }
    const data = zarAccountingPlainData(target.get('data'));
    const beforeRaw = String(data.remainingQuantity || '0');
    const deltaRaw = String(obl.quantityDelta);
    const isNeg = deltaRaw.startsWith('-');
    const deltaAbsRaw = isNeg ? deltaRaw.slice(1) : deltaRaw;
    // Metal / manufactured quantities are exact decimals; TOMAN stays integer.
    const useDecimal =
      beforeRaw.indexOf('.') !== -1 || String(deltaAbsRaw).indexOf('.') !== -1;
    let before;
    let deltaAbs;
    let rem;
    if (useDecimal) {
      before = beforeRaw;
      deltaAbs = zarAcctMath.zarAcctRequirePositiveDecimal(
        deltaAbsRaw,
        'quantityDelta',
      );
      rem = isNeg
        ? zarAcctMath.zarAcctSubDecimal(before, deltaAbs)
        : zarAcctMath.zarAcctAddDecimal(before, deltaAbs);
    } else {
      before = zarAcctMath.zarAcctNormalizeIntString(beforeRaw, 'remaining');
      deltaAbs = zarAcctMath.zarAcctNormalizeIntString(
        deltaAbsRaw,
        'quantityDelta',
      );
      rem = isNeg
        ? zarAcctMath.zarAcctSubIntString(before, deltaAbs)
        : zarAcctMath.zarAcctAddIntString(before, deltaAbs);
    }
    const originalCap = String(data.originalQuantity || '');
    if (
      originalCap &&
      originalCap.indexOf('.') === -1 &&
      String(rem).indexOf('.') === -1 &&
      zarAcctMath.zarAcctCmpIntString(
        zarAcctMath.zarAcctNormalizeIntString(rem, 'remaining'),
        zarAcctMath.zarAcctNormalizeIntString(originalCap, 'originalQuantity'),
      ) > 0
    ) {
      throw new BadRequestError('obligation restore exceeds original allocation.');
    }
    data.remainingQuantity = rem;
    data.lastEventId = eventId;
    if (obl.allocatedConsiderationToman != null) {
      data.allocatedConsiderationToman = zarAcctMath.zarAcctNormalizeIntString(
        obl.allocatedConsiderationToman,
        'allocatedConsiderationToman',
      );
    }
    target.set('data', data);
    const rev = Number(target.get('revision') || 1);
    target.set('revision', rev + 1);
    txApp.save(target);

    // Immutable fulfilment history
    try {
      const fcol = txApp.findCollectionByNameOrId('zar_accounting_fulfilments');
      const fid = $security.randomStringWithAlphabet(
        15,
        'abcdefghijklmnopqrstuvwxyz0123456789',
      );
      const frec = new Record(fcol);
      frec.set('id', fid);
      frec.set('workspace', workspaceId);
      frec.set('data', {
        obligationId: target.id,
        eventId: eventId,
        quantity: deltaAbs,
        before: before,
        after: rem,
        at: at,
      });
      frec.set('revision', 1);
      txApp.save(frec);
    } catch (fulErr) {
      // Collection may be absent on older lab DBs — still fail closed in P2.2.
      throw new BadRequestError('fulfilment persistence failed.');
    }
    return;
  }
  const oid = $security.randomStringWithAlphabet(
    15,
    'abcdefghijklmnopqrstuvwxyz0123456789',
  );
  const rec = new Record(col);
  rec.set('id', oid);
  rec.set('workspace', workspaceId);
  const oblData = {
    eventId: eventId,
    personId: obl.personId,
    direction: obl.direction,
    assetIdentityKey: obl.assetIdentityKey,
    openedQuantity: obl.quantity,
    remainingQuantity: obl.quantity,
    openedAt: at,
    economicKind: obl.economicKind || 'executoryTrade',
    linkedTradeId: obl.linkedTradeId || null,
    totalConsiderationToman: obl.totalConsiderationToman || null,
    totalAssetQuantity: obl.totalAssetQuantity || null,
  };
  if (obl.unitLabel) {
    oblData.unitLabel = String(obl.unitLabel);
  }
  if (obl.intendedCashboxId) {
    oblData.intendedCashboxId = String(obl.intendedCashboxId);
  }
  if (obl.pricingSnapshotId) {
    oblData.pricingSnapshotId = String(obl.pricingSnapshotId);
  }
  if (obl.tx14Version) {
    oblData.tx14Version = String(obl.tx14Version);
  }
  rec.set('data', oblData);
  rec.set('revision', 1);
  txApp.save(rec);
  const fulfilled = obl.immediateFulfilment
    ? zarAcctMath.zarAcctNormalizeIntString(obl.immediateFulfilment, 'immediateFulfilment')
    : '0';
  if (fulfilled === '0') return;
  const rem = zarAcctMath.zarAcctSubIntString(String(obl.quantity), fulfilled);
  const created = zarAccountingPlainData(rec.get('data'));
  created.remainingQuantity = rem;
  created.lastEventId = eventId;
  rec.set('data', created);
  txApp.save(rec);
  const fcol = txApp.findCollectionByNameOrId('zar_accounting_fulfilments');
  const fid = $security.randomStringWithAlphabet(
    15,
    'abcdefghijklmnopqrstuvwxyz0123456789',
  );
  const frec = new Record(fcol);
  frec.set('id', fid);
  frec.set('workspace', workspaceId);
  frec.set('data', {
    obligationId: oid,
    eventId: eventId,
    quantity: fulfilled,
    before: String(obl.quantity),
    after: rem,
    at: at,
  });
  frec.set('revision', 1);
  txApp.save(frec);
}

function zarAccountingAttachTx14Booking(
  app,
  workspaceId,
  economicType,
  payload,
  eventId,
  effects,
) {
  if (String(economicType) !== 'delivery') return;
  if (!zarAcctTx14.zarTx14Enabled(app)) return;
  const journals = effects.journals || [];
  let memo = '';
  const lines = [];
  for (let i = 0; i < journals.length; i++) {
    const journal = journals[i] || {};
    if (journal.memo) memo = String(journal.memo);
    const journalLines = journal.lines || [];
    for (let j = 0; j < journalLines.length; j++) lines.push(journalLines[j]);
  }
  if (String(memo).indexOf('tx14:1') < 0) return;
  const obligationId = String(payload.obligationId || '').trim();
  if (!obligationId) {
    throw new BadRequestError('TX-14 booking requires obligationId.');
  }
  const obl = app.findRecordById('zar_accounting_obligations', obligationId);
  if (String(obl.get('workspace') || '') !== String(workspaceId)) {
    throw new BadRequestError('TX-14 booking obligation is outside workspace.');
  }
  const odata = zarAccountingPlainData(obl.get('data'));
  const snapshotId = String(odata.pricingSnapshotId || '').trim();
  const identityKey = String(odata.assetIdentityKey || '').trim();
  if (!snapshotId || !identityKey) {
    throw new BadRequestError('TX-14 booking lineage is incomplete.');
  }
  let goods = '0';
  let wage = '0';
  let agreed = '0';
  for (let i = 0; i < lines.length; i++) {
    const line = zarAccountingIsObject(lines[i]) ? lines[i] : {};
    const accountId = String(line.accountId || '');
    const role = String(line.accountRole || '');
    const credit = String(line.creditToman || '0');
    const debit = String(line.debitToman || '0');
    if (accountId === 'acct-4100' || role === 'revenue_sales') {
      goods = zarAcctMath.zarAcctAddIntString(goods, credit);
    }
    if (accountId === 'acct-4500' || role === 'revenue_wage') {
      wage = zarAcctMath.zarAcctAddIntString(wage, credit);
    }
    if (role === 'ar_control') {
      agreed = zarAcctMath.zarAcctAddIntString(agreed, debit);
    }
  }
  payload.tx14Booking = {
    version: 'tx14-dev-v1',
    eventId: String(eventId),
    obligationId: obligationId,
    pricingSnapshotId: snapshotId,
    identityKey: identityKey,
    goodsNetToman: goods,
    labourToman: wage,
    agreedConsiderationToman: agreed,
  };
}

function post(e) {
  const app = e.app;
  if (!zarAccountingFoundationEnabled(app)) {
    throw new ForbiddenError('accounting foundation route disabled.');
  }

  const auth = e.auth;
  if (!auth || !auth.id) {
    throw new UnauthorizedError('authentication required.');
  }

  const body = e.requestInfo().body || {};
  // Never trust client-authored journals / fingerprints / policy snapshots.
  if (body.journals || (body.payload && body.payload.journals)) {
    throw new BadRequestError('client journals are not accepted; send economic command only.');
  }

  const workspaceId = body.workspaceId;
  const idempotencyKey = body.idempotencyKey;
  const economicType = body.economicType;
  const effectiveAt = body.effectiveAt;
  const payload = Object.assign({}, body.payload || {});
  delete payload.journals;
  delete payload.clientFingerprint;
  delete payload.expectedCogsToman;
  delete payload.tx14Booking;

  if (!workspaceId || !idempotencyKey || !economicType || !effectiveAt) {
    throw new BadRequestError(
      'workspaceId, idempotencyKey, economicType, effectiveAt required.',
    );
  }

  zarAccountingAssertMember(app, workspaceId, auth.id);

  const envelope = {
    schemaVersion: 'acct-cmd-v1',
    workspaceId: String(workspaceId).trim(),
    economicType: String(economicType),
    effectiveAt: String(effectiveAt),
    payload: payload,
  };
  const fingerprint = zarAccountingFingerprint(envelope);

  // Idempotency first — replay of committed receipt is allowed even if period later locks.
  const existing = zarAccountingFindByIdempotency(app, workspaceId, idempotencyKey);
  if (existing) {
    const priorFp =
      existing.get('payloadFingerprint') ||
      zarAccountingPlainData(existing.get('data')).payloadFingerprint;
    if (priorFp !== fingerprint) {
      throw new BadRequestError('idempotency key reused with different payload.');
    }
    const storedReplay = zarAccountingPlainData(existing.get('data'));
    if (
      zarAcctTx16.zarTx16IsType(String(economicType)) ||
      zarAcctTx16.zarTx16IsType(String(storedReplay.economicType || '')) ||
      zarAcctTx16.zarTx16LooksLikeConversion(storedReplay) ||
      zarAcctTx16.zarTx16LooksLikeConversion({ payload: payload })
    ) {
      if (String(storedReplay.economicType || '') !== String(economicType)) {
        throw new BadRequestError('stored conversion classification mismatch.');
      }
      zarAcctTx16.zarTx16RequirePersistedConversionIntegrity(
        app,
        workspaceId,
        { row: existing, data: storedReplay },
        zarAccountingTx16Helpers(),
      );
    }
    if (
      String(storedReplay.economicType || '') === 'collection' ||
      zarAcctTx16.zarTx16IsType(String(storedReplay.economicType || '')) ||
      zarAcctTx16.zarTx16IsArAllocationType(
        String(storedReplay.economicType || ''),
      )
    ) {
      zarAcctTx16.zarTx16AssertSnapshotIntegrity(
        app,
        workspaceId,
        zarAccountingTx16Helpers(),
      );
    }
    return e.json(200, {
      replayed: true,
      eventId: existing.id,
      workspaceId: String(workspaceId).trim(),
      idempotencyKey: String(idempotencyKey).trim(),
      payloadFingerprint: fingerprint,
    });
  }

  const eventId = $security.randomStringWithAlphabet(
    15,
    'abcdefghijklmnopqrstuvwxyz0123456789',
  );
  // Fault injection: server lab gate required; header alone is never enough.
  const debugFail = zarAccountingTestInjectAuthorized(e, app, payload);

  try {
    app.runInTransaction((txApp) => {
      // Authoritative gates INSIDE the write transaction (P3-B).
      zarAccountingAssertPeriodOpen(txApp, workspaceId, effectiveAt);
      zarAccountingValidateRefs(txApp, workspaceId, economicType, payload);
      zarAccountingEnsureLabPolicy(txApp, workspaceId);
      const policyVersion = zarAccountingResolvePolicyVersion(txApp, workspaceId);

      zarAccountingAssertJewelryExpectedSidCogsBeforeEffects(
        txApp,
        workspaceId,
        economicType,
        payload,
        body.expectedCogsToman,
      );

      // Build effects inside the transaction so collection limits see fresh state.
      const effects = zarAccountingBuildEffects(
        txApp,
        workspaceId,
        economicType,
        payload,
        effectiveAt,
      );
      zarAccountingAssertExpectedNativeFxSaleCogs(
        txApp,
        workspaceId,
        economicType,
        payload,
        effects,
        body.expectedCogsToman,
      );
      for (const journal of effects.journals) {
        zarAccountingAssertBalanced(journal.lines);
      }
      zarAccountingAttachTx14Booking(
        txApp,
        workspaceId,
        economicType,
        payload,
        eventId,
        effects,
      );

      const events = txApp.findCollectionByNameOrId('zar_accounting_events');
      const event = new Record(events);
      event.set('id', eventId);
      event.set('workspace', workspaceId);
      event.set('idempotencyKey', idempotencyKey);
      event.set('payloadFingerprint', fingerprint);
      event.set('data', {
        economicType: economicType,
        effectiveAt: effectiveAt,
        createdAt: new Date().toISOString(),
        actorId: auth.id,
        payload: payload,
        engineVersion: 'acct-engine-p3a',
        policyVersion: policyVersion,
      });
      event.set('revision', 1);
      txApp.save(event);

      const journalsCol = txApp.findCollectionByNameOrId('zar_accounting_journals');
      for (const journal of effects.journals) {
        const jid = $security.randomStringWithAlphabet(
          15,
          'abcdefghijklmnopqrstuvwxyz0123456789',
        );
        const rec = new Record(journalsCol);
        rec.set('id', jid);
        rec.set('workspace', workspaceId);
        rec.set('data', {
          eventId: eventId,
          documentNumber: journal.documentNumberPrefix + '-' + eventId,
          effectiveAt: effectiveAt,
          createdAt: new Date().toISOString(),
          status: 'posted',
          policyVersion: policyVersion,
          engineVersion: 'acct-engine-p3a',
          actorId: auth.id,
          reversesJournalId: journal.reversesJournalId || null,
          memo: journal.memo || null,
          lines: journal.lines,
        });
        rec.set('revision', 1);
        txApp.save(rec);
      }

      if (debugFail) {
        throw new BadRequestError('injected failure after journal');
      }

      const movesCol = txApp.findCollectionByNameOrId('zar_accounting_movements');
      for (const m of effects.movements) {
        const mid = $security.randomStringWithAlphabet(
          15,
          'abcdefghijklmnopqrstuvwxyz0123456789',
        );
        const rec = new Record(movesCol);
        rec.set('id', mid);
        rec.set('workspace', workspaceId);
        rec.set('data', Object.assign({ eventId: eventId, effectiveAt: effectiveAt }, m));
        rec.set('revision', 1);
        txApp.save(rec);
      }

      for (const obl of effects.obligations || []) {
        zarAccountingApplyObligationDelta(
          txApp,
          workspaceId,
          eventId,
          obl,
          effectiveAt,
        );
      }

      for (const layerEff of effects.costLayers || []) {
        zarAccountingApplyCostLayer(
          txApp,
          workspaceId,
          eventId,
          layerEff,
          effectiveAt,
        );
      }

      const receipts = txApp.findCollectionByNameOrId('zar_accounting_receipts');
      const rid = $security.randomStringWithAlphabet(
        15,
        'abcdefghijklmnopqrstuvwxyz0123456789',
      );
      const receipt = new Record(receipts);
      receipt.set('id', rid);
      receipt.set('workspace', workspaceId);
      receipt.set('data', {
        eventId: eventId,
        idempotencyKey: idempotencyKey,
        payloadFingerprint: fingerprint,
        replayed: false,
      });
      receipt.set('revision', 1);
      txApp.save(receipt);
      zarAcctTx16.zarTx16AssertSnapshotIntegrity(
        txApp,
        workspaceId,
        zarAccountingTx16Helpers(),
      );
    });
  } catch (err) {
    // Concurrent insert / unique race / retry after commit: resolve via key lookup.
    try {
      const prior = zarAccountingFindByIdempotency(app, workspaceId, idempotencyKey);
      if (prior) {
        const priorFp =
          prior.get('payloadFingerprint') ||
          zarAccountingPlainData(prior.get('data')).payloadFingerprint;
        if (priorFp === fingerprint) {
          const storedRace = zarAccountingPlainData(prior.get('data'));
          if (
            zarAcctTx16.zarTx16IsType(String(economicType)) ||
            zarAcctTx16.zarTx16IsType(String(storedRace.economicType || '')) ||
            zarAcctTx16.zarTx16LooksLikeConversion(storedRace) ||
            zarAcctTx16.zarTx16LooksLikeConversion({ payload: payload })
          ) {
            if (String(storedRace.economicType || '') !== String(economicType)) {
              throw new BadRequestError('stored conversion classification mismatch.');
            }
            zarAcctTx16.zarTx16RequirePersistedConversionIntegrity(
              app,
              workspaceId,
              { row: prior, data: storedRace },
              zarAccountingTx16Helpers(),
            );
          }
          if (
            String(storedRace.economicType || '') === 'collection' ||
            zarAcctTx16.zarTx16IsType(String(storedRace.economicType || '')) ||
            zarAcctTx16.zarTx16IsArAllocationType(
              String(storedRace.economicType || ''),
            )
          ) {
            zarAcctTx16.zarTx16AssertSnapshotIntegrity(
              app,
              workspaceId,
              zarAccountingTx16Helpers(),
            );
          }
          return e.json(200, {
            replayed: true,
            eventId: prior.id,
            workspaceId: String(workspaceId).trim(),
            idempotencyKey: String(idempotencyKey).trim(),
            payloadFingerprint: fingerprint,
          });
        }
        throw new BadRequestError('idempotency key reused with different payload.');
      }
    } catch (lookupErr) {
      if (lookupErr instanceof BadRequestError) {
        throw lookupErr;
      }
    }
    throw err;
  }

  return e.json(200, {
    replayed: false,
    eventId: eventId,
    workspaceId: String(workspaceId).trim(),
    idempotencyKey: String(idempotencyKey).trim(),
    payloadFingerprint: fingerprint,
  });
}

/// Dart default CoA account ids (must stay aligned with zar_default_coa.dart).
function zarAccountingRoleToAccountId(role) {
  const r = String(role || '').trim();
  if (!r) return null;
  if (r.indexOf('cashbox:') === 0) {
    return 'acct-cashbox-' + r.substring('cashbox:'.length);
  }
  if (r.indexOf('bank:') === 0) {
    return 'acct-bank-' + r.substring('bank:'.length);
  }
  const map = {
    cash_control: 'acct-1100',
    inventory_fx: 'acct-1300',
    inventory_gold: 'acct-1400',
    inventory_silver: 'acct-1410',
    inventory_coin: 'acct-1420',
    inventory_jewelry: 'acct-1430',
    revenue_jewelry: 'acct-4600',
    revenue_wage: 'acct-4500',
    ar_control: 'acct-1500',
    supplier_advances: 'acct-1600',
    ap_control: 'acct-2100',
    customer_advances: 'acct-2200',
    customer_deposits: 'acct-2300',
    capital: 'acct-3100',
    drawings: 'acct-3200',
    retained_earnings: 'acct-3300',
    opening_equity: 'acct-3400',
    revenue_sales: 'acct-4100',
    sales_returns: 'acct-4190',
    cogs: 'acct-5000',
    expense_operating: 'acct-6100',
    bank_control: 'acct-1200',
    funds_in_transit: 'acct-1250',
    pos_clearing: 'acct-1260',
    notes_receivable: 'acct-1510',
    notes_payable: 'acct-2400',
    merchant_fee_expense: 'acct-6110',
  };
  return map[r] || null;
}

function zarAccountingNormalizeJournalData(data) {
  const plain = zarAccountingPlainData(data);
  const linesIn = Array.isArray(plain.lines) ? plain.lines : [];
  const lines = [];
  for (let i = 0; i < linesIn.length; i++) {
    const line = zarAccountingIsObject(linesIn[i]) ? linesIn[i] : {};
    const role = line.accountRole || line.account_role || null;
    let accountId = line.accountId || line.account_id || null;
    if (!accountId && role) {
      accountId = zarAccountingRoleToAccountId(role);
    }
    if (!accountId) {
      throw new BadRequestError(
        'journal line missing resolvable account identity (accountId/accountRole).',
      );
    }
    if (
      line.debitToman === undefined ||
      line.debitToman === null ||
      line.creditToman === undefined ||
      line.creditToman === null
    ) {
      throw new BadRequestError('journal line missing debitToman/creditToman.');
    }
    lines.push(
      Object.assign({}, line, {
        accountId: String(accountId),
        accountRole: role || undefined,
        debitToman: String(line.debitToman),
        creditToman: String(line.creditToman),
      }),
    );
  }
  plain.lines = lines;
  return plain;
}

const ZAR_ACCOUNTING_SNAPSHOT_PAGE = 500;
const ZAR_ACCOUNTING_SNAPSHOT_MAX = 20000;

function zarAccountingListCollection(app, name, workspaceId) {
  const col = app.findCollectionByNameOrId(name);
  if (!col) {
    return { rows: [], truncated: false, total: 0 };
  }
  const out = [];
  let offset = 0;
  let truncated = false;
  while (offset < ZAR_ACCOUNTING_SNAPSHOT_MAX) {
    const rows = app.findRecordsByFilter(
      name,
      'workspace = {:ws}',
      '-created',
      ZAR_ACCOUNTING_SNAPSHOT_PAGE,
      offset,
      { ws: workspaceId },
    );
    const batch = rows || [];
    for (const rec of batch) {
      let data = zarAccountingPlainData(rec.get('data'));
      if (name === 'zar_accounting_journals') {
        data = zarAccountingNormalizeJournalData(data);
      }
      out.push({
        id: rec.id,
        workspace: workspaceId,
        idempotencyKey: rec.get('idempotencyKey') || null,
        payloadFingerprint: rec.get('payloadFingerprint') || null,
        revision: rec.get('revision') || 1,
        assetIdentityKey: rec.get('assetIdentityKey') || null,
        created: rec.get('created') || null,
        updated: rec.get('updated') || null,
        data: data,
      });
    }
    if (batch.length < ZAR_ACCOUNTING_SNAPSHOT_PAGE) {
      break;
    }
    offset += ZAR_ACCOUNTING_SNAPSHOT_PAGE;
    if (offset >= ZAR_ACCOUNTING_SNAPSHOT_MAX) {
      truncated = true;
      break;
    }
  }
  return { rows: out, truncated: truncated, total: out.length };
}

function zarAccountingListPeriods(app, workspaceId) {
  // zar_periods is a domain collection; sorting by `-created` can throw on
  // some lab/prod schemas and was previously swallowed into periods:[].
  // Prefer `-id`, then unsorted, before giving up.
  try {
    return zarAccountingListCollectionSorted(
      app,
      'zar_periods',
      workspaceId,
      '-id',
    );
  } catch (_) {
    try {
      return zarAccountingListCollectionSorted(app, 'zar_periods', workspaceId, '');
    } catch (__) {
      return { rows: [], truncated: false, total: 0 };
    }
  }
}

function zarAccountingListCollectionSorted(app, name, workspaceId, sort) {
  const col = app.findCollectionByNameOrId(name);
  if (!col) {
    return { rows: [], truncated: false, total: 0 };
  }
  const out = [];
  let offset = 0;
  let truncated = false;
  const sortArg = sort == null ? '-created' : sort;
  while (offset < ZAR_ACCOUNTING_SNAPSHOT_MAX) {
    const rows = app.findRecordsByFilter(
      name,
      'workspace = {:ws}',
      sortArg,
      ZAR_ACCOUNTING_SNAPSHOT_PAGE,
      offset,
      { ws: workspaceId },
    );
    const batch = rows || [];
    for (const rec of batch) {
      let data = zarAccountingPlainData(rec.get('data'));
      if (name === 'zar_accounting_journals') {
        data = zarAccountingNormalizeJournalData(data);
      }
      out.push({
        id: rec.id,
        workspace: workspaceId,
        idempotencyKey: rec.get('idempotencyKey') || null,
        payloadFingerprint: rec.get('payloadFingerprint') || null,
        revision: rec.get('revision') || 1,
        assetIdentityKey: rec.get('assetIdentityKey') || null,
        created: rec.get('created') || null,
        updated: rec.get('updated') || null,
        data: data,
      });
    }
    if (batch.length < ZAR_ACCOUNTING_SNAPSHOT_PAGE) {
      break;
    }
    offset += ZAR_ACCOUNTING_SNAPSHOT_PAGE;
    if (offset >= ZAR_ACCOUNTING_SNAPSHOT_MAX) {
      truncated = true;
      break;
    }
  }
  return { rows: out, truncated: truncated, total: out.length };
}

/// Authoritative accounting pull for second-device / post-drain hydrate.
function snapshot(e) {
  const app = e.app;
  if (!zarAccountingFoundationEnabled(app)) {
    throw new ForbiddenError('accounting foundation route disabled.');
  }
  const auth = e.auth;
  if (!auth || !auth.id) {
    throw new UnauthorizedError('authentication required.');
  }
  const q = e.requestInfo().query || {};
  const body = e.requestInfo().body || {};
  const workspaceId = String(q.workspaceId || body.workspaceId || '').trim();
  if (!workspaceId) {
    throw new BadRequestError('workspaceId required.');
  }
  zarAccountingAssertMember(app, workspaceId, auth.id);

  const events = zarAccountingListCollection(app, 'zar_accounting_events', workspaceId);
  const journals = zarAccountingListCollection(
    app,
    'zar_accounting_journals',
    workspaceId,
  );
  const movements = zarAccountingListCollection(
    app,
    'zar_accounting_movements',
    workspaceId,
  );
  const obligations = zarAccountingListCollection(
    app,
    'zar_accounting_obligations',
    workspaceId,
  );
  const fulfilments = zarAccountingListCollection(
    app,
    'zar_accounting_fulfilments',
    workspaceId,
  );
  const costBasis = zarAccountingListCollection(
    app,
    'zar_accounting_cost_basis',
    workspaceId,
  );
  const receipts = zarAccountingListCollection(
    app,
    'zar_accounting_receipts',
    workspaceId,
  );
  const accounts = zarAccountingListCollection(
    app,
    'zar_accounting_accounts',
    workspaceId,
  );
  const policies = zarAccountingListCollection(
    app,
    'zar_accounting_policies',
    workspaceId,
  );
  const audits = zarAccountingListCollection(
    app,
    'zar_accounting_audits',
    workspaceId,
  );
  const periods = zarAccountingListPeriods(app, workspaceId);
  const stocktakeObservations = zarAcctTx15.zarTx15List(app, workspaceId);
  zarAcctTx16.zarTx16AssertSnapshotIntegrity(
    app,
    workspaceId,
    zarAccountingTx16Helpers(),
  );

  const truncated =
    events.truncated ||
    journals.truncated ||
    movements.truncated ||
    obligations.truncated ||
    fulfilments.truncated ||
    costBasis.truncated ||
    receipts.truncated ||
    accounts.truncated ||
    policies.truncated ||
    audits.truncated ||
    periods.truncated ||
    stocktakeObservations.truncated;

  if (truncated) {
    throw new BadRequestError(
      'accounting snapshot truncated; refuse incomplete pull.',
    );
  }

  // Also echo replay identity fields used by client ack validation.
  return e.json(200, {
    workspaceId: workspaceId,
    complete: true,
    truncated: false,
    counts: {
      events: events.total,
      journals: journals.total,
      movements: movements.total,
      obligations: obligations.total,
      fulfilments: fulfilments.total,
      costBasis: costBasis.total,
      receipts: receipts.total,
      accounts: accounts.total,
      policies: policies.total,
      audits: audits.total,
      periods: periods.total,
      stocktakeObservations: stocktakeObservations.total,
    },
    events: events.rows,
    journals: journals.rows,
    movements: movements.rows,
    obligations: obligations.rows,
    fulfilments: fulfilments.rows,
    costBasis: costBasis.rows,
    receipts: receipts.rows,
    accounts: accounts.rows,
    policies: policies.rows,
    audits: audits.rows,
    periods: periods.rows,
    stocktakeObservations: stocktakeObservations.rows,
  });
}

/// Lab-only synthetic corruption for disposable integrity tests.
/// Never a repair path. Requires zar_accounting_test_inject.enabled.
function injectCorruption(e) {
  const auth = e.auth;
  if (!auth || !auth.id) {
    throw new UnauthorizedError('authentication required.');
  }
  if (!zarAccountingTestInjectLabGate(e.app)) {
    throw new ForbiddenError('corruption injection is disabled outside the disposable lab gate.');
  }
  const body = e.requestInfo().body || {};
  const workspaceId = String(body.workspaceId || '').trim();
  if (!workspaceId) throw new BadRequestError('workspaceId required.');
  zarAccountingAssertMember(e.app, workspaceId, auth.id);
  const kind = String(body.kind || '').trim();
  if (kind === 'costLayer') {
    const assetKey = String(body.assetIdentityKey || '').trim();
    if (!assetKey) throw new BadRequestError('assetIdentityKey required.');
    const layer = zarAccountingFindCostLayer(e.app, workspaceId, assetKey);
    if (!layer || !layer.row) throw new BadRequestError('cost layer not found.');
    const data = zarAccountingPlainData(layer.row.get('data'));
    if (body.remainingQuantity !== undefined && body.remainingQuantity !== null) {
      data.remainingQuantity = String(body.remainingQuantity);
    }
    if (body.clearCarryingCost === true) {
      delete data.carryingCostToman;
    } else if (body.carryingCostToman !== undefined && body.carryingCostToman !== null) {
      data.carryingCostToman = String(body.carryingCostToman);
    }
    layer.row.set('data', data);
    const rev = Number(layer.row.get('revision') || 1);
    layer.row.set('revision', rev + 1);
    e.app.save(layer.row);
    return e.json(200, { injected: true, kind: kind, id: layer.row.id });
  }
  if (kind === 'fulfilment') {
    const fulfilmentId = String(body.fulfilmentId || '').trim();
    if (!fulfilmentId) throw new BadRequestError('fulfilmentId required.');
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_fulfilments', fulfilmentId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('fulfilment not found in workspace.');
    }
    const data = zarAccountingPlainData(row.get('data'));
    if (body.quantity !== undefined && body.quantity !== null && body.quantity !== '') {
      data.quantity = String(body.quantity);
    }
    if (body.eventId !== undefined && body.eventId !== null && body.eventId !== '') {
      data.eventId = String(body.eventId);
    }
    if (body.at !== undefined && body.at !== null && body.at !== '') {
      data.at = String(body.at);
    }
    if (body.before !== undefined && body.before !== null && body.before !== '') {
      data.before = String(body.before);
    }
    if (body.after !== undefined && body.after !== null && body.after !== '') {
      data.after = String(body.after);
    }
    if (body.workspaceId !== undefined) {
      if (body.workspaceId === null || body.workspaceId === '') {
        delete data.workspaceId;
      } else {
        data.workspaceId = String(body.workspaceId);
      }
    }
    if (
      data.quantity === undefined ||
      data.quantity === null ||
      data.quantity === ''
    ) {
      throw new BadRequestError('fulfilment quantity missing after injection.');
    }
    row.set('data', data);
    const rev = Number(row.get('revision') || 1);
    row.set('revision', rev + 1);
    e.app.save(row);
    return e.json(200, { injected: true, kind: kind, id: row.id });
  }
  if (kind === 'obligation') {
    const obligationId = String(body.obligationId || '').trim();
    if (!obligationId) throw new BadRequestError('obligationId required.');
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_obligations', obligationId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('obligation not found in workspace.');
    }
    const data = zarAccountingPlainData(row.get('data'));
    const hasRemaining =
      body.remainingQuantity !== undefined &&
      body.remainingQuantity !== null &&
      body.remainingQuantity !== '';
    const hasOpened =
      body.openedQuantity !== undefined &&
      body.openedQuantity !== null &&
      body.openedQuantity !== '';
    if (!hasRemaining && !hasOpened) {
      throw new BadRequestError('remainingQuantity or openedQuantity required.');
    }
    if (hasRemaining) {
      data.remainingQuantity = String(body.remainingQuantity);
    }
    if (hasOpened) {
      data.openedQuantity = String(body.openedQuantity);
    }
    row.set('data', data);
    const rev = Number(row.get('revision') || 1);
    row.set('revision', rev + 1);
    e.app.save(row);
    return e.json(200, { injected: true, kind: kind, id: row.id });
  }
  if (kind === 'jewelryMappingConflict') {
    const marker = e.app.dataDir() + '/zar_accounting_test_jewelry_mapping_conflict';
    $os.writeFile(marker, '1', 420);
    return e.json(200, { injected: true, kind: kind });
  }
  if (
    kind === 'jewelryIncompatibleInventoryAccount' ||
    kind === 'jewelryIncompatibleRevenueAccount'
  ) {
    const inventory = kind === 'jewelryIncompatibleInventoryAccount';
    zarAccountingSaveJewelryAccount(e.app, workspaceId, {
      accountId: inventory ? 'acct-1430' : 'acct-4600',
      workspaceId: workspaceId,
      code: inventory ? '1430' : '4600',
      name: inventory ? 'موجودی جعلی' : 'فروش طلای جعلی',
      accountType: inventory ? 'asset' : 'revenue',
      normalBalance: inventory ? 'debit' : 'credit',
      parentAccountId: inventory ? 'acct-1000' : 'acct-4000',
      controlAccount: false,
      systemRole: inventory ? 'inventory_jewelry' : 'revenue_jewelry',
      postingAllowed: true,
      active: true,
    });
    return e.json(200, { injected: true, kind: kind });
  }
  if (kind === 'jewelryAlternateCompatibleOccupiedRevenue') {
    zarAccountingSaveJewelryAccount(e.app, workspaceId, {
      accountId: 'acct-4600-alt',
      workspaceId: workspaceId,
      code: '4600',
      name: 'فروش جواهر',
      accountType: 'revenue',
      normalBalance: 'credit',
      parentAccountId: 'acct-4000',
      controlAccount: false,
      systemRole: 'revenue_jewelry',
      postingAllowed: true,
      active: true,
    });
    zarAccountingSaveJewelryAccount(e.app, workspaceId, {
      accountId: 'acct-4600',
      workspaceId: workspaceId,
      code: '4699',
      name: 'حساب اشغال‌شده',
      accountType: 'revenue',
      normalBalance: 'credit',
      parentAccountId: 'acct-4000',
      controlAccount: false,
      systemRole: '',
      postingAllowed: true,
      active: true,
    });
    return e.json(200, { injected: true, kind: kind });
  }
  if (kind === 'historicalJewelryCarryingOnGold') {
    const movements = zarAccountingListCollection(
      e.app,
      'zar_accounting_movements',
      workspaceId,
    ).rows;
    const jewelryEvents = {};
    for (const row of movements) {
      const data = zarAccountingIsObject(row.data) ? row.data : {};
      const key = String(data.assetIdentityKey || '');
      if (key.indexOf('jewelry:') !== 0) continue;
      const eventId = String(data.eventId || '').trim();
      if (eventId) jewelryEvents[eventId] = true;
    }
    const journals = zarAccountingListCollection(
      e.app,
      'zar_accounting_journals',
      workspaceId,
    ).rows;
    let remapped = 0;
    for (const row of journals) {
      const data = zarAccountingPlainData(
        e.app.findRecordById('zar_accounting_journals', row.id).get('data'),
      );
      const eventId = String(data.eventId || '').trim();
      if (!jewelryEvents[eventId]) continue;
      const lines = Array.isArray(data.lines) ? data.lines : [];
      let changed = false;
      for (let i = 0; i < lines.length; i++) {
        const line = zarAccountingIsObject(lines[i]) ? lines[i] : {};
        const role = String(line.accountRole || line.account_role || '');
        const accountId = String(line.accountId || line.account_id || '');
        if (accountId !== 'acct-1430' && role !== 'inventory_jewelry') continue;
        line.accountId = 'acct-1400';
        line.accountRole = 'inventory_gold';
        lines[i] = line;
        changed = true;
      }
      if (!changed) continue;
      data.lines = lines;
      const rec = e.app.findRecordById('zar_accounting_journals', row.id);
      rec.set('data', data);
      e.app.save(rec);
      remapped += 1;
    }
    return e.json(200, {
      injected: true,
      kind: kind,
      remappedJournals: remapped,
    });
  }
  if (kind === 'historicalSilverCarryingOnGold') {
    // Disposable-lab fixture only: remap committed silver 1410 lines onto 1400
    // so the historical combined-control witness can be reconstructed. Record
    // API writes remain hook-denied; this is not a production migration.
    const movements = zarAccountingListCollection(
      e.app,
      'zar_accounting_movements',
      workspaceId,
    ).rows;
    const silverEvents = {};
    for (const row of movements) {
      const data = zarAccountingIsObject(row.data) ? row.data : {};
      const key = String(data.assetIdentityKey || '');
      if (key.indexOf('silver:') !== 0) continue;
      const eventId = String(data.eventId || '').trim();
      if (eventId) silverEvents[eventId] = true;
    }
    const journals = zarAccountingListCollection(
      e.app,
      'zar_accounting_journals',
      workspaceId,
    ).rows;
    let remapped = 0;
    for (const row of journals) {
      const data = zarAccountingPlainData(
        e.app.findRecordById('zar_accounting_journals', row.id).get('data'),
      );
      const eventId = String(data.eventId || '').trim();
      if (!silverEvents[eventId]) continue;
      const lines = Array.isArray(data.lines) ? data.lines : [];
      let changed = false;
      for (let i = 0; i < lines.length; i++) {
        const line = zarAccountingIsObject(lines[i]) ? lines[i] : {};
        const role = String(line.accountRole || line.account_role || '');
        const accountId = String(line.accountId || line.account_id || '');
        if (accountId !== 'acct-1410' && role !== 'inventory_silver') continue;
        line.accountId = 'acct-1400';
        line.accountRole = 'inventory_gold';
        lines[i] = line;
        changed = true;
      }
      if (!changed) continue;
      data.lines = lines;
      const rec = e.app.findRecordById('zar_accounting_journals', row.id);
      rec.set('data', data);
      e.app.save(rec);
      remapped += 1;
    }
    return e.json(200, {
      injected: true,
      kind: kind,
      remappedJournals: remapped,
    });
  }
  if (kind === 'forceTruncatedAccountingHistory') {
    // Disposable-lab witness only: mark authoritative history incomplete
    // without requiring a production-scale 20,000-row fixture.
    const marker = e.app.dataDir() + '/zar_accounting_test_truncate_history';
    try {
      $os.writeFile(marker, '1', 420);
    } catch (_) {
      // Dart lab fixture may already have written the marker.
    }
    if (!zarAccountingForcedHistoryTruncation(e.app)) {
      throw new BadRequestError(
        'truncated-history lab marker was not visible to the hold scan.',
      );
    }
    return e.json(200, { injected: true, kind: kind, truncated: true });
  }
  if (kind === 'tx14ComponentSwap') {
    const journals = zarAccountingListCollection(
      e.app,
      'zar_accounting_journals',
      workspaceId,
    ).rows;
    let swapped = 0;
    for (const row of journals) {
      const rec = e.app.findRecordById('zar_accounting_journals', row.id);
      const data = zarAccountingPlainData(rec.get('data'));
      const lines = Array.isArray(data.lines) ? data.lines : [];
      let goods = null;
      let wage = null;
      for (let i = 0; i < lines.length; i++) {
        const line = zarAccountingIsObject(lines[i]) ? lines[i] : {};
        const accountId = String(line.accountId || line.account_id || '');
        const role = String(line.accountRole || '');
        if (accountId === 'acct-4100' || role === 'revenue_sales') goods = line;
        if (accountId === 'acct-4500' || role === 'revenue_wage') wage = line;
      }
      if (!goods || !wage) continue;
      // Mission corruption witness: move 500,000 from wage into goods while
      // keeping the journal total, AR, and piece quantity unchanged.
      goods.creditToman = '10000000';
      wage.creditToman = '1000000';
      data.lines = lines;
      rec.set('data', data);
      e.app.save(rec);
      swapped += 1;
    }
    if (swapped === 0) {
      throw new BadRequestError('no TX-14 goods/wage journal found to swap.');
    }
    return e.json(200, { injected: true, kind: kind, swapped: swapped });
  }
  if (kind === 'tx14WageDowngradeStripMemo') {
    const journals = zarAccountingListCollection(
      e.app,
      'zar_accounting_journals',
      workspaceId,
    ).rows;
    let swapped = 0;
    for (const row of journals) {
      const rec = e.app.findRecordById('zar_accounting_journals', row.id);
      const data = zarAccountingPlainData(rec.get('data'));
      const lines = Array.isArray(data.lines) ? data.lines : [];
      let goods = null;
      let wage = null;
      for (let i = 0; i < lines.length; i++) {
        const line = zarAccountingIsObject(lines[i]) ? lines[i] : {};
        const accountId = String(line.accountId || line.account_id || '');
        const role = String(line.accountRole || '');
        if (accountId === 'acct-4100' || role === 'revenue_sales') goods = line;
        if (accountId === 'acct-4500' || role === 'revenue_wage') wage = line;
      }
      if (!goods || !wage) continue;
      goods.creditToman = '11000000';
      const kept = [];
      for (let i = 0; i < lines.length; i++) {
        if (lines[i] === wage) continue;
        kept.push(lines[i]);
      }
      data.lines = kept;
      data.memo = 'stripped';
      rec.set('data', data);
      e.app.save(rec);
      swapped += 1;
    }
    if (swapped === 0) {
      throw new BadRequestError('no TX-14 goods/wage journal found to downgrade.');
    }
    return e.json(200, { injected: true, kind: kind, swapped: swapped });
  }
  if (kind === 'tx14StripReturnMemo') {
    const journals = zarAccountingListCollection(
      e.app,
      'zar_accounting_journals',
      workspaceId,
    ).rows;
    let stripped = 0;
    for (const row of journals) {
      const rec = e.app.findRecordById('zar_accounting_journals', row.id);
      const data = zarAccountingPlainData(rec.get('data'));
      const memo = String(data.memo || '');
      if (memo.indexOf('returnOf=') < 0) continue;
      data.memo = 'stripped-return';
      rec.set('data', data);
      e.app.save(rec);
      stripped += 1;
    }
    if (stripped === 0) {
      throw new BadRequestError('no return journal memo found to strip.');
    }
    return e.json(200, { injected: true, kind: kind, stripped: stripped });
  }
  if (
    kind === 'tx14StripBookingKeepMemoStripped' ||
    kind === 'tx14BookingEventIdMismatch' ||
    kind === 'tx14BookingObligationIdMismatch'
  ) {
    const events = zarAccountingListCollection(
      e.app,
      'zar_accounting_events',
      workspaceId,
    ).rows;
    let mutated = 0;
    for (const row of events) {
      const rec = e.app.findRecordById('zar_accounting_events', row.id);
      const data = zarAccountingPlainData(rec.get('data'));
      if (String(data.economicType || '') !== 'delivery') continue;
      const payload = zarAccountingIsObject(data.payload)
        ? Object.assign({}, data.payload)
        : {};
      if (!zarAccountingIsObject(payload.tx14Booking)) {
        continue;
      }
      if (kind === 'tx14StripBookingKeepMemoStripped') {
        delete payload.tx14Booking;
      } else {
        const booking = Object.assign({}, payload.tx14Booking);
        if (kind === 'tx14BookingEventIdMismatch') {
          booking.eventId = 'evt-tx14-contradictory';
        } else {
          booking.obligationId = 'tob-tx14-contradictory';
        }
        payload.tx14Booking = booking;
      }
      data.payload = payload;
      rec.set('data', data);
      e.app.save(rec);
      mutated += 1;
    }
    if (kind === 'tx14StripBookingKeepMemoStripped') {
      const journals = zarAccountingListCollection(
        e.app,
        'zar_accounting_journals',
        workspaceId,
      ).rows;
      for (const row of journals) {
        const rec = e.app.findRecordById('zar_accounting_journals', row.id);
        const data = zarAccountingPlainData(rec.get('data'));
        const memo = String(data.memo || '');
        if (memo.indexOf('tx14:1') < 0) continue;
        data.memo = 'stripped';
        rec.set('data', data);
        e.app.save(rec);
      }
    }
    if (mutated === 0) {
      throw new BadRequestError('no TX-14 delivery booking found to mutate.');
    }
    return e.json(200, { injected: true, kind: kind, mutated: mutated });
  }
  if (
    kind === 'tx14StripBookingMemoMissingSnapshot' ||
    kind === 'tx14StripBookingMemoMismatchedSnapshot'
  ) {
    const events = zarAccountingListCollection(
      e.app,
      'zar_accounting_events',
      workspaceId,
    ).rows;
    let mutated = 0;
    for (const row of events) {
      const rec = e.app.findRecordById('zar_accounting_events', row.id);
      const data = zarAccountingPlainData(rec.get('data'));
      if (String(data.economicType || '') !== 'delivery') continue;
      const payload = zarAccountingIsObject(data.payload)
        ? Object.assign({}, data.payload)
        : {};
      if (!zarAccountingIsObject(payload.tx14Booking)) {
        continue;
      }
      delete payload.tx14Booking;
      data.payload = payload;
      rec.set('data', data);
      e.app.save(rec);
      mutated += 1;
    }
    const journals = zarAccountingListCollection(
      e.app,
      'zar_accounting_journals',
      workspaceId,
    ).rows;
    for (const row of journals) {
      const rec = e.app.findRecordById('zar_accounting_journals', row.id);
      const data = zarAccountingPlainData(rec.get('data'));
      const memo = String(data.memo || '');
      if (memo.indexOf('tx14:1') < 0) continue;
      data.memo = 'stripped';
      rec.set('data', data);
      e.app.save(rec);
    }
    if (mutated === 0) {
      throw new BadRequestError('no TX-14 delivery booking found to mutate.');
    }
    const obligations = zarAccountingListCollection(
      e.app,
      'zar_accounting_obligations',
      workspaceId,
    ).rows;
    const snapshotIds = [];
    for (const row of obligations) {
      const rec = e.app.findRecordById('zar_accounting_obligations', row.id);
      const data = zarAccountingPlainData(rec.get('data'));
      if (String(data.tx14Version || '') !== 'tx14-dev-v1') continue;
      if (String(data.direction || '') !== 'deliver') continue;
      const snapshotId = String(data.pricingSnapshotId || '').trim();
      if (snapshotId) snapshotIds.push(snapshotId);
      if (kind === 'tx14StripBookingMemoMismatchedSnapshot') {
        data.pricingSnapshotId = 'snap-tx14-mismatch';
        rec.set('data', data);
        e.app.save(rec);
      }
    }
    if (kind === 'tx14StripBookingMemoMissingSnapshot') {
      let deleted = 0;
      for (let i = 0; i < snapshotIds.length; i++) {
        try {
          const rec = e.app.findRecordById(
            'zar_manufactured_pricing_snapshots',
            snapshotIds[i],
          );
          e.app.delete(rec);
          deleted += 1;
        } catch (_) {}
      }
      if (deleted === 0) {
        throw new BadRequestError('no TX-14 sale snapshot found to delete.');
      }
    } else if (snapshotIds.length === 0) {
      throw new BadRequestError(
        'no TX-14 deliver obligation found to mismatch.',
      );
    }
    return e.json(200, { injected: true, kind: kind, mutated: mutated });
  }
  if (kind === 'eventPayload') {
    const eventId = String(body.eventId || '').trim();
    if (!eventId) throw new BadRequestError('eventId required.');
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_events', eventId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('event not found in workspace.');
    }
    const data = zarAccountingPlainData(row.get('data'));
    const payload = zarAccountingPlainData(data.payload);
    if (body.equivalentToman !== undefined && body.equivalentToman !== null) {
      payload.equivalentToman = String(body.equivalentToman);
    }
    if (body.agreedRateToman !== undefined && body.agreedRateToman !== null) {
      payload.agreedRateToman = String(body.agreedRateToman);
    }
    if (body.quantity !== undefined && body.quantity !== null) {
      payload.quantity = String(body.quantity);
    }
    if (body.originalEventId !== undefined && body.originalEventId !== null) {
      payload.originalEventId = String(body.originalEventId);
    }
    if (body.obligationId !== undefined && body.obligationId !== null) {
      payload.obligationId = String(body.obligationId);
    }
    if (body.agreementEventId !== undefined && body.agreementEventId !== null) {
      payload.agreementEventId = String(body.agreementEventId);
    }
    if (body.personId !== undefined && body.personId !== null) {
      payload.personId = String(body.personId);
    }
    if (body.cashboxId !== undefined && body.cashboxId !== null) {
      payload.cashboxId = String(body.cashboxId);
    }
    if (body.tomanCashAmount !== undefined && body.tomanCashAmount !== null) {
      payload.tomanCashAmount = String(body.tomanCashAmount);
    }
    if (body.confirmed !== undefined) {
      payload.confirmed = body.confirmed;
    }
    if (body.economicType !== undefined && body.economicType !== null) {
      data.economicType = String(body.economicType);
    }
    data.payload = payload;
    if (body.recomputeFingerprint === true) {
      const envelope = {
        schemaVersion: 'acct-cmd-v1',
        workspaceId: String(workspaceId).trim(),
        economicType: String(data.economicType || ''),
        effectiveAt: String(data.effectiveAt || ''),
        payload: payload,
      };
      const fp = zarAccountingFingerprint(envelope);
      data.payloadFingerprint = fp;
      row.set('payloadFingerprint', fp);
    }
    row.set('data', data);
    const rev = Number(row.get('revision') || 1);
    row.set('revision', rev + 1);
    e.app.save(row);
    return e.json(200, { injected: true, kind: kind, id: row.id });
  }
  if (kind === 'fulfilmentDelete') {
    const fulfilmentId = String(body.fulfilmentId || '').trim();
    if (!fulfilmentId) throw new BadRequestError('fulfilmentId required.');
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_fulfilments', fulfilmentId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('fulfilment not found in workspace.');
    }
    e.app.delete(row);
    return e.json(200, { injected: true, kind: kind, id: fulfilmentId });
  }
  if (kind === 'fulfilmentDuplicate') {
    const fulfilmentId = String(body.fulfilmentId || '').trim();
    if (!fulfilmentId) throw new BadRequestError('fulfilmentId required.');
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_fulfilments', fulfilmentId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('fulfilment not found in workspace.');
    }
    const col = e.app.findCollectionByNameOrId('zar_accounting_fulfilments');
    const dup = new Record(col);
    dup.set('id', $security.randomString(15));
    dup.set('workspace', workspaceId);
    dup.set('data', zarAccountingPlainData(row.get('data')));
    e.app.save(dup);
    return e.json(200, { injected: true, kind: kind, id: dup.id });
  }
  if (kind === 'movement') {
    const movementId = String(body.movementId || '').trim();
    if (!movementId) throw new BadRequestError('movementId required.');
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_movements', movementId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('movement not found in workspace.');
    }
    const data = zarAccountingPlainData(row.get('data'));
    if (body.quantityDelta !== undefined && body.quantityDelta !== null) {
      data.quantityDelta = String(body.quantityDelta);
    }
    if (body.cashboxId !== undefined && body.cashboxId !== null) {
      data.cashboxId = String(body.cashboxId);
    }
    if (body.effectiveAt !== undefined && body.effectiveAt !== null) {
      data.effectiveAt = String(body.effectiveAt);
    }
    if (body.ownership !== undefined && body.ownership !== null) {
      data.ownership = String(body.ownership);
    }
    row.set('data', data);
    e.app.save(row);
    return e.json(200, { injected: true, kind: kind, id: row.id });
  }
  if (kind === 'movementAdd') {
    const eventId = String(body.eventId || '').trim();
    if (!eventId) throw new BadRequestError('eventId required.');
    const col = e.app.findCollectionByNameOrId('zar_accounting_movements');
    const rec = new Record(col);
    rec.set('id', $security.randomString(15));
    rec.set('workspace', workspaceId);
    rec.set('data', {
      eventId: eventId,
      cashboxId: String(body.cashboxId || 'main'),
      assetIdentityKey: String(body.assetIdentityKey || 'currency:EUR'),
      quantityDelta: String(body.quantityDelta || '1'),
      ownership: String(body.ownership || 'owned'),
      effectiveAt: String(body.effectiveAt || new Date().toISOString()),
    });
    rec.set('revision', 1);
    e.app.save(rec);
    return e.json(200, { injected: true, kind: kind, id: rec.id });
  }
  if (kind === 'journalLines') {
    const journalId = String(body.journalId || '').trim();
    if (!journalId) throw new BadRequestError('journalId required.');
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_journals', journalId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('journal not found in workspace.');
    }
    const data = zarAccountingPlainData(row.get('data'));
    if (Array.isArray(body.lines)) {
      data.lines = body.lines;
    }
    if (body.effectiveAt !== undefined && body.effectiveAt !== null) {
      data.effectiveAt = String(body.effectiveAt);
    }
    if (!Array.isArray(body.lines) && body.effectiveAt === undefined) {
      throw new BadRequestError('lines required.');
    }
    row.set('data', data);
    e.app.save(row);
    return e.json(200, { injected: true, kind: kind, id: row.id });
  }
  if (kind === 'eventCreatedAt') {
    const eventId = String(body.eventId || '').trim();
    const createdAt = String(body.createdAt || '').trim();
    if (!eventId || !createdAt) {
      throw new BadRequestError('eventId and createdAt required.');
    }
    let row;
    try {
      row = e.app.findRecordById('zar_accounting_events', eventId);
    } catch (_) {
      row = null;
    }
    if (!row || row.get('workspace') !== workspaceId) {
      throw new BadRequestError('event not found in workspace.');
    }
    const data = zarAccountingPlainData(row.get('data'));
    data.createdAt = createdAt;
    row.set('data', data);
    const rev = Number(row.get('revision') || 1);
    row.set('revision', rev + 1);
    e.app.save(row);
    return e.json(200, { injected: true, kind: kind, id: row.id });
  }
  throw new BadRequestError('unsupported corruption injection kind.');
}

/// Trusted lab/CI seed for manufactured catalog + pricing snapshot.
/// Requires foundation + manufactured DEV enablement + test-inject lab gate.
/// Never activatable by an arbitrary client economic payload alone.
function seedManufactured(e) {
  const app = e.app;
  // Probe: proves this exact hook revision is loaded in the disposable lab.
  if ((e.requestInfo().body || {})._probeHookRevision === true) {
    return e.json(200, { hookRevision: 'b5-seed-v3' });
  }
  if (!zarAccountingFoundationEnabled(app)) {
    throw new ForbiddenError('accounting foundation route disabled.');
  }
  if (!zarAcctManufactured.zarManufacturedFinancialDevEnabled(app)) {
    throw new ForbiddenError(
      'manufactured financial DEV enablement required for catalog seed.',
    );
  }
  if (!zarAccountingTestInjectLabGate(app)) {
    throw new ForbiddenError(
      'manufactured catalog seed requires accounting test-inject lab gate.',
    );
  }
  const auth = e.auth;
  if (!auth || !auth.id) {
    throw new UnauthorizedError('authentication required.');
  }
  const body = e.requestInfo().body || {};
  const workspaceId = String(body.workspaceId || '').trim();
  if (!workspaceId) throw new BadRequestError('workspaceId required.');
  zarAccountingAssertMember(app, workspaceId, auth.id);

  // Prefer flat top-level fields (reliable under PocketBase body parsing).
  // Nested catalogPiece/pricingSnapshot objects are a fallback only.
  const nestedPiece =
    body.catalogPiece && typeof body.catalogPiece === 'object'
      ? body.catalogPiece
      : body.piece && typeof body.piece === 'object'
        ? body.piece
        : {};
  const nestedSnap =
    body.pricingSnapshot && typeof body.pricingSnapshot === 'object'
      ? body.pricingSnapshot
      : body.snapshot && typeof body.snapshot === 'object'
        ? body.snapshot
        : {};
  const piece = {
    workspaceId: workspaceId,
    identityKey: String(
      body.identityKey || nestedPiece.identityKey || '',
    ).trim(),
    pieceCount:
      body.pieceCount != null
        ? body.pieceCount
        : nestedPiece.pieceCount != null
          ? nestedPiece.pieceCount
          : 1,
    grossGrams: String(body.grossGrams || nestedPiece.grossGrams || '').trim(),
    nonMetalGrams: String(
      body.nonMetalGrams || nestedPiece.nonMetalGrams || '',
    ).trim(),
    netAlloyGrams: String(
      body.netAlloyGrams || nestedPiece.netAlloyGrams || '',
    ).trim(),
    fineness: String(body.fineness || nestedPiece.fineness || '').trim(),
    pureMetalGrams: String(
      body.pureMetalGrams || nestedPiece.pureMetalGrams || '',
    ).trim(),
    ownership: String(body.ownership || nestedPiece.ownership || 'owned').trim(),
    cashboxId: String(body.cashboxId || nestedPiece.cashboxId || '').trim(),
    skuId: String(body.skuId || nestedPiece.skuId || ''),
    productLabel: String(body.productLabel || nestedPiece.productLabel || ''),
    sealedAt: String(body.sealedAt || nestedPiece.sealedAt || ''),
  };
  if (!piece.identityKey) {
    throw new BadRequestError('identityKey required for manufactured seed.');
  }
  const snapshotBody = {
    snapshotId: String(
      body.snapshotId ||
        nestedSnap.snapshotId ||
        nestedSnap.id ||
        '',
    ).trim(),
    workspaceId: workspaceId,
    identityKey: String(
      body.snapshotIdentityKey ||
        nestedSnap.identityKey ||
        piece.identityKey ||
        '',
    ).trim(),
    sealedAttributeFingerprint: String(
      body.sealedAttributeFingerprint ||
        nestedSnap.sealedAttributeFingerprint ||
        '',
    ).trim(),
    policyVersion: String(
      body.policyVersion || nestedSnap.policyVersion || 'lab-b2',
    ).trim(),
    contractualConsiderationToman:
      body.contractualConsiderationToman != null
        ? String(body.contractualConsiderationToman)
        : nestedSnap.contractualConsiderationToman != null
          ? String(nestedSnap.contractualConsiderationToman)
          : null,
    sealedAt: String(body.snapshotSealedAt || nestedSnap.sealedAt || ''),
    pricing:
      nestedSnap.pricing && typeof nestedSnap.pricing === 'object'
        ? nestedSnap.pricing
        : body.pricing && typeof body.pricing === 'object'
          ? body.pricing
          : null,
    materialRefToman:
      body.materialRefToman || nestedSnap.materialRefToman || null,
    nonMetalCommercialToman:
      body.nonMetalCommercialToman ||
      nestedSnap.nonMetalCommercialToman ||
      null,
    labourToman: body.labourToman || nestedSnap.labourToman || null,
    markupToman: body.markupToman || nestedSnap.markupToman || null,
    discountToman: body.discountToman || nestedSnap.discountToman || null,
    preTaxCommercialToman:
      body.preTaxCommercialToman || nestedSnap.preTaxCommercialToman || null,
    taxInclusivePreviewToman:
      body.taxInclusivePreviewToman ||
      nestedSnap.taxInclusivePreviewToman ||
      null,
    hypotheticalTaxToman:
      body.hypotheticalTaxToman || nestedSnap.hypotheticalTaxToman || null,
  };
  if (!snapshotBody.snapshotId) {
    throw new BadRequestError('snapshotId required for manufactured seed.');
  }
  let catalogResult = null;
  let snapResult = null;
  app.runInTransaction((txApp) => {
    catalogResult = zarAcctManufactured.zarManufacturedUpsertCatalog(
      txApp,
      workspaceId,
      piece,
    );
    snapResult = zarAcctManufactured.zarManufacturedUpsertSnapshot(
      txApp,
      workspaceId,
      snapshotBody,
    );
  });
  return e.json(200, {
    seeded: true,
    catalog: catalogResult,
    pricingSnapshot: snapResult,
    note:
      'DEV fixture only — not production industry authorization (E3 deferred).',
  });
}

module.exports = {
  post,
  snapshot,
  injectCorruption,
  seedManufactured,
  zarAccountingFingerprint,
  zarAccountingCanonical,
  zarAccountingRequirePositiveToman,
  zarAccountingAssertBalanced,
  zarAccountingBuildEffects,
  zarAccountingAssertPeriodOpen,
  zarAccountingResolvePolicyVersion,
};
