import '../../domain/accounting/zar_manufactured_catalog_authority.dart';
import '../../domain/accounting/zar_manufactured_piece.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_accounting_sqlite.dart';

/// SQLite-backed manufactured catalog — authorized entry points only.
class ZarManufacturedCatalogRepository {
  ZarManufacturedCatalogRepository(this.db, {required this.workspaceId});

  final ZarAccountingSqlite db;
  final String workspaceId;

  ZarManufacturedCatalogAuthority authority() => ZarManufacturedCatalogAuthority(
        workspaceId: workspaceId,
        loadAll: _loadAllValidated,
        persistInsert: (record, actorId) {
          throw StateError(
            'persistInsert must not be used; create() calls authorized SQLite write',
          );
        },
      );

  Map<String, ZarManufacturedPieceRecord> _loadAllValidated() {
    final raw = db.loadManufacturedCatalog(workspaceId);
    final out = <String, ZarManufacturedPieceRecord>{};
    for (final e in raw.entries) {
      final record = ZarManufacturedPieceRecord.fromMap(e.value);
      if (record.workspaceId.trim() != workspaceId.trim()) {
        throw const FormatException('هیدریشن کاتالوگ با workspace ناسازگار است.');
      }
      if (record.identity.key != e.key) {
        throw const FormatException('کلید هویت کاتالوگ با payload ناسازگار است.');
      }
      out[e.key] = record;
    }
    return out;
  }

  ZarManufacturedPieceRecord create({
    required ZarManufacturedPieceRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    // Authz + typed write at the SQLite boundary (no unconstrained payload API).
    db.insertAuthorizedManufacturedCatalogRow(
      record: record,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
      boundWorkspaceId: workspaceId,
    );
    final after = read(
      identityKey: record.identity.key,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    if (after == null) {
      throw const FormatException('پایداری کاتالوگ طلای ساخته‌شده ناموفق بود.');
    }
    return after;
  }

  ZarManufacturedPieceRecord? read({
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      authority().read(
        identityKey: identityKey,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );

  Map<String, ZarManufacturedPieceRecord> list({
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      authority().list(
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );
}
