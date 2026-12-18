import 'zar_asset_identity.dart';

/// E2-C1 / R3 — compatible canonical melted economic keys for **new** writes.
///
/// Matches existing Dart/PB `^\d{3,4}$` + range 1…1000. Does **not** rewrite
/// historical keys or modify E1 financial validators.
abstract final class ZarMeltedCanonicalFineness {
  /// Numeric fineness in `[1, 1000]` → canonical key (`gold:001` … `gold:1000`).
  static String canonicalEconomicKeyFromFineness(int fineness) {
    if (fineness < 1 || fineness > 1000) {
      throw FormatException('عیار خارج از محدوده: $fineness');
    }
    if (fineness == 1000) {
      return 'gold:1000';
    }
    return 'gold:${fineness.toString().padLeft(3, '0')}';
  }

  /// Parse declared fineness string (digits only) → canonical economic key.
  static String canonicalEconomicKeyFromDeclared(String declaredFineness) {
    final f = parseFinenessNumber(declaredFineness);
    return canonicalEconomicKeyFromFineness(f);
  }

  static int parseFinenessNumber(String raw) {
    final t = raw.trim();
    if (!RegExp(r'^\d{1,4}$').hasMatch(t)) {
      throw FormatException('عیار نامعتبر: $raw');
    }
    final v = int.parse(t);
    if (v < 1 || v > 1000) {
      throw FormatException('عیار خارج از محدوده: $raw');
    }
    return v;
  }

  /// Accept only canonical form for **new** C1 melted economic references.
  ///
  /// Rejects aliases such as `gold:0740` (must be `gold:740`) and under-padded
  /// forms such as `gold:75` (must be `gold:075`). Does not mutate [key].
  static ZarAssetIdentity parseNewMeltedEconomicKey(String key) {
    final k = key.trim();
    if (k.isEmpty) {
      throw const FormatException('شناسه دارایی خالی است.');
    }
    if (k.startsWith('mgold:')) {
      throw const FormatException(
        'هویت طلای ساخته‌شده برای محمولهٔ آب‌شده مجاز نیست.',
      );
    }
    if (!k.startsWith('gold:')) {
      throw FormatException('شناسه اقتصادی آب‌شده نامعتبر است: $key');
    }
    final suffix = k.substring('gold:'.length);
    if (suffix == 'unknown') {
      throw const FormatException('عیار نامشخص برای ثبت محموله رد شد.');
    }
    if (!RegExp(r'^\d{3,4}$').hasMatch(suffix)) {
      throw FormatException('پسوند عیار نامعتبر است: $key');
    }
    final n = int.parse(suffix);
    if (n < 1 || n > 1000) {
      throw FormatException('عیار خارج از محدوده: $key');
    }
    final canonical = canonicalEconomicKeyFromFineness(n);
    if (k != canonical) {
      throw FormatException(
        'مرجع اقتصادی غیرکانونیکال برای ثبت جدید رد شد ($key؛ انتظار $canonical).',
      );
    }
    // Preserve byte-stable key string via existing parser (same as canonical).
    return ZarAssetIdentity.parse(canonical);
  }

  /// Declared fineness string stored on the lot (3–4 digit compatible form).
  static String canonicalDeclaredFinenessString(int fineness) {
    if (fineness < 1 || fineness > 1000) {
      throw FormatException('عیار خارج از محدوده: $fineness');
    }
    if (fineness == 1000) return '1000';
    return fineness.toString().padLeft(3, '0');
  }
}
