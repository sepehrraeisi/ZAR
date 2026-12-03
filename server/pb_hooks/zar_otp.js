/// Phone OTP request/verify (Melipayamak pattern SMS). Secrets via env only.

const ZAR_OTP_PHONE_DOMAIN = 'phone.zar.local';
const ZAR_OTP_TTL_MS = 5 * 60 * 1000;
const ZAR_OTP_MAX_ATTEMPTS = 5;
const ZAR_OTP_RESEND_MS = 45 * 1000;
const ZAR_OTP_IP_WINDOW_MS = 60 * 1000;
const ZAR_OTP_IP_MAX = 8;
const ZAR_OTP_STUB_CODE = '4242';
const ZAR_OTP_CODE_LEN = 4;

const zarOtpIpRecent = {};

function zarOtpIsObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function zarOtpNormalizePhone(raw) {
  if (typeof raw !== 'string') return '';
  let digits = raw.replace(/[^\d]/g, '');
  if (!digits) return '';
  if (digits.indexOf('98') === 0 && digits.length >= 12) {
    return digits;
  }
  if (digits.indexOf('0') === 0 && digits.length >= 11) {
    return '98' + digits.substring(1);
  }
  if (digits.length === 10 && digits.indexOf('9') === 0) {
    return '98' + digits;
  }
  return digits;
}

function zarOtpLocalPhone(phone98) {
  if (phone98.indexOf('98') === 0 && phone98.length >= 12) {
    return '0' + phone98.substring(2);
  }
  return phone98;
}

function zarOtpMaskPhone(phone98) {
  if (phone98.length < 4) return '****';
  return '******' + phone98.substring(phone98.length - 4);
}

function zarOtpSyntheticEmail(phone98) {
  return 'p' + phone98 + '@' + ZAR_OTP_PHONE_DOMAIN;
}

function zarOtpHashCode(code) {
  return $security.sha256(String(code));
}

function zarOtpRandomCode() {
  // 6-digit numeric from hex sample (PocketBase security helpers).
  const hex = $security.randomString(16);
  let out = '';
  for (let i = 0; i < hex.length && out.length < ZAR_OTP_CODE_LEN; i++) {
    const c = hex.charCodeAt(i);
    out += String(c % 10);
  }
  while (out.length < ZAR_OTP_CODE_LEN) {
    out += '0';
  }
  return out;
}

function zarOtpEnv(name) {
  try {
    const value = $os.getenv(name);
    return typeof value === 'string' ? value : '';
  } catch (err) {
    return '';
  }
}

function zarOtpClientIp(e) {
  const headers = e.requestInfo().headers || {};
  return headers['x-zar-client-ip'] || e.realIP || 'unknown';
}

function zarOtpRateLimitIp(ip) {
  const now = Date.now();
  const bucket = zarOtpIpRecent[ip] || [];
  const fresh = [];
  for (let i = 0; i < bucket.length; i++) {
    if (now - bucket[i] < ZAR_OTP_IP_WINDOW_MS) {
      fresh.push(bucket[i]);
    }
  }
  if (fresh.length >= ZAR_OTP_IP_MAX) {
    throw new ApiError(429, 'Too many OTP requests. Try again shortly.');
  }
  fresh.push(now);
  zarOtpIpRecent[ip] = fresh;
}

function zarOtpStubEnabled() {
  const raw = zarOtpEnv('ZAR_OTP_STUB');
  return raw === '1' || raw === 'true' || raw === 'TRUE';
}

