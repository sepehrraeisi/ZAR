/// E2-TX-16 bounded DEV: receive FX against recognized Toman AR.
/// Default fail-closed. Never posts sale revenue, COGS, or FX gain/loss.
/// Historical persisted integrity remains checkable when the posting gate is off.

function zarTx16Enabled(app) {
  try {
    const disabled = String(
      $os.readFile(app.dataDir() + '/zar_tx16_fx_ar_conversion_dev.disabled') ||
        '',
    ).trim();
    if (disabled === '1' || disabled.toLowerCase() === 'true') {
      return false;
    }
  } catch (_) {
    // ignore
  }
  try {
    const env = String($os.getenv('ZAR_TX16_FX_AR_CONVERSION_DEV') || '');
    if (env === '1' || env.toLowerCase() === 'true') {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const meta = app.settings().meta || {};
    if (meta.zarTx16FxArConversionDevEnabled === true) {
      return true;
    }
  } catch (_) {
    // ignore
  }
  try {
    const marker = app.dataDir() + '/zar_tx16_fx_ar_conversion_dev.enabled';
    const raw = String($os.readFile(marker) || '');
    return raw.trim() === '1' || raw.trim().toLowerCase() === 'true';
  } catch (_) {
    return false;
  }
}

function zarTx16IsType(economicType) {
  return (
    economicType === 'fxArConversionAgreement' ||
    economicType === 'fxArConversionReceipt' ||
    economicType === 'fxArConversionReceiptReversal'
  );
}

function zarTx16Plain(value) {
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
  if (typeof value === 'object' && !Array.isArray(value)) return value;
  return {};
}

function zarTx16RequireEnabled(app) {
  if (!zarTx16Enabled(app)) {
    throw new BadRequestError(
      'FX conversion settlement is disabled outside the isolated DEV lab.',
    );
  }
}

function zarTx16TrustedScale() {
  return {
    USD: 2,
    EUR: 2,
    AED: 2,
    TRY: 2,
    GBP: 2,
    CAD: 2,
  };
}

function zarTx16IsNativeFx(assetKey) {
  try {
    zarTx16RequireCanonicalFxKey(assetKey);
    return true;
  } catch (_) {
    return false;
  }
}

function zarTx16RequireCanonicalFxKey(assetKey) {
  const key = String(assetKey == null ? '' : assetKey);
  if (!key || key !== key.trim() || key.indexOf('currency:') !== 0) {
    throw new BadRequestError('conversion receipt requires an eligible FX identity.');
  }
  const code = key.substring('currency:'.length);
  if (
    !code ||
    code !== code.trim() ||
    code !== code.toUpperCase() ||
    code.indexOf(' ') >= 0 ||
    code === 'TOMAN' ||
    code === 'IRR' ||
    key !== 'currency:' + code ||
    !Object.prototype.hasOwnProperty.call(zarTx16TrustedScale(), code)
  ) {
    throw new BadRequestError('conversion receipt requires an eligible FX identity.');
  }
  return key;
}

function zarTx16LooksLikeConversion(data) {
  const payload = (data && data.payload) || {};
  if (
    payload.agreedRateToman ||
    payload.equivalentToman ||
    payload.agreementEventId ||
    payload.agreedRateAt
  ) {
    return true;
  }
  return false;
}

function zarTx16LooksLikeConversionJournal(documentNumber) {
  const doc = String(documentNumber || '').trim();
  return (
    doc.indexOf('TX16-RCV-') === 0 ||
    doc.indexOf('TX16-REV-') === 0 ||
    doc.indexOf('TX16RCV-') === 0 ||
    doc.indexOf('TX16REV-') === 0
  );
}

function zarTx16EventHasConversionJournal(app, workspaceId, helpers, eventId) {
  const journals = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_journals',
    eventId,
  );
  for (const row of journals) {
    const data = helpers.plain(row.data || row);
    if (zarTx16LooksLikeConversionJournal(data.documentNumber)) {
      return true;
    }
  }
  return false;
}

function zarTx16RequireCanonicalFxQuantity(app, helpers, payload) {
  const assetKey = zarTx16RequireCanonicalFxKey(payload.assetIdentityKey);
  const unit = String(payload.unit || payload.quantityUnit || '').trim().toLowerCase();
  const code = assetKey.substring('currency:'.length).toLowerCase();
  if (unit && unit !== 'unit' && unit !== 'currency' && unit !== code) {
    throw new BadRequestError('quantity unit is incompatible with FX identity.');
  }
  if (typeof helpers.canonicalQuantity === 'function') {
    helpers.canonicalQuantity(
      app,
      assetKey,
      payload.quantity,
      payload.unit || payload.quantityUnit || '',
      {},
    );
    return helpers.math.zarAcctRequirePositiveDecimal(payload.quantity, 'quantity');
  }
  const qty = helpers.math.zarAcctRequirePositiveDecimal(payload.quantity, 'quantity');
  const scale = zarTx16TrustedScale()[assetKey.substring('currency:'.length).toUpperCase()];
  const fraction = String(qty).indexOf('.') === -1 ? '' : String(qty).split('.')[1];
  if (fraction.length > scale && /[1-9]/.test(fraction.substring(scale))) {
    throw new BadRequestError(
      assetKey.substring('currency:'.length).toUpperCase() +
        ' exceeds trusted minor-unit scale ' +
        scale +
        '.',
    );
  }
  return qty;
}

function zarTx16RejectAutoRate(payload, math) {
  const source = String(payload.rateSource || payload.agreedRateSource || '')
    .trim()
    .toLowerCase();
  if (
    payload.useMarketRate === true ||
    source === 'market' ||
    source === 'wac' ||
    source === 'lasttrade' ||
    source === 'last_trade' ||
    source === 'default'
  ) {
    throw new BadRequestError(
      'market, WAC, last-trade, or default rate cannot replace the agreed conversion rate.',
    );
  }
  const rate = String(payload.agreedRateToman || '').trim();
  if (!rate) {
    throw new BadRequestError('explicit agreedRateToman required.');
  }
  math.zarAcctRequirePositiveDecimal(rate, 'agreedRateToman');
}

function zarTx16RequireRateTime(payload) {
  const raw = String(payload.agreedRateAt || '').trim();
  if (!raw) throw new BadRequestError('agreedRateAt required.');
  const t = new Date(raw).getTime();
  if (typeof t !== 'number' || isNaN(t)) {
    throw new BadRequestError('agreedRateAt invalid.');
  }
  return raw;
}

function zarTx16RequireRateNotAfter(rateAt, eventAt) {
  const rateMs = new Date(rateAt).getTime();
  const eventMs = new Date(eventAt).getTime();
  if (!isNaN(rateMs) && !isNaN(eventMs) && rateMs > eventMs) {
    throw new BadRequestError('agreed rate time cannot be after the event.');
  }
}

function zarTx16ExactEquivalent(math, quantity, rate) {
  const qty = math.zarAcctRequirePositiveDecimal(quantity, 'quantity');
  const agreed = math.zarAcctRequirePositiveDecimal(rate, 'agreedRateToman');
  const product = math.zarAcctMulDecimal(qty, agreed);
  if (String(product).indexOf('.') !== -1) {
    throw new BadRequestError(
      'fractional Toman conversion rejected; rounding policy is not authorized.',
    );
  }
  return math.zarAcctRequirePositiveIntString(product, 'equivalentToman');
}

function zarTx16MatchingEquivalent(math, payload) {
  const computed = zarTx16ExactEquivalent(
    math,
    payload.quantity,
    payload.agreedRateToman,
  );
  const claimed = String(payload.equivalentToman || '').trim();
  if (claimed && math.zarAcctNormalizeIntString(claimed, 'equivalentToman') !== computed) {
    throw new BadRequestError('forged agreed equivalent rejected.');
  }
  return computed;
}

function zarTx16OptionalCash(math, raw) {
  const text = String(raw == null ? '' : raw).trim();
  if (!text || text === '0') return '0';
  if (text.indexOf('.') !== -1) {
    throw new BadRequestError('fractional Toman cash rejected.');
  }
  return math.zarAcctRequirePositiveIntString(text, 'tomanCashAmount');
}

function zarTx16RequireAffirmativeConfirmation(payload) {
  if (payload.confirmed !== true) {
    throw new BadRequestError(
      'unconfirmed receipt posts nothing; record agreement separately.',
    );
  }
  const state = String(payload.receiptState || '')
    .trim()
    .toLowerCase();
  if (!state) return;
  if (
    state === 'pending' ||
    state === 'unconfirmed' ||
    state === 'false' ||
    state === 'draft'
  ) {
    throw new BadRequestError('contradictory or pending receipt state posts nothing.');
  }
  if (state !== 'confirmed' && state !== 'received') {
    throw new BadRequestError('invalid receipt confirmation.');
  }
}

function zarTx16FindEvent(app, workspaceId, eventId, plain) {
  let rec = null;
  try {
    rec = app.findRecordById('zar_accounting_events', eventId);
  } catch (_) {
    rec = null;
  }
  if (!rec || rec.get('workspace') !== workspaceId) return null;
  return { row: rec, data: plain(rec.get('data')) };
}

