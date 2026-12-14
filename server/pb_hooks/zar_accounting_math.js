/// Exact non-negative integer arithmetic via decimal digit strings.
/// Avoids JS Number aggregate precision loss in PocketBase JSVM.
///
/// Policy (aligned with Dart):
/// - Number inputs: must be non-negative Number.isSafeInteger (exact in IEEE).
/// - String inputs: exact digit-string arithmetic; do NOT reject at MAX_SAFE_INTEGER.
/// - Product max digits (serialization contract): 38 decimal digits (no silent truncate).

var ZAR_ACCT_MAX_INT_DIGITS = 38;

function zarAcctNormalizeIntString(raw, field) {
  if (typeof raw === 'number') {
    if (!Number.isSafeInteger(raw) || raw < 0) {
      throw new BadRequestError(field + ' must be a non-negative safe integer.');
    }
    return String(raw);
  }
  if (typeof raw === 'bigint') {
    if (raw < 0n) {
      throw new BadRequestError(field + ' must be a non-negative integer.');
    }
    raw = raw.toString();
  }
  if (typeof raw !== 'string' || !/^(0|[1-9]\d*)$/.test(raw)) {
    throw new BadRequestError(field + ' must be a non-negative integer string.');
  }
  var normalized = raw.replace(/^0+(?=\d)/, '') || '0';
  if (normalized.length > ZAR_ACCT_MAX_INT_DIGITS) {
    throw new BadRequestError(
      field + ' exceeds product exact integer digit limit (' + ZAR_ACCT_MAX_INT_DIGITS + ').',
    );
  }
  return normalized;
}

function zarAcctRequirePositiveIntString(raw, field) {
  const s = zarAcctNormalizeIntString(raw, field);
  if (s === '0') {
    throw new BadRequestError(field + ' must be a positive integer toman string.');
  }
  return s;
}

function zarAcctCmpIntString(a, b) {
  const aa = a.replace(/^0+(?=\d)/, '') || '0';
  const bb = b.replace(/^0+(?=\d)/, '') || '0';
  if (aa.length !== bb.length) return aa.length < bb.length ? -1 : 1;
  if (aa === bb) return 0;
  return aa < bb ? -1 : 1;
}

function zarAcctAddIntString(a, b) {
  let i = a.length - 1;
  let j = b.length - 1;
  let carry = 0;
  const out = [];
  while (i >= 0 || j >= 0 || carry) {
    const da = i >= 0 ? a.charCodeAt(i--) - 48 : 0;
    const db = j >= 0 ? b.charCodeAt(j--) - 48 : 0;
    const sum = da + db + carry;
    out.push(String(sum % 10));
    carry = (sum / 10) | 0;
  }
  const s = out.reverse().join('').replace(/^0+(?=\d)/, '') || '0';
  if (s.length > ZAR_ACCT_MAX_INT_DIGITS) {
    throw new BadRequestError(
      'aggregate exceeds product exact integer digit limit (' +
        ZAR_ACCT_MAX_INT_DIGITS +
        ').',
    );
  }
  return s;
}

function zarAcctSubIntString(a, b) {
  if (zarAcctCmpIntString(a, b) < 0) {
    throw new BadRequestError('integer subtraction would go negative.');
  }
  let i = a.length - 1;
  let j = b.length - 1;
  let borrow = 0;
  const out = [];
  while (i >= 0) {
    let da = a.charCodeAt(i--) - 48 - borrow;
    const db = j >= 0 ? b.charCodeAt(j--) - 48 : 0;
    if (da < db) {
      da += 10;
      borrow = 1;
    } else {
      borrow = 0;
    }
    out.push(String(da - db));
  }
  return out.reverse().join('').replace(/^0+(?=\d)/, '') || '0';
}

function zarAcctRequirePositiveDecimal(raw, field) {
  const s = String(raw == null ? '' : raw).trim();
  if (!/^(0|[1-9]\d*)(\.\d+)?$/.test(s) || s === '0' || /^0(\.0+)?$/.test(s)) {
    throw new BadRequestError(field + ' must be a positive decimal string.');
  }
  return s;
}

function zarAcctIsZeroDecimal(raw) {
  const s = String(raw == null ? '0' : raw).trim();
  return s === '0' || s === '0.0' || /^0(\.0+)?$/.test(s);
}

/// Convert two decimal strings to common-scale BigInt unscaled values.
function zarAcctDecimalPairUnscaled(a, b) {
  const sa = String(a || '0');
  const sb = String(b || '0');
  const aParts = sa.split('.');
  const bParts = sb.split('.');
  const aScale = aParts[1] ? aParts[1].length : 0;
  const bScale = bParts[1] ? bParts[1].length : 0;
  const scale = aScale > bScale ? aScale : bScale;
  const toU = (parts, sc) => {
    const frac = parts[1] || '';
    return (
      (parts[0] + frac + '0'.repeat(scale - sc)).replace(/^0+(?=\d)/, '') || '0'
    );
  };
  return {
    scale: scale,
    aU: BigInt(toU(aParts, aScale)),
    bU: BigInt(toU(bParts, bScale)),
  };
}

