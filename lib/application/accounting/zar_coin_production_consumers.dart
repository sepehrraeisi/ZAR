import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_coin_five_path_queries.dart';

/// Production coin consumer projections used by the real shell and tests.
abstract final class ZarCoinProductionConsumers {
  static ZarCoinFivePathSnapshot home({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    List<ZarMarketRateQuote> quotes = const [],
    bool coinOnlyWorkspace = false,
    bool mixedIndustryWorkspace = false,
  }) {
    return const ZarCoinFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      quotes: quotes,
      coinOnlyWorkspace: coinOnlyWorkspace,
      mixedIndustryWorkspace: mixedIndustryWorkspace,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarCoinFivePathSnapshot cashbox({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String cashboxId,
  }) {
    return const ZarCoinFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarCoinFivePathSnapshot person({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String personId,
  }) {
    return const ZarCoinFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      personId: personId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarCoinFivePathSnapshot reports({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    List<ZarMarketRateQuote> quotes = const [],
  }) {
    return const ZarCoinFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      quotes: quotes,
      scope: ZarAccountingEffectScope.confirmed,
    );
  }
}
