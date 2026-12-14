import '../../domain/accounting/zar_manufactured_catalog_authority.dart';
import '../../domain/accounting/zar_manufactured_piece.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_accounting_sqlite.dart';

/// SQLite-backed manufactured catalog — no direct bypass of [authority].
class ZarManufacturedCatalogRepository {
  ZarManufacturedCatalogRepository(this.db, {required this.workspaceId});

  final ZarAccountingSqlite db;
  final String workspaceId;

  ZarManufacturedCatalogAuthority authority() => ZarManufacturedCatalogAuthority(
        workspaceId: workspaceId,
        loadAll: _loadAllValidated,
        persistInsert: (record, actorId) {
          if (record.workspaceId.trim() != workspaceId.trim()) {
            throw const FormatException('رکورد متعلق به فضای کاری دیگری است.');
          }
          db.insertManufacturedCatalogRow(
            workspaceId: workspaceId,
            identityKey: record.identity.key,
            payload: record.toMap(),
            actorId: actorId,
            sealedAt: record.sealedAt,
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
  }) =>
      authority().createSealedPiece(
        record: record,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );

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
