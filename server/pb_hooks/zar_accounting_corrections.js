/// C3 correction commands on the existing PocketBase accounting engine.
/// Called from zar_accounting.js. Does not start a second engine.

const BLOCKED_MANUAL_ROLES = {
  inventory_gold: true,
  inventory_fx: true,
  inventory_coin: true,
  inventory_silver: true,
  ar_control: true,
  ap_control: true,
  cogs: true,
  cash_control: true,
  customer_deposits: true,
  customer_advances: true,
  supplier_advances: true,
  sales_returns: true,
  revenue_sales: true,
  revenue_wage: true,
};

const BLOCKED_MANUAL_IDS = {
  'acct-1100': true,
  'acct-1300': true,
  'acct-1400': true,
  'acct-1410': true,
  'acct-1420': true,
  'acct-1430': true,
  'acct-4600': true,
  'acct-1500': true,
  'acct-1600': true,
  'acct-2100': true,
  'acct-2200': true,
  'acct-2300': true,
  'acct-4100': true,
  'acct-4500': true,
  'acct-4190': true,
  'acct-5000': true,
};

const BLOCKED_CANCEL_KINDS = {
  recognizedReceivable: true,
  recognizedPayable: true,
  customerAdvance: true,
  supplierPrepayment: true,
  customerDeposit: true,
};

function zarCorrText(value, field) {
  const text = String(value == null ? '' : value).trim();
  if (!text) throw new BadRequestError(field + ' required.');
  return text;
}

function zarCorrRows(h, app, workspaceId, name) {
  return h.list(app, name, workspaceId).rows || [];
}

function zarCorrData(h, row) {
  return h.plain(row && row.data);
}

function zarCorrAbsDecimal(math, raw) {
  let text = String(raw == null ? '' : raw).trim();
  if (text.startsWith('-') || text.startsWith('+')) text = text.slice(1);
  // Validate magnitude with the same exact contract before any repair.
  return zarCorrNormDecimal(text);
}

/// Canonicalize only after the existing exact decimal contract accepts the
/// persisted string. Multi-dot / malformed values must fail closed — never
/// silently join fractional fragments (e.g. "100000000.0.0" → "100000000").
function zarCorrNormDecimal(raw) {
  let text = String(raw == null ? '' : raw).trim();
  if (!text) {
    throw new BadRequestError('persisted decimal quantity is missing or empty.');
  }
  const negative = text.startsWith('-');
  if (text.startsWith('+') || text.startsWith('-')) text = text.slice(1);
  // Same magnitude contract as zarAcctRequirePositiveDecimal / zarAcctMulDecimal.
  if (!/^(0|[1-9]\d*)(\.\d+)?$/.test(text)) {
    throw new BadRequestError('persisted decimal quantity is malformed.');
  }
  if (text.indexOf('.') >= 0) {
    const parts = text.split('.');
    let whole = parts[0].replace(/^0+(?=\d)/, '');
    if (!whole) whole = '0';
    const frac = (parts[1] || '').replace(/0+$/, '');
    text = frac ? whole + '.' + frac : whole;
  } else {
    text = text.replace(/^0+(?=\d)/, '') || '0';
  }
  if (!text || text === '0') return '0';
  return negative ? '-' + text : text;
}

function zarCorrFindWorkspaceEvent(app, workspaceId, eventId) {
  if (!eventId) return null;
  let row = null;
  try {
    row = app.findRecordById('zar_accounting_events', String(eventId));
  } catch (_) {
    row = null;
  }
  if (!row || String(row.get('workspace') || '') !== String(workspaceId)) {
    return null;
  }
  return row;
}

function zarCorrRequireCarryingCost(math, raw) {
  if (raw === undefined || raw === null || raw === '') {
    throw new BadRequestError('authoritative carrying cost is missing.');
  }
  return math.zarAcctNormalizeIntString(raw, 'carryingCost');
}