function zarOtpSendSms(phone98, code) {
  if (zarOtpStubEnabled()) {
    console.log('zar_otp stub send to ' + zarOtpMaskPhone(phone98));
    return true;
  }
  const username = zarOtpEnv('ZAR_MELIPAYAMAK_USERNAME');
  const apiKey = zarOtpEnv('ZAR_MELIPAYAMAK_API_KEY');
  const bodyId = zarOtpEnv('ZAR_MELIPAYAMAK_BODY_ID');
  if (!username || !apiKey || !bodyId) {
    throw new ApiError(503, 'SMS gateway is not configured.');
  }
  const toLocal = zarOtpLocalPhone(phone98);
  const form =
    'username=' +
    encodeURIComponent(username) +
    '&password=' +
    encodeURIComponent(apiKey) +
    '&text=' +
    encodeURIComponent(String(code)) +
    '&to=' +
    encodeURIComponent(toLocal) +
    '&bodyId=' +
    encodeURIComponent(String(bodyId));
  let res;
  try {
    res = $http.send({
      url: 'https://rest.payamak-panel.com/api/SendSMS/BaseServiceNumber',
      method: 'POST',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        Accept: 'application/json',
      },
      body: form,
      timeout: 20,
    });
  } catch (err) {
    console.log('zar_otp melipayamak transport failed');
    throw new ApiError(502, 'SMS send failed.');
  }
  let rawBody = '';
  try {
    if (typeof res.body === 'string') {
      rawBody = res.body;
    } else if (res.body && typeof res.body.bytes === 'function') {
      // PocketBase may expose body as { bytes(): number[] }.
      const bytes = res.body.bytes();
      const chars = [];
      for (let i = 0; i < bytes.length; i++) {
        chars.push(String.fromCharCode(bytes[i]));
      }
      rawBody = chars.join('');
    } else if (Array.isArray(res.body)) {
      const chars = [];
      for (let i = 0; i < res.body.length; i++) {
        chars.push(String.fromCharCode(res.body[i]));
      }
      rawBody = chars.join('');
    } else if (res.body != null) {
      rawBody = String(res.body);
    }
  } catch (err) {
    rawBody = '';
  }
  let parsed = null;
  try {
    parsed = JSON.parse(rawBody || '{}');
  } catch (err) {
    parsed = null;
  }
  const retStatus =
    parsed && parsed.RetStatus !== undefined && parsed.RetStatus !== null
      ? parsed.RetStatus
      : null;
  const valueText =
    parsed && parsed.Value !== undefined && parsed.Value !== null
      ? String(parsed.Value)
      : '';
  const ret = retStatus === 1 || retStatus === '1';
  // Melipayamak success: RetStatus=1 and Value is a long recId (>15 digits).
  // Error codes are commonly returned in Value (e.g. "-111", "18").
  const valueLooksLikeRecId = /^\d{15,}$/.test(valueText);
  if (!(ret && valueLooksLikeRecId)) {
    const detail =
      parsed && parsed.StrRetStatus ? String(parsed.StrRetStatus) : '';
    const preview = rawBody.replace(/\s+/g, ' ').substring(0, 120);
    console.log(
      'zar_otp melipayamak rejected send ret=' +
        (retStatus === null ? 'unknown' : String(retStatus)) +
        (detail ? ' str=' + detail : '') +
        (valueText ? ' value=' + valueText : '') +
        ' http=' +
        String(res.statusCode || 0) +
        (preview ? ' body=' + preview : ''),
    );
    throw new ApiError(502, 'SMS send failed.');
  }
  return true;
}

function zarOtpFindActiveChallenge(app, phone98) {
  const rows = app.findRecordsByFilter(
    'zar_otp_challenges',
    'phone = {:phone}',
    '-created',
    10,
    0,
    { phone: phone98 },
  );
  const active = [];
  for (let i = 0; i < rows.length; i++) {
    // Unset date fields may surface as empty string or zero-ish DateTime.
    const consumedStr = rows[i].getString('consumedAt');
    if (!consumedStr || consumedStr.indexOf('0001-01-01') === 0) {
      active.push(rows[i]);
    }
  }
  return active;
}

