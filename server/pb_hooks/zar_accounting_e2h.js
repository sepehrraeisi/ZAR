/// E2-H bounded DEV Toman bank / POS / whole-check posting.
/// Same ledger as zar_accounting.js. Not a second financial source of truth.

const HOLD =
  'bank/POS/check chart is incompatible; silent conversion is forbidden.';

function zarE2hIsType(economicType) {
  return (
    economicType === 'bankAccountRegister' ||
    economicType === 'bankOpening' ||
    economicType === 'bankTransferInitiate' ||
    economicType === 'bankTransferConfirm' ||
    economicType === 'bankTransferReturn' ||
    economicType === 'posCapture' ||
    economicType === 'posSettlement' ||
    economicType === 'posCancel' ||
    economicType === 'checkReceive' ||
    economicType === 'checkIssue' ||
    economicType === 'checkPresent' ||
    economicType === 'checkCollect' ||
    economicType === 'checkPay' ||
    economicType === 'checkCancel' ||
    economicType === 'checkReturn'
  );
}

function zarE2hRejectDeferred(payload) {
  const flags = [
    'endorse',
    'endorsement',
    'assign',
    'partial',
    'partialSettlement',
    'advanceAgainstCheck',
    'multiObligation',
    'chargeback',
    'overdraft',
    'fxBank',
    'goldBank',
  ];
  for (let i = 0; i < flags.length; i++) {
    const v = payload[flags[i]];
    if (v === true || String(v).toLowerCase() === 'true') {
      throw new BadRequestError('deferred bank/POS/check operation rejected.');
    }
  }
  if (String(payload.kind || '').indexOf('chargeback') !== -1) {
    throw new BadRequestError('post-settlement chargeback is deferred.');
  }
}

function zarE2hAccountField(data, camel, snake) {
  if (data[camel] !== undefined && data[camel] !== null) return data[camel];
  return data[snake];
}

function zarE2hListAccounts(app, workspaceId, helpers) {
  const listed = helpers.list(app, 'zar_accounting_accounts', workspaceId);
  if (listed.truncated) {
    throw new BadRequestError('account mapping history is incomplete; posting blocked.');
  }
  return listed.rows;
}

function zarE2hSaveAccount(app, workspaceId, data, helpers) {
  const col = app.findCollectionByNameOrId('zar_accounting_accounts');
  const logicalId = String(data.accountId);
  const rows = zarE2hListAccounts(app, workspaceId, helpers);
  let existing = null;
  for (let i = 0; i < rows.length; i++) {
    const rowData = helpers.plain(rows[i].data);
    const accountId = String(zarE2hAccountField(rowData, 'accountId', 'account_id') || '');
    if (accountId === logicalId) {
      existing = rows[i];
      break;
    }
  }
  let rec;
  if (existing) {
    rec = app.findRecordById('zar_accounting_accounts', existing.id);
    if (String(rec.get('workspace') || '') !== String(workspaceId)) {
      throw new BadRequestError(HOLD);
    }
  } else {
    rec = new Record(col);
    rec.set('workspace', workspaceId);
    rec.set('revision', 1);
  }
  rec.set('data', data);
  app.save(rec);
}

function zarE2hFindBy(rows, helpers, pred) {
  const hits = [];
  for (let i = 0; i < rows.length; i++) {
    const data = helpers.plain(rows[i].data);
    if (pred(data, rows[i])) hits.push({ row: rows[i], data: data });
  }
  return hits;
}

function zarE2hEnsureChart(app, workspaceId, helpers) {
  const rows = zarE2hListAccounts(app, workspaceId, helpers);
  function scan(code, role, expectedId) {
    const byCode = zarE2hFindBy(rows, helpers, function (data) {
      return String(zarE2hAccountField(data, 'code', 'code') || '') === code;
    });
    const byRole = zarE2hFindBy(rows, helpers, function (data) {
      return String(zarE2hAccountField(data, 'systemRole', 'system_role') || '') === role;
    });
    const byId = zarE2hFindBy(rows, helpers, function (data) {
      return String(zarE2hAccountField(data, 'accountId', 'account_id') || '') === expectedId;
    });
    if (byCode.length > 1 || byRole.length > 1 || byId.length > 1) {
      throw new BadRequestError(HOLD);
    }
    return {
      byCode: byCode[0] || null,
      byRole: byRole[0] || null,
      byId: byId[0] || null,
    };
  }
  function compatible(item, spec) {
    const data = item.data;
    const type = String(zarE2hAccountField(data, 'accountType', 'account_type') || '');
    const normal = String(zarE2hAccountField(data, 'normalBalance', 'normal_balance') || '');
    const parent = String(zarE2hAccountField(data, 'parentAccountId', 'parent_account_id') || '');
    const posting = zarE2hAccountField(data, 'postingAllowed', 'posting_allowed');
    const control = zarE2hAccountField(data, 'controlAccount', 'control_account');
    const role = String(zarE2hAccountField(data, 'systemRole', 'system_role') || '');
    const active = zarE2hAccountField(data, 'active', 'active');
    if (
      type !== spec.type ||
      normal !== spec.normal ||
      parent !== spec.parent ||
      role !== spec.role
    ) {
      throw new BadRequestError(HOLD);
    }
    if (posting === false || posting === 0) {
      if (spec.posting) throw new BadRequestError(HOLD);
    } else if (!spec.posting) {
      throw new BadRequestError(HOLD);
    }
    if (spec.control && !(control === true || control === 1)) {
      throw new BadRequestError(HOLD);
    }
    if (!spec.control && (control === true || control === 1)) {
      throw new BadRequestError(HOLD);
    }
    if (active === false || active === 0) {
      throw new BadRequestError(HOLD);
    }
  }
  function ensure(spec) {
    const found = scan(spec.code, spec.role, spec.accountId);
    if (found.byCode) {
      compatible(found.byCode, spec);
      if (String(zarE2hAccountField(found.byCode.data, 'accountId', 'account_id')) !== spec.accountId) {
        throw new BadRequestError(HOLD);
      }
      return;
    }
    if (found.byId || found.byRole) {
      throw new BadRequestError(HOLD);
    }
    zarE2hSaveAccount(app, workspaceId, {
      accountId: spec.accountId,
      workspaceId: workspaceId,
      code: spec.code,
      name: spec.name,
      accountType: spec.type,
      normalBalance: spec.normal,
      parentAccountId: spec.parent,
      controlAccount: spec.control,
      systemRole: spec.role,
      postingAllowed: spec.posting,
      active: true,
    }, helpers);
  }

  const existing1200 = scan('1200', 'bank_control', 'acct-1200');
  if (existing1200.byCode) {
    const posting = zarE2hAccountField(existing1200.byCode.data, 'postingAllowed', 'posting_allowed');
    const role = String(
      zarE2hAccountField(existing1200.byCode.data, 'systemRole', 'system_role') || '',
    );
    if ((posting !== false && posting !== 0) && !role) {
      throw new BadRequestError(HOLD);
    }
  }

  ensure({
    code: '1200',
    accountId: 'acct-1200',
    role: 'bank_control',
    name: 'کنترل بانک',
    type: 'asset',
    normal: 'debit',
    parent: 'acct-1000',
    posting: false,
    control: true,
  });
  ensure({
    code: '1250',
    accountId: 'acct-1250',
    role: 'funds_in_transit',
    name: 'وجوه در راه',
    type: 'asset',
    normal: 'debit',
    parent: 'acct-1000',
    posting: true,
    control: false,
  });
  ensure({
    code: '1260',
    accountId: 'acct-1260',
    role: 'pos_clearing',
    name: 'تسویه کارتخوان',
    type: 'asset',
    normal: 'debit',
    parent: 'acct-1000',
    posting: true,
    control: false,
  });
  ensure({
    code: '1510',
    accountId: 'acct-1510',
    role: 'notes_receivable',
    name: 'اسناد دریافتنی',
    type: 'asset',
    normal: 'debit',
    parent: 'acct-1000',
    posting: true,
    control: false,
  });
  ensure({
    code: '2400',
    accountId: 'acct-2400',
    role: 'notes_payable',
    name: 'اسناد پرداختنی',
    type: 'liability',
    normal: 'credit',
    parent: 'acct-2000',
    posting: true,
    control: false,
  });
  ensure({
    code: '6110',
    accountId: 'acct-6110',
    role: 'merchant_fee_expense',
    name: 'کارمزد پذیرنده',
    type: 'expense',
    normal: 'debit',
    parent: 'acct-6000',
      posting: true,
      control: false,
    });
  zarE2hAssertNoHistorical1200(app, workspaceId, helpers);
}

