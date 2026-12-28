/// E2-B5.2: bounded unique-piece manufactured support for PocketBase.
/// DEV/lab enablement only — never activated by arbitrary client payload.
/// Shared industry configuration remains E3. Production defaults disabled.

let zarAcctMath;
try {
  zarAcctMath = require(`${__hooks}/zar_accounting_math.js`);
} catch (_) {
  zarAcctMath = require('./zar_accounting_math.js');
}

let zarAcctTx14;
try {
  zarAcctTx14 = require(`${__hooks}/zar_accounting_tx14.js`);
} catch (_) {
  zarAcctTx14 = require('./zar_accounting_tx14.js');
}

const DEFERRED_MSG =
  'manufactured gold financial posting is not supported on PocketBase (deferred to B5).';

function zarManufacturedFinancialDevEnabled(app) {
  try {
    const env = String($os.getenv('ZAR_MANUFACTURED_FINANCIAL_DEV') || '');
    if (env === '1' || env.toLowerCase() === 'true') {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const meta = app.settings().meta || {};
    if (meta.zarManufacturedFinancialDevEnabled === true) {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const marker = app.dataDir() + '/zar_manufactured_financial_dev.enabled';
    const raw = String($os.readFile(marker) || '');
    return raw.trim() === '1' || raw.trim().toLowerCase() === 'true';
  } catch (_) {
    return false;
  }
}

function zarManufacturedIsPieceKey(key) {
  return String(key || '').indexOf('mgold:piece:') === 0;
}

function zarManufacturedIsSkuKey(key) {
  return String(key || '').indexOf('mgold:sku:') === 0;
}

function zarManufacturedDetectIntent(assetKey, finenessHint, assetTypeHint) {
  const key = String(assetKey == null ? '' : assetKey).trim();
  const fineness = String(finenessHint == null ? '' : finenessHint).trim();
  const assetType = String(assetTypeHint == null ? '' : assetTypeHint)
    .trim()
    .toLowerCase();
  const finenessLower = fineness.toLowerCase();
  return (
    assetType === 'manufactured' ||
    assetType === 'manufacturedgold' ||
    assetType === 'mgold' ||
    key.indexOf('mgold:') === 0 ||
    fineness.indexOf('mgold:') === 0 ||
    finenessLower === 'manufactured' ||
    finenessLower === 'manufacturedgold' ||
    finenessLower === 'mgold'
  );
}

/// Fail-closed by default. When DEV-enabled, only exact mgold:piece:* may pass
/// (openingInventory / transfer / SKU still rejected by callers).
function zarAccountingRejectManufacturedFinancial(
  app,
  assetKey,
  finenessHint,
  assetTypeHint,
  opts,
) {
  const intent = zarManufacturedDetectIntent(
    assetKey,
    finenessHint,
    assetTypeHint,
  );
  if (!intent) return;

  const key = String(assetKey == null ? '' : assetKey).trim();
  const economicType = opts && opts.economicType ? String(opts.economicType) : '';
  const enabled =
    app && typeof zarManufacturedFinancialDevEnabled === 'function'
      ? zarManufacturedFinancialDevEnabled(app)
      : false;

  if (!enabled) {
    throw new BadRequestError(DEFERRED_MSG);
  }

  // DEV-enabled: still permanently reject unsupported shapes.
  if (
    economicType === 'openingInventory' ||
    (opts && opts.forceRejectOpening === true)
  ) {
    throw new BadRequestError(
      'manufactured openingInventory is not supported (unique-piece lifecycle only).',
    );
  }
  if (economicType === 'transfer' || (opts && opts.forceRejectTransfer === true)) {
    throw new BadRequestError(
      'manufactured transfers are not supported in B5.',
    );
  }
  if (zarManufacturedIsSkuKey(key)) {
    throw new BadRequestError(
      'manufactured SKU-WAC financial posting is not supported (deferred).',
    );
  }
  if (!zarManufacturedIsPieceKey(key)) {
    throw new BadRequestError(
      'ambiguous or unsupported manufactured identity; only mgold:piece:<id> is allowed.',
    );
  }
  // Unique piece key allowed through reject gate; binding validates catalog.
}

function zarManufacturedPlainData(value) {
  if (value === null || value === undefined) return {};
  if (typeof value === 'object' && !Array.isArray(value)) {
    try {
      return JSON.parse(JSON.stringify(value));
    } catch (_) {
      return value;
    }
  }
  if (typeof value === 'string') {
    try {
      const parsed = JSON.parse(value);
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        return parsed;
      }
    } catch (_) {
      // ignore
    }
  }
  // PocketBase JSON fields may surface as byte arrays / JSONRaw.
  try {
    const asString = String.fromCharCode.apply(
      null,
      Array.prototype.slice.call(value),
    );
    const parsed = JSON.parse(asString);
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      return parsed;
    }
  } catch (_) {
    // ignore
  }
  try {
    const parsed = JSON.parse(String(value));
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      return parsed;
    }
  } catch (_) {
    // ignore
  }
  return {};
}

