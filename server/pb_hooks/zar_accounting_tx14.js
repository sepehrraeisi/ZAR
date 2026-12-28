/// E2-TX-14 manufactured wage/discount posting (bounded DEV).
/// PocketBase independently validates sealed snapshot components.
/// Client-sent splits are never authority. Default fail-closed.

let zarAcctMath;
try {
  zarAcctMath = require(`${__hooks}/zar_accounting_math.js`);
} catch (_) {
  zarAcctMath = require('./zar_accounting_math.js');
}

function zarTx14ReadMarkerText(path) {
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

function zarTx14Enabled(app) {
  try {
    const off = zarTx14ReadMarkerText(
      app.dataDir() + '/zar_tx14_wage_discount_dev.disabled',
    );
    if (off.trim() === '1' || off.trim().toLowerCase() === 'true') return false;
  } catch (_) {}
  try {
    const env = String($os.getenv('ZAR_TX14_WAGE_DISCOUNT_DEV') || '');
    if (env === '1' || env.toLowerCase() === 'true') return true;
  } catch (_) {}
  try {
    const meta = app.settings().meta || {};
    if (meta.zarTx14WageDiscountDevEnabled === true) return true;
  } catch (_) {}
  try {
    const marker = app.dataDir() + '/zar_tx14_wage_discount_dev.enabled';
    const raw = zarTx14ReadMarkerText(marker);
    return raw.trim() === '1' || raw.trim().toLowerCase() === 'true';
  } catch (_) {
    return false;
  }
}

function zarTx14Int(value, field) {
  if (value == null || String(value).trim() === '') {
    throw new BadRequestError(
      'sealed manufactured component ' + field + ' is missing.',
    );
  }
  return zarAcctMath.zarAcctNormalizeIntString(String(value), field);
}

function zarTx14Add(a, b) {
  return zarAcctMath.zarAcctAddIntString(a, b);
}

function zarTx14Sub(a, b) {
  return zarAcctMath.zarAcctSubIntString(a, b);
}

function zarTx14Cmp(a, b) {
  return zarAcctMath.zarAcctCmpIntString(a, b);
}

function zarTx14LooksLikeByteArray(value) {
  if (!value || typeof value !== 'object') return false;
  if (Array.isArray(value)) {
    return value.length > 0 && typeof value[0] === 'number';
  }
  return typeof value.length === 'number' && typeof value[0] === 'number';
}

function zarTx14DecodeJsonRaw(value) {
  // JSONRaw is UTF-8 bytes. fromCharCode would Latin-1-decode Persian names.
  try {
    const decoded = JSON.parse(toString(value));
    if (decoded && typeof decoded === 'object' && !Array.isArray(decoded)) {
      return decoded;
    }
  } catch (_) {
    // ignore
  }
  try {
    const bytes = Array.prototype.slice.call(value);
    let utf8 = '';
    for (let i = 0; i < bytes.length; ) {
      const b0 = bytes[i++] & 0xff;
      if (b0 < 0x80) {
        utf8 += String.fromCharCode(b0);
      } else if (b0 < 0xe0 && i < bytes.length) {
        const b1 = bytes[i++] & 0xff;
        utf8 += String.fromCharCode(((b0 & 0x1f) << 6) | (b1 & 0x3f));
      } else if (b0 < 0xf0 && i + 1 < bytes.length) {
        const b1 = bytes[i++] & 0xff;
        const b2 = bytes[i++] & 0xff;
        utf8 += String.fromCharCode(
          ((b0 & 0x0f) << 12) | ((b1 & 0x3f) << 6) | (b2 & 0x3f),
        );
      } else if (i + 2 < bytes.length) {
        const b1 = bytes[i++] & 0xff;
        const b2 = bytes[i++] & 0xff;
        const b3 = bytes[i++] & 0xff;
        let cp =
          ((b0 & 0x07) << 18) |
          ((b1 & 0x3f) << 12) |
          ((b2 & 0x3f) << 6) |
          (b3 & 0x3f);
        cp -= 0x10000;
        utf8 += String.fromCharCode(0xd800 + (cp >> 10), 0xdc00 + (cp & 0x3ff));
      }
    }
    const parsed = JSON.parse(utf8);
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      return parsed;
    }
  } catch (_) {
    // ignore
  }
  return {};
}

