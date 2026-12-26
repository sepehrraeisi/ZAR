import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_fx_five_path_queries.dart';

/// Production FX consumer projections used by the real shell and tests.
///
/// Each surface keeps its explicit canonical scope. This is not a second
/// reporting engine.
abstract final class ZarFxProductionConsumers {
  static ZarFxFivePathSnapshot home({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    List<ZarMarketRateQuote> quotes = const [],
    bool usdOnlyWorkspace = false,
    bool mixedIndustryWorkspace = false,
  }) {
    return const ZarFxFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      quotes: quotes,
      usdOnlyWorkspace: usdOnlyWorkspace,
      mixedIndustryWorkspace: mixedIndustryWorkspace,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarFxFivePathSnapshot cashbox({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String cashboxId,
  }) {
    return const ZarFxFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarFxFivePathSnapshot person({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String personId,
  }) {
    return const ZarFxFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      personId: personId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarFxFivePathSnapshot reports({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    List<ZarMarketRateQuote> quotes = const [],
  }) {
    return const ZarFxFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      quotes: quotes,
      scope: ZarAccountingEffectScope.confirmed,
    );
  }
}