function zarE2hAssertNoHistorical1200(app, workspaceId, helpers) {
  const journals = helpers.list(app, 'zar_accounting_journals', workspaceId);
  if (journals.truncated) {
    throw new BadRequestError('journal history is incomplete; posting blocked.');
  }
  for (let i = 0; i < journals.rows.length; i++) {
    const data = helpers.plain(journals.rows[i].data);
    const lines = Array.isArray(data.lines) ? data.lines : [];
    for (let j = 0; j < lines.length; j++) {
      const line = helpers.plain(lines[j]);
      const lineId = String(line.accountId || '');
      const lineRole = String(line.accountRole || '');
      if (lineId === 'acct-1200' || lineRole === 'bank' || lineRole === '1200') {
        throw new BadRequestError(HOLD);
      }
    }
  }
}

function zarE2hAssertBankChild(app, workspaceId, helpers, bankAccountId) {
  const rows = zarE2hListAccounts(app, workspaceId, helpers);
  const expectedId = 'acct-bank-' + bankAccountId;
  const expectedRole = 'bank:' + bankAccountId;
  const expectedCode = '12B' + bankAccountId;
  const hits = zarE2hFindBy(rows, helpers, function (data) {
    return (
      String(zarE2hAccountField(data, 'accountId', 'account_id') || '') === expectedId ||
      String(zarE2hAccountField(data, 'systemRole', 'system_role') || '') === expectedRole ||
      String(zarE2hAccountField(data, 'code', 'code') || '') === expectedCode
    );
  });
  if (hits.length !== 1) throw new BadRequestError(HOLD);
  const data = hits[0].data;
  const rowWorkspace = String(
    (hits[0].row && (hits[0].row.workspace || (hits[0].row.get && hits[0].row.get('workspace')))) ||
      data.workspaceId ||
      '',
  );
  if (rowWorkspace && rowWorkspace !== String(workspaceId)) {
    throw new BadRequestError(HOLD);
  }
  if (
    String(zarE2hAccountField(data, 'accountId', 'account_id') || '') !== expectedId ||
    String(zarE2hAccountField(data, 'systemRole', 'system_role') || '') !== expectedRole ||
    String(zarE2hAccountField(data, 'code', 'code') || '') !== expectedCode ||
    String(zarE2hAccountField(data, 'accountType', 'account_type') || '') !== 'asset' ||
    String(zarE2hAccountField(data, 'normalBalance', 'normal_balance') || '') !== 'debit' ||
    String(zarE2hAccountField(data, 'parentAccountId', 'parent_account_id') || '') !== 'acct-1200' ||
    zarE2hAccountField(data, 'postingAllowed', 'posting_allowed') === false ||
    zarE2hAccountField(data, 'controlAccount', 'control_account') === true ||
    zarE2hAccountField(data, 'active', 'active') === false
  ) {
    throw new BadRequestError(HOLD);
  }
}

function zarE2hEvents(app, workspaceId, helpers) {
  const listed = helpers.list(app, 'zar_accounting_events', workspaceId);
  if (listed.truncated) {
    throw new BadRequestError('event history is incomplete; posting blocked.');
  }
  const rows = listed.rows.slice();
  rows.sort(function (a, b) {
    const ac = String(a.created || '');
    const bc = String(b.created || '');
    if (ac !== bc) return ac < bc ? -1 : 1;
    return String(a.id).localeCompare(String(b.id));
  });
  return rows;
}