function zarTx14Plain(data) {
  // PocketBase JSON fields may be objects, JSON strings, or JSONRaw byte arrays.
  if (data === null || data === undefined) return {};
  if (zarTx14LooksLikeByteArray(data)) {
    return zarTx14DecodeJsonRaw(data);
  }
  if (typeof data === 'object' && !Array.isArray(data)) {
    try {
      const parsed = JSON.parse(JSON.stringify(data));
      if (zarTx14LooksLikeByteArray(parsed)) {
        return zarTx14DecodeJsonRaw(parsed);
      }
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        return parsed;
      }
    } catch (_) {
      return zarTx14DecodeJsonRaw(data);
    }
  }
  if (typeof data === 'string') {
    try {
      const parsed = JSON.parse(data);
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        return parsed;
      }
    } catch (_) {
      return {};
    }
  }
  return zarTx14DecodeJsonRaw(data);
}

function zarTx14ComponentsFromSnapshotData(data) {
  const plain = zarTx14Plain(data);
  const pricing =
    plain.pricing && typeof plain.pricing === 'object' ? plain.pricing : plain;
  const materialRaw =
    pricing.materialRefToman != null
      ? pricing.materialRefToman
      : pricing.materialToman != null
      ? pricing.materialToman
      : plain.materialToman;
  const nonMetalRaw =
    pricing.nonMetalCommercialToman != null
      ? pricing.nonMetalCommercialToman
      : pricing.nonMetalToman != null
      ? pricing.nonMetalToman
      : plain.nonMetalToman;
  const labourRaw =
    pricing.labourToman != null ? pricing.labourToman : plain.labourToman;
  const markupRaw =
    pricing.markupToman != null ? pricing.markupToman : plain.markupToman;
  const discountRaw =
    pricing.discountToman != null ? pricing.discountToman : plain.discountToman;
  const preTaxRaw =
    pricing.preTaxCommercialToman != null
      ? pricing.preTaxCommercialToman
      : plain.preTaxCommercialToman;
  const material = zarTx14Int(materialRaw, 'materialToman');
  const nonMetal = zarTx14Int(nonMetalRaw, 'nonMetalToman');
  const labour = zarTx14Int(labourRaw, 'labourToman');
  const markup = zarTx14Int(markupRaw, 'markupToman');
  const discount = zarTx14Int(discountRaw, 'discountToman');
  const preTax = zarTx14Int(preTaxRaw, 'preTaxCommercialToman');
  const goodsGross = zarTx14Add(zarTx14Add(material, nonMetal), markup);
  const goodsNet = zarTx14Sub(goodsGross, discount);
  const agreed = zarTx14Add(goodsNet, labour);
  if (
    zarTx14Cmp(material, '0') < 0 ||
    zarTx14Cmp(nonMetal, '0') < 0 ||
    zarTx14Cmp(labour, '0') < 0 ||
    zarTx14Cmp(markup, '0') < 0 ||
    zarTx14Cmp(discount, '0') < 0
  ) {
    throw new BadRequestError('sealed manufactured components are invalid.');
  }
  if (zarTx14Cmp(discount, goodsGross) > 0) {
    throw new BadRequestError(
      'sale discount may allocate only against goods components.',
    );
  }
  if (zarTx14Cmp(goodsNet, '0') < 0) {
    throw new BadRequestError('negative goods revenue is forbidden.');
  }
  if (zarTx14Cmp(agreed, '0') <= 0) {
    throw new BadRequestError('agreed consideration must be positive.');
  }
  if (preTax !== agreed) {
    throw new BadRequestError(
      'sealed pre-tax total does not match goods net plus labour.',
    );
  }
  return {
    materialToman: material,
    nonMetalToman: nonMetal,
    labourToman: labour,
    markupToman: markup,
    discountToman: discount,
    goodsGrossToman: goodsGross,
    goodsNetToman: goodsNet,
    preTaxCommercialToman: preTax,
    agreedConsiderationToman: agreed,
    taxInclusivePreviewToman:
      pricing.taxInclusivePreviewToman != null
        ? zarTx14Int(pricing.taxInclusivePreviewToman, 'taxInclusivePreviewToman')
        : preTax,
    hypotheticalTaxToman:
      pricing.hypotheticalTaxToman != null
        ? zarTx14Int(pricing.hypotheticalTaxToman, 'hypotheticalTaxToman')
        : '0',
  };
}

