import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_silver_five_path_queries.dart';

/// Production silver consumer projections used by the real shell and tests.
abstract final class ZarSilverProductionConsumers {
  static ZarSilverFivePathSnapshot home({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    List<ZarMarketRateQuote> quotes = const [],
    bool silverOnlyWorkspace = false,
    bool mixedIndustryWorkspace = false,
  }) {
    return const ZarSilverFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      quotes: quotes,
      silverOnlyWorkspace: silverOnlyWorkspace,
      mixedIndustryWorkspace: mixedIndustryWorkspace,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarSilverFivePathSnapshot cashbox({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String cashboxId,
  }) {
    return const ZarSilverFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarSilverFivePathSnapshot person({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String personId,
  }) {
    return const ZarSilverFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      personId: personId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarSilverFivePathSnapshot reports({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    List<ZarMarketRateQuote> quotes = const [],
  }) {
    return const ZarSilverFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      quotes: quotes,
      scope: ZarAccountingEffectScope.confirmed,
    );
  }
}
