import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/industry/zar_workspace_capabilities.dart';
import '../../domain/zar_domain_models.dart';

/// Application submission boundary for melted Quick Add (E2-C5-R1).
///
/// Plans typed identity, explicit sale lot, fail-closed quotation preview, and
/// authorized purchase-lot create **inside** the same SQLite transaction as
/// accounting, binding, operational record and outbox. Never writes a lot
/// before the canonical compound is accepted.
class ZarMeltedQuickAddSubmission {
  const ZarMeltedQuickAddSubmission();

  ZarMeltedQuickAddPlan plan({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String opsDocumentId,
    required String operation,
    required String assetLabel,
    required String? currencyCode,
    required String? goldFineness,
    required String quantityGrams,
    required String deliveredQuantityGrams,
    required BigInt? totalToman,
    required String? cashboxId,
    required DateTime effectiveAt,
    required String? tomanRate,
    required String? goldPriceReferenceFineness,
    required String? goldPriceUnit,
    String? explicitSaleLotId,
    String? negotiationNote,
  }) {
    final asset = ZarQuickAddCanonicalBridge.assetFromDraft(
      assetLabel: assetLabel,
      currencyCode: currencyCode,
      goldFineness: goldFineness,
    );
    if (!asset.isMeltedGold) {
      return ZarMeltedQuickAddPlan.unrelated();
    }
    final raw = accountingRepo.db.loadIndustryConfig(workspaceId);
    if (raw == null) {
      throw const FormatException(
        'پیکربندی صنف برای ثبت آب‌شده الزامی است.',
      );
    }
    final caps = ZarWorkspaceCapabilities.fromMap(raw);
    if (!caps.enabledActivities.contains(ZarBusinessActivity.meltedGold) &&
        !caps.enabledActivities.contains(ZarBusinessActivity.mixed)) {
      throw const FormatException('فعالیت آب‌شده در این فضا فعال نیست.');
    }
    final fineness = int.tryParse(asset.key.substring('gold:'.length));
    if (fineness == null) {
      throw const FormatException('عیار آب‌شده نامعتبر است.');
    }
    final rateRaw = (tomanRate ?? '').trim();
    if (rateRaw.isEmpty) {
      throw const FormatException('نرخ مظنه برای پیش‌نمایش آب‌شده الزامی است.');
    }
    final q = BigInt.tryParse(rateRaw.split('.').first);
    if (q == null || q <= BigInt.zero) {
      throw const FormatException('نرخ مظنه آب‌شده نامعتبر است.');
    }
    if (totalToman == null || totalToman <= BigInt.zero) {
      throw const FormatException('مبلغ معامله برای ثبت مالی الزامی است.');
    }
    final refFineness = int.tryParse(
      (goldPriceReferenceFineness ?? goldFineness ?? '').trim(),
    );
    if (refFineness == null) {
      throw const FormatException('عیار مبنای مظنه الزامی است.');
    }
    final priceUnit = (goldPriceUnit ?? 'gram').trim();
    final basis = priceUnit == 'mesghal'
        ? ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled
        : ZarMeltedQuoteReferenceBasis.explicitGrams;
    final wRef = priceUnit == 'mesghal'
        ? ZarMeltedQuotationMath.physicalMithqalGrams
        : '1';
    final preview = ZarMeltedQuotationEnvelope.preview(
      quoteId: 'qa-quote-$opsDocumentId',
      actualAlloyGramsN: quantityGrams,
      finenessF: fineness,
      quotationTomanQ: q,
      referenceWeightGramsWRef: wRef,
      referenceFinenessFRef: refFineness,
      referenceBasis: basis,
      quoteSource: 'quick-add-preview',
      quotedAt: effectiveAt,
    );
    // Canonical C2 accept: preview is informational; negotiated consideration
    // is authoritative when an explanation is present (Q7).
    final accepted = preview.accept(
      agreedConsiderationToman: totalToman,
      negotiationNote: negotiationNote,
      acceptedAt: effectiveAt,
    );

    String? lotId;
    ZarMeltedLotRecord? lotToCreate;
    final delivered = deliveredQuantityGrams.trim();
    final box = (cashboxId ?? 'main').trim();
    if (delivered.isNotEmpty) {
      if (operation == 'خرید') {
        lotId = 'lot-$opsDocumentId';
        final existing = accountingRepo.db.loadMeltedLotInternal(
          workspaceId: workspaceId,
          lotId: lotId,
        );
        if (existing == null) {
          lotToCreate = ZarMeltedLotRecord(
            workspaceId: workspaceId,
            lotId: lotId,
            economicAssetKey: asset.key,
            observationalAlloyGrams: delivered,
            declaredFineness: '$fineness',
            ownership: ZarOwnershipKind.owned,
            cashboxId: box,
            actorId: actorId,
            createdAt: effectiveAt,
          );
        } else if (existing.economicAssetKey != asset.key ||
            existing.cashboxId != box) {
          throw const FormatException(
            'محمولهٔ پیشنهادی با هویت یا صندوق معامله هم‌خوان نیست.',
          );
        }
      } else if (operation == 'فروش') {
        final chosen = (explicitSaleLotId ?? '').trim();
        if (chosen.isEmpty) {
          throw const FormatException(
            'انتخاب صریح محموله برای فروش آب‌شده الزامی است.',
          );
        }
        final lot = accountingRepo.db.loadMeltedLotInternal(
          workspaceId: workspaceId,
          lotId: chosen,
        );
        if (lot == null) {
          throw const FormatException('محمولهٔ انتخاب‌شده یافت نشد.');
        }
        if (lot.economicAssetKey != asset.key) {
          throw const FormatException(
            'هویت محموله با دارایی معامله هم‌خوان نیست.',
          );
        }
        if (lot.cashboxId != box) {
          throw const FormatException(
            'محمولهٔ انتخاب‌شده متعلق به این صندوق نیست.',
          );
        }
        if (lot.ownership != ZarOwnershipKind.owned) {
          throw const FormatException(
            'فروش فقط از محمولهٔ ملکی مجاز است.',
          );
        }
        // Remaining is a fresh-sale eligibility check. Exact replay of a
        // fully consumed lot must reach canonical idempotency, not fail here.
        if (!_opsDocumentAlreadyPosted(
          accountingRepo: accountingRepo,
          opsDocumentId: opsDocumentId,
        )) {
          final remaining = ZarExactDecimal.parse(
            accountingRepo.meltedLotRemainingGrams(lot.lotId),
          );
          final need = ZarExactDecimal.parse(delivered);
          if (need.isGreaterThan(remaining)) {
            throw const FormatException(
              'مانده محمولهٔ انتخاب‌شده برای فروش کافی نیست.',
            );
          }
        }
        lotId = lot.lotId;
      }
    }
    return ZarMeltedQuickAddPlan(
      asset: asset,
      meltedLotId: lotId,
      acceptedQuotation: accepted,
      lotToCreate: lotToCreate,
      permissions: permissions,
      actorId: actorId,
      workspaceId: workspaceId,
    );
  }