function zarTx14AssertClientSplitMatches(payload, components) {
  const keys = [
    'materialToman',
    'nonMetalToman',
    'labourToman',
    'markupToman',
    'discountToman',
    'goodsNetToman',
    'preTaxCommercialToman',
  ];
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    if (payload[key] == null) continue;
    const given = zarTx14Int(payload[key], key);
    if (given !== components[key]) {
      throw new BadRequestError(
        'client-supplied manufactured component split is not authoritative.',
      );
    }
  }
}

function zarTx14AssertAgreed(payload, components) {
  const posted = zarTx14Int(payload.amountToman, 'amountToman');
  if (
    components.hypotheticalTaxToman !== '0' &&
    posted === components.taxInclusivePreviewToman &&
    components.taxInclusivePreviewToman !== components.preTaxCommercialToman
  ) {
    throw new BadRequestError(
      'tax-inclusive preview cannot be posted as recognized consideration.',
    );
  }
  if (posted !== components.agreedConsiderationToman) {
    throw new BadRequestError(
      'agreed amount must equal the sealed pre-tax commercial total.',
    );
  }
}

function zarTx14RejectDeferredCost(payload) {
  if (
    payload.postAcquisitionCostToman != null ||
    payload.workshopCostToman != null ||
    payload.capitalizeLandedCost != null ||
    payload.landedCostToman != null
  ) {
    throw new BadRequestError(
      'post-acquisition cost capitalization is deferred and rejected.',
    );
  }
}

function zarTx14RequireSnapshot(app, workspaceId, snapshotId, identityKey) {
  let rec;
  try {
    rec = app.findRecordById('zar_manufactured_pricing_snapshots', snapshotId);
  } catch (_) {
    rec = null;
  }
  if (!rec) {
    throw new BadRequestError('authoritative TX-14 pricing snapshot not found.');
  }
  if (String(rec.get('workspace') || '') !== workspaceId) {
    throw new BadRequestError('pricing snapshot workspace mismatch.');
  }
  const data = zarTx14Plain(rec.get('data'));
  if (String(data.identityKey || '') !== identityKey) {
    throw new BadRequestError('pricing snapshot identity mismatch.');
  }
  zarTx14ComponentsFromSnapshotData(data);
  const bound =
    data.tx14Bound === true || String(data.tx14Bound || '') === 'true';
  if (!bound) {
    const next = Object.assign({}, data, { tx14Bound: true });
    rec.set('data', next);
    const rev = Number(rec.get('revision') || 1);
    rec.set('revision', rev + 1);
    app.save(rec);
    return next;
  }
  return data;
}

function zarTx14ScanWageAccount(app, workspaceId) {
  const rows = [];
  let page = 0;
  while (true) {
    const batch = app.findRecordsByFilter(
      'zar_accounting_accounts',
      'workspace = {:ws}',
      'id',
      200,
      page * 200,
      { ws: workspaceId },
    );
    for (let i = 0; i < batch.length; i++) rows.push(batch[i]);
    if (batch.length < 200) break;
    page += 1;
  }
  let byCode = null;
  let byRole = null;
  const byLogical = [];
  for (let i = 0; i < rows.length; i++) {
    const rec = rows[i];
    const data = zarTx14Plain(rec.get('data'));
    const accountId = String(data.accountId || rec.id || '');
    const code = String(data.code || '');
    const role = String(data.systemRole || '');
    if (code === '4500') {
      if (byCode) {
        throw new BadRequestError('duplicate 4500 accounts in workspace.');
      }
      byCode = { rec: rec, data: data, accountId: accountId };
    }
    if (role === 'revenue_wage') {
      if (byRole) {
        throw new BadRequestError('duplicate wage-income role in workspace.');
      }
      byRole = { rec: rec, data: data, accountId: accountId };
    }
    if (accountId === 'acct-4500' || rec.id === 'acct-4500') {
      byLogical.push({ rec: rec, data: data, accountId: accountId });
    }
  }
  if (byLogical.length > 1) {
    throw new BadRequestError(
      'duplicate wage account logical identity acct-4500 in workspace.',
    );
  }
  return {
    byCode: byCode,
    byRole: byRole,
    byId: byLogical.length === 1 ? byLogical[0] : null,
  };
}

function zarTx14FindWorkspaceAccountRecord(app, workspaceId, logicalAccountId) {
  const listed = [];
  let page = 0;
  while (true) {
    const batch = app.findRecordsByFilter(
      'zar_accounting_accounts',
      'workspace = {:ws}',
      'id',
      200,
      page * 200,
      { ws: workspaceId },
    );
    for (let i = 0; i < batch.length; i++) listed.push(batch[i]);
    if (batch.length < 200) break;
    page += 1;
  }
  const wanted = String(logicalAccountId || '');
  for (let i = 0; i < listed.length; i++) {
    const rec = listed[i];
    const data = zarTx14Plain(rec.get('data'));
    const accountId = String(data.accountId || rec.id || '');
    if (accountId === wanted) return rec;
  }
  return null;
}