function zarCorrRequireExplainedHistory(math, h, app, workspaceId, fulfilments, obligationRow, effectiveAt) {
  const data = h.plain(obligationRow.data);
  if (data.openedQuantity === undefined || data.openedQuantity === null || data.openedQuantity === '') {
    throw new BadRequestError('original obligation quantity is missing; correction fails closed.');
  }
  if (data.remainingQuantity === undefined || data.remainingQuantity === null || data.remainingQuantity === '') {
    throw new BadRequestError('persisted obligation remaining is missing; correction fails closed.');
  }
  if (!data.eventId) {
    throw new BadRequestError('obligation creation event is missing; correction fails closed.');
  }
  if (!zarCorrFindWorkspaceEvent(app, workspaceId, data.eventId)) {
    throw new BadRequestError(
      'obligation creation event is missing or outside the workspace; correction fails closed.',
    );
  }
  if (!data.openedAt) {
    throw new BadRequestError('obligation openedAt is missing; correction fails closed.');
  }
  const openedAt = new Date(data.openedAt).getTime();
  if (isNaN(openedAt)) {
    throw new BadRequestError('obligation openedAt is invalid; correction fails closed.');
  }
  const opened = zarCorrNormDecimal(data.openedQuantity);
  const persisted = zarCorrNormDecimal(data.remainingQuantity);
  const limit = new Date(effectiveAt).getTime();
  if (isNaN(limit)) throw new BadRequestError('effectiveAt invalid.');
  if (limit < openedAt) {
    throw new BadRequestError('correction cannot precede the obligation openedAt.');
  }
  let consumed = '0';
  for (const row of fulfilments) {
    const fulfilment = h.plain(row.data);
    if (String(fulfilment.obligationId || '') !== String(obligationRow.id)) continue;
    const rowWorkspace = String(row.workspace || row.get && row.get('workspace') || '');
    if (rowWorkspace && rowWorkspace !== String(workspaceId)) {
      throw new BadRequestError(
        'fulfilment belongs to a foreign workspace; correction fails closed.',
      );
    }
    if (fulfilment.workspaceId && String(fulfilment.workspaceId) !== String(workspaceId)) {
      throw new BadRequestError(
        'fulfilment workspace attribution is foreign; correction fails closed.',
      );
    }
    if (!fulfilment.eventId) {
      throw new BadRequestError('fulfilment event reference is missing; correction fails closed.');
    }
    // Nonempty dangling / foreign event ids are not authoritative evidence.
    if (!zarCorrFindWorkspaceEvent(app, workspaceId, fulfilment.eventId)) {
      throw new BadRequestError(
        'fulfilment event is missing or outside the workspace; correction fails closed.',
      );
    }
    if (fulfilment.quantity === undefined || fulfilment.quantity === null || fulfilment.quantity === '') {
      throw new BadRequestError('fulfilment quantity is missing; correction fails closed.');
    }
    const qty = zarCorrNormDecimal(fulfilment.quantity);
    if (qty === '0' || String(qty).startsWith('-')) {
      throw new BadRequestError('fulfilment quantity is invalid; correction fails closed.');
    }
    if (!fulfilment.at) {
      throw new BadRequestError('fulfilment effective date is missing.');
    }
    const at = new Date(fulfilment.at).getTime();
    if (isNaN(at)) throw new BadRequestError('fulfilment effective date is missing.');
    if (at < openedAt) {
      throw new BadRequestError(
        'fulfilment effective date precedes the obligation openedAt; correction fails closed.',
      );
    }
    if (at > limit) {
      throw new BadRequestError('backdated correction after a later fulfilment is rejected.');
    }
    consumed = math.zarAcctAddDecimal(consumed, qty);
  }
  let historical;
  try {
    historical = math.zarAcctSubDecimal(opened, consumed);
  } catch (_) {
    throw new BadRequestError('obligation history does not explain the remaining quantity.');
  }
  if (zarCorrNormDecimal(historical) !== persisted) {
    throw new BadRequestError(
      'historical remaining differs from persisted remaining; backdated correction is rejected.',
    );
  }
}

function zarCorrWorkspaceOwned(math, h, app, workspaceId, assetKey) {
  const boxes = {};
  const movements = zarCorrRows(h, app, workspaceId, 'zar_accounting_movements');
  for (const row of movements) {
    const data = zarCorrData(h, row);
    if (String(data.assetIdentityKey || '') !== assetKey) continue;
    if ((data.ownership || 'owned') !== 'owned') continue;
    if (data.cashboxId) boxes[String(data.cashboxId)] = true;
  }
  let total = '0';
  for (const cashboxId of Object.keys(boxes)) {
    total = math.zarAcctAddDecimal(total, h.ownedQty(app, workspaceId, cashboxId, assetKey));
  }
  return zarCorrNormDecimal(total);
}

