import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_c4_noloss_policy.dart';
import 'zar_cost_basis.dart';
import 'zar_melted_canonical_fineness.dart';
import 'zar_melted_lot.dart';
import 'zar_melted_lot_binding.dart';
import 'zar_physical_movement.dart';
import 'zar_post_accounting_event.dart';
import 'zar_posting_receipt.dart';

/// Authoritative C4 lot/provenance writer helpers. Remaining stays derived
/// from movement-bound allocations, including C4 consume/produce kinds.
class ZarC4NoLossBinder {
  ZarC4NoLossBinder({
    required this.loadLot,
    required this.loadAssays,
    required this.loadBindings,
    required this.loadProvenance,
    this.hasLaterPoolCostEffect,
  });

  final ZarMeltedLotRecord? Function(String lotId) loadLot;
  final List<ZarMeltedAssayRecord> Function(String lotId) loadAssays;
  final List<ZarMeltedLotBindingRecord> Function() loadBindings;
  final List<ZarC4PolicyProvenanceRecord> Function() loadProvenance;

  /// Durable insert-order probe: true when any later cost-consuming movement
  /// touched [sourceAssetKey] or [destAssetKey] after [originalEventId].
  final bool Function({
    required String originalEventId,
    required String sourceAssetKey,
    required String destAssetKey,
  })?
  hasLaterPoolCostEffect;

  String remainingForLot(String lotId, ZarAccountingLedgerStore store) =>
      ZarMeltedLotC3Math.remainingGrams(
        ZarMeltedLotC3Math.operationalOnly(
          loadBindings().where((b) => b.lotId == lotId),
          store,
        ),
      );

  void validateBeforePost({
    required ZarPostAccountingCommand command,
    required ZarAccountingLedgerStore store,
  }) {
    if (!ZarC4NoLossPolicy.isC4EconomicType(command.economicType)) {
      return;
    }
    ZarC4NoLossPolicy.assertLabAuthorized(store);
    if (command.economicType ==
        ZarSettlementEconomicType.physicalTransformation) {
      _validateTransform(command, store);
      return;
    }
    _validateReversal(command, store);
  }

  ZarMeltedLotRecord? destLotToInsert({
    required ZarPostAccountingCommand command,
    required ZarPostingReceipt receipt,
  }) {
    if (receipt.replayed) return null;
    if (command.economicType !=
        ZarSettlementEconomicType.physicalTransformation) {
      return null;
    }
    final destLotId = (command.payload['destLotId'] as String?)?.trim() ?? '';
    final sourceLotId =
        (command.payload['sourceLotId'] as String?)?.trim() ?? '';
    final destFineness =
        (command.payload['destFineness'] as String?)?.trim() ?? '';
    final destGrams =
        (command.payload['destAlloyGrams'] as String?)?.trim() ?? '';
    final cashboxId = (command.payload['cashboxId'] as String?)?.trim() ?? '';
    final destKey = ZarC4NoLossPolicy.canonicalGoldKey(
      ZarC4NoLossPolicy.parseFineness(destFineness),
    );
    return ZarMeltedLotRecord.c4Child(
      workspaceId: command.workspaceId,
      lotId: destLotId,
      economicAssetKey: destKey,
      observationalAlloyGrams: destGrams,
      declaredFineness: destFineness,
      ownership: ZarOwnershipKind.owned,
      cashboxId: cashboxId,
      actorId: command.actorId,
      createdAt: receipt.postedAt,
      originalLotId: sourceLotId,
    );
  }

  List<ZarMeltedLotBindingRecord> bindAfterPost({
    required ZarPostAccountingCommand command,
    required ZarPostingReceipt receipt,
    required ZarAccountingLedgerStore store,
  }) {
    if (receipt.replayed) return const [];
    if (!ZarC4NoLossPolicy.isC4EconomicType(command.economicType)) {
      return const [];
    }
    final gold = receipt.movements
        .where((m) => m.assetIdentity.isMeltedGold)
        .toList();
    if (gold.length != 2) {
      throw const FormatException(
        'تبدیل C4 نیازمند دقیقاً دو گردش طلای آب‌شده است.',
      );
    }
    if (command.economicType ==
        ZarSettlementEconomicType.physicalTransformation) {
      return _bindPair(
        command: command,
        receipt: receipt,
        consumeLotId: (command.payload['sourceLotId'] as String).trim(),
        produceLotId: (command.payload['destLotId'] as String).trim(),
        consumeKind: ZarMeltedLotBindingKind.transformConsume,
        produceKind: ZarMeltedLotBindingKind.transformProduce,
        movements: gold,
      );
    }
    final originalId =
        (command.payload['originalEventId'] as String?)?.trim() ?? '';
    final original = _provenanceFor(originalId);
    return _bindPair(
      command: command,
      receipt: receipt,
      consumeLotId: original.destLotId,
      produceLotId: original.sourceLotId,
      consumeKind: ZarMeltedLotBindingKind.transformReverseConsume,
      produceKind: ZarMeltedLotBindingKind.transformReverseProduce,
      movements: gold,
    );
  }

