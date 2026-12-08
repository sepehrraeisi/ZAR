#!/usr/bin/env node
/**
 * Isolated P2.1 self-test for zar_accounting.js (no PocketBase process).
 * Run: node server/tests/zar_accounting_p2_selftest.js
 */

globalThis.BadRequestError = class BadRequestError extends Error {
  constructor(message) {
    super(message);
    this.name = 'BadRequestError';
  }
};

const nodeCrypto = require('crypto');
globalThis.__zarNodeSha256 = (text) =>
  nodeCrypto.createHash('sha256').update(String(text), 'utf8').digest('hex');
globalThis.$security = {
  sha256: globalThis.__zarNodeSha256,
  randomStringWithAlphabet: (n, alphabet) => {
    let out = '';
    for (let i = 0; i < n; i++) {
      out += alphabet[Math.floor(Math.random() * alphabet.length)];
    }
    return out;
  },
};

const path = require('path');
const acct = require(path.join(__dirname, '..', 'pb_hooks', 'zar_accounting.js'));

let failed = 0;
function assert(cond, msg) {
  if (!cond) {
    console.error('FAIL:', msg);
    failed += 1;
  } else {
    console.log('PASS:', msg);
  }
}

function expectThrow(fn, msg) {
  try {
    fn();
    console.error('FAIL (no throw):', msg);
    failed += 1;
  } catch (e) {
    console.log('PASS:', msg, '(' + e.message + ')');
  }
}

const envelope = {
  schemaVersion: 'acct-cmd-v1',
  workspaceId: 'ws-parity',
  economicType: 'opening',
  effectiveAt: '2026-06-01T12:00:00.000Z',
  payload: { amountToman: 1000, cashboxId: 'cashbox-a' },
};
const fp1 = acct.zarAccountingFingerprint(envelope);
const fp2 = acct.zarAccountingFingerprint({
  schemaVersion: 'acct-cmd-v1',
  workspaceId: 'ws-parity',
  economicType: 'opening',
  effectiveAt: '2026-06-01T12:00:00.000Z',
  payload: { cashboxId: 'cashbox-a', amountToman: 1000 },
});
assert(fp1 === fp2, 'canonical fingerprint ignores key order');

const fpFa = acct.zarAccountingFingerprint({
  schemaVersion: 'acct-cmd-v1',
  workspaceId: 'ws-parity',
  economicType: 'opening',
  effectiveAt: '2026-06-01T12:00:00.000Z',
  payload: { amountToman: 1000, cashboxId: 'cashbox-a', memo: 'افتتاحیه' },
});
assert(fpFa.length === 64, 'unicode memo fingerprints');

const fakeApp = {
  findRecordsByFilter: () => [],
};
const opening = acct.zarAccountingBuildEffects(fakeApp, 'ws', 'opening', {
  amountToman: 1000,
  cashboxId: 'cashbox-a',
});
acct.zarAccountingAssertBalanced(opening.journals[0].lines);
assert(
  String(opening.journals[0].lines[0].debitToman) === '1000',
  'opening debit 1000',
);

const trade = acct.zarAccountingBuildEffects(fakeApp, 'ws', 'tradeAgreement', {
  personId: 'p1',
  goldGrams: '100',
  fineness: '750',
  amountToman: 1000,
});
assert(trade.journals.length === 0, 'unfulfilled trade has zero journals');

expectThrow(
  () =>
    acct.zarAccountingAssertBalanced([
      { debitToman: 10, creditToman: 0 },
      { debitToman: 0, creditToman: 9 },
    ]),
  'unbalanced rejected',
);

const fs = require('fs');
const fixturePath = path.join(
  __dirname,
  '..',
  '..',
  'test',
  'fixtures',
  'accounting_fingerprint_fixtures.json',
);
const fixtures = JSON.parse(fs.readFileSync(fixturePath, 'utf8'));
if (fixtures.crossRuntime) {
  const got = acct.zarAccountingFingerprint(fixtures.crossRuntime.envelope);
  assert(
    got === fixtures.crossRuntime.sha256,
    'crossRuntime sha256 matches fixture (' + got + ')',
  );
}
for (const c of fixtures.cases) {
  const fa = acct.zarAccountingFingerprint(c.a);
  const fb = acct.zarAccountingFingerprint(c.b);
  if (c.expectEqual) {
    assert(fa === fb, 'fixture ' + c.id + ' equal');
  } else {
    assert(fa !== fb, 'fixture ' + c.id + ' differs');
  }
}

const math = require(path.join(__dirname, '..', 'pb_hooks', 'zar_accounting_math.js'));
assert(
  math.zarAcctNormalizeIntString('1000000000000000', 'n') === '1000000000000000',
  'string 1e15 accepted',
);
assert(
  math.zarAcctNormalizeIntString('9007199254740991', 'n') === '9007199254740991',
  'MAX_SAFE string accepted',
);
assert(
  math.zarAcctAddIntString('999999999999999', '1') === '1000000000000000',
  'add beyond 15 digits via string math',
);
assert(
  math.zarAcctNormalizeIntString(1000, 'n') === '1000',
  'safe Number accepted',
);
expectThrow(
  () => math.zarAcctNormalizeIntString(9007199254740992, 'n'),
  'unsafe Number rejected',
);
expectThrow(
  () => math.zarAcctNormalizeIntString(1.5, 'n'),
  'non-integer Number rejected',
);
expectThrow(
  () =>
    acct.zarAccountingBuildEffects(fakeApp, 'ws', 'tradeAgreement', {
      personId: 'p1',
      goldGrams: '-1',
      fineness: '750',
      amountToman: 1000,
    }),
  'negative goldGrams rejected',
);
expectThrow(
  () =>
    acct.zarAccountingBuildEffects(fakeApp, 'ws', 'tradeAgreement', {
      personId: 'p1',
      goldGrams: '10',
      fineness: '123',
      amountToman: 1000,
    }),
  'invalid fineness rejected',
);

// Period fail-closed helpers
const periodAppEmpty = { findRecordsByFilter: () => [] };
expectThrow(
  () => acct.zarAccountingAssertPeriodOpen(periodAppEmpty, 'ws', '2026-06-01T12:00:00.000Z'),
  'missing period rejected',
);

if (failed > 0) {
  console.error('Self-test failures:', failed);
  process.exit(1);
}
console.log('All P2/P3-A accounting stub/self tests passed.');
process.exit(0);