function zarTx16RequireCompleteList(listed, label) {
  if (!listed || listed.truncated) {
    throw new BadRequestError(label + ' history is incomplete; fail closed.');
  }
  return listed.rows || [];
}

function zarTx16ListMovements(app, workspaceId, list, plain) {
  return zarTx16RequireCompleteList(
    list(app, 'zar_accounting_movements', workspaceId),
    'movement',
  ).map((row) => {
    const data = plain(row.data || row);
    data.eventId = data.eventId || row.id;
    return data;
  });
}

function zarTx16HasLaterDisposition(
  app,
  workspaceId,
  assetKey,
  originalEventId,
  originalEffectiveAt,
  list,
  plain,
) {
  const originalMs = new Date(originalEffectiveAt).getTime();
  const movements = zarTx16ListMovements(app, workspaceId, list, plain);
  for (const m of movements) {
    if (String(m.eventId || '') === originalEventId) continue;
    if (String(m.assetIdentityKey || '') !== assetKey) continue;
    const delta = String(m.quantityDelta || '');
    if (delta.charAt(0) !== '-') continue;
    const at = new Date(m.effectiveAt || 0).getTime();
    if (!isNaN(originalMs) && !isNaN(at) && at < originalMs) continue;
    const ev = zarTx16FindEvent(app, workspaceId, String(m.eventId || ''), plain);
    if (!ev) return true;
    if (
      ev.data.economicType === 'fxArConversionReceiptReversal' &&
      String((ev.data.payload || {}).originalEventId || '') === originalEventId
    ) {
      continue;
    }
    return true;
  }
  return false;
}

function zarTx16AssertTomanAr(app, workspaceId, personId, obligationId, effectiveAt, helpers, requireOpen) {
  let rec = null;
  try {
    rec = app.findRecordById('zar_accounting_obligations', obligationId);
  } catch (_) {
    rec = null;
  }
  if (!rec || rec.get('workspace') !== workspaceId) {
    throw new BadRequestError('obligation not found in workspace.');
  }
  const data = helpers.plain(rec.get('data'));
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
  zarTx16AssertCurrentObligationState(app, workspaceId, helpers, obligationId);
  const rem = helpers.math.zarAcctNormalizeIntString(
    data.remainingQuantity || 0,
    'remaining',
  );
  if (requireOpen !== false && rem === '0') {
    throw new BadRequestError('obligation is closed.');
  }
  if (data.openedAt) {
    const opened = new Date(data.openedAt).getTime();
    const eff = new Date(effectiveAt).getTime();
    if (!isNaN(opened) && !isNaN(eff) && eff < opened) {
      throw new BadRequestError('collection before obligation openedAt.');
    }
  }
  return { rec: rec, data: data, remaining: rem };
}

function zarTx16ValidateShape(app, workspaceId, payload, effectiveAt, helpers) {
  if (String(payload.direction || '') === 'pay' || String(payload.side || '') === 'pay') {
    throw new BadRequestError('outgoing FX conversion settlement is deferred.');
  }
  if (String(payload.bankAccountId || '').trim()) {
    throw new BadRequestError('FX bank is deferred.');
  }
  zarTx16RejectAutoRate(payload, helpers.math);
  const rateAt = zarTx16RequireRateTime(payload);
  zarTx16RequireRateNotAfter(rateAt, effectiveAt);
  const personId = String(payload.personId || '').trim();
  const cashboxId = String(payload.cashboxId || '').trim();
  const obligationId = String(payload.obligationId || '').trim();
  if (!personId || !cashboxId || !obligationId) {
    throw new BadRequestError(
      'personId, cashboxId, and obligationId required for conversion settlement.',
    );
  }
  helpers.requirePerson(app, workspaceId, personId);
  helpers.requireCashbox(app, workspaceId, cashboxId);
  const assetKey = zarTx16RequireCanonicalFxKey(payload.assetIdentityKey);
  const quantity = zarTx16RequireCanonicalFxQuantity(app, helpers, payload);
  const equivalent = zarTx16MatchingEquivalent(helpers.math, payload);
  const cash = zarTx16OptionalCash(helpers.math, payload.tomanCashAmount);
  const target = zarTx16AssertTomanAr(
    app,
    workspaceId,
    personId,
    obligationId,
    effectiveAt,
    helpers,
    true,
  );
  const total = helpers.math.zarAcctAddIntString(equivalent, cash);
  if (helpers.math.zarAcctCmpIntString(total, target.remaining) > 0) {
    throw new BadRequestError(
      'collection exceeds remaining receivable (' + target.remaining + ').',
    );
  }
  return {
    personId: personId,
    cashboxId: cashboxId,
    obligationId: obligationId,
    assetKey: assetKey,
    quantity: quantity,
    equivalent: equivalent,
    cash: cash,
    total: total,
  };
}

function zarTx16Sealed(payload) {
  return {
    personId: String(payload.personId || '').trim(),
    obligationId: String(payload.obligationId || '').trim(),
    cashboxId: String(payload.cashboxId || '').trim(),
    assetIdentityKey: zarTx16RequireCanonicalFxKey(payload.assetIdentityKey),
    quantity: String(payload.quantity || '').trim(),
    agreedRateToman: String(payload.agreedRateToman || '').trim(),
    agreedRateAt: String(payload.agreedRateAt || '').trim(),
    equivalentToman: String(payload.equivalentToman || '').trim(),
    tomanCashAmount: String(payload.tomanCashAmount || '0').trim() || '0',
  };
}

function zarTx16AssertSealedMatch(agreementPayload, receiptPayload) {
  const left = zarTx16Sealed(agreementPayload);
  const right = zarTx16Sealed(receiptPayload);
  const keys = Object.keys(left);
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    if (key === 'equivalentToman' && (!left[key] || !right[key])) continue;
    if (left[key] !== right[key]) {
      throw new BadRequestError('sealed conversion agreement mutation rejected.');
    }
  }
}

function zarTx16EventId(eventRow, data) {
  return eventRow.row ? eventRow.row.id : eventRow.id || data.eventId;
}

function zarTx16AssertLinkedAgreement(app, workspaceId, payload, effectiveAt, helpers, eventId) {
  const agreementId = String(payload.agreementEventId || '').trim();
  if (!agreementId) return;
  const agreement = zarTx16FindEvent(app, workspaceId, agreementId, helpers.plain);
  if (!agreement || agreement.data.economicType !== 'fxArConversionAgreement') {
    throw new BadRequestError('original conversion agreement not found.');
  }
  const agreementAt = new Date(agreement.data.effectiveAt).getTime();
  const receiptAt = new Date(effectiveAt).getTime();
  if (!isNaN(agreementAt) && !isNaN(receiptAt) && receiptAt < agreementAt) {
    throw new BadRequestError('linked receipt cannot precede its agreement.');
  }
  zarTx16AssertSealedMatch(agreement.data.payload || {}, payload);
  const events = zarTx16RequireCompleteList(
    helpers.list(app, 'zar_accounting_events', workspaceId),
    'event',
  );
  for (const row of events) {
    const data = helpers.plain(row.data || row);
    if (String(row.id || '') === String(eventId || '')) continue;
    if (data.economicType !== 'fxArConversionReceipt') continue;
    if (String((data.payload || {}).agreementEventId || '').trim() === agreementId) {
      throw new BadRequestError('sealed conversion agreement already consumed.');
    }
  }
}