  ZarC4PolicyProvenanceRecord provenanceAfterPost({
    required ZarPostAccountingCommand command,
    required ZarPostingReceipt receipt,
    required ZarAccountingLedgerStore store,
  }) {
    if (command.economicType ==
        ZarSettlementEconomicType.physicalTransformation) {
      final sourceKey = ZarC4NoLossPolicy.canonicalGoldKey(
        ZarC4NoLossPolicy.parseFineness(
          (command.payload['sourceFineness'] as String).trim(),
        ),
      );
      final destKey = ZarC4NoLossPolicy.canonicalGoldKey(
        ZarC4NoLossPolicy.parseFineness(
          (command.payload['destFineness'] as String).trim(),
        ),
      );
      final sourceLayer = _layerIncludingZero(store, sourceKey);
      final destLayer = _layerIncludingZero(store, destKey);
      final allocated = _journalAmount(receipt);
      return ZarC4PolicyProvenanceRecord(
        workspaceId: command.workspaceId,
        eventId: receipt.event.eventId,
        policyId: ZarC4NoLossPolicy.policyId,
        policyVersion: ZarC4NoLossPolicy.policyVersion,
        kind: 'physicalTransformation',
        sourceLotId: (command.payload['sourceLotId'] as String).trim(),
        destLotId: (command.payload['destLotId'] as String).trim(),
        sourceAssetKey: sourceKey,
        destAssetKey: destKey,
        sourceAlloyGrams: ZarC4NoLossPolicy.parsePhysicalGrams(
          command.payload['sourceAlloyGrams'] as String,
        ).toString(),
        destAlloyGrams: ZarC4NoLossPolicy.parsePhysicalGrams(
          command.payload['destAlloyGrams'] as String,
        ).toString(),
        allocatedCarryingToman: allocated.toString(),
        sourceQtyAfter: sourceLayer?.remainingQuantity ?? '0',
        sourceCarryingAfter:
            (sourceLayer?.carryingCostToman ?? BigInt.zero).toString(),
        destQtyAfter: destLayer?.remainingQuantity ?? '0',
        destCarryingAfter:
            (destLayer?.carryingCostToman ?? BigInt.zero).toString(),
        actorId: command.actorId,
        recordedAt: receipt.postedAt,
      );
    }
    final originalId =
        (command.payload['originalEventId'] as String).trim();
    final original = _provenanceFor(originalId);
    return ZarC4PolicyProvenanceRecord(
      workspaceId: command.workspaceId,
      eventId: receipt.event.eventId,
      policyId: original.policyId,
      policyVersion: original.policyVersion,
      kind: 'physicalTransformationReversal',
      sourceLotId: original.sourceLotId,
      destLotId: original.destLotId,
      sourceAssetKey: original.sourceAssetKey,
      destAssetKey: original.destAssetKey,
      sourceAlloyGrams: original.sourceAlloyGrams,
      destAlloyGrams: original.destAlloyGrams,
      allocatedCarryingToman: original.allocatedCarryingToman,
      sourceQtyAfter:
          _layerIncludingZero(store, original.sourceAssetKey)
              ?.remainingQuantity ??
          '0',
      sourceCarryingAfter:
          (_layerIncludingZero(store, original.sourceAssetKey)
                      ?.carryingCostToman ??
                  BigInt.zero)
              .toString(),
      destQtyAfter:
          _layerIncludingZero(store, original.destAssetKey)?.remainingQuantity ??
          '0',
      destCarryingAfter:
          (_layerIncludingZero(store, original.destAssetKey)
                      ?.carryingCostToman ??
                  BigInt.zero)
              .toString(),
      actorId: command.actorId,
      recordedAt: receipt.postedAt,
      originalEventId: original.eventId,
    );
  }