function zarE2hCatalog(app, workspaceId, helpers) {
  const banks = {};
  const transfers = {};
  const captures = {};
  const checks = {};
  const physical = {};
  const events = zarE2hEvents(app, workspaceId, helpers);
  for (let i = 0; i < events.length; i++) {
    const data = helpers.plain(events[i].data);
    const type = String(data.economicType || '');
    const payload = helpers.plain(data.payload || {});
    const eventId = String(events[i].id);
    if (type === 'bankAccountRegister') {
      const id = String(payload.bankAccountId || '').trim();
      banks[id] = { bankAccountId: id, displayName: String(payload.displayName || id) };
    } else if (type === 'bankTransferInitiate') {
      const id = String(payload.transferId || '').trim();
      transfers[id] = {
        transferId: id,
        sourceKind: String(payload.sourceKind || ''),
        sourceId: String(payload.sourceId || ''),
        destinationKind: String(payload.destinationKind || ''),
        destinationId: String(payload.destinationId || ''),
        amountToman: String(payload.amountToman || '0'),
        businessState: 'pending_settlement',
        initiationEventId: eventId,
        effectiveAt: String(data.effectiveAt || ''),
      };
    } else if (type === 'bankTransferConfirm') {
      const id = String(payload.transferId || '').trim();
      if (transfers[id]) {
        transfers[id].businessState = 'confirmed_settlement';
        transfers[id].settledAt = String(data.effectiveAt || '');
      }
    } else if (type === 'bankTransferReturn') {
      const id = String(payload.transferId || '').trim();
      if (transfers[id]) transfers[id].businessState = 'reversed';
    } else if (type === 'posCapture') {
      const id = String(payload.captureId || '').trim();
      const gross = String(payload.grossToman || payload.amountToman || '0');
      const fee = String(payload.feeToman || '0');
      captures[id] = {
        captureId: id,
        personId: String(payload.personId || ''),
        obligationId: String(payload.obligationId || ''),
        bankAccountId: String(payload.bankAccountId || ''),
        grossToman: gross,
        feeToman: fee,
        netToman: String(payload.netToman || ''),
        lifecycle: 'accepted',
        captureEventId: eventId,
        capturedAt: String(data.effectiveAt || ''),
      };
    } else if (type === 'posSettlement') {
      const id = String(payload.captureId || '').trim();
      if (captures[id]) captures[id].lifecycle = 'settled';
    } else if (type === 'posCancel') {
      const id = String(payload.captureId || '').trim();
      if (captures[id]) captures[id].lifecycle = 'cancelled';
    } else if (type === 'checkReceive' || type === 'checkIssue') {
      const id = String(payload.checkId || '').trim();
      const ident = [
        String(payload.issuerId || '').trim().toLowerCase(),
        String(payload.drawerBank || '').trim().toLowerCase(),
        String(payload.series || '').trim().toLowerCase(),
        String(payload.number || '').trim().toLowerCase(),
      ].join('|');
      checks[id] = {
        checkId: id,
        physicalIdentity: ident,
        direction: type === 'checkReceive' ? 'receivable' : 'payable',
        personId: String(payload.personId || ''),
        obligationId: String(payload.obligationId || ''),
        bankAccountId: String(payload.bankAccountId || ''),
        amountToman: String(payload.amountToman || '0'),
        lifecycle: type === 'checkReceive' ? 'received' : 'issued',
        originEventId: eventId,
        originAt: String(data.effectiveAt || ''),
      };
      physical[ident] = id;
    } else if (type === 'checkPresent') {
      const id = String(payload.checkId || '').trim();
      if (checks[id]) {
        checks[id].lifecycle = 'presented';
        const at = String(data.effectiveAt || '');
        const prior = String(checks[id].presentedAt || '');
        // Repeated presentation is already accepted by the existing cycle.
        // The close boundary is the latest accepted presentation, not the first.
        if (!prior || zarE2hBefore(prior, at)) {
          checks[id].presentedAt = at;
        }
      }
    } else if (type === 'checkCollect') {
      const id = String(payload.checkId || '').trim();
      if (checks[id]) {
        checks[id].lifecycle = 'collected';
        checks[id].closedAt = String(data.effectiveAt || '');
      }
    } else if (type === 'checkPay') {
      const id = String(payload.checkId || '').trim();
      if (checks[id]) {
        checks[id].lifecycle = 'paid';
        checks[id].closedAt = String(data.effectiveAt || '');
      }
    } else if (type === 'checkCancel' || type === 'checkReturn') {
      const id = String(payload.checkId || '').trim();
      if (checks[id]) {
        physical[checks[id].physicalIdentity] = null;
        checks[id].lifecycle = type === 'checkCancel' ? 'cancelled' : 'returned';
      }
    }
  }
  return { banks: banks, transfers: transfers, captures: captures, checks: checks, physical: physical };
}

function zarE2hInt(helpers, raw, field) {
  return helpers.math.zarAcctNormalizeIntString(raw == null || raw === '' ? '0' : raw, field);
}

function zarE2hOnOrBefore(raw, asOf) {
  if (!asOf) return true;
  const left = new Date(String(raw || '')).getTime();
  const right = new Date(String(asOf)).getTime();
  if (isNaN(left) || isNaN(right)) return false;
  return left <= right;
}

function zarE2hSigned(app, workspaceId, helpers, role, asOf) {
  const journals = helpers.list(app, 'zar_accounting_journals', workspaceId);
  if (journals.truncated) {
    throw new BadRequestError('journal history is incomplete; posting blocked.');
  }
  let debit = '0';
  let credit = '0';
  const accountId =
    role.indexOf('bank:') === 0
      ? 'acct-bank-' + role.substring(5)
      : role.indexOf('cashbox:') === 0
        ? 'acct-cashbox-' + role.substring(8)
        : role === 'funds_in_transit'
          ? 'acct-1250'
          : role === 'pos_clearing'
            ? 'acct-1260'
            : role === 'notes_receivable'
              ? 'acct-1510'
              : role === 'notes_payable'
                ? 'acct-2400'
                : '';
  for (let i = 0; i < journals.rows.length; i++) {
    const data = helpers.plain(journals.rows[i].data);
    if (!zarE2hOnOrBefore(data.effectiveAt, asOf)) continue;
    const lines = Array.isArray(data.lines) ? data.lines : [];
    for (let j = 0; j < lines.length; j++) {
      const line = helpers.plain(lines[j]);
      const lineRole = String(line.accountRole || '');
      const lineId = String(line.accountId || '');
      const roleHit = lineRole === role;
      const idHit = accountId !== '' && lineId === accountId;
      if (!roleHit && !idHit) continue;
      if ((lineRole && lineId && accountId && (roleHit !== idHit || lineId !== accountId || lineRole !== role))) {
        throw new BadRequestError('journal account identity is contradictory; posting blocked.');
      }
      if (roleHit && lineId && accountId && lineId !== accountId) {
        throw new BadRequestError('journal account identity is contradictory; posting blocked.');
      }
      if (idHit && lineRole && lineRole !== role) {
        throw new BadRequestError('journal account identity is contradictory; posting blocked.');
      }
      debit = helpers.math.zarAcctAddIntString(debit, zarE2hInt(helpers, line.debitToman, 'debitToman'));
      credit = helpers.math.zarAcctAddIntString(credit, zarE2hInt(helpers, line.creditToman, 'creditToman'));
    }
  }
  if (helpers.math.zarAcctCmpIntString(debit, credit) < 0) {
    return '-' + helpers.math.zarAcctSubIntString(credit, debit);
  }
  return helpers.math.zarAcctSubIntString(debit, credit);
}