function zarTx16BuildEffects(app, workspaceId, economicType, payload, effectiveAt, helpers) {
  zarTx16RequireEnabled(app);
  if (economicType === 'fxArConversionAgreement') {
    zarTx16ValidateShape(app, workspaceId, payload, effectiveAt, helpers);
    return { journals: [], movements: [], obligations: [], costLayers: [] };
  }
  if (economicType === 'fxArConversionReceipt') {
    zarTx16RequireAffirmativeConfirmation(payload);
    const shape = zarTx16ValidateShape(
      app,
      workspaceId,
      payload,
      effectiveAt,
      helpers,
    );
    zarTx16AssertLinkedAgreement(
      app,
      workspaceId,
      {
        ...payload,
        equivalentToman: shape.equivalent,
      },
      effectiveAt,
      helpers,
      null,
    );
    const costEffect = helpers.acquireCostLayer(
      app,
      workspaceId,
      shape.assetKey,
      shape.quantity,
      shape.equivalent,
      null,
      effectiveAt,
    );
    const lines = [
      {
        accountRole: 'inventory_fx',
        debitToman: shape.equivalent,
        creditToman: '0',
        personId: shape.personId,
      },
    ];
    const movements = [
      {
        cashboxId: shape.cashboxId,
        assetIdentityKey: shape.assetKey,
        quantityDelta: shape.quantity,
        ownership: 'owned',
      },
    ];
    if (shape.cash !== '0') {
      lines.push({
        accountRole: 'cashbox:' + shape.cashboxId,
        debitToman: shape.cash,
        creditToman: '0',
        cashboxId: shape.cashboxId,
        personId: shape.personId,
      });
      movements.push({
        cashboxId: shape.cashboxId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: shape.cash,
        ownership: 'owned',
      });
    }
    lines.push({
      accountRole: 'ar_control',
      debitToman: '0',
      creditToman: shape.total,
      personId: shape.personId,
    });
    return {
      journals: [{ documentNumberPrefix: 'TX16RCV', lines: lines }],
      movements: movements,
      obligations: [
        {
          obligationId: shape.obligationId,
          personId: shape.personId,
          direction: 'receive',
          assetIdentityKey: 'currency:TOMAN',
          quantityDelta: '-' + shape.total,
        },
      ],
      costLayers: [costEffect],
    };
  }
  if (economicType === 'fxArConversionReceiptReversal') {
    const originalId = String(payload.originalEventId || '').trim();
    if (!originalId) {
      throw new BadRequestError('originalEventId required for conversion reverse.');
    }
    const original = zarTx16FindEvent(app, workspaceId, originalId, helpers.plain);
    if (!original || original.data.economicType !== 'fxArConversionReceipt') {
      throw new BadRequestError('original conversion receipt not found.');
    }
    const originalAt = new Date(original.data.effectiveAt).getTime();
    const reverseAt = new Date(effectiveAt).getTime();
    if (!isNaN(originalAt) && !isNaN(reverseAt) && reverseAt < originalAt) {
      throw new BadRequestError('conversion reverse cannot precede original receipt.');
    }
    zarTx16RequirePersistedConversionIntegrity(app, workspaceId, original, helpers);
    const events = zarTx16RequireCompleteList(
      helpers.list(app, 'zar_accounting_events', workspaceId),
      'event',
    );
    for (const row of events) {
      const data = helpers.plain(row.data || row);
      if (data.economicType !== 'fxArConversionReceiptReversal') continue;
      if (String((data.payload || {}).originalEventId || '') === originalId) {
        throw new BadRequestError('duplicate conversion reverse rejected.');
      }
    }
    const originalPayload = original.data.payload || {};
    if (zarTx16OptionalCash(helpers.math, originalPayload.tomanCashAmount) !== '0') {
      throw new BadRequestError(
        'mixed conversion reverse is fail-closed without a scoped contract.',
      );
    }
    const qty = helpers.math.zarAcctRequirePositiveDecimal(
      originalPayload.quantity,
      'quantity',
    );
    const equivalent = zarTx16MatchingEquivalent(helpers.math, originalPayload);
    zarTx16RequireRateTime(originalPayload);
    const assetKey = zarTx16RequireCanonicalFxKey(originalPayload.assetIdentityKey);
    const cashboxId = String(originalPayload.cashboxId || '');
    const originalMoves = zarTx16ListMovements(app, workspaceId, helpers.list, helpers.plain).filter(
      (m) =>
        String(m.eventId || '') === originalId &&
        String(m.assetIdentityKey || '') === assetKey,
    );
    if (
      originalMoves.length !== 1 ||
      String(originalMoves[0].cashboxId || '') !== cashboxId ||
      String(originalMoves[0].ownership || '') !== 'owned' ||
      String(originalMoves[0].quantityDelta || '') !== String(qty)
    ) {
      throw new BadRequestError(
        'original conversion cashbox, ownership, or quantity cannot be proven.',
      );
    }
    if (
      zarTx16HasLaterDisposition(
        app,
        workspaceId,
        assetKey,
        originalId,
        original.data.effectiveAt,
        helpers.list,
        helpers.plain,
      )
    ) {
      throw new BadRequestError(
        'conversion reverse held after WAC pool disposition.',
      );
    }
    const layer = helpers.findCostLayer(app, workspaceId, assetKey);
    if (!layer) {
      throw new BadRequestError(
        'original conversion quantity/carrying cannot be proven.',
      );
    }
    const rem = String(layer.data.remainingQuantity || '0');
    if (helpers.math.zarAcctCmpDecimal(rem, qty) < 0) {
      throw new BadRequestError(
        'original conversion quantity is no longer available.',
      );
    }
    const carrying = helpers.math.zarAcctNormalizeIntString(
      layer.data.carryingCostToman,
      'carryingCostToman',
    );
    if (helpers.math.zarAcctCmpIntString(carrying, equivalent) < 0) {
      throw new BadRequestError(
        'original conversion carrying is no longer available.',
      );
    }
    const nextQty = helpers.math.zarAcctSubDecimal(rem, qty);
    const nextCost = helpers.math.zarAcctSubIntString(carrying, equivalent);
    if (helpers.math.zarAcctIsZeroDecimal(nextQty) && nextCost !== '0') {
      throw new BadRequestError(
        'conversion reverse cannot leave carrying without quantity.',
      );
    }
    const obligationId = String(originalPayload.obligationId || '');
    const personId = String(originalPayload.personId || '');
    return {
      journals: [
        {
          documentNumberPrefix: 'TX16REV',
          lines: [
            {
              accountRole: 'ar_control',
              debitToman: equivalent,
              creditToman: '0',
              personId: personId,
            },
            {
              accountRole: 'inventory_fx',
              debitToman: '0',
              creditToman: equivalent,
              personId: personId,
            },
          ],
        },
      ],
      movements: [
        {
          cashboxId: cashboxId,
          assetIdentityKey: assetKey,
          quantityDelta: '-' + qty,
          ownership: 'owned',
        },
      ],
      obligations: [
        {
          obligationId: obligationId,
          personId: personId,
          direction: 'receive',
          assetIdentityKey: 'currency:TOMAN',
          quantityDelta: equivalent,
        },
      ],
      costLayers: [
        {
          assetIdentityKey: assetKey,
          layerId: layer.row.id,
          create: false,
          data: {
            remainingQuantity: nextQty,
            carryingCostToman: nextCost,
            lastDisposalEventId: null,
            lastEffectiveAt: effectiveAt,
          },
        },
      ],
    };
  }
  throw new BadRequestError('economicType not supported: ' + economicType);
}

function zarTx16StoredFingerprint(eventRow, data, workspaceId, helpers) {
  if (typeof helpers.fingerprint !== 'function') {
    throw new BadRequestError('fingerprint helper unavailable.');
  }
  const envelope = {
    schemaVersion: 'acct-cmd-v1',
    workspaceId: String(workspaceId).trim(),
    economicType: String(data.economicType || ''),
    effectiveAt: String(data.effectiveAt || ''),
    payload: data.payload || {},
  };
  const computed = helpers.fingerprint(envelope);
  const stored = eventRow.row
    ? eventRow.row.get('payloadFingerprint') || data.payloadFingerprint
    : eventRow.payloadFingerprint || data.payloadFingerprint;
  if (!stored || computed !== stored) {
    throw new BadRequestError('stored conversion fingerprint does not match payload.');
  }
}

function zarTx16RowsForEvent(app, workspaceId, helpers, collection, eventId) {
  return zarTx16RequireCompleteList(
    helpers.list(app, collection, workspaceId),
    collection,
  ).filter((row) => String((row.data || row).eventId || '') === String(eventId));
}

function zarTx16SameInstant(left, right) {
  const a = new Date(left).getTime();
  const b = new Date(right).getTime();
  return !isNaN(a) && !isNaN(b) && a === b;
}

function zarTx16RequirePersistedInstant(raw, expected, message) {
  const actual = String(raw || '').trim();
  if (!actual) {
    throw new BadRequestError(message);
  }
  if (!zarTx16SameInstant(actual, expected)) {
    throw new BadRequestError(message);
  }
}

function zarTx16CreatedAt(data, message) {
  const created = String((data && data.createdAt) || '').trim();
  if (!created || isNaN(new Date(created).getTime())) {
    throw new BadRequestError(message || 'conversion event createdAt missing.');
  }
  return created;
}

function zarTx16CreatedAtMillis(data, message) {
  return new Date(zarTx16CreatedAt(data, message)).getTime();
}

function zarTx16ObligationTouchedByConversion(app, workspaceId, helpers, obligationId) {
  const events = zarTx16RequireCompleteList(
    helpers.list(app, 'zar_accounting_events', workspaceId),
    'event',
  );
  for (const row of events) {
    const data = helpers.plain(row.data || row);
    const type = String(data.economicType || '');
    if (!zarTx16IsType(type)) continue;
    const payload = data.payload || {};
    if (String(payload.obligationId || '').trim() === String(obligationId)) {
      return true;
    }
    if (type === 'fxArConversionReceiptReversal') {
      const original = zarTx16FindEvent(
        app,
        workspaceId,
        String(payload.originalEventId || ''),
        helpers.plain,
      );
      const originalObligation = original
        ? String((original.data.payload || {}).obligationId || '').trim()
        : '';
      if (originalObligation === String(obligationId)) return true;
    }
  }
  return false;
}

