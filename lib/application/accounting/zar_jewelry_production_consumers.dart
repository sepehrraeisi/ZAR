import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_jewelry_five_path_queries.dart';

abstract final class ZarJewelryProductionConsumers {
  static ZarJewelryFivePathSnapshot home({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    List<ZarMarketRateQuote> quotes = const [],
  }) {
    return const ZarJewelryFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      quotes: quotes,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarJewelryFivePathSnapshot cashbox({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String cashboxId,
  }) {
    return const ZarJewelryFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarJewelryFivePathSnapshot person({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String personId,
  }) {
    return const ZarJewelryFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      personId: personId,
      scope: ZarAccountingEffectScope.operational,
    );
  }

  static ZarJewelryFivePathSnapshot reports({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    List<ZarMarketRateQuote> quotes = const [],
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    DateTime? asOf,
  }) {
    return const ZarJewelryFivePathQueries().project(
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      quotes: quotes,
      scope: scope,
      asOf: asOf,
    );
  }
}