function zarE2hCash(app, workspaceId, helpers, cashboxId, asOf) {
  const moves = helpers.list(app, 'zar_accounting_movements', workspaceId);
  if (moves.truncated) {
    throw new BadRequestError('movement history is incomplete; posting blocked.');
  }
  let pos = '0';
  let neg = '0';
  for (let i = 0; i < moves.rows.length; i++) {
    const data = helpers.plain(moves.rows[i].data);
    if (!zarE2hOnOrBefore(data.effectiveAt, asOf)) continue;
    if (String(data.cashboxId || '') !== String(cashboxId)) continue;
    if (String(data.assetIdentityKey || '') !== 'currency:TOMAN') continue;
    const delta = String(data.quantityDelta || '0');
    if (delta.charAt(0) === '-') {
      neg = helpers.math.zarAcctAddIntString(neg, zarE2hInt(helpers, delta.substring(1), 'quantityDelta'));
    } else {
      pos = helpers.math.zarAcctAddIntString(pos, zarE2hInt(helpers, delta, 'quantityDelta'));
    }
  }
  if (helpers.math.zarAcctCmpIntString(pos, neg) < 0) {
    return '-' + helpers.math.zarAcctSubIntString(neg, pos);
  }
  return helpers.math.zarAcctSubIntString(pos, neg);
}

function zarE2hBefore(raw, origin) {
  if (!origin) return false;
  const left = new Date(String(raw || '')).getTime();
  const right = new Date(String(origin)).getTime();
  if (isNaN(left) || isNaN(right)) return false;
  return left < right;
}

function zarE2hAssertNotBefore(effectiveAt, originAt, message) {
  if (zarE2hBefore(effectiveAt, originAt)) {
    throw new BadRequestError(message);
  }
}

function zarE2hAssertBankHeadroom(app, workspaceId, helpers, bankAccountId, amount, effectiveAt) {
  const role = 'bank:' + bankAccountId;
  if (helpers.math.zarAcctCmpIntString(zarE2hSigned(app, workspaceId, helpers, role, effectiveAt), amount) < 0) {
    throw new BadRequestError('insufficient confirmed bank funds.');
  }
  const journals = helpers.list(app, 'zar_accounting_journals', workspaceId);
  if (journals.truncated) {
    throw new BadRequestError('journal history is incomplete; posting blocked.');
  }
  const points = [];
  const accountId = 'acct-bank-' + bankAccountId;
  for (let i = 0; i < journals.rows.length; i++) {
    const data = helpers.plain(journals.rows[i].data);
    const lines = Array.isArray(data.lines) ? data.lines : [];
    let debit = '0';
    let credit = '0';
    let hit = false;
    for (let j = 0; j < lines.length; j++) {
      const line = helpers.plain(lines[j]);
      const lineRole = String(line.accountRole || '');
      const lineId = String(line.accountId || '');
      const roleHit = lineRole === role;
      const idHit = lineId === accountId;
      if (!roleHit && !idHit) continue;
      if ((lineRole && lineId) && (lineRole !== role || lineId !== accountId)) {
        throw new BadRequestError('journal account identity is contradictory; posting blocked.');
      }
      hit = true;
      debit = helpers.math.zarAcctAddIntString(debit, zarE2hInt(helpers, line.debitToman, 'debitToman'));
      credit = helpers.math.zarAcctAddIntString(credit, zarE2hInt(helpers, line.creditToman, 'creditToman'));
    }
    if (!hit) continue;
    const signed = helpers.math.zarAcctCmpIntString(debit, credit) < 0
      ? '-' + helpers.math.zarAcctSubIntString(credit, debit)
      : helpers.math.zarAcctSubIntString(debit, credit);
    points.push({ at: String(data.effectiveAt || ''), delta: signed });
  }
  points.push({ at: String(effectiveAt || ''), delta: '-' + amount });
  points.sort(function (a, b) {
    const left = new Date(a.at).getTime();
    const right = new Date(b.at).getTime();
    if (left === right) return 0;
    return left < right ? -1 : 1;
  });
  let bal = '0';
  for (let i = 0; i < points.length; i++) {
    const delta = String(points[i].delta);
    if (delta.charAt(0) === '-') {
      bal = helpers.math.zarAcctSubIntString(bal, delta.substring(1));
    } else {
      bal = helpers.math.zarAcctAddIntString(bal, delta);
    }
    if (bal.charAt(0) === '-') {
      throw new BadRequestError('bank debit would make a later balance negative.');
    }
  }
}

function zarE2hAssertCashHeadroom(app, workspaceId, helpers, cashboxId, amount, effectiveAt) {
  if (helpers.math.zarAcctCmpIntString(zarE2hCash(app, workspaceId, helpers, cashboxId, effectiveAt), amount) < 0) {
    throw new BadRequestError('insufficient source cash.');
  }
  const moves = helpers.list(app, 'zar_accounting_movements', workspaceId);
  if (moves.truncated) {
    throw new BadRequestError('movement history is incomplete; posting blocked.');
  }
  const points = [];
  for (let i = 0; i < moves.rows.length; i++) {
    const data = helpers.plain(moves.rows[i].data);
    if (String(data.cashboxId || '') !== String(cashboxId)) continue;
    if (String(data.assetIdentityKey || '') !== 'currency:TOMAN') continue;
    points.push({ at: String(data.effectiveAt || ''), delta: String(data.quantityDelta || '0') });
  }
  points.push({ at: String(effectiveAt || ''), delta: '-' + amount });
  points.sort(function (a, b) {
    const left = new Date(a.at).getTime();
    const right = new Date(b.at).getTime();
    if (left === right) return 0;
    return left < right ? -1 : 1;
  });
  let bal = '0';
  for (let i = 0; i < points.length; i++) {
    const delta = String(points[i].delta);
    if (delta.charAt(0) === '-') {
      bal = helpers.math.zarAcctSubIntString(bal, delta.substring(1));
    } else {
      bal = helpers.math.zarAcctAddIntString(bal, delta);
    }
    if (bal.charAt(0) === '-') {
      throw new BadRequestError('cash debit would make a later balance negative.');
    }
  }
}

function zarE2hRequireBank(catalog, bankAccountId) {
  const id = String(bankAccountId || '').trim();
  if (!id || !catalog.banks[id]) {
    throw new BadRequestError('bank account not found in workspace.');
  }
  return id;
}

function zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, bankAccountId) {
  const id = zarE2hRequireBank(catalog, bankAccountId);
  zarE2hAssertBankChild(app, workspaceId, helpers, id);
  return id;
}