function zarCorrRequireLayerReconciled(math, h, app, workspaceId, assetKey) {
  const owned = zarCorrWorkspaceOwned(math, h, app, workspaceId, assetKey);
  const layer = h.findLayer(app, workspaceId, assetKey);
  if (!layer) {
    if (owned !== '0') {
      throw new BadRequestError('cost layer is missing while owned quantity remains.');
    }
    return;
  }
  if (
    layer.data.remainingQuantity === undefined ||
    layer.data.remainingQuantity === null ||
    layer.data.remainingQuantity === ''
  ) {
    throw new BadRequestError('cost layer remaining quantity is missing.');
  }
  const remaining = zarCorrNormDecimal(layer.data.remainingQuantity);
  const carrying = zarCorrRequireCarryingCost(math, layer.data.carryingCostToman);
  if (remaining !== owned) {
    throw new BadRequestError('cost layer quantity does not reconcile to owned quantity.');
  }
  if (remaining === '0' && carrying !== '0') {
    throw new BadRequestError('depleted cost layer must have zero carrying.');
  }
}

function zarCorrManualBlocked(accountId, role) {
  if (role && (BLOCKED_MANUAL_ROLES[role] || role.indexOf('cashbox:') === 0)) return true;
  if (
    role === 'capital' ||
    role === 'drawings' ||
    role === 'retained_earnings' ||
    role === 'opening_equity'
  ) {
    return true;
  }
  if (BLOCKED_MANUAL_IDS[accountId] || accountId.indexOf('acct-cashbox-') === 0) return true;
  if (
    accountId === 'acct-3100' ||
    accountId === 'acct-3200' ||
    accountId === 'acct-3300' ||
    accountId === 'acct-3400'
  ) {
    return true;
  }
  return accountId !== 'acct-4900' && accountId !== 'acct-6100';
}

function zarCorrManualIdentity(h, raw) {
  const role = raw.accountRole ? String(raw.accountRole).trim() : '';
  const accountId = raw.accountId ? String(raw.accountId).trim() : '';
  const fromRole = role && h.roleToAccountId ? h.roleToAccountId(role) : '';
  if (role && accountId && fromRole !== accountId) {
    throw new BadRequestError('manual journal role does not match the account identity.');
  }
  const id = accountId || fromRole || '';
  if (!id) throw new BadRequestError('manual journal line has no account.');
  if (zarCorrManualBlocked(id, role)) {
    throw new BadRequestError('manual journal cannot post a controlled account.');
  }
  return { accountId: id, accountRole: role || undefined };
}