  void _validateTransform(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final payload = command.payload;
    ZarC4NoLossPolicy.assertExactPolicy(
      policyId: payload['policyId'] as String?,
      policyVersion: payload['policyVersion'] as String?,
    );
    _rejectUnsupported(payload);
    final sourceLotId = (payload['sourceLotId'] as String?)?.trim() ?? '';
    final destLotId = (payload['destLotId'] as String?)?.trim() ?? '';
    if (sourceLotId.isEmpty || destLotId.isEmpty || sourceLotId == destLotId) {
      throw const FormatException('محموله مبدأ و مقصد C4 باید صریح و متمایز باشند.');
    }
    if (loadLot(destLotId) != null) {
      throw const FormatException('شناسه محموله مقصد از قبل وجود دارد.');
    }
    final source = loadLot(sourceLotId);
    if (source == null) {
      throw const FormatException('محموله مبدأ C4 یافت نشد.');
    }
    if (source.ownership != ZarOwnershipKind.owned) {
      throw const FormatException('تبدیل C4 فقط برای موجودی مالکیتی مجاز است.');
    }
    _rejectAssayMismatch(source);
    final cashboxId = (payload['cashboxId'] as String?)?.trim() ?? '';
    if (cashboxId.isEmpty || cashboxId != source.cashboxId) {
      throw const FormatException('صندوق مبدأ و مقصد تبدیل باید یکسان باشد.');
    }
    final sourceF = ZarC4NoLossPolicy.parseFineness(
      (payload['sourceFineness'] as String?) ?? '',
    );
    final destF = ZarC4NoLossPolicy.parseFineness(
      (payload['destFineness'] as String?) ?? '',
    );
    if (sourceF == destF) {
      throw const FormatException('بازذوب هم‌کلید در این برش مجاز نیست.');
    }
    final sourceKey = ZarC4NoLossPolicy.canonicalGoldKey(sourceF);
    final destKey = ZarC4NoLossPolicy.canonicalGoldKey(destF);
    if (source.economicAssetKey != sourceKey) {
      throw const FormatException('عیار مبدأ با هویت محموله هم‌خوان نیست.');
    }
    final sourceQty = ZarC4NoLossPolicy.parsePhysicalGrams(
      (payload['sourceAlloyGrams'] as String?) ?? '',
    );
    final destQty = ZarC4NoLossPolicy.parsePhysicalGrams(
      (payload['destAlloyGrams'] as String?) ?? '',
    );
    if (!ZarC4NoLossPolicy.destAlloyIsRepresentable(
      sourceAlloy: sourceQty,
      sourceFineness: sourceF,
      destFineness: destF,
    )) {
      throw const FormatException(
        'مقدار مقصد تبدیل بدون زیان در دامنه اعشار پذیرفته‌شده قابل نمایش نیست.',
      );
    }
    if (!ZarC4NoLossPolicy.exactNoLossMatch(
      sourceAlloy: sourceQty,
      sourceFineness: sourceF,
      destAlloy: destQty,
      destFineness: destF,
    )) {
      throw const FormatException(
        'مقدار مقصد با بقای دقیق طلای خالص هم‌خوان نیست.',
      );
    }
    final remaining = ZarExactDecimal.parse(remainingForLot(sourceLotId, store));
    if (_compare(sourceQty, remaining) > 0) {
      throw const FormatException('مانده محموله مبدأ برای تبدیل کافی نیست.');
    }
    final sourceLayer = store.costLayerForAsset(sourceKey);
    if (sourceLayer == null || sourceLayer.carryingCostToman <= BigInt.zero) {
      throw const FormatException(
        'تبدیل بدون بهای تمام‌شده معتبر مبدأ مسدود شد.',
      );
    }
    ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(destKey);
    ZarAssetIdentity.parse(destKey);
  }