function zarTx14SaveValidatedAccount(app, workspaceId, physicalRecordId, data) {
  const rec = app.findRecordById(
    'zar_accounting_accounts',
    String(physicalRecordId || ''),
  );
  if (String(rec.get('workspace') || '') !== String(workspaceId)) {
    throw new BadRequestError(
      'wage account identity is occupied; overwrite is forbidden.',
    );
  }
  const current = zarTx14Plain(rec.get('data'));
  const currentLogical = String(current.accountId || rec.id || '');
  if (currentLogical !== 'acct-4500' || String(current.code || '') !== '4500') {
    throw new BadRequestError(
      'wage account identity is occupied; overwrite is forbidden.',
    );
  }
  rec.set('data', data);
  app.save(rec);
}

function zarTx14EnsureWageAccount(app, workspaceId) {
  const scan = zarTx14ScanWageAccount(app, workspaceId);
  if (scan.byRole && String(scan.byRole.data.code || '') !== '4500') {
    throw new BadRequestError(
      'wage-income role is mapped to another account; posting blocked.',
    );
  }
  if (scan.byId && String(scan.byId.data.code || '') !== '4500') {
    throw new BadRequestError(
      'wage account identity acct-4500 is occupied; overwrite is forbidden.',
    );
  }
  if (
    scan.byCode &&
    scan.byId &&
    String(scan.byCode.rec.id) !== String(scan.byId.rec.id)
  ) {
    throw new BadRequestError(
      'wage account logical identity conflicts with the validated 4500 record.',
    );
  }
  if (
    scan.byRole &&
    scan.byCode &&
    String(scan.byRole.rec.id) !== String(scan.byCode.rec.id)
  ) {
    throw new BadRequestError(
      'wage-income role is not bound to the validated 4500 record.',
    );
  }
  if (scan.byCode) {
    const data = scan.byCode.data;
    if (scan.byCode.accountId !== 'acct-4500') {
      throw new BadRequestError(
        '4500 physical identity does not match the validated wage mapping.',
      );
    }
    if (!scan.byId || String(scan.byId.rec.id) !== String(scan.byCode.rec.id)) {
      throw new BadRequestError(
        '4500 physical identity does not match the validated wage mapping.',
      );
    }
    if (
      String(data.accountType || '') !== 'revenue' ||
      String(data.normalBalance || '') !== 'credit' ||
      String(data.name || '').trim() !== 'درآمد اجرت' ||
      String(data.parentAccountId || '') !== 'acct-4000'
    ) {
      throw new BadRequestError(
        'account 4500 is incompatible with the wage-income mapping.',
      );
    }
    if (data.postingAllowed === false || data.active === false) {
      throw new BadRequestError('account 4500 is not postable.');
    }
    const role = String(data.systemRole || '').trim();
    if (role && role !== 'revenue_wage') {
      throw new BadRequestError(
        'account 4500 has a conflicting role; overwrite is forbidden.',
      );
    }
    if (String(data.workspaceId || workspaceId) !== workspaceId) {
      throw new BadRequestError('account 4500 belongs to another workspace.');
    }
    if (!role) {
      const next = Object.assign({}, data, {
        accountId: scan.byCode.accountId,
        workspaceId: workspaceId,
        systemRole: 'revenue_wage',
      });
      zarTx14SaveValidatedAccount(app, workspaceId, scan.byCode.rec.id, next);
    }
    return scan.byCode.accountId;
  }
  throw new BadRequestError('wage-income account 4500 is missing.');
}

module.exports = {
  zarTx14Enabled: zarTx14Enabled,
  zarTx14ComponentsFromSnapshotData: zarTx14ComponentsFromSnapshotData,
  zarTx14AssertClientSplitMatches: zarTx14AssertClientSplitMatches,
  zarTx14AssertAgreed: zarTx14AssertAgreed,
  zarTx14RejectDeferredCost: zarTx14RejectDeferredCost,
  zarTx14RequireSnapshot: zarTx14RequireSnapshot,
  zarTx14EnsureWageAccount: zarTx14EnsureWageAccount,
};
