#!/usr/bin/env node
/**
 * Isolated self-test for zar_accounting_validate_stub.js (P1).
 * Does not start PocketBase. Run: node server/tests/zar_accounting_validate_stub_selftest.js
 */

globalThis.BadRequestError = class BadRequestError extends Error {
  constructor(message) {
    super(message);
    this.name = 'BadRequestError';
  }
};

require('./zar_accounting_validate_stub.js');

const v = globalThis.zarAccountingValidate;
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

v.assertBalancedLines(
  [
    { debitToman: 1000, creditToman: 0 },
    { debitToman: 0, creditToman: 1000 },
  ],
  'opening',
);
assert(true, 'balanced journal accepted');

expectThrow(
  () =>
    v.assertBalancedLines(
      [
        { debitToman: 100, creditToman: 0 },
        { debitToman: 0, creditToman: 90 },
      ],
      'unbalanced',
    ),
  'unbalanced journal rejected',
);

assert(v.requirePositiveToman(40, 'amount') === 40, 'positive toman accepted');
expectThrow(() => v.requirePositiveToman(0, 'amount'), 'zero toman rejected');
expectThrow(() => v.requirePositiveToman(-1, 'amount'), 'negative toman rejected');

if (failed > 0) {
  console.error('Self-test failures:', failed);
  process.exit(1);
}
console.log('All stub self-tests passed.');
process.exit(0);