function zarManufacturedSealedFingerprint(piece) {
  return [
    String(piece.identityKey || ''),
    String(piece.netAlloyGrams || ''),
    String(piece.fineness || ''),
    String(piece.pureMetalGrams || ''),
    String(piece.grossGrams || ''),
    String(piece.nonMetalGrams || ''),
    String(piece.pieceCount == null ? '' : piece.pieceCount),
    String(piece.cashboxId || ''),
    String(piece.ownership || ''),
    String(piece.skuId || ''),
  ].join('|');
}

function zarManufacturedFindCatalog(app, workspaceId, identityKey) {
  let col = null;
  try {
    col = app.findCollectionByNameOrId('zar_manufactured_catalog');
  } catch (_) {
    col = null;
  }
  if (!col) {
    throw new BadRequestError(
      'zar_manufactured_catalog missing; run migration 1793604715.',
    );
  }
  const rows = app.findRecordsByFilter(
    'zar_manufactured_catalog',
    'workspace = {:ws} && assetIdentityKey = {:key}',
    '-created',
    5,
    0,
    { ws: workspaceId, key: identityKey },
  );
  if (!rows || rows.length === 0) return null;
  const row = rows[0];
  return {
    row: row,
    data: zarManufacturedPlainData(row.get('data')),
  };
}

function zarManufacturedFindSnapshot(app, workspaceId, snapshotId) {
  let col = null;
  try {
    col = app.findCollectionByNameOrId('zar_manufactured_pricing_snapshots');
  } catch (_) {
    col = null;
  }
  if (!col) {
    throw new BadRequestError(
      'zar_manufactured_pricing_snapshots missing; run migration 1793604715.',
    );
  }
  let row = null;
  try {
    row = app.findRecordById('zar_manufactured_pricing_snapshots', snapshotId);
  } catch (_) {
    row = null;
  }
  if (!row || row.get('workspace') !== workspaceId) return null;
  return {
    row: row,
    data: zarManufacturedPlainData(row.get('data')),
  };
}

function zarManufacturedValidateCatalogPiece(data, workspaceId, identityKey) {
  if (!data || typeof data !== 'object') {
    throw new BadRequestError('manufactured catalog record is corrupt.');
  }
  const expectWs = String(workspaceId || '').trim();
  if (!expectWs) {
    throw new BadRequestError('manufactured catalog workspaceId required.');
  }
  // Authoritative workspace comes from the authenticated route binding.
  // Persist it onto the record even when the client omitted/blanked it.
  const dataWs = String(data.workspaceId || '').trim();
  if (dataWs && dataWs !== expectWs) {
    throw new BadRequestError(
      'manufactured catalog workspace mismatch (' +
        dataWs +
        ' != ' +
        expectWs +
        ').',
    );
  }
  data.workspaceId = expectWs;
  const expectKey = String(identityKey || '').trim();
  const dataKey = String(data.identityKey || '').trim();
  if (dataKey && expectKey && dataKey !== expectKey) {
    throw new BadRequestError(
      'manufactured catalog identity mismatch (' +
        dataKey +
        ' != ' +
        expectKey +
        ').',
    );
  }
  if (!expectKey) {
    throw new BadRequestError('manufactured catalog identityKey required.');
  }
  data.identityKey = expectKey;
  // Unique pieces are always pieceCount=1; coerce missing client fields.
  data.pieceCount = 1;
  const ownership = String(data.ownership || 'owned').trim() || 'owned';
  if (ownership !== 'owned') {
    throw new BadRequestError(
      'manufactured acquisition destination ownership must be owned; custody deferred (got ' +
        ownership +
        ').',
    );
  }
  data.ownership = 'owned';
  const cashboxId = String(data.cashboxId || '').trim();
  if (!cashboxId) {
    throw new BadRequestError(
      'manufactured catalog cashboxId is required (fields=' +
        Object.keys(data).join(',') +
        ').',
    );
  }
  const required = [
    'netAlloyGrams',
    'fineness',
    'pureMetalGrams',
    'grossGrams',
    'nonMetalGrams',
  ];
  for (let i = 0; i < required.length; i++) {
    const f = required[i];
    if (!String(data[f] || '').trim()) {
      throw new BadRequestError(
        'manufactured catalog missing sealed field: ' +
          f +
          ' (keys=' +
          Object.keys(data).join(',') +
          ')',
      );
    }
  }
  return {
    identityKey: identityKey,
    pieceCount: 1,
    netAlloyGrams: String(data.netAlloyGrams),
    fineness: String(data.fineness),
    pureMetalGrams: String(data.pureMetalGrams),
    grossGrams: String(data.grossGrams),
    nonMetalGrams: String(data.nonMetalGrams),
    cashboxId: cashboxId,
    ownership: 'owned',
    skuId: data.skuId ? String(data.skuId) : '',
    productLabel: data.productLabel ? String(data.productLabel) : '',
  };
}