function zarE2hRejectFailed(payload) {
  const status = String(payload.status || payload.lifecycle || '').trim().toLowerCase();
  if (
    status === 'failed' ||
    status === 'rejected' ||
    payload.failedBeforeDebit === true ||
    String(payload.failedBeforeDebit).toLowerCase() === 'true'
  ) {
    throw new BadRequestError('failed status is not financial evidence.');
  }
}

function zarE2hRequireSourceDebit(payload) {
  const dedicated = String(payload.sourceDebitEvidenceRef || '').trim();
  const kind = String(payload.evidenceKind || '').trim().toLowerCase();
  const shared = String(payload.evidenceRef || '').trim();
  const confirmed =
    payload.sourceDebitConfirmed === true ||
    String(payload.sourceDebitConfirmed).toLowerCase() === 'true';
  const witness = dedicated || ((kind === 'sourcedebit' || kind === 'remittance') ? shared : '');
  if (!witness || !confirmed) {
    throw new BadRequestError('manual source-debit or remittance witness required.');
  }
  return witness;
}

function zarE2hAssertTransferTerms(payload, transfer, workspaceId) {
  if (String(payload.originalEventId || '') !== String(transfer.initiationEventId || '')) {
    throw new BadRequestError('original transfer event linkage required.');
  }
  function match(key, expected) {
    if (payload[key] == null || String(payload[key]).trim() === '') return;
    if (String(payload[key]).trim() !== String(expected)) {
      throw new BadRequestError('confirmation terms do not match original transfer.');
    }
  }
  match('workspaceId', workspaceId);
  match('sourceKind', transfer.sourceKind);
  match('sourceId', transfer.sourceId);
  match('destinationKind', transfer.destinationKind);
  match('destinationId', transfer.destinationId);
  if (payload.amountToman != null && String(payload.amountToman).trim() !== '') {
    if (String(payload.amountToman) !== String(transfer.amountToman)) {
      throw new BadRequestError('confirmation terms do not match original transfer.');
    }
  }
}

function zarE2hRequireObligation(app, workspaceId, helpers, obligationId, personId, kind) {
  let rec = null;
  try {
    rec = app.findRecordById('zar_accounting_obligations', obligationId);
  } catch (_) {
    rec = null;
  }
  if (!rec || rec.get('workspace') !== workspaceId) {
    throw new BadRequestError('obligation not found.');
  }
  const data = helpers.plain(rec.get('data'));
  if (String(data.personId || '') !== String(personId)) {
    throw new BadRequestError('obligation person mismatch.');
  }
  if (String(data.economicKind || '') !== kind) {
    throw new BadRequestError('obligation kind mismatch.');
  }
  return data;
}

function zarE2hLine(role, debit, credit, extra) {
  return Object.assign(
    {
      accountRole: role,
      debitToman: String(debit),
      creditToman: String(credit),
    },
    extra || {},
  );
}

