import '../../domain/accounting/zar_accounting_feature_flags.dart';
import '../../domain/accounting/zar_accounting_types.dart';

/// Who may supply financial truth for a given shell / query call.
///
/// Production default remains [legacy] (`foundationEnabled=false`).
/// When foundation is enabled but the canonical repository is not ready,
/// authority is [unavailable] — never a silent legacy substitute.
enum ZarFinancialAuthorityKind {
  /// Live financial writers/readers are legacy projectors/store.
  legacy,

  /// Canonical Accounting Core is ready and is the financial authority.
  canonical,

  /// Foundation mode is on but canonical data cannot be served.
  unavailable,
}

/// Resolves financial authority from flags + repository readiness.
///
/// Does not flip production defaults; callers pass observed flag/repo state.
abstract final class ZarFinancialAuthority {
  static ZarFinancialAuthorityKind resolve({
    required bool foundationEnabled,
    required bool canonicalReady,
  }) {
    if (!foundationEnabled) return ZarFinancialAuthorityKind.legacy;
    if (canonicalReady) return ZarFinancialAuthorityKind.canonical;
    return ZarFinancialAuthorityKind.unavailable;
  }

  /// Convenience using [ZarAccountingFeatureFlags] + optional readiness.
  static ZarFinancialAuthorityKind fromFlags({required bool canonicalReady}) =>
      resolve(
        foundationEnabled: ZarAccountingFeatureFlags.foundationEnabled,
        canonicalReady: canonicalReady,
      );

  static String reasonFa(ZarFinancialAuthorityKind kind) => switch (kind) {
        ZarFinancialAuthorityKind.legacy =>
          'منبع مالی عملیاتی (legacy) فعال است.',
        ZarFinancialAuthorityKind.canonical =>
          'Accounting Core منبع مالی است.',
        ZarFinancialAuthorityKind.unavailable =>
          'حالت بنیاد فعال است اما مخزن حسابداری آماده نیست؛ '
              'جایگزین legacy انجام نشد.',
      };
}

/// Explicit confirmed vs operational financial scopes (ACC effect scopes).
typedef ZarFinancialEffectScope = ZarAccountingEffectScope;
