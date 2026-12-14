import '../../domain/accounting/zar_manufactured_catalog_authority.dart';
import '../../domain/accounting/zar_manufactured_piece.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_accounting_sqlite.dart';

/// SQLite-backed manufactured catalog — authorized entry points only.
class ZarManufacturedCatalogRepository {
  ZarManufacturedCatalogRepository(this.db, {required this.workspaceId});

  final ZarAccountingSqlite db;
  final String workspaceId;

  ZarManufacturedCatalogAuthority authority({
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      ZarManufacturedCatalogAuthority(
        workspaceId: workspaceId,
        loadAll: () => db.loadAuthorizedManufacturedCatalog(
          boundWorkspaceId: workspaceId,
          actorId: actorId,
          trustedPermissions: trustedPermissions,
        ),
        persistInsert: (record, persistActorId) {
          throw StateError(
            'persistInsert must not be used; create() calls authorized SQLite write',
          );
        },
      );

  /// Atomic authorized create — verified record returned from the SQLite txn.
  ZarManufacturedPieceRecord create({
    required ZarManufacturedPieceRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    return db.insertAuthorizedManufacturedCatalogRow(
      record: record,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
      boundWorkspaceId: workspaceId,
    );
  }

  ZarManufacturedPieceRecord? read({
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: workspaceId,
        identityKey: identityKey,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );

  Map<String, ZarManufacturedPieceRecord> list({
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      db.loadAuthorizedManufacturedCatalog(
        boundWorkspaceId: workspaceId,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );
}
