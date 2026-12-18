import '../../domain/accounting/zar_melted_lot.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_accounting_sqlite.dart';

/// Authorized SQLite entry points for E2-C1 melted lot / assay provenance.
///
/// Non-financial overlay only — does not post journals or mutate inventory.
class ZarMeltedLotRepository {
  ZarMeltedLotRepository(this.db, {required this.workspaceId});

  final ZarAccountingSqlite db;
  final String workspaceId;

  ZarMeltedLotRecord createLot({
    required ZarMeltedLotRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      db.insertAuthorizedMeltedLot(
        record: record,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
        boundWorkspaceId: workspaceId,
      );

  ZarMeltedLotRecord? readLot({
    required String lotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      db.loadAuthorizedMeltedLot(
        boundWorkspaceId: workspaceId,
        lotId: lotId,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );

  Map<String, ZarMeltedLotRecord> listLots({
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      db.loadAuthorizedMeltedLots(
        boundWorkspaceId: workspaceId,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );

  ZarMeltedAssayRecord appendAssay({
    required ZarMeltedAssayRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      db.appendAuthorizedMeltedAssay(
        record: record,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
        boundWorkspaceId: workspaceId,
      );

  List<ZarMeltedAssayRecord> assayHistory({
    required String lotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) =>
      db.loadAuthorizedMeltedAssayHistory(
        boundWorkspaceId: workspaceId,
        lotId: lotId,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );
}
