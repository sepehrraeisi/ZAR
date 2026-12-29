/// Experimental accounting post route — disabled unless foundation lab enabled.

routerAdd(
  'POST',
  '/api/zar/accounting/post',
  (e) => {
    const acct = require(`${__hooks}/zar_accounting.js`);
    try {
      return acct.post(e);
    } catch (err) {
      const msg = err && err.message ? String(err.message) : String(err);
      const name = err && err.name ? String(err.name) : typeof err;
      console.log('zar_accounting post error:', name, msg);
      if (
        err instanceof BadRequestError ||
        err instanceof ForbiddenError ||
        err instanceof UnauthorizedError ||
        err instanceof NotFoundError ||
        err instanceof ApiError
      ) {
        throw err;
      }
      // Do not leak internal stack/details to clients outside lab marker.
      throw new BadRequestError('accounting post failed.');
    }
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(2 * 1024 * 1024),
);

routerAdd(
  'GET',
  '/api/zar/accounting/snapshot',
  (e) => {
    const acct = require(`${__hooks}/zar_accounting.js`);
    try {
      return acct.snapshot(e);
    } catch (err) {
      const msg = err && err.message ? String(err.message) : String(err);
      const name = err && err.name ? String(err.name) : typeof err;
      console.log('zar_accounting snapshot error:', name, msg);
      if (
        err instanceof BadRequestError ||
        err instanceof ForbiddenError ||
        err instanceof UnauthorizedError ||
        err instanceof NotFoundError ||
        err instanceof ApiError
      ) {
        throw err;
      }
      throw new BadRequestError('accounting snapshot failed.');
    }
  },
  $apis.requireAuth('users'),
);

// Disposable-lab only. Injects synthetic inconsistency for integrity tests.
// Disabled unless zar_accounting_test_inject.enabled / ZAR_ACCOUNTING_TEST_INJECT.
routerAdd(
  'POST',
  '/api/zar/accounting/test/inject-corruption',
  (e) => {
    const acct = require(`${__hooks}/zar_accounting.js`);
    try {
      return acct.injectCorruption(e);
    } catch (err) {
      const msg = err && err.message ? String(err.message) : String(err);
      const name = err && err.name ? String(err.name) : typeof err;
      console.log('zar_accounting inject-corruption error:', name, msg);
      if (
        err instanceof BadRequestError ||
        err instanceof ForbiddenError ||
        err instanceof UnauthorizedError ||
        err instanceof NotFoundError ||
        err instanceof ApiError
      ) {
        throw err;
      }
      throw new BadRequestError('corruption injection failed.');
    }
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

// Disposable-lab only. Seeds authoritative manufactured catalog + snapshot.
// Requires foundation + ZAR_MANUFACTURED_FINANCIAL_DEV + test-inject lab gate.
// Not production industry authorization (E3 deferred).
routerAdd(
  'POST',
  '/api/zar/accounting/test/manufactured-seed',
  (e) => {
    const acct = require(`${__hooks}/zar_accounting.js`);
    try {
      return acct.seedManufactured(e);
    } catch (err) {
      const msg = err && err.message ? String(err.message) : String(err);
      const name = err && err.name ? String(err.name) : typeof err;
      console.log('zar_accounting manufactured-seed error:', name, msg);
      if (
        err instanceof BadRequestError ||
        err instanceof ForbiddenError ||
        err instanceof UnauthorizedError ||
        err instanceof NotFoundError ||
        err instanceof ApiError
      ) {
        throw err;
      }
      throw new BadRequestError('manufactured seed failed.');
    }
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/accounting/stocktake/observe',
  (e) => {
    const tx15 = require(`${__hooks}/zar_accounting_tx15.js`);
    try {
      return tx15.zarTx15Observe(e);
    } catch (err) {
      const msg = err && err.message ? String(err.message) : String(err);
      const name = err && err.name ? String(err.name) : typeof err;
      console.log('zar_accounting stocktake observe error:', name, msg);
      if (
        err instanceof BadRequestError ||
        err instanceof ForbiddenError ||
        err instanceof UnauthorizedError ||
        err instanceof NotFoundError ||
        err instanceof ApiError
      ) {
        throw err;
      }
      throw new BadRequestError('stocktake observe failed.');
    }
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/accounting/stocktake/adjust',
  (e) => {
    const tx15 = require(`${__hooks}/zar_accounting_tx15.js`);
    try {
      return tx15.zarTx15RejectAdjustment(e);
    } catch (err) {
      if (
        err instanceof BadRequestError ||
        err instanceof ForbiddenError ||
        err instanceof UnauthorizedError ||
        err instanceof NotFoundError ||
        err instanceof ApiError
      ) {
        throw err;
      }
      throw new ForbiddenError('stocktake adjustment rejected.');
    }
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);

function zarAccountingDenyRecordApi(e) {
  throw new ForbiddenError(
    'Accounting collections are hook-only; use /api/zar/accounting/post.',
  );
}

const zarAcctDenied = [
  'zar_accounting_events',
  'zar_accounting_journals',
  'zar_accounting_movements',
  'zar_accounting_receipts',
  'zar_accounting_obligations',
  'zar_accounting_audits',
  'zar_accounting_fulfilments',
  'zar_accounting_accounts',
  'zar_accounting_policies',
  'zar_accounting_cost_basis',
  'zar_manufactured_catalog',
  'zar_manufactured_pricing_snapshots',
  'zar_accounting_stocktake_observations',
];

for (const name of zarAcctDenied) {
  onRecordCreateRequest((e) => zarAccountingDenyRecordApi(e), name);
  onRecordUpdateRequest((e) => zarAccountingDenyRecordApi(e), name);
  onRecordDeleteRequest((e) => zarAccountingDenyRecordApi(e), name);
}
