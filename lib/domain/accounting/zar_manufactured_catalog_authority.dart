import '../industry/zar_security_permissions.dart';
import 'zar_manufactured_piece.dart';

/// Authorized mutations for manufactured piece/SKU catalog (E2-B1).
///
/// Does not enable financial posting. Catalog rows are sealed after insert.
class ZarManufacturedCatalogAuthority {
  ZarManufacturedCatalogAuthority({
    required this.workspaceId,
    required Map<String, ZarManufacturedPieceRecord> Function() loadAll,
    required void Function(ZarManufacturedPieceRecord record, String actorId)
        persistInsert,
  })  : _loadAll = loadAll,
        _persistInsert = persistInsert;

  final String workspaceId;
  final Map<String, ZarManufacturedPieceRecord> Function() _loadAll;
  final void Function(ZarManufacturedPieceRecord record, String actorId)
      _persistInsert;

  void _requireTrustedActor({
    required ZarUserPermissionSnapshot trustedPermissions,
    required String actorId,
  }) {
    if (actorId.trim().isEmpty) {
      throw const FormatException('شناسهٔ عامل الزامی است.');
    }
    final bound = trustedPermissions.workspaceId;
    if (bound == null || bound.trim().isEmpty) {
      throw const FormatException('مجوز بدون workspace معتبر رد شد.');
    }
    if (bound.trim() != workspaceId.trim()) {
      throw const FormatException('دسترسی بین workspace مجاز نیست.');
    }
    if (trustedPermissions.userId.trim() != actorId.trim()) {
      throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
    }
    final role = trustedPermissions.role?.trim();
    if (role == null || role.isEmpty) {
      throw const FormatException('عضویت workspace معتبر نیست.');
    }
    if (!trustedPermissions.canViewSensitiveFinancial) {
      throw const FormatException(
        'دسترسی کاتالوگ طلای ساخته‌شده بدون مجوز مالی رد شد.',
      );
    }
  }

  void _requireOwnerCreate({
    required ZarUserPermissionSnapshot trustedPermissions,
    required String actorId,
  }) {
    _requireTrustedActor(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    if (trustedPermissions.role != 'owner' ||
        !trustedPermissions.canPostManualJournal) {
      throw const FormatException(
        'ایجاد کاتالوگ طلای ساخته‌شده فقط برای مالک مجاز است.',
      );
    }
  }

  /// Inserts a sealed catalog row. Duplicate identity → reject (no mutation).
  ZarManufacturedPieceRecord createSealedPiece({
    required ZarManufacturedPieceRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireOwnerCreate(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    if (record.workspaceId.trim() != workspaceId.trim()) {
      throw const FormatException('رکورد متعلق به فضای کاری دیگری است.');
    }
    final existing = _loadAll();
    if (existing.containsKey(record.identity.key)) {
      throw const FormatException('هویت قطعه تکراری است.');
    }
    // Persistence callback must enforce its own authz + typed write.
    _persistInsert(record, actorId);
    final after = _loadAll()[record.identity.key];
    if (after == null) {
      throw const FormatException('پایداری کاتالوگ طلای ساخته‌شده ناموفق بود.');
    }
    return after;
  }

  ZarManufacturedPieceRecord? read({
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireTrustedActor(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    return _loadAll()[identityKey.trim()];
  }

  Map<String, ZarManufacturedPieceRecord> list({
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireTrustedActor(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    return Map.unmodifiable(_loadAll());
  }
}