function zarE2hBuildEffects(app, workspaceId, economicType, payload, effectiveAt, helpers) {
  zarE2hRejectDeferred(payload);
  zarE2hEnsureChart(app, workspaceId, helpers);
  const catalog = zarE2hCatalog(app, workspaceId, helpers);
  const npos = function (raw, field) {
    return helpers.requirePositiveToman(raw, field);
  };

  if (economicType === 'bankAccountRegister') {
    const id = String(payload.bankAccountId || '').trim();
    if (!id) throw new BadRequestError('bankAccountId required.');
    if (catalog.banks[id]) throw new BadRequestError('duplicate bank account identity.');
    const rows = zarE2hListAccounts(app, workspaceId, helpers);
    const occupied = zarE2hFindBy(rows, helpers, function (data) {
      return String(zarE2hAccountField(data, 'accountId', 'account_id') || '') === 'acct-bank-' + id;
    });
    if (occupied.length) throw new BadRequestError('bank logical account id occupied.');
    const codeHits = zarE2hFindBy(rows, helpers, function (data) {
      return String(zarE2hAccountField(data, 'code', 'code') || '') === '12B' + id;
    });
    if (codeHits.length) throw new BadRequestError('bank account code collision.');
    zarE2hSaveAccount(app, workspaceId, {
      accountId: 'acct-bank-' + id,
      workspaceId: workspaceId,
      code: '12B' + id,
      name: String(payload.displayName || ('بانک ' + id)),
      accountType: 'asset',
      normalBalance: 'debit',
      parentAccountId: 'acct-1200',
      controlAccount: false,
      systemRole: 'bank:' + id,
      postingAllowed: true,
      active: true,
    }, helpers);
    return { journals: [], movements: [], obligations: [] };
  }

  if (economicType === 'bankOpening') {
    const id = zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, payload.bankAccountId);
    const n = npos(payload.amountToman, 'amountToman');
    return {
      journals: [
        {
          documentNumberPrefix: 'BOPEN',
          lines: [
            zarE2hLine('bank:' + id, n, '0'),
            zarE2hLine('opening_equity', '0', n),
          ],
        },
      ],
      movements: [],
      obligations: [],
    };
  }

  if (economicType === 'bankTransferInitiate') {
    const transferId = String(payload.transferId || '').trim();
    if (!transferId) throw new BadRequestError('transferId required.');
    if (catalog.transfers[transferId]) throw new BadRequestError('duplicate transfer identity.');
    const sourceKind = String(payload.sourceKind || '');
    const destKind = String(payload.destinationKind || '');
    const sourceId = String(payload.sourceId || '').trim();
    const destId = String(payload.destinationId || '').trim();
    if (sourceKind === destKind && sourceId === destId) {
      throw new BadRequestError('same-account transfer rejected.');
    }
    if (sourceKind === 'transit' || destKind === 'transit') {
      throw new BadRequestError('transit is not spendable.');
    }
    zarE2hRejectFailed(payload);
    zarE2hRequireSourceDebit(payload);
    const n = npos(payload.amountToman, 'amountToman');
    let sourceRole;
    if (sourceKind === 'cashbox') {
      helpers.requireCashbox(app, workspaceId, sourceId);
      zarE2hAssertCashHeadroom(app, workspaceId, helpers, sourceId, n, effectiveAt);
      sourceRole = 'cashbox:' + sourceId;
    } else if (sourceKind === 'bank') {
      zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, sourceId);
      zarE2hAssertBankHeadroom(app, workspaceId, helpers, sourceId, n, effectiveAt);
      sourceRole = 'bank:' + sourceId;
    } else {
      throw new BadRequestError('invalid transfer source.');
    }
    if (destKind === 'cashbox') helpers.requireCashbox(app, workspaceId, destId);
    else if (destKind === 'bank') zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, destId);
    else throw new BadRequestError('invalid transfer destination.');
    const movements = [];
    if (sourceKind === 'cashbox') {
      movements.push({
        cashboxId: sourceId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: '-' + n,
        ownership: 'owned',
      });
    }
    return {
      journals: [
        {
          documentNumberPrefix: 'BXFER',
          lines: [
            zarE2hLine('funds_in_transit', n, '0', sourceKind === 'cashbox' ? { cashboxId: sourceId } : {}),
            zarE2hLine(sourceRole, '0', n, sourceKind === 'cashbox' ? { cashboxId: sourceId } : {}),
          ],
        },
      ],
      movements: movements,
      obligations: [],
    };
  }

  if (economicType === 'bankTransferConfirm') {
    const transfer = catalog.transfers[String(payload.transferId || '').trim()];
    if (!transfer) throw new BadRequestError('transfer not found.');
    if (transfer.businessState === 'confirmed_settlement') {
      throw new BadRequestError('duplicate transfer confirmation.');
    }
    if (transfer.businessState !== 'pending_settlement') {
      throw new BadRequestError('transfer cannot be confirmed.');
    }
    if (!String(payload.evidenceRef || '').trim()) {
      throw new BadRequestError('settlement evidence required.');
    }
    zarE2hAssertNotBefore(effectiveAt, transfer.effectiveAt, 'transfer confirmation before initiation.');
    zarE2hAssertTransferTerms(payload, transfer, workspaceId);
    const n = transfer.amountToman;
    let destRole;
    const movements = [];
    if (transfer.destinationKind === 'cashbox') {
      destRole = 'cashbox:' + transfer.destinationId;
      movements.push({
        cashboxId: transfer.destinationId,
        assetIdentityKey: 'currency:TOMAN',
        quantityDelta: n,
        ownership: 'owned',
      });
    } else {
      zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, transfer.destinationId);
      destRole = 'bank:' + transfer.destinationId;
    }
    return {
      journals: [
        {
          documentNumberPrefix: 'BSET',
          lines: [
            zarE2hLine(destRole, n, '0', transfer.destinationKind === 'cashbox' ? { cashboxId: transfer.destinationId } : {}),
            zarE2hLine('funds_in_transit', '0', n),
          ],
        },
      ],
      movements: movements,
      obligations: [],
    };
  }

  if (economicType === 'bankTransferReturn') {
    const transfer = catalog.transfers[String(payload.transferId || '').trim()];
    if (!transfer) throw new BadRequestError('transfer not found.');
    if (!String(payload.evidenceRef || '').trim()) {
      throw new BadRequestError('return evidence required.');
    }
    if (String(payload.originalEventId || '') !== transfer.initiationEventId) {
      throw new BadRequestError('original transfer event linkage required.');
    }
    zarE2hAssertNotBefore(effectiveAt, transfer.effectiveAt, 'transfer return before initiation.');
    if (transfer.businessState === 'confirmed_settlement') {
      zarE2hAssertNotBefore(effectiveAt, transfer.settledAt, 'transfer return before confirmation.');
    }
    const n = transfer.amountToman;
    const sourceRole =
      transfer.sourceKind === 'cashbox'
        ? 'cashbox:' + transfer.sourceId
        : 'bank:' + transfer.sourceId;
    if (transfer.sourceKind === 'bank') {
      zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, transfer.sourceId);
    }
    const journals = [];
    const movements = [];
    if (transfer.businessState === 'pending_settlement') {
      journals.push({
        documentNumberPrefix: 'BRET',
        lines: [
          zarE2hLine(sourceRole, n, '0', transfer.sourceKind === 'cashbox' ? { cashboxId: transfer.sourceId } : {}),
          zarE2hLine('funds_in_transit', '0', n),
        ],
      });
      if (transfer.sourceKind === 'cashbox') {
        movements.push({
          cashboxId: transfer.sourceId,
          assetIdentityKey: 'currency:TOMAN',
          quantityDelta: n,
          ownership: 'owned',
        });
      }
    } else if (transfer.businessState === 'confirmed_settlement') {
      if (transfer.destinationKind === 'bank') {
        zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, transfer.destinationId);
        zarE2hAssertBankHeadroom(app, workspaceId, helpers, transfer.destinationId, n, effectiveAt);
      } else if (transfer.destinationKind === 'cashbox') {
        zarE2hAssertCashHeadroom(app, workspaceId, helpers, transfer.destinationId, n, effectiveAt);
      }
      const destRole =
        transfer.destinationKind === 'cashbox'
          ? 'cashbox:' + transfer.destinationId
          : 'bank:' + transfer.destinationId;
      journals.push({
        documentNumberPrefix: 'BREV1',
        lines: [
          zarE2hLine('funds_in_transit', n, '0'),
          zarE2hLine(destRole, '0', n, transfer.destinationKind === 'cashbox' ? { cashboxId: transfer.destinationId } : {}),
        ],
      });
      journals.push({
        documentNumberPrefix: 'BREV2',
        lines: [
          zarE2hLine(sourceRole, n, '0', transfer.sourceKind === 'cashbox' ? { cashboxId: transfer.sourceId } : {}),
          zarE2hLine('funds_in_transit', '0', n),
        ],
      });
      if (transfer.destinationKind === 'cashbox') {
        movements.push({
          cashboxId: transfer.destinationId,
          assetIdentityKey: 'currency:TOMAN',
          quantityDelta: '-' + n,
          ownership: 'owned',
        });
      }
      if (transfer.sourceKind === 'cashbox') {
        movements.push({
          cashboxId: transfer.sourceId,
          assetIdentityKey: 'currency:TOMAN',
          quantityDelta: n,
          ownership: 'owned',
        });
      }
    } else {
      throw new BadRequestError('transfer cannot be reversed.');
    }
    return { journals: journals, movements: movements, obligations: [] };
  }

  if (economicType === 'posCapture') {
    const captureId = String(payload.captureId || '').trim();
    if (!captureId) throw new BadRequestError('captureId required.');
    if (catalog.captures[captureId]) throw new BadRequestError('duplicate POS capture.');
    zarE2hRejectFailed(payload);
    if (payload.accepted === false || String(payload.accepted).toLowerCase() === 'false') {
      throw new BadRequestError('failed POS capture has no financial effect.');
    }
    const personId = String(payload.personId || '').trim();
    helpers.requirePerson(app, workspaceId, personId);
    const bankId = zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, payload.bankAccountId);
    const gross = npos(payload.grossToman || payload.amountToman, 'grossToman');
    const fee = zarE2hInt(helpers, payload.feeToman || '0', 'feeToman');
    const net = payload.netToman == null
      ? helpers.math.zarAcctSubIntString(gross, fee)
      : zarE2hInt(helpers, payload.netToman, 'netToman');
    if (helpers.math.zarAcctCmpIntString(gross, helpers.math.zarAcctAddIntString(net, fee)) !== 0) {
      throw new BadRequestError('gross must equal net plus fee.');
    }
    const obl = zarE2hRequireObligation(
      app,
      workspaceId,
      helpers,
      String(payload.obligationId || ''),
      personId,
      'recognizedReceivable',
    );
    if (helpers.math.zarAcctCmpIntString(gross, zarE2hInt(helpers, obl.remainingQuantity || '0', 'remainingQuantity')) > 0) {
      throw new BadRequestError('POS capture exceeds recognized AR.');
    }
    return {
      journals: [
        {
          documentNumberPrefix: 'POSC',
          lines: [
            zarE2hLine('pos_clearing', gross, '0', { personId: personId }),
            zarE2hLine('ar_control', '0', gross, { personId: personId }),
          ],
        },
      ],
      movements: [],
      obligations: [{ obligationId: payload.obligationId, quantityDelta: '-' + gross }],
    };
  }

  if (economicType === 'posSettlement') {
    const capture = catalog.captures[String(payload.captureId || '').trim()];
    if (!capture) throw new BadRequestError('POS capture not found.');
    if (capture.lifecycle === 'cancelled') throw new BadRequestError('settlement of cancelled capture rejected.');
    if (capture.lifecycle !== 'accepted') throw new BadRequestError('duplicate POS settlement.');
    zarE2hAssertNotBefore(effectiveAt, capture.capturedAt, 'POS settlement before capture.');
    const bankId = zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, payload.bankAccountId);
    if (bankId !== capture.bankAccountId) throw new BadRequestError('settlement bank mismatch.');
    if (!String(payload.evidenceRef || '').trim()) throw new BadRequestError('settlement evidence required.');
    const expectedGross = zarE2hInt(helpers, capture.grossToman, 'grossToman');
    const expectedFee = zarE2hInt(helpers, capture.feeToman, 'feeToman');
    const expectedNet = capture.netToman
      ? zarE2hInt(helpers, capture.netToman, 'netToman')
      : helpers.math.zarAcctSubIntString(expectedGross, expectedFee);
    if (payload.grossToman != null && zarE2hInt(helpers, payload.grossToman, 'grossToman') !== expectedGross) {
      throw new BadRequestError('settlement amounts do not match accepted capture.');
    }
    if (payload.feeToman != null && zarE2hInt(helpers, payload.feeToman, 'feeToman') !== expectedFee) {
      throw new BadRequestError('settlement amounts do not match accepted capture.');
    }
    if (payload.netToman != null && zarE2hInt(helpers, payload.netToman, 'netToman') !== expectedNet) {
      throw new BadRequestError('settlement amounts do not match accepted capture.');
    }
    const lines = [];
    const net = capture.netToman
      ? zarE2hInt(helpers, capture.netToman, 'netToman')
      : helpers.math.zarAcctSubIntString(
          zarE2hInt(helpers, capture.grossToman, 'grossToman'),
          zarE2hInt(helpers, capture.feeToman, 'feeToman'),
        );
    const fee = zarE2hInt(helpers, capture.feeToman, 'feeToman');
    if (helpers.math.zarAcctCmpIntString(net, '0') > 0) {
      lines.push(zarE2hLine('bank:' + bankId, net, '0'));
    }
    if (helpers.math.zarAcctCmpIntString(fee, '0') > 0) {
      lines.push(zarE2hLine('merchant_fee_expense', fee, '0'));
    }
    lines.push(zarE2hLine('pos_clearing', '0', capture.grossToman));
    return {
      journals: [{ documentNumberPrefix: 'POSS', lines: lines }],
      movements: [],
      obligations: [],
    };
  }

  if (economicType === 'posCancel') {
    const capture = catalog.captures[String(payload.captureId || '').trim()];
    if (!capture || capture.lifecycle !== 'accepted') {
      throw new BadRequestError('only unsettled accepted capture may be cancelled.');
    }
    if (String(payload.originalEventId || '') !== capture.captureEventId) {
      throw new BadRequestError('original capture linkage required.');
    }
    zarE2hAssertNotBefore(effectiveAt, capture.capturedAt, 'POS cancel before capture.');
    return {
      journals: [
        {
          documentNumberPrefix: 'POSX',
          lines: [
            zarE2hLine('ar_control', capture.grossToman, '0', { personId: capture.personId }),
            zarE2hLine('pos_clearing', '0', capture.grossToman, { personId: capture.personId }),
          ],
        },
      ],
      movements: [],
      obligations: [{ obligationId: capture.obligationId, quantityDelta: capture.grossToman }],
    };
  }

  if (economicType === 'checkReceive' || economicType === 'checkIssue') {
    const checkId = String(payload.checkId || '').trim();
    if (!checkId) throw new BadRequestError('checkId required.');
    if (catalog.checks[checkId]) throw new BadRequestError('duplicate check identity.');
    const ident = [
      String(payload.issuerId || '').trim().toLowerCase(),
      String(payload.drawerBank || '').trim().toLowerCase(),
      String(payload.series || '').trim().toLowerCase(),
      String(payload.number || '').trim().toLowerCase(),
    ].join('|');
    if (ident.split('|').some(function (p) { return !p; })) {
      throw new BadRequestError('physical check identity incomplete.');
    }
    if (catalog.physical[ident]) throw new BadRequestError('duplicate physical check identity.');
    const personId = String(payload.personId || '').trim();
    helpers.requirePerson(app, workspaceId, personId);
    zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, payload.bankAccountId);
    const n = npos(payload.amountToman, 'amountToman');
    const kind = economicType === 'checkReceive' ? 'recognizedReceivable' : 'recognizedPayable';
    const obl = zarE2hRequireObligation(
      app,
      workspaceId,
      helpers,
      String(payload.obligationId || ''),
      personId,
      kind,
    );
    if (String(n) !== String(obl.remainingQuantity)) {
      throw new BadRequestError('bounded DEV accepts whole-check allocation only.');
    }
    const lines =
      economicType === 'checkReceive'
        ? [
            zarE2hLine('notes_receivable', n, '0', { personId: personId }),
            zarE2hLine('ar_control', '0', n, { personId: personId }),
          ]
        : [
            zarE2hLine('ap_control', n, '0', { personId: personId }),
            zarE2hLine('notes_payable', '0', n, { personId: personId }),
          ];
    return {
      journals: [{ documentNumberPrefix: economicType === 'checkReceive' ? 'CHKR' : 'CHKI', lines: lines }],
      movements: [],
      obligations: [{ obligationId: payload.obligationId, quantityDelta: '-' + n }],
    };
  }

  if (economicType === 'checkPresent') {
    const check = catalog.checks[String(payload.checkId || '').trim()];
    if (!check) throw new BadRequestError('check not found.');
    if (
      check.lifecycle !== 'received' &&
      check.lifecycle !== 'issued' &&
      check.lifecycle !== 'presented'
    ) {
      throw new BadRequestError('check cannot be presented.');
    }
    zarE2hAssertNotBefore(effectiveAt, check.originAt, 'check presentation before origin.');
    return { journals: [], movements: [], obligations: [] };
  }

  if (economicType === 'checkCollect') {
    const check = catalog.checks[String(payload.checkId || '').trim()];
    if (!check || check.direction !== 'receivable') throw new BadRequestError('receivable check required.');
    if (check.lifecycle === 'collected') throw new BadRequestError('duplicate check collection.');
    if (check.lifecycle !== 'received' && check.lifecycle !== 'presented') {
      throw new BadRequestError('check cannot be collected.');
    }
    if (!String(payload.evidenceRef || '').trim()) throw new BadRequestError('collection evidence required.');
    zarE2hAssertNotBefore(effectiveAt, check.originAt, 'check collection before receipt.');
    zarE2hAssertNotBefore(effectiveAt, check.presentedAt, 'check collection before presentation.');
    const bankId = zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, payload.bankAccountId);
    if (bankId !== check.bankAccountId) throw new BadRequestError('collection bank mismatch.');
    return {
      journals: [
        {
          documentNumberPrefix: 'CHKC',
          lines: [
            zarE2hLine('bank:' + bankId, check.amountToman, '0'),
            zarE2hLine('notes_receivable', '0', check.amountToman, { personId: check.personId }),
          ],
        },
      ],
      movements: [],
      obligations: [],
    };
  }

  if (economicType === 'checkPay') {
    const check = catalog.checks[String(payload.checkId || '').trim()];
    if (!check || check.direction !== 'payable') throw new BadRequestError('payable check required.');
    if (check.lifecycle === 'paid') throw new BadRequestError('duplicate check payment.');
    if (check.lifecycle !== 'issued' && check.lifecycle !== 'presented') {
      throw new BadRequestError('check cannot be paid.');
    }
    if (!String(payload.evidenceRef || '').trim()) throw new BadRequestError('payment evidence required.');
    zarE2hAssertNotBefore(effectiveAt, check.originAt, 'check payment before issue.');
    zarE2hAssertNotBefore(effectiveAt, check.presentedAt, 'check payment before presentation.');
    const bankId = zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, payload.bankAccountId);
    if (bankId !== check.bankAccountId) throw new BadRequestError('payment bank mismatch.');
    zarE2hAssertBankHeadroom(app, workspaceId, helpers, bankId, check.amountToman, effectiveAt);
    return {
      journals: [
        {
          documentNumberPrefix: 'CHKP',
          lines: [
            zarE2hLine('notes_payable', check.amountToman, '0', { personId: check.personId }),
            zarE2hLine('bank:' + bankId, '0', check.amountToman),
          ],
        },
      ],
      movements: [],
      obligations: [],
    };
  }

  if (economicType === 'checkCancel' || economicType === 'checkReturn') {
    const check = catalog.checks[String(payload.checkId || '').trim()];
    if (!check) throw new BadRequestError('check not found.');
    if (String(payload.originalEventId || '') !== check.originEventId) {
      throw new BadRequestError('original check linkage required.');
    }
    zarE2hAssertNotBefore(effectiveAt, check.originAt, 'check cancel/return before origin.');
    zarE2hAssertNotBefore(effectiveAt, check.presentedAt, 'check cancel/return before presentation.');
    if (check.lifecycle === 'collected' || check.lifecycle === 'paid') {
      zarE2hAssertNotBefore(effectiveAt, check.closedAt, 'check return before clearance.');
    }
    const outstanding =
      check.lifecycle === 'received' ||
      check.lifecycle === 'issued' ||
      check.lifecycle === 'presented';
    const cleared = check.lifecycle === 'collected' || check.lifecycle === 'paid';
    const journals = [];
    if (!outstanding) {
      if (economicType === 'checkCancel') {
        throw new BadRequestError('cleared check cannot be cancelled without return evidence.');
      }
      if (!cleared) {
        throw new BadRequestError('check cannot be returned in this state.');
      }
      if (!String(payload.evidenceRef || '').trim() || !String(payload.bankEvidenceRef || '').trim()) {
        throw new BadRequestError('post-clearance return requires verified bank evidence.');
      }
      zarE2hRequireBankMapped(app, workspaceId, helpers, catalog, check.bankAccountId);
      if (check.direction === 'receivable') {
        zarE2hAssertBankHeadroom(app, workspaceId, helpers, check.bankAccountId, check.amountToman, effectiveAt);
      }
      if (check.direction === 'receivable') {
        journals.push({
          documentNumberPrefix: 'CHKV',
          lines: [
            zarE2hLine('notes_receivable', check.amountToman, '0', { personId: check.personId }),
            zarE2hLine('bank:' + check.bankAccountId, '0', check.amountToman),
          ],
        });
      } else {
        journals.push({
          documentNumberPrefix: 'CHKV',
          lines: [
            zarE2hLine('bank:' + check.bankAccountId, check.amountToman, '0'),
            zarE2hLine('notes_payable', '0', check.amountToman, { personId: check.personId }),
          ],
        });
      }
    }
    const restore =
      check.direction === 'receivable'
        ? [
            zarE2hLine('ar_control', check.amountToman, '0', { personId: check.personId }),
            zarE2hLine('notes_receivable', '0', check.amountToman, { personId: check.personId }),
          ]
        : [
            zarE2hLine('notes_payable', check.amountToman, '0', { personId: check.personId }),
            zarE2hLine('ap_control', '0', check.amountToman, { personId: check.personId }),
          ];
    journals.push({ documentNumberPrefix: 'CHKX', lines: restore });
    return {
      journals: journals,
      movements: [],
      obligations: [{ obligationId: check.obligationId, quantityDelta: check.amountToman }],
    };
  }

  throw new BadRequestError('economicType not supported: ' + economicType);
}

module.exports = {
  zarE2hIsType: zarE2hIsType,
  zarE2hBuildEffects: zarE2hBuildEffects,
};
