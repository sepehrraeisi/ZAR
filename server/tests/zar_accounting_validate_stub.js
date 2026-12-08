/// Experimental P1 accounting validation helpers (NOT wired into production routes).
/// Shared rules: balanced journals, positive toman integers, workspace isolation.
/// Authoritative posting route will call these once feature-flagged.

function zarAccountingIsObject(v) {
  return v !== null && typeof v === 'object' && !Array.isArray(v);
}

function zarAccountingRequirePositiveToman(raw, field) {
  if (typeof raw !== 'number' || !Number.isSafeInteger(raw) || raw <= 0) {
    throw new BadRequestError(field + ' must be a positive safe integer toman.');
  }
  return raw;
}

function zarAccountingAssertBalancedLines(lines, field) {
  if (!Array.isArray(lines) || lines.length < 2) {
    throw new BadRequestError(field + ' requires at least two lines.');
  }
  let debit = 0;
  let credit = 0;
  for (const line of lines) {
    if (!zarAccountingIsObject(line)) {
      throw new BadRequestError(field + ' line is invalid.');
    }
    const d = line.debitToman | 0;
    const c = line.creditToman | 0;
    if (d < 0 || c < 0 || (d > 0 && c > 0) || (d === 0 && c === 0)) {
      throw new BadRequestError(field + ' line amounts are invalid.');
    }
    debit += d;
    credit += c;
  }
  if (debit !== credit) {
    throw new BadRequestError(field + ' journal is unbalanced.');
  }
}

// Exported for future route wiring only — no router.register in P1.
globalThis.zarAccountingValidate = {
  requirePositiveToman: zarAccountingRequirePositiveToman,
  assertBalancedLines: zarAccountingAssertBalancedLines,
};