function zarCorrBuildPhysicalReturn(h, app, workspaceId, payload, effectiveAt, sale) {
  const math = h.math;
  const reason = zarCorrText(payload.reason, 'reason');
  const personId = zarCorrText(payload.personId, 'personId');
  const cashboxId = zarCorrText(payload.cashboxId, 'cashboxId');
  const originalId = zarCorrText(payload.originalEventId, 'originalEventId');
  const events = zarCorrRows(h, app, workspaceId, 'zar_accounting_events');
  let original = null;
  for (const row of events) {
    if (row.id === originalId) original = row;
  }
  if (!original) throw new BadRequestError('original event not in workspace.');
  const originalData = zarCorrData(h, original);
  if (originalData.economicType !== 'delivery') {
    throw new BadRequestError('return attaches only to a recognized delivery.');
  }
  const originalMs = new Date(originalData.effectiveAt).getTime();
  const returnMs = new Date(effectiveAt).getTime();
  if (isNaN(originalMs) || isNaN(returnMs) || returnMs < originalMs) {
    throw new BadRequestError(
      'return before the original effective date requires historical WAC and is rejected.',
    );
  }

  const movements = zarCorrRows(h, app, workspaceId, 'zar_accounting_movements');
  let movement = null;
  for (const row of movements) {
    const data = zarCorrData(h, row);
    if (data.eventId !== originalId || data.ownership !== 'owned') continue;
    const key = String(data.assetIdentityKey || '');
    if (!key || key === 'currency:TOMAN') continue;
    const inbound = !String(data.quantityDelta || '').startsWith('-');
    if (sale === inbound) continue;
    movement = data;
    break;
  }
  if (!movement) throw new BadRequestError('original owned asset movement not found.');
  const assetKey = String(movement.assetIdentityKey);
  if (payload.assetIdentityKey && String(payload.assetIdentityKey) !== assetKey) {
    throw new BadRequestError('return asset does not match the original.');
  }
  if (typeof h.assertNewSilverInventoryAllowed === 'function') {
    h.assertNewSilverInventoryAllowed(app, workspaceId, assetKey);
  }
  const jewelry =
    typeof h.isJewelryAssetKey === 'function'
      ? h.isJewelryAssetKey(assetKey)
      : String(assetKey).indexOf('jewelry:piece:') === 0;
  if (jewelry) {
    if (typeof h.assertJewelryMapping === 'function') {
      h.assertJewelryMapping(app, workspaceId, assetKey);
    }
    if (typeof h.assertNewJewelryInventoryAllowed === 'function') {
      h.assertNewJewelryInventoryAllowed(app, workspaceId, assetKey);
    }
    if (String(payload.quantity) !== '1') {
      throw new BadRequestError('jewelry unique piece quantity must be exactly 1.');
    }
    if (zarCorrAbsDecimal(math, movement.quantityDelta) !== '1') {
      throw new BadRequestError('jewelry original delivery quantity must be exactly 1.');
    }
    if (String(movement.cashboxId || '') !== String(cashboxId)) {
      throw new BadRequestError(
        'jewelry return cashbox does not match the original authorized location.',
      );
    }
  }
  const originalQty = zarCorrAbsDecimal(math, movement.quantityDelta);

  const fulfilments = zarCorrRows(h, app, workspaceId, 'zar_accounting_fulfilments');
  const obligationRows = zarCorrRows(h, app, workspaceId, 'zar_accounting_obligations');
  const obligationById = {};
  for (const row of obligationRows) obligationById[row.id] = row;
  let assetObligation = null;
  let assetFulfilment = null;
  let assetFulfilmentCount = 0;
  for (const row of fulfilments) {
    const data = zarCorrData(h, row);
    if (data.eventId !== originalId) continue;
    if (!data.obligationId) {
      throw new BadRequestError('original fulfilment obligation reference is missing.');
    }
    if (data.quantity === undefined || data.quantity === null || data.quantity === '') {
      throw new BadRequestError('original fulfilment quantity is missing.');
    }
    const obligation = obligationById[data.obligationId];
    if (!obligation) {
      throw new BadRequestError(
        'original fulfilment refers to a missing obligation; correction fails closed.',
      );
    }
    const obligationData = zarCorrData(h, obligation);
    if (obligationData.assetIdentityKey !== assetKey) continue;
    assetObligation = obligation;
    assetFulfilment = data;
    assetFulfilmentCount += 1;
  }
  if (!assetObligation || assetFulfilmentCount !== 1 || !assetFulfilment) {
    throw new BadRequestError('original asset fulfilment is not identifiable.');
  }
  if (zarCorrNormDecimal(assetFulfilment.quantity) !== zarCorrNormDecimal(originalQty)) {
    throw new BadRequestError('original asset fulfilment does not match the delivered movement.');
  }
  const assetData = zarCorrData(h, assetObligation);
  if (assetData.personId !== personId) {
    throw new BadRequestError('return person does not match the original.');
  }
  const tradeId = assetData.linkedTradeId;
  if (!tradeId) throw new BadRequestError('return without a trade link is rejected.');

  const journals = zarCorrRows(h, app, workspaceId, 'zar_accounting_journals');
  const originalJournalIds = {};
  let originalCost = '0';
  let originalConsideration = '0';
  let sawCost = false;
  for (const row of journals) {
    const data = zarCorrData(h, row);
    if (data.eventId !== originalId) continue;
    originalJournalIds[row.id] = true;
    for (const line of data.lines || []) {
      const role = line.accountRole;
      const debit = math.zarAcctNormalizeIntString(line.debitToman || '0', 'debit');
      const credit = math.zarAcctNormalizeIntString(line.creditToman || '0', 'credit');
      if (role === 'cogs' && debit !== '0') {
        originalCost = math.zarAcctAddIntString(originalCost, debit);
        sawCost = true;
      }
      if ((role === 'inventory_gold' || role === 'inventory_fx' || role === 'inventory_coin' || role === 'inventory_silver' || role === 'inventory_jewelry') && debit !== '0') {
        originalCost = math.zarAcctAddIntString(originalCost, debit);
        sawCost = true;
      }
      if (
        sale &&
        credit !== '0' &&
        (role === 'revenue_sales' ||
          line.accountId === 'acct-4200' ||
          line.accountId === 'acct-4300' ||
          line.accountId === 'acct-4400' ||
          line.accountId === 'acct-4600' ||
          line.account_id === 'acct-4200' ||
          line.account_id === 'acct-4300' ||
          line.account_id === 'acct-4400' ||
          line.account_id === 'acct-4600' ||
          role === 'revenue_wage' ||
          line.accountId === 'acct-4500' ||
          line.account_id === 'acct-4500')
      ) {
        originalConsideration = math.zarAcctAddIntString(originalConsideration, credit);
      }
    }
  }
  for (const row of journals) {
    const data = zarCorrData(h, row);
    if (data.reversesJournalId && originalJournalIds[data.reversesJournalId]) {
      throw new BadRequestError(
        'original journal was reversed; a separate physical return is rejected.',
      );
    }
  }
  if (!sawCost || originalCost === '0') {
    throw new BadRequestError(
      jewelry
        ? 'original jewelry delivery cost is unavailable, null or zero; return is not supported.'
        : 'original delivery cost is unavailable; a zero-COGS return is not supported.',
    );
  }
  if (sale && originalConsideration === '0') {
    throw new BadRequestError('original sale consideration is unavailable.');
  }
  if (!sale) originalConsideration = originalCost;

  const returnType = sale ? 'saleReturn' : 'purchaseReturn';
  let priorQty = '0';
  let priorCost = '0';
  let priorMoney = '0';
  const returnEventIds = {};
  for (const row of events) {
    const data = zarCorrData(h, row);
    if (data.economicType !== returnType) continue;
    const body = data.payload || {};
    if (body.originalEventId !== originalId) continue;
    returnEventIds[row.id] = true;
    priorQty = math.zarAcctAddDecimal(priorQty, String(body.quantity));
  }
  for (const row of journals) {
    const data = zarCorrData(h, row);
    if (!returnEventIds[data.eventId]) continue;
    for (const line of data.lines || []) {
      const debit = math.zarAcctNormalizeIntString(line.debitToman || '0', 'debit');
      const credit = math.zarAcctNormalizeIntString(line.creditToman || '0', 'credit');
      if (
        sale &&
        (line.accountRole === 'inventory_gold' || line.accountRole === 'inventory_fx' || line.accountRole === 'inventory_coin' || line.accountRole === 'inventory_silver' || line.accountRole === 'inventory_jewelry') &&
        debit !== '0'
      ) {
        priorCost = math.zarAcctAddIntString(priorCost, debit);
      }
      if (
        !sale &&
        (line.accountRole === 'inventory_gold' || line.accountRole === 'inventory_fx' || line.accountRole === 'inventory_coin' || line.accountRole === 'inventory_silver' || line.accountRole === 'inventory_jewelry') &&
        credit !== '0'
      ) {
        priorCost = math.zarAcctAddIntString(priorCost, credit);
      }
      if (sale && line.accountRole === 'sales_returns' && debit !== '0') {
        priorMoney = math.zarAcctAddIntString(priorMoney, debit);
      }
    }
  }
  if (!sale) priorMoney = priorCost;

  const take = math.zarAcctRequirePositiveDecimal(payload.quantity, 'quantity');
  const unreturnedQty = math.zarAcctSubDecimal(originalQty, priorQty);
  let afterQty;
  try {
    afterQty = math.zarAcctSubDecimal(unreturnedQty, take);
  } catch (_) {
    throw new BadRequestError('return quantity exceeds the original delivery.');
  }
  const costPortion = math.zarAcctProportionalConsideration(
    originalQty,
    take,
    originalCost,
    priorCost,
    afterQty,
  );
  const moneyPortion = math.zarAcctProportionalConsideration(
    originalQty,
    take,
    originalConsideration,
    priorMoney,
    afterQty,
  );
  if (
    math.zarAcctCmpIntString(
      math.zarAcctAddIntString(priorCost, costPortion),
      originalCost,
    ) > 0 ||
    math.zarAcctCmpIntString(
      math.zarAcctAddIntString(priorMoney, moneyPortion),
      originalConsideration,
    ) > 0
  ) {
    throw new BadRequestError('return allocations exceed the original cost or amount.');
  }

  zarCorrRequireExplainedHistory(
    math,
    h,
    app,
    workspaceId,
    fulfilments,
    assetObligation,
    effectiveAt,
  );
  const moneyKind = sale ? 'recognizedReceivable' : 'recognizedPayable';
  for (const row of obligationRows) {
    const money = zarCorrData(h, row);
    if (money.personId !== personId || money.linkedTradeId !== tradeId) continue;
    if (money.economicKind !== moneyKind || money.assetIdentityKey !== 'currency:TOMAN') continue;
    zarCorrRequireExplainedHistory(math, h, app, workspaceId, fulfilments, row, effectiveAt);
  }
  zarCorrRequireLayerReconciled(math, h, app, workspaceId, assetKey);

  if (
    assetKey.indexOf('silver:') === 0 &&
    typeof h.assertNewSilverInventoryAllowed === 'function'
  ) {
    h.assertNewSilverInventoryAllowed(app, workspaceId, assetKey);
  }
  const invRole =
    assetKey.indexOf('currency:') === 0
      ? 'inventory_fx'
      : assetKey.indexOf('coin:') === 0
        ? 'inventory_coin'
        : assetKey.indexOf('silver:') === 0
          ? 'inventory_silver'
          : jewelry
            ? 'inventory_jewelry'
            : 'inventory_gold';
  let costLayers;
  if (sale) {
    if (jewelry) {
      if (typeof h.restoreJewelrySid !== 'function') {
        throw new BadRequestError('jewelry SID restore helper is unavailable.');
      }
      costLayers = [
        h.restoreJewelrySid(
          app,
          workspaceId,
          assetKey,
          take,
          costPortion,
          null,
          effectiveAt,
        ),
      ];
    } else {
      costLayers = [
        h.acquire(app, workspaceId, assetKey, take, costPortion, null, effectiveAt),
      ];
    }
  } else {
    const layer = h.findLayer(app, workspaceId, assetKey);
    if (!layer) throw new BadRequestError('purchase cost layer is unavailable.');
    if (jewelry && String(layer.data.method || '') !== 'specific_identification') {
      throw new BadRequestError(
        'jewelry purchase return requires specific_identification SID layer.',
      );
    }
    const held = h.ownedQty(app, workspaceId, cashboxId, assetKey);
    if (jewelry && held !== '1') {
      throw new BadRequestError(
        'jewelry purchase return requires the exact owned piece in the original cashbox.',
      );
    }
    try {
      math.zarAcctSubDecimal(held, take);
    } catch (_) {
      throw new BadRequestError('physical quantity is insufficient for the purchase return.');
    }
    const unreturnedCost = math.zarAcctSubIntString(originalCost, priorCost);
    const layerQty = String(layer.data.remainingQuantity || '0');
    const layerCost = zarCorrRequireCarryingCost(math, layer.data.carryingCostToman);
    if (
      zarCorrNormDecimal(layerQty) !== zarCorrNormDecimal(unreturnedQty) ||
      layerCost !== unreturnedCost
    ) {
      throw new BadRequestError(
        'purchase cost is no longer separable on the layer; mixed-cost return is rejected.',
      );
    }
    const nextQty = math.zarAcctSubDecimal(layerQty, take);
    const nextCost = math.zarAcctSubIntString(layerCost, costPortion);
    if (math.zarAcctIsZeroDecimal(nextQty) && nextCost !== '0') {
      throw new BadRequestError('purchase return would leave cost without quantity.');
    }
    costLayers = [
      {
        assetIdentityKey: assetKey,
        layerId: layer.row.id,
        create: false,
        data: {
          remainingQuantity: nextQty,
          carryingCostToman: nextCost,
          lastEffectiveAt: effectiveAt,
        },
      },
    ];
  }

  const lines = [];
  const obligations = [];
  if (sale) {
    lines.push({ accountRole: invRole, debitToman: costPortion, creditToman: '0' });
    lines.push({ accountRole: 'cogs', debitToman: '0', creditToman: costPortion });
    lines.push({
      accountRole: 'sales_returns',
      debitToman: moneyPortion,
      creditToman: '0',
      personId: personId,
    });
  } else {
    lines.push({ accountRole: invRole, debitToman: '0', creditToman: costPortion });
  }
  zarCorrSettleReturnMoney(
    math,
    obligationRows,
    h,
    sale,
    personId,
    tradeId,
    moneyPortion,
    lines,
    obligations,
  );

  return {
    journals: [
      {
        documentNumberPrefix: sale ? 'SRET' : 'PRET',
        lines: lines,
        memo: 'returnOf=' + originalId + ';qty=' + take + ';reason=' + reason,
      },
    ],
    movements: [
      {
        cashboxId: cashboxId,
        assetIdentityKey: assetKey,
        quantityDelta: sale ? take : '-' + take,
        ownership: 'owned',
      },
    ],
    obligations: obligations,
    costLayers: costLayers,
  };
}