function zarTx16OrderLinkedFulfilments(items, openedRaw, helpers) {
  const seenEvents = {};
  for (const item of items) {
    const eventId = String(item.data.eventId || '');
    if (!eventId || seenEvents[eventId]) {
      throw new BadRequestError('conversion fulfilment event uniqueness mismatch.');
    }
    seenEvents[eventId] = true;
  }
  let chainComplete = items.length > 0;
  for (const item of items) {
    const before = String(item.data.before == null ? '' : item.data.before).trim();
    const after = String(item.data.after == null ? '' : item.data.after).trim();
    if (!before || !after) chainComplete = false;
  }
  if (chainComplete) {
    const unused = items.slice();
    const ordered = [];
    let current = helpers.math.zarAcctNormalizeIntString(openedRaw, 'original');
    while (unused.length) {
      const matches = [];
      for (let i = 0; i < unused.length; i++) {
        const before = helpers.math.zarAcctNormalizeIntString(
          unused[i].data.before,
          'before',
        );
        if (before === current) matches.push(i);
      }
      if (matches.length === 0) {
        throw new BadRequestError('conversion causal order cannot be proven.');
      }
      let chosenIndex = matches[0];
      if (matches.length > 1) {
        let bestCreated = zarTx16CreatedAtMillis(unused[matches[0]].prior.data);
        let tied = false;
        for (let m = 1; m < matches.length; m++) {
          const created = zarTx16CreatedAtMillis(unused[matches[m]].prior.data);
          if (created < bestCreated) {
            bestCreated = created;
            chosenIndex = matches[m];
            tied = false;
          } else if (created === bestCreated) {
            tied = true;
          }
        }
        if (tied) {
          throw new BadRequestError('conversion causal order cannot be proven.');
        }
      }
      const chosen = unused.splice(chosenIndex, 1)[0];
      const qty = helpers.math.zarAcctNormalizeIntString(
        chosen.data.quantity || 0,
        'fulfilment',
      );
      const after = helpers.math.zarAcctNormalizeIntString(chosen.data.after, 'after');
      const expected = zarTx16FulfilmentRestores(chosen, helpers)
        ? helpers.math.zarAcctAddIntString(current, qty)
        : helpers.math.zarAcctSubIntString(current, qty);
      if (after !== expected) {
        throw new BadRequestError('conversion fulfilment before/after mismatch.');
      }
      current = after;
      ordered.push(chosen);
    }
    return ordered;
  }
  const ordered = items.slice();
  ordered.sort((left, right) => {
    const leftCreated = zarTx16CreatedAtMillis(left.prior.data);
    const rightCreated = zarTx16CreatedAtMillis(right.prior.data);
    if (leftCreated < rightCreated) return -1;
    if (leftCreated > rightCreated) return 1;
    return 0;
  });
  for (let i = 1; i < ordered.length; i++) {
    if (
      zarTx16CreatedAtMillis(ordered[i - 1].prior.data) ===
      zarTx16CreatedAtMillis(ordered[i].prior.data)
    ) {
      throw new BadRequestError('conversion causal order cannot be proven.');
    }
  }
  return ordered;
}

function zarTx16IsRestoreType(type) {
  return (
    type === 'fxArConversionReceiptReversal' ||
    type === 'posCancel' ||
    type === 'checkCancel' ||
    type === 'checkReturn'
  );
}

function zarTx16IsArAllocationType(type) {
  return (
    type === 'collection' ||
    type === 'fxArConversionReceipt' ||
    type === 'posCapture' ||
    type === 'checkReceive' ||
    zarTx16IsRestoreType(type)
  );
}

function zarTx16FulfilmentRestores(item, helpers) {
  const type = String(item.prior.data.economicType || '');
  if (!zarTx16IsArAllocationType(type)) {
    throw new BadRequestError('unsupported fulfilment type on conversion receivable.');
  }
  const before = String(item.data.before == null ? '' : item.data.before).trim();
  const after = String(item.data.after == null ? '' : item.data.after).trim();
  const restores = zarTx16IsRestoreType(type);
  if (before && after) {
    const beforeQty = helpers.math.zarAcctNormalizeIntString(before, 'before');
    const afterQty = helpers.math.zarAcctNormalizeIntString(after, 'after');
    const cmp = helpers.math.zarAcctCmpIntString(afterQty, beforeQty);
    if (cmp === 0) {
      throw new BadRequestError('conversion fulfilment before/after mismatch.');
    }
    if ((cmp > 0) !== restores) {
      throw new BadRequestError('linked fulfilment direction mismatch.');
    }
  }
  return restores;
}

function zarTx16ImplicitCollectionTargetObligationId(
  app,
  workspaceId,
  helpers,
  data,
  eventId,
) {
  const payload = data.payload || {};
  const personId = String(payload.personId || '').trim();
  const amount = helpers.math.zarAcctNormalizeIntString(
    payload.amountToman || 0,
    'collection',
  );
  if (!personId || helpers.math.zarAcctCmpIntString(amount, '0') <= 0) {
    throw new BadRequestError('implicit ordinary collection lineage incomplete.');
  }
  const obligations = zarTx16RequireCompleteList(
    helpers.list(app, 'zar_accounting_obligations', workspaceId),
    'obligation',
  );
  const eligible = [];
  let uniqueRemaining = '';
  const eventAt = String(data.effectiveAt || '');
  const collectionCreated = zarTx16CreatedAtMillis(
    data,
    'implicit ordinary collection createdAt missing.',
  );
  for (const row of obligations) {
    const obl = helpers.plain(row.data || row);
    const obligationId = String(row.id || obl.obligationId || '');
    if (!obligationId) continue;
    if (String(obl.personId || '') !== personId) continue;
    if (String(obl.direction || '') !== 'receive') continue;
    if (String(obl.assetIdentityKey || '') !== 'currency:TOMAN') continue;
    if (String(obl.economicKind || '') !== 'recognizedReceivable') continue;
    if (obl.openedAt) {
      const opened = new Date(obl.openedAt).getTime();
      const eff = new Date(eventAt).getTime();
      if (!isNaN(opened) && !isNaN(eff) && eff < opened) continue;
    }
    const openingEventId = String(obl.eventId || '').trim();
    if (!openingEventId) {
      throw new BadRequestError('implicit ordinary collection lineage incomplete.');
    }
    const openingEvent = zarTx16FindEvent(
      app,
      workspaceId,
      openingEventId,
      helpers.plain,
    );
    if (!openingEvent) {
      throw new BadRequestError('implicit ordinary collection lineage incomplete.');
    }
    const openingCreated = zarTx16CreatedAtMillis(
      openingEvent.data,
      'obligation opening event createdAt missing.',
    );
    if (openingCreated === collectionCreated) {
      throw new BadRequestError('causal order of simultaneous events unprovable.');
    }
    if (openingCreated > collectionCreated) continue;
    const remaining = zarTx16ApplyObligationHistory(
      app,
      workspaceId,
      helpers,
      obligationId,
      eventId,
      true,
    );
    if (helpers.math.zarAcctCmpIntString(remaining, '0') <= 0) continue;
    eligible.push(obligationId);
    uniqueRemaining = remaining;
  }
  if (eligible.length === 0) {
    throw new BadRequestError('implicit ordinary collection target missing.');
  }
  if (eligible.length !== 1) {
    throw new BadRequestError('implicit ordinary collection target ambiguous.');
  }
  if (helpers.math.zarAcctCmpIntString(amount, uniqueRemaining) > 0) {
    throw new BadRequestError('implicit ordinary collection target missing.');
  }
  return eligible[0];
}

function zarTx16EventTargetObligationId(app, workspaceId, helpers, data, eventId) {
  const type = String(data.economicType || '');
  const payload = data.payload || {};
  if (type === 'collection') {
    const explicit = String(payload.obligationId || '').trim();
    if (explicit) return explicit;
    return zarTx16ImplicitCollectionTargetObligationId(
      app,
      workspaceId,
      helpers,
      data,
      eventId,
    );
  }
  if (
    type === 'fxArConversionReceipt' ||
    type === 'posCapture' ||
    type === 'checkReceive'
  ) {
    return String(payload.obligationId || '').trim();
  }
  if (
    type === 'fxArConversionReceiptReversal' ||
    type === 'posCancel' ||
    type === 'checkCancel' ||
    type === 'checkReturn'
  ) {
    const original = zarTx16FindEvent(
      app,
      workspaceId,
      String(payload.originalEventId || ''),
      helpers.plain,
    );
    if (!original) {
      throw new BadRequestError('linked original allocation missing.');
    }
    return String((original.data.payload || {}).obligationId || '').trim();
  }
  return '';
}

function zarTx16RequireExactJournalLines(
  app,
  workspaceId,
  helpers,
  eventId,
  eventAt,
  expectedLines,
  missingMessage,
) {
  const journals = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_journals',
    eventId,
  );
  if (journals.length < 1) {
    throw new BadRequestError(missingMessage);
  }
  let matched = null;
  for (const row of journals) {
    const journal = helpers.plain(row.data || row);
    const lines = journal.lines || [];
    if (lines.length !== expectedLines.length) continue;
    let ok = true;
    const used = {};
    for (const expected of expectedLines) {
      let found = false;
      for (let i = 0; i < lines.length; i++) {
        if (used[i]) continue;
        const line = lines[i];
        const role = String(line.accountRole || '');
        const debit = helpers.math.zarAcctNormalizeIntString(line.debitToman || 0, 'debit');
        const credit = helpers.math.zarAcctNormalizeIntString(line.creditToman || 0, 'credit');
        if (role !== expected.role) continue;
        if (debit !== expected.debit || credit !== expected.credit) continue;
        if (
          expected.personId &&
          String(line.personId || '').trim() !== String(expected.personId)
        ) {
          continue;
        }
        zarTx16RequirePersistedLineAccount(line, role, helpers);
        used[i] = true;
        found = true;
        break;
      }
      if (!found) {
        ok = false;
        break;
      }
    }
    if (ok) {
      zarTx16RequirePersistedInstant(
        journal.effectiveAt,
        eventAt,
        missingMessage,
      );
      matched = journal;
      break;
    }
  }
  if (!matched) {
    throw new BadRequestError(missingMessage);
  }
  return journals;
}