  bool _opsDocumentAlreadyPosted({
    required ZarPersistentAccountingRepository accountingRepo,
    required String opsDocumentId,
  }) {
    final prefix = 'qa:${opsDocumentId.trim()}:';
    return accountingRepo.memoryStore.events.values.any(
      (e) => e.idempotencyKey.startsWith(prefix),
    );
  }
}

class ZarMeltedQuickAddPlan {
  const ZarMeltedQuickAddPlan({
    required this.asset,
    required this.meltedLotId,
    required this.acceptedQuotation,
    required this.lotToCreate,
    required this.permissions,
    required this.actorId,
    required this.workspaceId,
  });

  factory ZarMeltedQuickAddPlan.unrelated() => const ZarMeltedQuickAddPlan(
    asset: null,
    meltedLotId: null,
    acceptedQuotation: null,
    lotToCreate: null,
    permissions: null,
    actorId: '',
    workspaceId: '',
  );

  final ZarAssetIdentity? asset;
  final String? meltedLotId;
  final ZarMeltedQuotationEnvelope? acceptedQuotation;
  final ZarMeltedLotRecord? lotToCreate;
  final ZarUserPermissionSnapshot? permissions;
  final String actorId;
  final String workspaceId;

  bool get isMelted => asset != null && asset!.isMeltedGold;

  void createLotIfNeeded(ZarPersistentAccountingRepository repo) {
    final lot = lotToCreate;
    final perms = permissions;
    if (lot == null || perms == null) return;
    repo.db.insertAuthorizedMeltedLot(
      record: lot,
      actorId: actorId,
      trustedPermissions: perms,
      boundWorkspaceId: workspaceId,
      alreadyInTransaction: true,
    );
  }
}