function zarCorrSettleReturnMoney(
  math,
  obligationRows,
  h,
  sale,
  personId,
  tradeId,
  amount,
  lines,
  obligations,
) {
  const wanted = sale ? 'recognizedReceivable' : 'recognizedPayable';
  let left = amount;
  for (const row of obligationRows) {
    if (left === '0') break;
    const data = h.plain(row.data);
    if (data.personId !== personId || data.linkedTradeId !== tradeId) continue;
    if (data.economicKind !== wanted || data.assetIdentityKey !== 'currency:TOMAN') continue;
    const remaining = math.zarAcctNormalizeIntString(data.remainingQuantity || '0', 'remaining');
    if (remaining === '0') continue;
    const cut = math.zarAcctCmpIntString(remaining, left) < 0 ? remaining : left;
    obligations.push({ obligationId: row.id, quantityDelta: '-' + cut });
    if (sale) {
      lines.push({
        accountRole: 'ar_control',
        debitToman: '0',
        creditToman: cut,
        personId: personId,
      });
    } else {
      lines.push({
        accountRole: 'ap_control',
        debitToman: cut,
        creditToman: '0',
        personId: personId,
      });
    }
    left = math.zarAcctSubIntString(left, cut);
  }
  if (left === '0') return;
  if (sale) {
    lines.push({
      accountRole: 'ap_control',
      debitToman: '0',
      creditToman: left,
      personId: personId,
    });
    obligations.push({
      personId: personId,
      direction: 'deliver',
      assetIdentityKey: 'currency:TOMAN',
      quantity: left,
      economicKind: 'recognizedPayable',
      linkedTradeId: tradeId,
    });
    return;
  }
  lines.push({
    accountRole: 'ar_control',
    debitToman: left,
    creditToman: '0',
    personId: personId,
  });
  obligations.push({
    personId: personId,
    direction: 'receive',
    assetIdentityKey: 'currency:TOMAN',
    quantity: left,
    economicKind: 'recognizedReceivable',
    linkedTradeId: tradeId,
  });
}