  void _validateReversal(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final payload = command.payload;
    ZarC4NoLossPolicy.assertExactPolicy(
      policyId: payload['policyId'] as String?,
      policyVersion: payload['policyVersion'] as String?,
    );
    final originalId = (payload['originalEventId'] as String?)?.trim() ?? '';
    if (originalId.isEmpty) {
      throw const FormatException('رویداد اصلی تبدیل برای برگشت الزامی است.');
    }
    final originalEvent = store.events[originalId];
    if (originalEvent == null ||
        originalEvent.economicType !=
            ZarSettlementEconomicType.physicalTransformation) {
      throw const FormatException('رویداد اصلی تبدیل C4 یافت نشد.');
    }
    final original = _provenanceFor(originalId);
    if ((original.reversedByEventId ?? '').trim().isNotEmpty) {
      throw const FormatException('این تبدیل قبلاً برگشت خورده است.');
    }
    if (original.policyId != ZarC4NoLossPolicy.policyId ||
        original.policyVersion != ZarC4NoLossPolicy.policyVersion) {
      throw const FormatException(
        'برگشت باید از سیاست ثبت‌شده روی رویداد اصلی استفاده کند.',
      );
    }
    final destLot = loadLot(original.destLotId);
    if (destLot == null) {
      throw const FormatException('محموله مقصد تبدیل یافت نشد.');
    }
    final destRemaining = ZarExactDecimal.parse(
      remainingForLot(original.destLotId, store),
    );
    final originalDest = ZarExactDecimal.parse(original.destAlloyGrams);
    if (destRemaining.toString() != originalDest.toString()) {
      throw const FormatException(
        'برگشت پس از مصرف محموله مقصد مجاز نیست.',
      );
    }
    // C4-R4: lineage/order, not net balance. A later sale + compensating
    // return that restores qty/carrying must still block reversal.
    final probe = hasLaterPoolCostEffect;
    if (probe == null) {
      throw const FormatException(
        'پروب ترتیب اثر هزینه‌ای C4 در مرز نویسنده موجود نیست.',
      );
    }
    if (probe(
      originalEventId: original.eventId,
      sourceAssetKey: original.sourceAssetKey,
      destAssetKey: original.destAssetKey,
    )) {
      throw const FormatException(
        'برگشت پس از اثر هزینه‌ای بعدی روی استخر مبدأ یا مقصد مجاز نیست.',
      );
    }
    final sourceLayer = _layerIncludingZero(store, original.sourceAssetKey);
    final destLayer = _layerIncludingZero(store, original.destAssetKey);
    if ((sourceLayer?.remainingQuantity ?? '0') != original.sourceQtyAfter ||
        (sourceLayer?.carryingCostToman ?? BigInt.zero).toString() !=
            original.sourceCarryingAfter ||
        (destLayer?.remainingQuantity ?? '0') != original.destQtyAfter ||
        (destLayer?.carryingCostToman ?? BigInt.zero).toString() !=
            original.destCarryingAfter) {
      throw const FormatException(
        'برگشت پس از اثر هزینه‌ای بعدی روی استخر مبدأ یا مقصد مجاز نیست.',
      );
    }
    final allocated = BigInt.parse(original.allocatedCarryingToman);
    if (allocated < BigInt.zero) {
      throw const FormatException('بهای ثبت‌شده تبدیل برای برگشت نامعتبر است.');
    }
    final destCarry = destLayer?.carryingCostToman ?? BigInt.zero;
    if (destCarry < allocated) {
      throw const FormatException(
        'بهای مقصد برای برگشت دقیق کافی نیست.',
      );
    }
  }

  void _rejectUnsupported(Map<String, Object?> payload) {
    if (payload['verifiedLoss'] == true ||
        payload['pureLossGrams'] != null ||
        payload['lossEvidence'] != null) {
      throw const FormatException('مسیر زیان تأییدشده C4 مسدود است.');
    }
    if (payload['processingFeeToman'] != null ||
        payload['additionalValuedInputs'] != null ||
        payload['byproducts'] != null) {
      throw const FormatException(
        'کارمزد، ورودی ارزش‌دار اضافه یا محصول فرعی در این برش مجاز نیست.',
      );
    }
    final sources = payload['sourceLotIds'];
    if (sources is List && sources.length != 1) {
      throw const FormatException('ذوب چندمبدأ در این برش مجاز نیست.');
    }
    if (payload['autoDestFromDisplay'] == true) {
      throw const FormatException(
        'مقدار نمایشی گردشده نمی‌تواند مقصد فیزیکی تبدیل باشد.',
      );
    }
  }

  void _rejectAssayMismatch(ZarMeltedLotRecord lot) {
    if (lot.assayMismatchNoted) {
      throw const FormatException(
        'ناهم‌خوانی ری‌گیری حل‌نشده تبدیل فیزیکی را مسدود می‌کند.',
      );
    }
    final assays = loadAssays(lot.lotId);
    final current = ZarMeltedLotContract.currentAssay(assays);
    if (current != null && current.status == ZarMeltedAssayStatus.pending) {
      throw const FormatException(
        'ری‌گیری در انتظار تبدیل فیزیکی را مسدود می‌کند.',
      );
    }
    if (ZarMeltedLotContract.hasAssayMismatch(
      declaredFineness: lot.declaredFineness,
      current: current,
    )) {
      throw const FormatException(
        'ناهم‌خوانی ری‌گیری حل‌نشده تبدیل فیزیکی را مسدود می‌کند.',
      );
    }
  }