/// Authoritative bind for purchase/sale agreement. Never trusts caller catalog maps.
function zarManufacturedBindAgreement(app, workspaceId, payload, side) {
  const identityKey = String(payload.assetIdentityKey || '').trim();
  if (!zarManufacturedIsPieceKey(identityKey)) {
    throw new BadRequestError(
      'manufactured agreement requires mgold:piece:<id>.',
    );
  }
  // Caller-supplied maps are never authority.
  if (payload.catalogPiece != null || payload.pricingSnapshot != null) {
    throw new BadRequestError(
      'caller-supplied manufactured catalog/pricing maps are not authoritative.',
    );
  }
  const snapshotId = String(payload.pricingSnapshotId || '').trim();
  if (!snapshotId) {
    throw new BadRequestError(
      'pricingSnapshotId is required for manufactured agreements.',
    );
  }
  const catalog = zarManufacturedFindCatalog(app, workspaceId, identityKey);
  if (!catalog) {
    throw new BadRequestError(
      'authoritative manufactured catalog piece not found for workspace.',
    );
  }
  const piece = zarManufacturedValidateCatalogPiece(
    catalog.data,
    workspaceId,
    identityKey,
  );
  const snap = zarManufacturedFindSnapshot(app, workspaceId, snapshotId);
  if (!snap) {
    throw new BadRequestError(
      'authoritative manufactured pricing snapshot not found for workspace.',
    );
  }
  const sdata = snap.data;
  if (String(sdata.workspaceId || '') !== workspaceId) {
    throw new BadRequestError('pricing snapshot workspace mismatch.');
  }
  if (String(sdata.identityKey || '') !== identityKey) {
    throw new BadRequestError('pricing snapshot identity mismatch.');
  }
  const expectedFp = zarManufacturedSealedFingerprint(piece);
  if (String(sdata.sealedAttributeFingerprint || '') !== expectedFp) {
    throw new BadRequestError(
      'pricing snapshot sealed fingerprint does not match catalog.',
    );
  }
  const qty = zarAcctMath.zarAcctRequirePositiveDecimal(
    payload.quantity || payload.goldGrams,
    'quantity',
  );
  if (qty !== piece.netAlloyGrams) {
    throw new BadRequestError(
      'manufactured agreement quantity must equal sealed netAlloyGrams.',
    );
  }
  if (
    String(side || '') === 'sell' &&
    zarAcctTx14.zarTx14Enabled(app)
  ) {
    let page = 0;
    while (true) {
      const rows = app.findRecordsByFilter(
        'zar_accounting_obligations',
        'workspace = {:ws}',
        'id',
        200,
        page * 200,
        { ws: workspaceId },
      );
      const batch = rows || [];
      for (let i = 0; i < batch.length; i++) {
        const data = zarManufacturedPlainData(batch[i].get('data'));
        const key = String(
          data.assetIdentityKey || data.asset_identity_key || '',
        );
        if (key !== identityKey) continue;
        if (String(data.direction || '') !== 'deliver') continue;
        const kind = String(data.economicKind || data.economic_kind || '');
        if (kind !== 'executoryTrade') continue;
        const rem = String(
          data.remainingQuantity || data.remaining_quantity || '0',
        );
        if (rem !== '0' && rem !== '0.000') {
          throw new BadRequestError(
            'conflicting manufactured unique-piece sale agreement.',
          );
        }
      }
      if (batch.length < 200) break;
      page += 1;
    }
  }
  return {
    identityKey: identityKey,
    snapshotId: snapshotId,
    intendedCashboxId: piece.cashboxId,
    sealedNetAlloyGrams: piece.netAlloyGrams,
    piece: piece,
  };
}