function zarCorrBuildAgreementCancellation(h, app, workspaceId, payload, effectiveAt) {
  const math = h.math;
  const tradeId = zarCorrText(payload.tradeId, 'tradeId');
  zarCorrText(payload.reason, 'reason');
  const events = zarCorrRows(h, app, workspaceId, 'zar_accounting_events');
  const obligationRows = zarCorrRows(h, app, workspaceId, 'zar_accounting_obligations');
  const fulfilments = zarCorrRows(h, app, workspaceId, 'zar_accounting_fulfilments');
  const fulfilled = {};
  for (const row of fulfilments) {
    const data = zarCorrData(h, row);
    if (data.obligationId) fulfilled[data.obligationId] = true;
  }
  const trade = [];
  for (const row of obligationRows) {
    const data = zarCorrData(h, row);
    if (data.linkedTradeId === tradeId) trade.push({ row: row, data: data });
  }
  const openExec = trade.filter((item) => {
    if (item.data.economicKind !== 'executoryTrade') return false;
    return !math.zarAcctIsZeroDecimal(String(item.data.remainingQuantity || '0'));
  });
  if (openExec.length === 0) {
    throw new BadRequestError('no open unfulfilled agreement to cancel.');
  }
  for (const item of openExec) {
    zarCorrRequireExplainedHistory(
      math,
      h,
      app,
      workspaceId,
      fulfilments,
      item.row,
      effectiveAt,
    );
  }
  const agreementIds = {};
  for (const item of openExec) agreementIds[item.data.eventId] = true;
  const ids = Object.keys(agreementIds);
  if (ids.length !== 1) throw new BadRequestError('agreement history is ambiguous.');
  let agreement = null;
  for (const row of events) {
    if (row.id === ids[0]) agreement = row;
  }
  const agreementData = agreement ? zarCorrData(h, agreement) : null;
  if (!agreementData || agreementData.economicType !== 'tradeAgreement') {
    throw new BadRequestError('original agreement event was not found.');
  }
  const agreementMs = new Date(agreementData.effectiveAt).getTime();
  const cancelMs = new Date(effectiveAt).getTime();
  if (isNaN(agreementMs) || isNaN(cancelMs) || cancelMs < agreementMs) {
    throw new BadRequestError('cancellation cannot precede the agreement.');
  }
  for (const item of trade) {
    if (fulfilled[item.row.id] || BLOCKED_CANCEL_KINDS[item.data.economicKind]) {
      throw new BadRequestError(
        'an agreement with delivery, recognition, prepayment, or deposit is not cancelled by this command.',
      );
    }
  }
  return {
    journals: [],
    movements: [],
    obligations: openExec.map((item) => ({
      obligationId: item.row.id,
      quantityDelta:
        '-' + math.zarAcctRequirePositiveDecimal(item.data.remainingQuantity, 'remaining'),
    })),
    costLayers: [],
  };
}