function zarTx16RequireLinkedFulfilmentLineage(
  app,
  workspaceId,
  helpers,
  item,
  obligationId,
  personId,
) {
  const data = item.data;
  const prior = item.prior;
  const type = String(prior.data.economicType || '');
  const payload = prior.data.payload || {};
  const qty = helpers.math.zarAcctNormalizeIntString(data.quantity || 0, 'fulfilment');
  if (String(data.obligationId || '') !== String(obligationId)) {
    throw new BadRequestError('linked fulfilment obligation mismatch.');
  }
  if (String(data.eventId || '') !== String(item.eventId || '')) {
    throw new BadRequestError('linked fulfilment event mismatch.');
  }
  zarTx16RequirePersistedInstant(
    data.at,
    prior.data.effectiveAt,
    'linked fulfilment time mismatch.',
  );
  if (type === 'fxArConversionReceipt') {
    const equivalent = zarTx16MatchingEquivalent(helpers.math, payload);
    const cash = zarTx16OptionalCash(helpers.math, payload.tomanCashAmount);
    if (qty !== helpers.math.zarAcctAddIntString(equivalent, cash)) {
      throw new BadRequestError('linked conversion receipt fulfilment quantity mismatch.');
    }
    if (String(payload.obligationId || '') !== String(obligationId)) {
      throw new BadRequestError('linked conversion receipt obligation mismatch.');
    }
    if (String(payload.personId || '') !== String(personId)) {
      throw new BadRequestError('linked conversion receipt person mismatch.');
    }
    return;
  }
  if (type === 'fxArConversionReceiptReversal') {
    const original = zarTx16FindEvent(
      app,
      workspaceId,
      String(payload.originalEventId || ''),
      helpers.plain,
    );
    if (!original || original.data.economicType !== 'fxArConversionReceipt') {
      throw new BadRequestError('linked conversion reverse original missing.');
    }
    const originalPayload = original.data.payload || {};
    const equivalent = zarTx16MatchingEquivalent(helpers.math, originalPayload);
    if (qty !== equivalent) {
      throw new BadRequestError('linked conversion reverse fulfilment quantity mismatch.');
    }
    if (String(originalPayload.obligationId || '') !== String(obligationId)) {
      throw new BadRequestError('linked conversion reverse obligation mismatch.');
    }
    return;
  }
  if (type === 'posCapture' || type === 'posCancel') {
    zarTx16RequirePosFulfilmentLineage(
      app,
      workspaceId,
      helpers,
      item,
      obligationId,
      personId,
      type,
      qty,
    );
    return;
  }
  if (type === 'checkReceive' || type === 'checkCancel' || type === 'checkReturn') {
    zarTx16RequireCheckFulfilmentLineage(
      app,
      workspaceId,
      helpers,
      item,
      obligationId,
      personId,
      type,
      qty,
    );
    return;
  }
  if (type !== 'collection') {
    throw new BadRequestError('unsupported fulfilment type on conversion receivable.');
  }
  const amount = helpers.math.zarAcctNormalizeIntString(
    payload.amountToman || 0,
    'collection',
  );
  if (qty !== amount) {
    throw new BadRequestError('ordinary collection fulfilment quantity mismatch.');
  }
  if (String(payload.personId || '') !== String(personId)) {
    throw new BadRequestError('ordinary collection person mismatch.');
  }
  const eventId = String(item.eventId || data.eventId || '');
  const payloadObligation = String(payload.obligationId || '').trim();
  const resolvedObligation = payloadObligation
    ? payloadObligation
    : zarTx16ImplicitCollectionTargetObligationId(
        app,
        workspaceId,
        helpers,
        prior.data,
        eventId,
      );
  if (resolvedObligation !== String(obligationId)) {
    throw new BadRequestError('ordinary collection obligation mismatch.');
  }
  const cashboxId = String(payload.cashboxId || '').trim();
  if (!cashboxId) {
    throw new BadRequestError('ordinary collection cashbox missing.');
  }
  const journals = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_journals',
    eventId,
  );
  const movements = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_movements',
    eventId,
  );
  if (journals.length !== 1) {
    throw new BadRequestError('ordinary collection journal missing.');
  }
  const journal = helpers.plain(journals[0].data || journals[0]);
  zarTx16RequirePersistedInstant(
    journal.effectiveAt,
    prior.data.effectiveAt,
    'ordinary collection journal date mismatch.',
  );
  const lines = journal.lines || [];
  if (lines.length !== 2) {
    throw new BadRequestError('ordinary collection journal line count mismatch.');
  }
  let cashDebit = '0';
  let arCredit = '0';
  let cashLines = 0;
  let arLines = 0;
  for (const line of lines) {
    const role = String(line.accountRole || '');
    const debit = helpers.math.zarAcctNormalizeIntString(line.debitToman || 0, 'debit');
    const credit = helpers.math.zarAcctNormalizeIntString(line.creditToman || 0, 'credit');
    if (role === 'cashbox:' + cashboxId) {
      cashLines += 1;
      if (String(line.cashboxId || line.cashbox_id || '').trim() !== cashboxId) {
        throw new BadRequestError('ordinary collection journal cashbox mismatch.');
      }
      if (debit !== amount || credit !== '0') {
        throw new BadRequestError('ordinary collection journal direction mismatch.');
      }
      zarTx16RequirePersistedLineAccount(line, role, helpers);
      cashDebit = debit;
    } else if (role === 'ar_control') {
      arLines += 1;
      if (credit !== amount || debit !== '0') {
        throw new BadRequestError('ordinary collection journal direction mismatch.');
      }
      zarTx16RequirePersistedLineAccount(line, role, helpers);
      arCredit = credit;
    } else {
      throw new BadRequestError('ordinary collection journal role mismatch.');
    }
    if (String(line.personId || '').trim() !== String(personId)) {
      throw new BadRequestError('ordinary collection journal person mismatch.');
    }
  }
  if (cashLines !== 1 || arLines !== 1 || cashDebit !== amount || arCredit !== amount) {
    throw new BadRequestError('ordinary collection journal mismatch.');
  }
  if (
    movements.length !== 1 ||
    String((movements[0].data || movements[0]).assetIdentityKey || '') !== 'currency:TOMAN' ||
    String((movements[0].data || movements[0]).quantityDelta || '') !== amount ||
    String((movements[0].data || movements[0]).cashboxId || '') !== cashboxId ||
    String((movements[0].data || movements[0]).ownership || '') !== 'owned'
  ) {
    throw new BadRequestError('ordinary collection cash movement mismatch.');
  }
  zarTx16RequirePersistedInstant(
    (movements[0].data || movements[0]).effectiveAt,
    prior.data.effectiveAt,
    'ordinary collection movement date mismatch.',
  );
}

function zarTx16RequirePosFulfilmentLineage(
  app,
  workspaceId,
  helpers,
  item,
  obligationId,
  personId,
  type,
  qty,
) {
  const payload = item.prior.data.payload || {};
  const captureId = String(payload.captureId || '').trim();
  if (!captureId) {
    throw new BadRequestError('POS capture identity missing.');
  }
  let origin = item.prior;
  if (type === 'posCancel') {
    origin = zarTx16FindEvent(
      app,
      workspaceId,
      String(payload.originalEventId || ''),
      helpers.plain,
    );
    if (!origin || origin.data.economicType !== 'posCapture') {
      throw new BadRequestError('linked POS capture original missing.');
    }
    if (String((origin.data.payload || {}).captureId || '').trim() !== captureId) {
      throw new BadRequestError('linked POS cancel capture mismatch.');
    }
  }
  const originPayload = origin.data.payload || {};
  const gross = helpers.math.zarAcctNormalizeIntString(
    originPayload.grossToman || originPayload.amountToman || 0,
    'grossToman',
  );
  if (qty !== gross) {
    throw new BadRequestError('linked POS fulfilment quantity mismatch.');
  }
  if (String(originPayload.obligationId || '') !== String(obligationId)) {
    throw new BadRequestError('linked POS obligation mismatch.');
  }
  if (String(originPayload.personId || '') !== String(personId)) {
    throw new BadRequestError('linked POS person mismatch.');
  }
  const expected =
    type === 'posCapture'
      ? [
          { role: 'pos_clearing', debit: gross, credit: '0', personId: personId },
          { role: 'ar_control', debit: '0', credit: gross, personId: personId },
        ]
      : [
          { role: 'ar_control', debit: gross, credit: '0', personId: personId },
          { role: 'pos_clearing', debit: '0', credit: gross, personId: personId },
        ];
  const journals = zarTx16RequireExactJournalLines(
    app,
    workspaceId,
    helpers,
    String(item.data.eventId || ''),
    item.prior.data.effectiveAt,
    expected,
    'linked POS journal mismatch.',
  );
  if (journals.length !== 1) {
    throw new BadRequestError('linked POS journal mismatch.');
  }
  const movements = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_movements',
    String(item.data.eventId || ''),
  );
  if (movements.length !== 0) {
    throw new BadRequestError('linked POS cash movement mismatch.');
  }
}

