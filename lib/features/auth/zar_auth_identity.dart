/// Phone / email identity helpers for cloud signup and login.
/// Phone OTP lives in `/api/zar/auth/otp/*` (Melipayamak); email uses password.
library;

const zarPhoneIdentityDomain = 'phone.zar.local';

/// Digits-only phone; Iranian locals (09…) become 98… without a leading +.
String zarNormalizePhoneDigits(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('98') && digits.length >= 12) {
    return digits;
  }
  if (digits.startsWith('0') && digits.length >= 11) {
    return '98${digits.substring(1)}';
  }
  if (digits.length == 10 && digits.startsWith('9')) {
    return '98$digits';
  }
  return digits;
}

bool zarLooksLikeEmail(String raw) {
  final value = raw.trim();
  return value.contains('@') && value.contains('.');
}

bool zarLooksLikePhoneIdentity(String raw) {
  if (zarLooksLikeEmail(raw)) return false;
  final digits = zarNormalizePhoneDigits(raw);
  return digits.length >= 10;
}

/// PocketBase auth email for a phone-only account.
String zarPhoneAuthEmail(String phoneDigits) {
  final digits = zarNormalizePhoneDigits(phoneDigits);
  return 'p$digits@$zarPhoneIdentityDomain';
}

bool zarIsSyntheticPhoneEmail(String? email) {
  final value = (email ?? '').trim().toLowerCase();
  return value.endsWith('@$zarPhoneIdentityDomain');
}

String zarMaskEmail(String email) {
  final trimmed = email.trim();
  final at = trimmed.indexOf('@');
  if (at <= 0) return '***';
  final local = trimmed.substring(0, at);
  final domain = trimmed.substring(at + 1);
  if (local.length <= 2) {
    return '${local[0]}***@$domain';
  }
  return '${local.substring(0, 3)}***@$domain';
}

String zarMaskPhone(String phone) {
  final digits = zarNormalizePhoneDigits(phone);
  if (digits.length < 4) return '****';
  final tail = digits.substring(digits.length - 4);
  return '******$tail';
}

/// Resolves the PocketBase auth identity from a typed email or phone.
({String identity, String? phone, bool usedPhone}) zarResolveAuthIdentity(
  String raw,
) {
  final trimmed = raw.trim();
  if (zarLooksLikePhoneIdentity(trimmed)) {
    final phone = zarNormalizePhoneDigits(trimmed);
    return (
      identity: zarPhoneAuthEmail(phone),
      phone: phone,
      usedPhone: true,
    );
  }
  return (identity: trimmed.toLowerCase(), phone: null, usedPhone: false);
}