function zarManufacturedAssertCompletePieceQty(deliveryQty, remainingQty) {
  const take = zarAcctMath.zarAcctRequirePositiveDecimal(
    deliveryQty,
    'quantity',
  );
  const rem = zarAcctMath.zarAcctRequirePositiveDecimal(
    remainingQty,
    'remainingQuantity',
  );
  if (take !== rem) {
    throw new BadRequestError(
      'fractional unique-piece delivery/return is not allowed; must be complete.',
    );
  }
  return take;
}

function zarManufacturedAcquireSidCostLayerEffect(
  app,
  workspaceId,
  assetIdentityKey,
  acquiredQty,
  acquisitionCost,
  eventIdHint,
  effectiveAt,
) {
  // SID layers are never merged / never WAC.
  let existing = null;
  try {
    const rows = app.findRecordsByFilter(
      'zar_accounting_cost_basis',
      'workspace = {:ws} && assetIdentityKey = {:key}',
      '-created',
      5,
      0,
      { ws: workspaceId, key: assetIdentityKey },
    );
    if (rows && rows.length > 0) existing = rows[0];
  } catch (_) {
    existing = null;
  }
  if (existing) {
    throw new BadRequestError(
      'duplicate ownership / SID cost layer already exists for unique piece.',
    );
  }
  const cost = zarAcctMath.zarAcctNormalizeIntString(
    acquisitionCost,
    'acquisitionCost',
  );
  const qty = zarAcctMath.zarAcctRequirePositiveDecimal(
    acquiredQty,
    'acquiredQuantity',
  );
  return {
    assetIdentityKey: assetIdentityKey,
    create: true,
    data: {
      assetIdentityKey: assetIdentityKey,
      originalQuantity: qty,
      remainingQuantity: qty,
      carryingCostToman: cost,
      method: 'specific_identification',
      policyVersion: 'lab-manufactured-sid',
      acquisitionEventId: eventIdHint || null,
      effectiveAt: effectiveAt,
      originalCurrencyCode: 'TOMAN',
      acquisitionProvenance: 'manufactured_unique_piece_receipt',
    },
  };
}

