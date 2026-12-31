import '../../data/local/zar_accounting_sqlite.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_commands.dart';

/// Production manufactured Quick Add submission shared by the real shell and tests.
///
/// Confirmation binds the exact snapshot the user saw. Save never substitutes
/// a later snapshot, even when the agreed total is unchanged.
class ZarManufacturedQuickAddSubmission {
  const ZarManufacturedQuickAddSubmission();

  static ZarManufacturedQuickAddConfirmation? resolveLatestConfirmation({
    required ZarAccountingSqlite db,
    required String workspaceId,
    required String pieceId,
    required String actorId,
    required ZarUserPermissionSnapshot permissions,
  }) {
    if (!ZarManufacturedTx14Posting.enabled) return null;
    final identity = ZarAssetIdentity.manufacturedPiece(pieceId);
    final snapshotId = db.latestAuthorizedManufacturedPricingSnapshotId(
      boundWorkspaceId: workspaceId,
      identityKey: identity.key,
      actorId: actorId,
      trustedPermissions: permissions,
    );
    if (snapshotId == null || snapshotId.trim().isEmpty) return null;
    return confirmationForSnapshot(
      db: db,
      workspaceId: workspaceId,
      snapshotId: snapshotId,
      actorId: actorId,
      permissions: permissions,
    );
  }

  static ZarManufacturedQuickAddConfirmation confirmationForSnapshot({
    required ZarAccountingSqlite db,
    required String workspaceId,
    required String snapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot permissions,
  }) {
    final snap = db.loadAuthorizedManufacturedPricingSnapshot(
      boundWorkspaceId: workspaceId,
      snapshotId: snapshotId,
      actorId: actorId,
      trustedPermissions: permissions,
    );
    if (snap == null) {
      throw const FormatException(
        'اسنپ‌شات تأییدشده مصنوعات موجود نیست؛ ثبت مسدود شد.',
      );
    }
    if (snap.workspaceId.trim() != workspaceId.trim()) {
      throw const FormatException(
        'اسنپ‌شات تأییدشده متعلق به فضای کاری دیگری است.',
      );
    }
    final components = ZarManufacturedTx14Posting.componentsFromSnapshot(snap);
    return ZarManufacturedQuickAddConfirmation(
      workspaceId: snap.workspaceId,
      identityKey: snap.identityKey,
      pricingSnapshotId: snap.snapshotId,
      contentFingerprint: snap.contentFingerprint,
      agreedConsiderationToman: components.agreedConsiderationToman,
      components: components,
    );
  }

  static String requireConfirmedSnapshotId({
    required ZarAccountingSqlite db,
    required String workspaceId,
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot permissions,
    required BigInt postedAmountToman,
    String? confirmedSnapshotId,
    String? confirmedWorkspaceId,
    String? confirmedIdentityKey,
    String? confirmedFingerprint,
    String? confirmedAgreedToman,
  }) {
    if (!ZarManufacturedTx14Posting.enabled) {
      final latest = db.latestAuthorizedManufacturedPricingSnapshotId(
        boundWorkspaceId: workspaceId,
        identityKey: identityKey,
        actorId: actorId,
        trustedPermissions: permissions,
      );
      if (latest == null || latest.trim().isEmpty) {
        throw const FormatException(
          'قیمت‌گذاری مجاز مصنوعات برای این قطعه موجود نیست.',
        );
      }
      return latest;
    }
    final confirmedId = (confirmedSnapshotId ?? '').trim();
    if (confirmedId.isEmpty) {
      throw const FormatException(
        'اسنپ‌شات تأییدشده کاربر برای ثبت مصنوعات موجود نیست.',
      );
    }
    if ((confirmedWorkspaceId ?? '').trim() != workspaceId.trim()) {
      throw const FormatException(
        'فضای کاری تأییدشده با ثبت جاری هم‌خوان نیست.',
      );
    }
    if ((confirmedIdentityKey ?? '').trim() != identityKey.trim()) {
      throw const FormatException(
        'هویت قطعه تأییدشده با ثبت جاری هم‌خوان نیست.',
      );
    }
    final confirmed = confirmationForSnapshot(
      db: db,
      workspaceId: workspaceId,
      snapshotId: confirmedId,
      actorId: actorId,
      permissions: permissions,
    );
    if (confirmed.identityKey != identityKey) {
      throw const FormatException(
        'اسنپ‌شات تأییدشده به قطعه دیگری تعلق دارد.',
      );
    }
    if ((confirmedFingerprint ?? '').trim() != confirmed.contentFingerprint) {
      throw const FormatException(
        'محتوای تجاری تأییدشده تغییر کرده است؛ ثبت مسدود شد.',
      );
    }
    if (postedAmountToman != confirmed.agreedConsiderationToman) {
      throw const FormatException(
        'مبلغ توافقی تأییدشده با اسنپ‌شات مهرشده هم‌خوان نیست.',
      );
    }
    final draftAgreed = (confirmedAgreedToman ?? '').trim();
    if (draftAgreed.isNotEmpty &&
        BigInt.parse(draftAgreed) != confirmed.agreedConsiderationToman) {
      throw const FormatException(
        'مبلغ توافقی تأییدشده با پیش‌نمایش کاربر هم‌خوان نیست.',
      );
    }
    return confirmed.pricingSnapshotId;
  }

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submit({
    required ZarFinancialCommands cmds,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String assetLabel,
    required String personId,
    required String amount,
    required String? goldFineness,
    required String? totalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
    String? confirmedSnapshotId,
    String? confirmedWorkspaceId,
    String? confirmedIdentityKey,
    String? confirmedFingerprint,
    String? confirmedAgreedToman,
    void Function()? opsWriter,
  }) {
    late final ZarAssetIdentity asset;
    try {
      asset = ZarQuickAddCanonicalBridge.assetFromDraft(
        assetLabel: assetLabel,
        currencyCode: null,
        goldFineness: goldFineness,
      );
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: e.message,
      );
    }
    final rawTotal = (totalToman ?? '').trim();
    if (rawTotal.isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: 'مبلغ توافقی طلای ساخته‌شده الزامی است.',
      );
    }
    final normalized = normalizeDecimal(rawTotal);
    if (normalized.contains('.') &&
        RegExp(r'[1-9]').hasMatch(normalized.split('.').last)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: 'مبلغ توافقی طلای ساخته‌شده باید تومان صحیح باشد.',
      );
    }
    final total = BigInt.parse(normalized.split('.').first);
    late final String snapshotId;
    try {
      snapshotId = requireConfirmedSnapshotId(
        db: db,
        workspaceId: workspaceId,
        identityKey: asset.key,
        actorId: actorId,
        permissions: permissions,
        postedAmountToman: total,
        confirmedSnapshotId: confirmedSnapshotId,
        confirmedWorkspaceId: confirmedWorkspaceId,
        confirmedIdentityKey: confirmedIdentityKey,
        confirmedFingerprint: confirmedFingerprint,
        confirmedAgreedToman: confirmedAgreedToman,
      );
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: e.message,
      );
    }
    return cmds.postQuickAdd(
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: asset.key,
      personId: personId,
      amount: amount,
      currencyCode: null,
      goldFineness: asset.manufacturedId,
      totalToman: total,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: deliveredQuantity.isEmpty ? amount : deliveredQuantity,
      settledToman: settledToman ?? BigInt.zero,
      pricingSnapshotId: snapshotId,
      opsWriter: opsWriter,
    );
  }
}
