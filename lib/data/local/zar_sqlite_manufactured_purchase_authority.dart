import '../../domain/accounting/zar_manufactured_piece.dart';
import '../../domain/accounting/zar_manufactured_pricing.dart';
import '../../domain/accounting/zar_manufactured_purchase_authority.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_accounting_sqlite.dart';

/// SQLite-backed E2-B3 purchase binding authority (B1/B2 durable contracts).
class ZarSqliteManufacturedPurchaseAuthority
    implements ZarManufacturedPurchaseAuthority {
  ZarSqliteManufacturedPurchaseAuthority(this.db);

  final ZarAccountingSqlite db;

  @override
  ({
    ZarManufacturedPieceRecord catalogPiece,
    ZarManufacturedPricingSnapshot pricingSnapshot,
  }) resolveAuthoritativeBinding({
    required String workspaceId,
    required String identityKey,
    required String pricingSnapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    Map<String, Object?>? callerCatalogPiece,
    Map<String, Object?>? callerPricingSnapshot,
  }) {
    return db.resolveAuthoritativeManufacturedPurchaseBinding(
      boundWorkspaceId: workspaceId,
      identityKey: identityKey,
      pricingSnapshotId: pricingSnapshotId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
      callerCatalogPiece: callerCatalogPiece,
      callerPricingSnapshot: callerPricingSnapshot,
    );
  }
}