function zarManufacturedUpsertCatalog(app, workspaceId, pieceData) {
  const identityKey = String(pieceData.identityKey || '').trim();
  if (!zarManufacturedIsPieceKey(identityKey)) {
    throw new BadRequestError('catalog upsert requires mgold:piece:<id>.');
  }
  const merged = {};
  const src = pieceData || {};
  const keys = Object.keys(src);
  for (let i = 0; i < keys.length; i++) {
    merged[keys[i]] = src[keys[i]];
  }
  // Build a brand-new plain object — never mutate caller/body maps.
  const plain = {
    workspaceId: String(workspaceId || ''),
    identityKey: identityKey,
    pieceCount: 1,
    grossGrams: String(pieceData.grossGrams || ''),
    nonMetalGrams: String(pieceData.nonMetalGrams || ''),
    netAlloyGrams: String(pieceData.netAlloyGrams || ''),
    fineness: String(pieceData.fineness || ''),
    pureMetalGrams: String(pieceData.pureMetalGrams || ''),
    ownership: String(pieceData.ownership || 'owned'),
    cashboxId: String(pieceData.cashboxId || ''),
    skuId: String(pieceData.skuId || ''),
    productLabel: String(pieceData.productLabel || ''),
    sealedAt: String(pieceData.sealedAt || ''),
  };
  if (String(plain.pieceCount) !== '1') {
    throw new BadRequestError(
      'internal seed plain.pieceCount broken: ' + String(plain.pieceCount),
    );
  }
  // Force sealed fields after literal — diagnose empty PB body maps.
  plain.cashboxId = String(
    pieceData.cashboxId || plain.cashboxId || 'main',
  );
  plain.netAlloyGrams = String(
    pieceData.netAlloyGrams || plain.netAlloyGrams || '',
  );
  plain.fineness = String(pieceData.fineness || plain.fineness || '');
  plain.pureMetalGrams = String(
    pieceData.pureMetalGrams || plain.pureMetalGrams || '',
  );
  plain.grossGrams = String(pieceData.grossGrams || plain.grossGrams || '');
  plain.nonMetalGrams = String(
    pieceData.nonMetalGrams || plain.nonMetalGrams || '',
  );
  plain.ownership = 'owned';
  if (!plain.netAlloyGrams || !plain.fineness || !plain.cashboxId) {
    throw new BadRequestError(
      'seed missing sealed attrs after force: keys=' +
        Object.keys(plain).join(',') +
        ' net=' +
        plain.netAlloyGrams +
        ' pieceKeys=' +
        Object.keys(pieceData || {}).join(','),
    );
  }
  // Inline validation — avoid any cross-function object shape surprises in goja.
  const validated = {
    identityKey: identityKey,
    pieceCount: 1,
    netAlloyGrams: String(plain.netAlloyGrams),
    fineness: String(plain.fineness),
    pureMetalGrams: String(plain.pureMetalGrams),
    grossGrams: String(plain.grossGrams),
    nonMetalGrams: String(plain.nonMetalGrams),
    cashboxId: String(plain.cashboxId),
    ownership: 'owned',
    skuId: String(plain.skuId || ''),
    productLabel: String(plain.productLabel || ''),
  };
  if (
    !validated.netAlloyGrams ||
    !validated.fineness ||
    !validated.pureMetalGrams ||
    !validated.grossGrams ||
    !validated.nonMetalGrams ||
    !validated.cashboxId
  ) {
    throw new BadRequestError(
      'inline catalog validation missing sealed field; keys=' +
        Object.keys(plain).join(',') +
        ' values=' +
        [
          validated.netAlloyGrams,
          validated.fineness,
          validated.pureMetalGrams,
          validated.grossGrams,
          validated.nonMetalGrams,
          validated.cashboxId,
        ].join('/'),
    );
  }
  const data = {
    workspaceId: String(workspaceId || ''),
    identityKey: identityKey,
    pieceCount: 1,
    netAlloyGrams: validated.netAlloyGrams,
    fineness: validated.fineness,
    pureMetalGrams: validated.pureMetalGrams,
    grossGrams: validated.grossGrams,
    nonMetalGrams: validated.nonMetalGrams,
    cashboxId: validated.cashboxId,
    ownership: 'owned',
    skuId: validated.skuId || '',
    productLabel: validated.productLabel || '',
    sealedAt: String(pieceData.sealedAt || new Date().toISOString()),
  };
  const existing = zarManufacturedFindCatalog(app, workspaceId, identityKey);
  const col = app.findCollectionByNameOrId('zar_manufactured_catalog');
  if (existing) {
    // Sealed attrs immutable once present — compare fingerprints only.
    const prevFp = zarManufacturedSealedFingerprint(
      Object.assign({}, existing.data, {
        identityKey: identityKey,
        pieceCount: 1,
      }),
    );
    const nextFp = zarManufacturedSealedFingerprint(data);
    if (prevFp !== nextFp) {
      throw new BadRequestError(
        'manufactured catalog sealed attributes are immutable.',
      );
    }
    const prevSealedAt = String(existing.data.sealedAt || '');
    const nextData = Object.assign({}, data, {
      sealedAt: prevSealedAt || data.sealedAt,
    });
    const same =
      prevFp === nextFp &&
      String(existing.data.grossGrams || '') === String(nextData.grossGrams || '') &&
      String(existing.data.nonMetalGrams || '') ===
        String(nextData.nonMetalGrams || '') &&
      String(existing.data.cashboxId || '') === String(nextData.cashboxId || '') &&
      String(existing.data.ownership || '') === String(nextData.ownership || '') &&
      String(existing.data.skuId || '') === String(nextData.skuId || '') &&
      String(existing.data.productLabel || '') ===
        String(nextData.productLabel || '');
    if (same) {
      return { id: existing.row.id, identityKey: identityKey, revised: false };
    }
    existing.row.set('data', nextData);
    const rev = Number(existing.row.get('revision') || 1);
    existing.row.set('revision', rev + 1);
    app.save(existing.row);
    return { id: existing.row.id, identityKey: identityKey, revised: true };
  }
  const id = $security.randomStringWithAlphabet(
    15,
    'abcdefghijklmnopqrstuvwxyz0123456789',
  );
  const rec = new Record(col);
  rec.set('id', id);
  rec.set('workspace', workspaceId);
  rec.set('assetIdentityKey', identityKey);
  rec.set('data', data);
  rec.set('revision', 1);
  app.save(rec);
  return { id: id, identityKey: identityKey, revised: false };
}