function zarTx16RequireCheckFulfilmentLineage(
  app,
  workspaceId,
  helpers,
  item,
  obligationId,
  personId,
  type,
  qty,
) {
  const payload = item.prior.data.payload || {};
  let origin = item.prior;
  if (type !== 'checkReceive') {
    origin = zarTx16FindEvent(
      app,
      workspaceId,
      String(payload.originalEventId || ''),
      helpers.plain,
    );
    if (!origin || origin.data.economicType !== 'checkReceive') {
      throw new BadRequestError('linked check original missing.');
    }
    if (
      String(payload.checkId || '').trim() &&
      String((origin.data.payload || {}).checkId || '').trim() !==
        String(payload.checkId || '').trim()
    ) {
      throw new BadRequestError('linked check identity mismatch.');
    }
  }
  const originPayload = origin.data.payload || {};
  const amount = helpers.math.zarAcctNormalizeIntString(
    originPayload.amountToman || 0,
    'amountToman',
  );
  if (qty !== amount) {
    throw new BadRequestError('linked check fulfilment quantity mismatch.');
  }
  if (String(originPayload.obligationId || '') !== String(obligationId)) {
    throw new BadRequestError('linked check obligation mismatch.');
  }
  if (String(originPayload.personId || '') !== String(personId)) {
    throw new BadRequestError('linked check person mismatch.');
  }
  const restoreLines = [
    { role: 'ar_control', debit: amount, credit: '0', personId: personId },
    { role: 'notes_receivable', debit: '0', credit: amount, personId: personId },
  ];
  const receiveLines = [
    { role: 'notes_receivable', debit: amount, credit: '0', personId: personId },
    { role: 'ar_control', debit: '0', credit: amount, personId: personId },
  ];
  const journals = zarTx16RequireExactJournalLines(
    app,
    workspaceId,
    helpers,
    String(item.data.eventId || ''),
    item.prior.data.effectiveAt,
    type === 'checkReceive' ? receiveLines : restoreLines,
    'linked check journal mismatch.',
  );
  if (type === 'checkReceive' && journals.length !== 1) {
    throw new BadRequestError('linked check journal mismatch.');
  }
  if (type !== 'checkReceive' && journals.length !== 1 && journals.length !== 2) {
    throw new BadRequestError('linked check journal mismatch.');
  }
  const movements = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_movements',
    String(item.data.eventId || ''),
  );
  if (movements.length !== 0) {
    throw new BadRequestError('linked check cash movement mismatch.');
  }
}

function zarTx16RequireCompleteAllocationLineage(
  app,
  workspaceId,
  helpers,
  obligationId,
  linked,
) {
  const byEvent = {};
  for (const item of linked) {
    const eventId = String(item.eventId || '');
    byEvent[eventId] = (byEvent[eventId] || 0) + 1;
  }
  const events = zarTx16RequireCompleteList(
    helpers.list(app, 'zar_accounting_events', workspaceId),
    'event',
  );
  for (const row of events) {
    const data = helpers.plain(row.data || row);
    const type = String(data.economicType || '');
    if (!zarTx16IsArAllocationType(type)) continue;
    const eventId = String(row.id || data.eventId || '');
    const target = zarTx16EventTargetObligationId(
      app,
      workspaceId,
      helpers,
      data,
      eventId,
    );
    if (target !== String(obligationId)) continue;
    if (byEvent[eventId] !== 1) {
      throw new BadRequestError('linked fulfilment missing for conversion receivable.');
    }
  }
}

function zarTx16RequireLineAccount(line, role, helpers) {
  const expected =
    typeof helpers.roleToAccountId === 'function'
      ? String(helpers.roleToAccountId(role) || '')
      : '';
  const actual = String(line.accountId || line.account_id || '').trim();
  if (expected && actual && actual !== expected) {
    throw new BadRequestError('conversion journal account mismatch.');
  }
}

function zarTx16RequirePersistedLineAccount(line, role, helpers) {
  const expected =
    typeof helpers.roleToAccountId === 'function'
      ? String(helpers.roleToAccountId(role) || '')
      : '';
  const actual = String(line.accountId || line.account_id || '').trim();
  if (!expected || !actual || actual !== expected) {
    throw new BadRequestError('conversion journal account mismatch.');
  }
}

function zarTx16ApplyObligationHistory(
  app,
  workspaceId,
  helpers,
  obligationId,
  beforeEventId,
  skipLineage,
) {
  let obligation = null;
  try {
    obligation = app.findRecordById('zar_accounting_obligations', obligationId);
  } catch (_) {
    obligation = null;
  }
  if (!obligation || obligation.get('workspace') !== workspaceId) {
    throw new BadRequestError('obligation not found in workspace.');
  }
  const obl = helpers.plain(obligation.get('data'));
  const openedRaw = String(obl.openedQuantity || obl.originalQuantity || '').trim();
  if (!openedRaw) {
    throw new BadRequestError('obligation opened quantity missing.');
  }
  let remaining = helpers.math.zarAcctNormalizeIntString(openedRaw, 'original');
  let target = null;
  if (beforeEventId) {
    target = zarTx16FindEvent(app, workspaceId, String(beforeEventId), helpers.plain);
    if (!target) {
      throw new BadRequestError('conversion target event missing for remaining reconstruction.');
    }
  }
  const rows = zarTx16RequireCompleteList(
    helpers.list(app, 'zar_accounting_fulfilments', workspaceId),
    'fulfilment',
  );
  const linked = [];
  for (const row of rows) {
    const data = helpers.plain(row.data || row);
    if (String(data.obligationId || '') !== String(obligationId)) continue;
    const prior = zarTx16FindEvent(app, workspaceId, String(data.eventId || ''), helpers.plain);
    if (!prior) {
      throw new BadRequestError('fulfilment event missing for remaining reconstruction.');
    }
    linked.push({
      data: data,
      prior: prior,
      eventId: String(data.eventId || ''),
    });
  }
  const touched = zarTx16ObligationTouchedByConversion(
    app,
    workspaceId,
    helpers,
    obligationId,
  );
  if (touched && !skipLineage) {
    const personId = String(obl.personId || '');
    zarTx16RequireCompleteAllocationLineage(
      app,
      workspaceId,
      helpers,
      obligationId,
      linked,
    );
    for (const item of linked) {
      zarTx16RequireLinkedFulfilmentLineage(
        app,
        workspaceId,
        helpers,
        item,
        obligationId,
        personId,
      );
    }
  }
  const ordered = zarTx16OrderLinkedFulfilments(linked, openedRaw, helpers);
  const beforeMissing =
    !!beforeEventId &&
    ordered.every((item) => item.eventId !== String(beforeEventId));
  for (const item of ordered) {
    if (beforeEventId && item.eventId === String(beforeEventId)) break;
    if (skipLineage && beforeMissing && target) {
      const priorCreated = zarTx16CreatedAtMillis(
        item.prior.data,
        'fulfilment event createdAt missing.',
      );
      const targetCreated = zarTx16CreatedAtMillis(
        target.data,
        'conversion target event createdAt missing.',
      );
      if (priorCreated > targetCreated) continue;
      if (priorCreated === targetCreated) {
        throw new BadRequestError('causal order of simultaneous events unprovable.');
      }
    }
    const qty = helpers.math.zarAcctNormalizeIntString(item.data.quantity || 0, 'fulfilment');
    if (zarTx16FulfilmentRestores(item, helpers)) {
      remaining = helpers.math.zarAcctAddIntString(remaining, qty);
    } else {
      remaining = helpers.math.zarAcctSubIntString(remaining, qty);
    }
  }
  return remaining;
}

function zarTx16ReconstructRemainingBefore(
  app,
  workspaceId,
  helpers,
  obligationId,
  eventAt,
  eventId,
) {
  return zarTx16ApplyObligationHistory(
    app,
    workspaceId,
    helpers,
    obligationId,
    eventId,
  );
}

function zarTx16AssertCurrentObligationState(app, workspaceId, helpers, obligationId) {
  let obligation = null;
  try {
    obligation = app.findRecordById('zar_accounting_obligations', obligationId);
  } catch (_) {
    obligation = null;
  }
  if (!obligation || obligation.get('workspace') !== workspaceId) {
    throw new BadRequestError('obligation not found in workspace.');
  }
  const obl = helpers.plain(obligation.get('data'));
  const reconstructed = zarTx16ApplyObligationHistory(
    app,
    workspaceId,
    helpers,
    obligationId,
    null,
  );
  const stored = helpers.math.zarAcctNormalizeIntString(
    obl.remainingQuantity || 0,
    'remaining',
  );
  if (stored !== reconstructed) {
    throw new BadRequestError('obligation remaining does not match authoritative history.');
  }
}