function zarAcctFormatUnscaled(unscaled, scale) {
  if (typeof unscaled !== 'bigint') unscaled = BigInt(unscaled);
  if (unscaled < 0n) {
    throw new BadRequestError('decimal result would be negative.');
  }
  if (scale <= 0) return unscaled.toString();
  let s = unscaled.toString();
  while (s.length <= scale) s = '0' + s;
  const whole = s.slice(0, s.length - scale).replace(/^0+(?=\d)/, '') || '0';
  const frac = s.slice(s.length - scale).replace(/0+$/, '');
  return frac ? whole + '.' + frac : whole;
}

function zarAcctAddDecimal(a, b) {
  const pair = zarAcctDecimalPairUnscaled(a, b);
  return zarAcctFormatUnscaled(pair.aU + pair.bU, pair.scale);
}

/// Exact product of two non-negative decimal strings. No binary float.
function zarAcctMulDecimal(a, b) {
  const sa = String(a == null ? '' : a).trim();
  const sb = String(b == null ? '' : b).trim();
  if (!/^(0|[1-9]\d*)(\.\d+)?$/.test(sa) || !/^(0|[1-9]\d*)(\.\d+)?$/.test(sb)) {
    throw new BadRequestError('decimal multiply invalid.');
  }
  const aParts = sa.split('.');
  const bParts = sb.split('.');
  const aScale = aParts[1] ? aParts[1].length : 0;
  const bScale = bParts[1] ? bParts[1].length : 0;
  const ai = BigInt(aParts[0] + (aParts[1] || ''));
  const bi = BigInt(bParts[0] + (bParts[1] || ''));
  return zarAcctFormatUnscaled(ai * bi, aScale + bScale);
}

function zarAcctSubDecimal(a, b) {
  const pair = zarAcctDecimalPairUnscaled(a, b);
  if (pair.aU < pair.bU) {
    throw new BadRequestError('decimal subtraction would go negative.');
  }
  return zarAcctFormatUnscaled(pair.aU - pair.bU, pair.scale);
}

function zarAcctCmpDecimal(a, b) {
  const pair = zarAcctDecimalPairUnscaled(a, b);
  if (pair.aU === pair.bU) return 0;
  return pair.aU < pair.bU ? -1 : 1;
}

/// Floor(totalMoney * portion / total) with residual on final portion.
function zarAcctProportionalConsideration(
  totalQty,
  portionQty,
  totalMoney,
  alreadyAllocated,
  remainingQtyAfter,
) {
  const total = String(totalQty || '');
  const portion = String(portionQty || '');
  const money = zarAcctNormalizeIntString(totalMoney, 'totalConsideration');
  const allocated = zarAcctNormalizeIntString(
    alreadyAllocated == null ? '0' : alreadyAllocated,
    'alreadyAllocated',
  );
  if (!/^(0|[1-9]\d*)(\.\d+)?$/.test(total) || total === '0') {
    throw new BadRequestError('totalQuantity invalid.');
  }
  if (!/^(0|[1-9]\d*)(\.\d+)?$/.test(portion) || portion === '0') {
    throw new BadRequestError('portionQuantity invalid.');
  }
  if (zarAcctCmpIntString(allocated, money) > 0) {
    throw new BadRequestError('alreadyAllocated exceeds total.');
  }
  const remainingMoney = zarAcctSubIntString(money, allocated);
  const remAfter = String(remainingQtyAfter == null ? '1' : remainingQtyAfter);
  if (zarAcctIsZeroDecimal(remAfter)) {
    return remainingMoney;
  }
  const pair = zarAcctDecimalPairUnscaled(total, portion);
  if (pair.aU === 0n) {
    throw new BadRequestError('totalQuantity invalid.');
  }
  const floor = ((BigInt(money) * pair.bU) / pair.aU).toString();
  if (zarAcctCmpIntString(floor, remainingMoney) > 0) {
    return remainingMoney;
  }
  return floor;
}

/// Exact MWA COGS: floor(carrying * sold / remaining); residual on final exit.
function zarAcctAllocateCogs(remainingQty, soldQty, carryingCostToman) {
  const rem = zarAcctRequirePositiveDecimal(remainingQty, 'remainingQuantity');
  const sold = zarAcctRequirePositiveDecimal(soldQty, 'soldQuantity');
  const carrying = zarAcctNormalizeIntString(carryingCostToman, 'carryingCost');
  const next = zarAcctSubDecimal(rem, sold);
  if (zarAcctIsZeroDecimal(next)) {
    return { cogs: carrying, remainingQuantity: '0', carryingCostToman: '0' };
  }
  const pair = zarAcctDecimalPairUnscaled(rem, sold);
  if (pair.aU === 0n) {
    throw new BadRequestError('remainingQuantity invalid for COGS.');
  }
  const cogs = ((BigInt(carrying) * pair.bU) / pair.aU).toString();
  const nextCost = zarAcctSubIntString(carrying, cogs);
  return {
    cogs: cogs,
    remainingQuantity: next,
    carryingCostToman: nextCost,
  };
}

module.exports = {
  zarAcctNormalizeIntString,
  zarAcctRequirePositiveIntString,
  zarAcctCmpIntString,
  zarAcctAddIntString,
  zarAcctSubIntString,
  zarAcctProportionalConsideration,
  zarAcctRequirePositiveDecimal,
  zarAcctIsZeroDecimal,
  zarAcctAddDecimal,
  zarAcctMulDecimal,
  zarAcctSubDecimal,
  zarAcctCmpDecimal,
  zarAcctAllocateCogs,
  ZAR_ACCT_MAX_INT_DIGITS: ZAR_ACCT_MAX_INT_DIGITS,
};