function zarCorrBuildManualJournal(h, payload) {
  const math = h.math;
  const reason = zarCorrText(payload.reason, 'reason');
  const rawLines = payload.lines;
  if (!Array.isArray(rawLines) || rawLines.length < 2) {
    throw new BadRequestError('manual journal requires at least two lines.');
  }
  const lines = [];
  let debit = '0';
  let credit = '0';
  for (const raw of rawLines) {
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
      throw new BadRequestError('manual journal line is invalid.');
    }
    if (raw.personId || raw.cashboxId) {
      throw new BadRequestError('manual journal cannot address a person or cashbox subledger.');
    }
    const identity = zarCorrManualIdentity(h, raw);
    const lineDebit = math.zarAcctNormalizeIntString(raw.debitToman || '0', 'debitToman');
    const lineCredit = math.zarAcctNormalizeIntString(raw.creditToman || '0', 'creditToman');
    if ((lineDebit !== '0' && lineCredit !== '0') || (lineDebit === '0' && lineCredit === '0')) {
      throw new BadRequestError('each manual journal line is debit or credit, not both.');
    }
    debit = math.zarAcctAddIntString(debit, lineDebit);
    credit = math.zarAcctAddIntString(credit, lineCredit);
    const line = {
      accountId: identity.accountId,
      debitToman: lineDebit,
      creditToman: lineCredit,
      memo: reason,
    };
    if (identity.accountRole) line.accountRole = identity.accountRole;
    lines.push(line);
  }
  if (debit !== credit || debit === '0') {
    throw new BadRequestError('manual journal is not balanced.');
  }
  return {
    journals: [
      {
        documentNumberPrefix: 'MAN',
        lines: lines,
        memo: 'manual;reason=' + reason,
      },
    ],
    movements: [],
    obligations: [],
    costLayers: [],
  };
}

module.exports = {
  buildSaleReturn: function (h, app, workspaceId, payload, effectiveAt) {
    return zarCorrBuildPhysicalReturn(h, app, workspaceId, payload, effectiveAt, true);
  },
  buildPurchaseReturn: function (h, app, workspaceId, payload, effectiveAt) {
    return zarCorrBuildPhysicalReturn(h, app, workspaceId, payload, effectiveAt, false);
  },
  buildAgreementCancellation: zarCorrBuildAgreementCancellation,
  buildManualJournal: zarCorrBuildManualJournal,
  requireLayerReconciled: zarCorrRequireLayerReconciled,
  requireExplainedHistory: zarCorrRequireExplainedHistory,
  requireCarryingCost: zarCorrRequireCarryingCost,
  workspaceOwned: zarCorrWorkspaceOwned,
};