function zarTx16RequireFulfilmentLineage(app, workspaceId, helpers, fulfilment, eventId, eventAt, restore) {
  const before = helpers.math.zarAcctNormalizeIntString(fulfilment.before || 0, 'before');
  const after = helpers.math.zarAcctNormalizeIntString(fulfilment.after || 0, 'after');
  const qty = helpers.math.zarAcctNormalizeIntString(fulfilment.quantity || 0, 'fulfilment');
  if (fulfilment.before == null || fulfilment.after == null) {
    throw new BadRequestError('conversion fulfilment before/after missing.');
  }
  if (restore) {
    if (after !== helpers.math.zarAcctAddIntString(before, qty)) {
      throw new BadRequestError('conversion reverse fulfilment before/after mismatch.');
    }
  } else if (after !== helpers.math.zarAcctSubIntString(before, qty)) {
    throw new BadRequestError('conversion receipt fulfilment before/after mismatch.');
  }
  const reconstructed = zarTx16ReconstructRemainingBefore(
    app,
    workspaceId,
    helpers,
    String(fulfilment.obligationId || ''),
    eventAt,
    eventId,
  );
  if (reconstructed !== before) {
    throw new BadRequestError('conversion fulfilment before remaining mismatch.');
  }
}

function zarTx16RequirePersistedConversionIntegrity(
  app,
  workspaceId,
  eventRow,
  helpers,
) {
  const data = eventRow.data || helpers.plain(
    eventRow.row ? eventRow.row.get('data') : eventRow.data,
  );
  const type = String(data.economicType || '');
  const payload = data.payload || {};
  if (!zarTx16IsType(type)) {
    const eventIdForClass = zarTx16EventId(eventRow, data);
    if (
      zarTx16LooksLikeConversion(data) ||
      zarTx16EventHasConversionJournal(app, workspaceId, helpers, eventIdForClass)
    ) {
      throw new BadRequestError('stored conversion classification mismatch.');
    }
    return;
  }
  const eventId = zarTx16EventId(eventRow, data);
  zarTx16StoredFingerprint(eventRow, data, workspaceId, helpers);
  const journals = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_journals',
    eventId,
  );
  const movements = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_movements',
    eventId,
  );
  const fulfilments = zarTx16RowsForEvent(
    app,
    workspaceId,
    helpers,
    'zar_accounting_fulfilments',
    eventId,
  );
  if (type === 'fxArConversionAgreement') {
    zarTx16RejectAutoRate(payload, helpers.math);
    zarTx16RequireRateTime(payload);
    zarTx16RequireCanonicalFxKey(payload.assetIdentityKey);
    zarTx16RequireCanonicalFxQuantity(app, helpers, payload);
    zarTx16MatchingEquivalent(helpers.math, payload);
    zarTx16OptionalCash(helpers.math, payload.tomanCashAmount);
    zarTx16AssertTomanAr(
      app,
      workspaceId,
      String(payload.personId || ''),
      String(payload.obligationId || ''),
      data.effectiveAt,
      helpers,
      false,
    );
    if (journals.length || movements.length || fulfilments.length) {
      throw new BadRequestError('conversion agreement must not post journals.');
    }
    return;
  }
  if (type === 'fxArConversionReceipt') {
    zarTx16RequireAffirmativeConfirmation(payload);
    zarTx16RejectAutoRate(payload, helpers.math);
    const rateAt = zarTx16RequireRateTime(payload);
    zarTx16RequireRateNotAfter(rateAt, data.effectiveAt);
    zarTx16RequireCanonicalFxKey(payload.assetIdentityKey);
    zarTx16RequireCanonicalFxQuantity(app, helpers, payload);
    const equivalent = zarTx16MatchingEquivalent(helpers.math, payload);
    const cash = zarTx16OptionalCash(helpers.math, payload.tomanCashAmount);
    const personId = String(payload.personId || '').trim();
    const cashboxId = String(payload.cashboxId || '').trim();
    const obligationId = String(payload.obligationId || '').trim();
    zarTx16AssertTomanAr(
      app,
      workspaceId,
      personId,
      obligationId,
      data.effectiveAt,
      helpers,
      false,
    );
    zarTx16AssertLinkedAgreement(
      app,
      workspaceId,
      { ...payload, equivalentToman: equivalent },
      data.effectiveAt,
      helpers,
      eventId,
    );
    if (journals.length !== 1) {
      throw new BadRequestError('conversion receipt journal missing.');
    }
    const journal = helpers.plain(journals[0].data || journals[0]);
    zarTx16RequirePersistedInstant(
      journal.effectiveAt,
      data.effectiveAt,
      'conversion receipt journal date mismatch.',
    );
    const lines = journal.lines || [];
    const expectedLines = cash !== '0' ? 3 : 2;
    if (lines.length !== expectedLines) {
      throw new BadRequestError('conversion receipt journal line count mismatch.');
    }
    let fxDebit = '0';
    let arCredit = '0';
    let cashDebit = '0';
    let fxLines = 0;
    let arLines = 0;
    let cashLines = 0;
    for (const line of lines) {
      const role = String(line.accountRole || '');
      const debit = helpers.math.zarAcctNormalizeIntString(line.debitToman || 0, 'debit');
      const credit = helpers.math.zarAcctNormalizeIntString(line.creditToman || 0, 'credit');
      if (role === 'inventory_fx') {
        fxLines += 1;
        if (debit === '0' || credit !== '0' || debit !== equivalent) {
          throw new BadRequestError('conversion receipt journal direction mismatch.');
        }
        fxDebit = debit;
      } else if (role === 'ar_control') {
        arLines += 1;
        const expectedCredit = helpers.math.zarAcctAddIntString(equivalent, cash);
        if (credit === '0' || debit !== '0' || credit !== expectedCredit) {
          throw new BadRequestError('conversion receipt journal direction mismatch.');
        }
        arCredit = credit;
      } else if (role === 'cashbox:' + cashboxId) {
        cashLines += 1;
        if (String(line.cashboxId || line.cashbox_id || '').trim() !== cashboxId) {
          throw new BadRequestError('conversion receipt journal cashbox mismatch.');
        }
        if (cash === '0' || debit === '0' || credit !== '0' || debit !== cash) {
          throw new BadRequestError('conversion receipt journal direction mismatch.');
        }
        cashDebit = debit;
      } else {
        throw new BadRequestError('conversion receipt journal role mismatch.');
      }
      zarTx16RequireLineAccount(line, role, helpers);
      const linePerson = String(line.personId || '').trim();
      if (linePerson !== personId) {
        throw new BadRequestError('conversion receipt journal person mismatch.');
      }
    }
    if (fxLines !== 1 || arLines !== 1 || (cash !== '0' ? cashLines !== 1 : cashLines !== 0)) {
      throw new BadRequestError('conversion receipt journal line count mismatch.');
    }
    if (fxDebit !== equivalent) {
      throw new BadRequestError(
        'stored conversion carrying does not match agreed equivalent.',
      );
    }
    if (arCredit !== helpers.math.zarAcctAddIntString(equivalent, cash)) {
      throw new BadRequestError(
        'stored conversion AR allocation does not match authorized consideration.',
      );
    }
    if (cash !== '0' && cashDebit !== cash) {
      throw new BadRequestError('stored mixed cash component mismatch.');
    }
    if (cash === '0' && cashDebit !== '0') {
      throw new BadRequestError('stored cash debit without mixed cash component.');
    }
    const fxMoves = movements.filter(
      (row) =>
        String((row.data || row).assetIdentityKey || '') ===
        String(payload.assetIdentityKey || ''),
    );
    if (
      fxMoves.length !== 1 ||
      String((fxMoves[0].data || fxMoves[0]).quantityDelta || '') !==
        String(payload.quantity || '') ||
      String((fxMoves[0].data || fxMoves[0]).cashboxId || '') !== cashboxId ||
      String((fxMoves[0].data || fxMoves[0]).ownership || '') !== 'owned' ||
      !zarTx16SameInstant(
        (fxMoves[0].data || fxMoves[0]).effectiveAt,
        data.effectiveAt,
      ) ||
      !String((fxMoves[0].data || fxMoves[0]).effectiveAt || '').trim()
    ) {
      throw new BadRequestError('stored conversion FX movement mismatch.');
    }
    const tomanMoves = movements.filter(
      (row) => String((row.data || row).assetIdentityKey || '') === 'currency:TOMAN',
    );
    if (cash !== '0') {
      if (
        tomanMoves.length !== 1 ||
        String((tomanMoves[0].data || tomanMoves[0]).quantityDelta || '') !== cash ||
        String((tomanMoves[0].data || tomanMoves[0]).cashboxId || '') !== cashboxId ||
        String((tomanMoves[0].data || tomanMoves[0]).ownership || '') !== 'owned' ||
        !zarTx16SameInstant(
          (tomanMoves[0].data || tomanMoves[0]).effectiveAt,
          data.effectiveAt,
        ) ||
        !String((tomanMoves[0].data || tomanMoves[0]).effectiveAt || '').trim()
      ) {
        throw new BadRequestError('stored mixed cash movement mismatch.');
      }
    } else if (tomanMoves.length) {
      throw new BadRequestError('unexpected conversion cash movement.');
    }
    if (movements.length !== (cash !== '0' ? 2 : 1)) {
      throw new BadRequestError('unexpected conversion movement.');
    }
    if (fulfilments.length !== 1) {
      throw new BadRequestError('conversion receipt fulfilment must be unique.');
    }
    const fulfilment = helpers.plain(fulfilments[0].data || fulfilments[0]);
    if (String(fulfilment.obligationId || '') !== obligationId) {
      throw new BadRequestError('conversion receipt fulfilment obligation mismatch.');
    }
    if (String(fulfilment.eventId || eventId) !== String(eventId)) {
      throw new BadRequestError('conversion receipt fulfilment event mismatch.');
    }
    zarTx16RequirePersistedInstant(
      fulfilment.at,
      data.effectiveAt,
      'conversion receipt fulfilment time mismatch.',
    );
    if (
      helpers.math.zarAcctNormalizeIntString(fulfilment.quantity || 0, 'fulfilment') !==
      helpers.math.zarAcctAddIntString(equivalent, cash)
    ) {
      throw new BadRequestError('conversion receipt fulfilment quantity mismatch.');
    }
    zarTx16RequireFulfilmentLineage(
      app,
      workspaceId,
      helpers,
      fulfilment,
      eventId,
      data.effectiveAt,
      false,
    );
    return;
  }
  if (type === 'fxArConversionReceiptReversal') {
    const originalId = String(payload.originalEventId || '').trim();
    if (!originalId) {
      throw new BadRequestError('originalEventId required for conversion reverse.');
    }
    const original = zarTx16FindEvent(app, workspaceId, originalId, helpers.plain);
    if (!original || original.data.economicType !== 'fxArConversionReceipt') {
      throw new BadRequestError('original conversion receipt not found.');
    }
    const originalAt = new Date(original.data.effectiveAt).getTime();
    const reverseAt = new Date(data.effectiveAt).getTime();
    if (!isNaN(originalAt) && !isNaN(reverseAt) && reverseAt < originalAt) {
      throw new BadRequestError('conversion reverse cannot precede original receipt.');
    }
    zarTx16RequirePersistedConversionIntegrity(app, workspaceId, original, helpers);
    const originalPayload = original.data.payload || {};
    if (zarTx16OptionalCash(helpers.math, originalPayload.tomanCashAmount) !== '0') {
      throw new BadRequestError(
        'mixed conversion reverse is fail-closed without a scoped contract.',
      );
    }
    const qty = String(originalPayload.quantity || '');
    const equivalent = zarTx16MatchingEquivalent(helpers.math, originalPayload);
    const cashboxId = String(originalPayload.cashboxId || '');
    const personId = String(originalPayload.personId || '');
    const assetKey = zarTx16RequireCanonicalFxKey(originalPayload.assetIdentityKey);
    if (journals.length !== 1) {
      throw new BadRequestError('conversion reverse journal missing.');
    }
    const journal = helpers.plain(journals[0].data || journals[0]);
    zarTx16RequirePersistedInstant(
      journal.effectiveAt,
      data.effectiveAt,
      'conversion reverse journal date mismatch.',
    );
    const reverseLines = journal.lines || [];
    if (reverseLines.length !== 2) {
      throw new BadRequestError('conversion reverse journal line count mismatch.');
    }
    let arDebit = '0';
    let fxCredit = '0';
    let reverseArLines = 0;
    let reverseFxLines = 0;
    for (const line of reverseLines) {
      const role = String(line.accountRole || '');
      const debit = helpers.math.zarAcctNormalizeIntString(line.debitToman || 0, 'debit');
      const credit = helpers.math.zarAcctNormalizeIntString(line.creditToman || 0, 'credit');
      if (role === 'ar_control') {
        reverseArLines += 1;
        if (debit === '0' || credit !== '0' || debit !== equivalent) {
          throw new BadRequestError('conversion reverse journal direction mismatch.');
        }
        arDebit = debit;
      } else if (role === 'inventory_fx') {
        reverseFxLines += 1;
        if (credit === '0' || debit !== '0' || credit !== equivalent) {
          throw new BadRequestError('conversion reverse journal direction mismatch.');
        }
        fxCredit = credit;
      } else {
        throw new BadRequestError('conversion reverse journal role mismatch.');
      }
      zarTx16RequireLineAccount(line, role, helpers);
      const linePerson = String(line.personId || '').trim();
      if (linePerson !== personId) {
        throw new BadRequestError('conversion reverse journal person mismatch.');
      }
    }
    if (reverseArLines !== 1 || reverseFxLines !== 1) {
      throw new BadRequestError('conversion reverse journal line count mismatch.');
    }
    if (arDebit !== equivalent || fxCredit !== equivalent) {
      throw new BadRequestError('conversion reverse must preserve original agreed carrying.');
    }
    if (
      movements.length !== 1 ||
      String((movements[0].data || movements[0]).assetIdentityKey || '') !== assetKey ||
      String((movements[0].data || movements[0]).quantityDelta || '') !== '-' + qty ||
      String((movements[0].data || movements[0]).cashboxId || '') !== cashboxId ||
      String((movements[0].data || movements[0]).ownership || '') !== 'owned' ||
      !zarTx16SameInstant(
        (movements[0].data || movements[0]).effectiveAt,
        data.effectiveAt,
      ) ||
      !String((movements[0].data || movements[0]).effectiveAt || '').trim()
    ) {
      throw new BadRequestError('conversion reverse movement mismatch.');
    }
    if (fulfilments.length !== 1) {
      throw new BadRequestError('conversion reverse fulfilment must be unique.');
    }
    const restore = helpers.plain(fulfilments[0].data || fulfilments[0]);
    const originalObligationId = String(originalPayload.obligationId || '');
    if (String(restore.obligationId || '') !== originalObligationId) {
      throw new BadRequestError('conversion reverse fulfilment obligation mismatch.');
    }
    if (
      helpers.math.zarAcctNormalizeIntString(restore.quantity || 0, 'fulfilment') !==
      equivalent
    ) {
      throw new BadRequestError('conversion reverse fulfilment quantity mismatch.');
    }
    zarTx16RequirePersistedInstant(
      restore.at,
      data.effectiveAt,
      'conversion reverse fulfilment time mismatch.',
    );
    zarTx16RequireFulfilmentLineage(
      app,
      workspaceId,
      helpers,
      restore,
      eventId,
      data.effectiveAt,
      true,
    );
  }
}

