/// E2-TX-16 bounded DEV: receive FX against recognized Toman AR.
/// Default fail-closed. Never posts sale revenue, COGS, or FX gain/loss.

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

function zarTx16IsNativeFx(assetKey) {
  const key = String(assetKey || '');
  return (
    key.indexOf('currency:') === 0 &&
    key !== 'currency:TOMAN' &&
    key !== 'currency:IRR'
  );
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
  return math.zarAcctRequirePositiveIntString(text, 'tomanCashAmount');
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

function zarTx16ListMovements(app, workspaceId, list, plain) {
  return list(app, 'zar_accounting_movements', workspaceId).rows.map((row) => {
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
    if (
      ev &&
      ev.data.economicType === 'fxArConversionReceiptReversal' &&
      String((ev.data.payload || {}).originalEventId || '') === originalEventId
    ) {
      continue;
    }
    return true;
  }
  return false;
}

function zarTx16AssertTomanAr(app, workspaceId, personId, obligationId, effectiveAt, helpers) {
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
  const rem = helpers.math.zarAcctNormalizeIntString(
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
  zarTx16RequireRateTime(payload);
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
  const assetKey = String(payload.assetIdentityKey || '').trim();
  if (!zarTx16IsNativeFx(assetKey)) {
    throw new BadRequestError('conversion receipt requires an eligible FX identity.');
  }
  const quantity = helpers.math.zarAcctRequirePositiveDecimal(
    payload.quantity,
    'quantity',
  );
  const equivalent = zarTx16MatchingEquivalent(helpers.math, payload);
  const cash = zarTx16OptionalCash(helpers.math, payload.tomanCashAmount);
  const target = zarTx16AssertTomanAr(
    app,
    workspaceId,
    personId,
    obligationId,
    effectiveAt,
    helpers,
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
    assetIdentityKey: String(payload.assetIdentityKey || '').trim(),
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

function zarTx16BuildEffects(app, workspaceId, economicType, payload, effectiveAt, helpers) {
  zarTx16RequireEnabled(app);
  if (economicType === 'fxArConversionAgreement') {
    zarTx16ValidateShape(app, workspaceId, payload, effectiveAt, helpers);
    return { journals: [], movements: [], obligations: [], costLayers: [] };
  }
  if (economicType === 'fxArConversionReceipt') {
    if (payload.confirmed === false || String(payload.receiptState || '') === 'pending') {
      throw new BadRequestError(
        'unconfirmed receipt posts nothing; record agreement separately.',
      );
    }
    const shape = zarTx16ValidateShape(
      app,
      workspaceId,
      payload,
      effectiveAt,
      helpers,
    );
    const agreementId = String(payload.agreementEventId || '').trim();
    if (agreementId) {
      const agreement = zarTx16FindEvent(
        app,
        workspaceId,
        agreementId,
        helpers.plain,
      );
      if (!agreement || agreement.data.economicType !== 'fxArConversionAgreement') {
        throw new BadRequestError('original conversion agreement not found.');
      }
      zarTx16AssertSealedMatch(agreement.data.payload || {}, {
        ...payload,
        equivalentToman: shape.equivalent,
      });
    }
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
    zarTx16RequirePersistedConversionIntegrity(app, workspaceId, original, helpers);
    const events = helpers.list(app, 'zar_accounting_events', workspaceId).rows;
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
    const assetKey = String(originalPayload.assetIdentityKey || '');
    if (!zarTx16IsNativeFx(assetKey)) {
      throw new BadRequestError('original conversion FX identity invalid.');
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
    const cashboxId = String(originalPayload.cashboxId || '');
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
  if (!zarTx16IsType(type)) return;
  const payload = data.payload || {};
  const eventId = eventRow.row
    ? eventRow.row.id
    : eventRow.id || data.eventId;
  if (type === 'fxArConversionAgreement') {
    zarTx16RejectAutoRate(payload, helpers.math);
    zarTx16RequireRateTime(payload);
    zarTx16MatchingEquivalent(helpers.math, payload);
    const journals = helpers
      .list(app, 'zar_accounting_journals', workspaceId)
      .rows.filter((row) => String((row.data || row).eventId || '') === eventId);
    const movements = helpers
      .list(app, 'zar_accounting_movements', workspaceId)
      .rows.filter((row) => String((row.data || row).eventId || '') === eventId);
    if (journals.length || movements.length) {
      throw new BadRequestError('conversion agreement must not post journals.');
    }
    return;
  }
  if (type === 'fxArConversionReceipt') {
    const equivalent = zarTx16MatchingEquivalent(helpers.math, payload);
    const cash = zarTx16OptionalCash(helpers.math, payload.tomanCashAmount);
    const journals = helpers
      .list(app, 'zar_accounting_journals', workspaceId)
      .rows.filter((row) => String((row.data || row).eventId || '') === eventId);
    if (journals.length !== 1) {
      throw new BadRequestError('conversion receipt journal missing.');
    }
    const journal = helpers.plain(journals[0].data || journals[0]);
    const lines = journal.lines || [];
    let fxDebit = '0';
    let arCredit = '0';
    let cashDebit = '0';
    for (const line of lines) {
      const role = String(line.accountRole || '');
      if (role === 'inventory_fx') {
        fxDebit = helpers.math.zarAcctAddIntString(
          fxDebit,
          helpers.math.zarAcctNormalizeIntString(line.debitToman || 0, 'debit'),
        );
      }
      if (role === 'ar_control') {
        arCredit = helpers.math.zarAcctAddIntString(
          arCredit,
          helpers.math.zarAcctNormalizeIntString(line.creditToman || 0, 'credit'),
        );
      }
      if (String(role).indexOf('cashbox:') === 0) {
        cashDebit = helpers.math.zarAcctAddIntString(
          cashDebit,
          helpers.math.zarAcctNormalizeIntString(line.debitToman || 0, 'debit'),
        );
      }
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
    const movements = helpers
      .list(app, 'zar_accounting_movements', workspaceId)
      .rows.filter((row) => String((row.data || row).eventId || '') === eventId);
    const fxMoves = movements.filter(
      (row) =>
        String((row.data || row).assetIdentityKey || '') ===
        String(payload.assetIdentityKey || ''),
    );
    if (
      fxMoves.length !== 1 ||
      String((fxMoves[0].data || fxMoves[0]).quantityDelta || '') !==
        String(payload.quantity || '')
    ) {
      throw new BadRequestError('stored conversion FX movement mismatch.');
    }
  }
}

function zarTx16AssertSnapshotIntegrity(app, workspaceId, helpers) {
  if (!zarTx16Enabled(app)) return;
  const events = helpers.list(app, 'zar_accounting_events', workspaceId).rows;
  for (const row of events) {
    const data = helpers.plain(row.data || row);
    if (!zarTx16IsType(String(data.economicType || ''))) continue;
    zarTx16RequirePersistedConversionIntegrity(
      app,
      workspaceId,
      { id: row.id, data: data },
      helpers,
    );
  }
}

module.exports = {
  zarTx16Enabled,
  zarTx16IsType,
  zarTx16BuildEffects,
  zarTx16RequirePersistedConversionIntegrity,
  zarTx16AssertSnapshotIntegrity,
};