  List<ZarMeltedLotBindingRecord> _bindPair({
    required ZarPostAccountingCommand command,
    required ZarPostingReceipt receipt,
    required String consumeLotId,
    required String produceLotId,
    required ZarMeltedLotBindingKind consumeKind,
    required ZarMeltedLotBindingKind produceKind,
    required List<ZarPhysicalAssetMovement> movements,
  }) {
    final consumeLot = loadLot(consumeLotId);
    final produceLot = loadLot(produceLotId);
    if (consumeLot == null || produceLot == null) {
      throw const FormatException('محموله پیوند C4 یافت نشد.');
    }
    ZarPhysicalAssetMovement? consumeMove;
    ZarPhysicalAssetMovement? produceMove;
    for (final m in movements) {
      final delta = ZarExactDecimal.parseSigned(m.quantityDelta);
      if (delta.unscaled < BigInt.zero) consumeMove = m;
      if (delta.unscaled > BigInt.zero) produceMove = m;
    }
    if (consumeMove == null || produceMove == null) {
      throw const FormatException('جهت گردش تبدیل C4 نامعتبر است.');
    }
    if (consumeMove.cashboxId != consumeLot.cashboxId ||
        produceMove.cashboxId != produceLot.cashboxId ||
        consumeMove.assetIdentity.key != consumeLot.economicAssetKey ||
        produceMove.assetIdentity.key != produceLot.economicAssetKey) {
      throw const FormatException('گردش تبدیل با هویت محموله هم‌خوان نیست.');
    }
    return [
      ZarMeltedLotBindingRecord(
        workspaceId: command.workspaceId,
        bindingId: 'mlb-${receipt.event.eventId}-${consumeMove.movementId}',
        lotId: consumeLot.lotId,
        eventId: receipt.event.eventId,
        movementId: consumeMove.movementId,
        economicAssetKey: consumeLot.economicAssetKey,
        cashboxId: consumeMove.cashboxId,
        ownership: consumeLot.ownership,
        quantityGrams: ZarExactDecimal.parseSigned(
          consumeMove.quantityDelta,
        ).unsignedMagnitude().toString(),
        kind: consumeKind,
        actorId: command.actorId,
        boundAt: receipt.postedAt,
      ),
      ZarMeltedLotBindingRecord(
        workspaceId: command.workspaceId,
        bindingId: 'mlb-${receipt.event.eventId}-${produceMove.movementId}',
        lotId: produceLot.lotId,
        eventId: receipt.event.eventId,
        movementId: produceMove.movementId,
        economicAssetKey: produceLot.economicAssetKey,
        cashboxId: produceMove.cashboxId,
        ownership: produceLot.ownership,
        quantityGrams: ZarExactDecimal.parseSigned(
          produceMove.quantityDelta,
        ).unsignedMagnitude().toString(),
        kind: produceKind,
        actorId: command.actorId,
        boundAt: receipt.postedAt,
      ),
    ];
  }

  ZarC4PolicyProvenanceRecord _provenanceFor(String eventId) {
    for (final row in loadProvenance()) {
      if (row.eventId == eventId) return row;
    }
    throw const FormatException('سابقه سیاست C4 برای رویداد یافت نشد.');
  }

  ZarCostBasisLayer? _layerIncludingZero(
    ZarAccountingLedgerStore store,
    String key,
  ) {
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey == key) return layer;
    }
    return null;
  }

  BigInt _journalAmount(ZarPostingReceipt receipt) {
    if (receipt.journals.isEmpty) {
      // Floor-zero allocation posts movements without a journal (§4.3 / C4-R5).
      return BigInt.zero;
    }
    var debit = BigInt.zero;
    for (final line in receipt.journals.first.lines) {
      debit += line.debitToman;
    }
    return debit;
  }

  int _compare(ZarExactDecimal a, ZarExactDecimal b) {
    final scale = a.scale > b.scale ? a.scale : b.scale;
    final left = a.unscaled * BigInt.from(10).pow(scale - a.scale);
    final right = b.unscaled * BigInt.from(10).pow(scale - b.scale);
    return left.compareTo(right);
  }
}