function zarTx16WorkspaceHasConversionLineage(app, workspaceId, helpers, events) {
  for (const row of events) {
    const data = helpers.plain(row.data || row);
    if (zarTx16IsType(String(data.economicType || ''))) return true;
    if (zarTx16LooksLikeConversion(data)) return true;
  }
  const journals = zarTx16RequireCompleteList(
    helpers.list(app, 'zar_accounting_journals', workspaceId),
    'journal',
  );
  for (const row of journals) {
    const data = helpers.plain(row.data || row);
    if (zarTx16LooksLikeConversionJournal(data.documentNumber)) return true;
  }
  return false;
}

function zarTx16AssertSnapshotIntegrity(app, workspaceId, helpers) {
  const events = zarTx16RequireCompleteList(
    helpers.list(app, 'zar_accounting_events', workspaceId),
    'event',
  );
  if (!zarTx16WorkspaceHasConversionLineage(app, workspaceId, helpers, events)) {
    return;
  }
  for (const row of events) {
    const data = helpers.plain(row.data || row);
    zarTx16RequirePersistedConversionIntegrity(
      app,
      workspaceId,
      {
        row: null,
        id: row.id,
        data: data,
        payloadFingerprint: row.payloadFingerprint,
      },
      helpers,
    );
  }
  const obligationIds = {};
  for (const row of events) {
    const data = helpers.plain(row.data || row);
    const type = String(data.economicType || '');
    if (!zarTx16IsType(type)) continue;
    const payload = data.payload || {};
    const obligationId = String(payload.obligationId || '').trim();
    if (obligationId) obligationIds[obligationId] = true;
    if (type === 'fxArConversionReceiptReversal') {
      const original = zarTx16FindEvent(
        app,
        workspaceId,
        String(payload.originalEventId || ''),
        helpers.plain,
      );
      const originalObligation = original
        ? String((original.data.payload || {}).obligationId || '').trim()
        : '';
      if (originalObligation) obligationIds[originalObligation] = true;
    }
  }
  for (const obligationId in obligationIds) {
    zarTx16AssertCurrentObligationState(app, workspaceId, helpers, obligationId);
  }
}

module.exports = {
  zarTx16Enabled,
  zarTx16IsType,
  zarTx16LooksLikeConversion,
  zarTx16LooksLikeConversionJournal,
  zarTx16BuildEffects,
  zarTx16RequirePersistedConversionIntegrity,
  zarTx16AssertSnapshotIntegrity,
  zarTx16ObligationTouchedByConversion,
  zarTx16AssertCurrentObligationState,
  zarTx16IsArAllocationType,
};