function _zarManufacturedTx14CommercialEqual(prev, next) {
  const keys = [
    'workspaceId',
    'identityKey',
    'sealedAttributeFingerprint',
    'materialToman',
    'nonMetalToman',
    'labourToman',
    'markupToman',
    'discountToman',
    'preTaxCommercialToman',
  ];
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    if (String(prev[key] == null ? '' : prev[key]) !==
        String(next[key] == null ? '' : next[key])) {
      return false;
    }
  }
  return true;
}

function zarManufacturedUpsertSnapshot(app, workspaceId, snapshot) {
  const snapshotId = String(snapshot.snapshotId || snapshot.id || '').trim();
  const identityKey = String(snapshot.identityKey || '').trim();
  if (!snapshotId) throw new BadRequestError('snapshotId required.');
  if (!zarManufacturedIsPieceKey(identityKey)) {
    throw new BadRequestError('snapshot requires mgold:piece identity.');
  }
  const catalog = zarManufacturedFindCatalog(app, workspaceId, identityKey);
  if (!catalog) {
    throw new BadRequestError('catalog piece required before pricing snapshot.');
  }
  const piece = zarManufacturedValidateCatalogPiece(
    catalog.data,
    workspaceId,
    identityKey,
  );
  const expectedFp = zarManufacturedSealedFingerprint(piece);
  const givenFp = String(snapshot.sealedAttributeFingerprint || '').trim();
  if (givenFp && givenFp !== expectedFp) {
    throw new BadRequestError(
      'snapshot sealedAttributeFingerprint does not match catalog.',
    );
  }
  const data = {
    workspaceId: workspaceId,
    identityKey: identityKey,
    sealedAttributeFingerprint: expectedFp,
    policyVersion: String(snapshot.policyVersion || 'lab-b2'),
    // Explicit consideration witnesses may be stored for audit; never posted
    // as tax. ACC-21 remains OPEN.
    contractualConsiderationToman:
      snapshot.contractualConsiderationToman != null
        ? String(snapshot.contractualConsiderationToman)
        : null,
    sealedAt: snapshot.sealedAt || new Date().toISOString(),
  };
  const pricing =
    snapshot.pricing && typeof snapshot.pricing === 'object'
      ? snapshot.pricing
      : snapshot;
  const tx14On = !!(zarAcctTx14 && zarAcctTx14.zarTx14Enabled(app));
  if (pricing.labourToman != null || pricing.materialRefToman != null || tx14On) {
    data.pricing = pricing.materialRefToman != null || pricing.labourToman != null
      ? pricing
      : snapshot.pricing || pricing;
    const materialRaw =
      pricing.materialRefToman != null
        ? pricing.materialRefToman
        : pricing.materialToman != null
        ? pricing.materialToman
        : snapshot.materialToman;
    const nonMetalRaw =
      pricing.nonMetalCommercialToman != null
        ? pricing.nonMetalCommercialToman
        : pricing.nonMetalToman != null
        ? pricing.nonMetalToman
        : snapshot.nonMetalToman;
    const labourRaw =
      pricing.labourToman != null ? pricing.labourToman : snapshot.labourToman;
    const markupRaw =
      pricing.markupToman != null ? pricing.markupToman : snapshot.markupToman;
    const discountRaw =
      pricing.discountToman != null
        ? pricing.discountToman
        : snapshot.discountToman;
    const preTaxRaw =
      pricing.preTaxCommercialToman != null
        ? pricing.preTaxCommercialToman
        : snapshot.preTaxCommercialToman != null
        ? snapshot.preTaxCommercialToman
        : snapshot.contractualConsiderationToman;
    if (tx14On) {
      if (
        materialRaw == null ||
        nonMetalRaw == null ||
        labourRaw == null ||
        markupRaw == null ||
        discountRaw == null ||
        preTaxRaw == null
      ) {
        throw new BadRequestError(
          'TX-14 snapshot upsert requires explicit sealed commercial components.',
        );
      }
    }
    data.materialToman = String(
      materialRaw != null ? materialRaw : tx14On ? '' : '0',
    );
    data.nonMetalToman = String(
      nonMetalRaw != null ? nonMetalRaw : tx14On ? '' : '0',
    );
    data.labourToman = String(labourRaw != null ? labourRaw : tx14On ? '' : '0');
    data.markupToman = String(markupRaw != null ? markupRaw : tx14On ? '' : '0');
    data.discountToman = String(
      discountRaw != null ? discountRaw : tx14On ? '' : '0',
    );
    data.preTaxCommercialToman = String(
      preTaxRaw != null
        ? preTaxRaw
        : tx14On
        ? ''
        : snapshot.contractualConsiderationToman || '0',
    );
    if (tx14On) {
      zarAcctTx14.zarTx14ComponentsFromSnapshotData(data);
      data.tx14Bound = true;
    }
  } else if (tx14On) {
    throw new BadRequestError(
      'TX-14 snapshot upsert requires sealed commercial components.',
    );
  }
  const col = app.findCollectionByNameOrId('zar_manufactured_pricing_snapshots');
  let existing = null;
  try {
    existing = app.findRecordById(
      'zar_manufactured_pricing_snapshots',
      snapshotId,
    );
  } catch (_) {
    existing = null;
  }
  if (existing) {
    if (existing.get('workspace') !== workspaceId) {
      throw new BadRequestError('snapshot belongs to another workspace.');
    }
    const prev = zarManufacturedPlainData(existing.get('data'));
    if (
      String(prev.sealedAttributeFingerprint || '') !== expectedFp ||
      String(prev.identityKey || '') !== identityKey
    ) {
      throw new BadRequestError(
        'existing pricing snapshot sealed binding is immutable.',
      );
    }
    const tx14Bound =
      prev.tx14Bound === true ||
      String(prev.tx14Bound || '') === 'true' ||
      tx14On;
    if (tx14Bound) {
      if (!_zarManufacturedTx14CommercialEqual(prev, data)) {
        throw new BadRequestError(
          'pricing snapshot commercial content is immutable.',
        );
      }
      const alreadyBound =
        prev.tx14Bound === true || String(prev.tx14Bound || '') === 'true';
      if (tx14On && !alreadyBound) {
        existing.set('data', Object.assign({}, prev, { tx14Bound: true }));
        app.save(existing);
      }
      return { id: snapshotId, revised: false };
    }
    existing.set('data', Object.assign({}, prev, data));
    const rev = Number(existing.get('revision') || 1);
    existing.set('revision', rev + 1);
    app.save(existing);
    return { id: snapshotId, revised: true };
  }
  const rec = new Record(col);
  rec.set('id', snapshotId);
  rec.set('workspace', workspaceId);
  rec.set('assetIdentityKey', identityKey);
  rec.set('data', data);
  rec.set('revision', 1);
  app.save(rec);
  return { id: snapshotId, revised: false };
}

module.exports = {
  DEFERRED_MSG: DEFERRED_MSG,
  zarManufacturedFinancialDevEnabled: zarManufacturedFinancialDevEnabled,
  zarManufacturedIsPieceKey: zarManufacturedIsPieceKey,
  zarManufacturedIsSkuKey: zarManufacturedIsSkuKey,
  zarManufacturedDetectIntent: zarManufacturedDetectIntent,
  zarAccountingRejectManufacturedFinancial:
    zarAccountingRejectManufacturedFinancial,
  zarManufacturedSealedFingerprint: zarManufacturedSealedFingerprint,
  zarManufacturedFindCatalog: zarManufacturedFindCatalog,
  zarManufacturedFindSnapshot: zarManufacturedFindSnapshot,
  zarManufacturedBindAgreement: zarManufacturedBindAgreement,
  zarManufacturedAssertCompletePieceQty: zarManufacturedAssertCompletePieceQty,
  zarManufacturedAcquireSidCostLayerEffect:
    zarManufacturedAcquireSidCostLayerEffect,
  zarManufacturedUpsertCatalog: zarManufacturedUpsertCatalog,
  zarManufacturedUpsertSnapshot: zarManufacturedUpsertSnapshot,
};