function zarOtpRequest(e) {
  const body = e.requestInfo().body;
  if (!zarOtpIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const phone98 = zarOtpNormalizePhone(
    body.phone === undefined || body.phone === null ? '' : String(body.phone),
  );
  if (phone98.length < 12 || phone98.indexOf('98') !== 0) {
    throw new BadRequestError('Enter a full Iranian mobile number.');
  }

  const ip = zarOtpClientIp(e);
  zarOtpRateLimitIp(ip);

  const existing = zarOtpFindActiveChallenge(e.app, phone98);
  const now = Date.now();
  for (let i = 0; i < existing.length; i++) {
    const row = existing[i];
    // Infer request time from expiresAt - TTL.
    const expiresStr = row.getString('expiresAt');
    const expiresMs = Date.parse(expiresStr);
    if (Number.isFinite(expiresMs)) {
      const createdMs = expiresMs - ZAR_OTP_TTL_MS;
      if (now - createdMs < ZAR_OTP_RESEND_MS) {
        throw new ApiError(429, 'Wait before requesting another code.');
      }
    }
  }

  const code = zarOtpStubEnabled() ? ZAR_OTP_STUB_CODE : zarOtpRandomCode();
  const codeHash = zarOtpHashCode(code);
  const expires = new Date(now + ZAR_OTP_TTL_MS);

  zarOtpSendSms(phone98, code);

  const collection = e.app.findCollectionByNameOrId('zar_otp_challenges');
  const record = new Record(collection);
  record.set('phone', phone98);
  record.set('codeHash', codeHash);
  record.set('expiresAt', expires.toISOString());
  // Leave attempts unset (treated as 0); PB rejects numeric 0 as "blank" when required.
  record.set('requestIp', String(ip).slice(0, 64));
  e.app.save(record);

  return e.json(200, {
    ok: true,
    maskedPhone: zarOtpMaskPhone(phone98),
    expiresInSec: Math.floor(ZAR_OTP_TTL_MS / 1000),
    stub: zarOtpStubEnabled(),
  });
}

function zarOtpFindUserByPhone(app, phone98) {
  let matches = app.findRecordsByFilter(
    'users',
    'phone = {:phone}',
    'id',
    2,
    0,
    { phone: phone98 },
  );
  if (matches.length === 0) {
    const local = zarOtpLocalPhone(phone98);
    matches = app.findRecordsByFilter(
      'users',
      'phone = {:phone}',
      'id',
      2,
      0,
      { phone: local },
    );
  }
  if (matches.length === 0) {
    const email = zarOtpSyntheticEmail(phone98);
    matches = app.findRecordsByFilter(
      'users',
      'email = {:email}',
      'id',
      2,
      0,
      { email: email },
    );
  }
  if (matches.length > 1) {
    throw new BadRequestError('Phone is ambiguous.');
  }
  return matches.length === 1 ? matches[0] : null;
}

function zarOtpCreatePhoneUser(app, phone98, displayName) {
  const users = app.findCollectionByNameOrId('users');
  const record = new Record(users);
  const password = $security.randomString(32) + 'Aa1!';
  record.set('email', zarOtpSyntheticEmail(phone98));
  record.set('password', password);
  record.set('passwordConfirm', password);
  record.set('phone', phone98);
  if (typeof displayName === 'string' && displayName.trim()) {
    record.set('displayName', displayName.trim().slice(0, 80));
  }
  app.save(record);
  return record;
}

function zarOtpVerify(e) {
  const body = e.requestInfo().body;
  if (!zarOtpIsObject(body)) {
    throw new BadRequestError('Request body is required.');
  }
  const phone98 = zarOtpNormalizePhone(
    body.phone === undefined || body.phone === null ? '' : String(body.phone),
  );
  if (phone98.length < 12 || phone98.indexOf('98') !== 0) {
    throw new BadRequestError('Enter a full Iranian mobile number.');
  }
  const codeRaw =
    body.code === undefined || body.code === null ? '' : String(body.code).trim();
  if (!/^\d{4,8}$/.test(codeRaw)) {
    throw new BadRequestError('OTP code is invalid.');
  }
  const displayName =
    body.displayName === undefined || body.displayName === null
      ? ''
      : String(body.displayName);

  const rows = zarOtpFindActiveChallenge(e.app, phone98);
  if (rows.length === 0) {
    throw new BadRequestError('No active code. Request a new one.');
  }
  const challenge = rows[0];
  const expiresAt = challenge.getDateTime('expiresAt');
  const expiresMs = expiresAt && expiresAt.unixMilli
    ? expiresAt.unixMilli()
    : Date.parse(String(challenge.get('expiresAt')));
  if (!Number.isFinite(expiresMs) || Date.now() > expiresMs) {
    throw new BadRequestError('Code expired. Request a new one.');
  }
  const attempts = Number(challenge.get('attempts') || 0);
  if (attempts >= ZAR_OTP_MAX_ATTEMPTS) {
    throw new ApiError(429, 'Too many attempts. Request a new code.');
  }

  const expected = challenge.getString('codeHash');
  const actual = zarOtpHashCode(codeRaw);
  if (expected !== actual) {
    challenge.set('attempts', attempts + 1);
    e.app.save(challenge);
    throw new BadRequestError('Code is incorrect.');
  }

  challenge.set('consumedAt', new Date().toISOString());
  e.app.save(challenge);

  let user = zarOtpFindUserByPhone(e.app, phone98);
  if (!user) {
    user = zarOtpCreatePhoneUser(e.app, phone98, displayName);
  } else if (displayName.trim() && !user.getString('displayName')) {
    user.set('displayName', displayName.trim().slice(0, 80));
    if (!user.getString('phone')) {
      user.set('phone', phone98);
    }
    e.app.save(user);
  } else if (!user.getString('phone')) {
    user.set('phone', phone98);
    e.app.save(user);
  }

  return $apis.recordAuthResponse(e, user);
}

module.exports = {
  request: zarOtpRequest,
  verify: zarOtpVerify,
};
