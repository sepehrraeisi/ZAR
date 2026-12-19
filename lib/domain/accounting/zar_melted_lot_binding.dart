import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_melted_canonical_fineness.dart';
import 'zar_melted_lot.dart';
import 'zar_melted_quotation.dart';
import 'zar_physical_movement.dart';
import 'zar_posting_receipt.dart';
import 'zar_post_accounting_event.dart';

/// C3 movement-bound lot allocation kind. Remaining is derived — never a
/// second independently mutable stock ledger.
enum ZarMeltedLotBindingKind { receive, deliver, saleReturn, purchaseReturn }

/// Durable C3 allocation row bound to a canonical event + movement.
class ZarMeltedLotBindingRecord {
  ZarMeltedLotBindingRecord({
    required this.workspaceId,
    required this.bindingId,
    required this.lotId,
    required this.eventId,
    required this.movementId,
    required this.economicAssetKey,
    required this.cashboxId,
    required this.ownership,
    required this.quantityGrams,
    required this.kind,
    required this.actorId,
    DateTime? boundAt,
  }) : boundAt = (boundAt ?? DateTime.now()).toUtc() {
    if (workspaceId.trim().isEmpty ||
        bindingId.trim().isEmpty ||
        lotId.trim().isEmpty ||
        eventId.trim().isEmpty ||
        movementId.trim().isEmpty) {
      throw const FormatException('پیوند محمولهٔ C3 ناقص است.');
    }
    final qty = ZarExactDecimal.parse(quantityGrams.trim());
    if (qty.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار پیوند محموله باید مثبت باشد.');
    }
  }

  final String workspaceId;
  final String bindingId;
  final String lotId;
  final String eventId;
  final String movementId;
  final String economicAssetKey;
  final String cashboxId;
  final ZarOwnershipKind ownership;
  final String quantityGrams;
  final ZarMeltedLotBindingKind kind;
  final String actorId;
  final DateTime boundAt;

  bool get increasesRemaining =>
      kind == ZarMeltedLotBindingKind.receive ||
      kind == ZarMeltedLotBindingKind.saleReturn;

  Map<String, Object?> toSqlRow() => {
    'workspace_id': workspaceId,
    'binding_id': bindingId,
    'lot_id': lotId,
    'event_id': eventId,
    'movement_id': movementId,
    'economic_asset_key': economicAssetKey,
    'cashbox_id': cashboxId,
    'ownership': ownership.name,
    'quantity_grams': quantityGrams,
    'kind': kind.name,
    'bound_at': boundAt.toUtc().toIso8601String(),
    'actor_id': actorId,
  };

  factory ZarMeltedLotBindingRecord.fromSqlRow(Map<String, Object?> row) {
    return ZarMeltedLotBindingRecord(
      workspaceId: (row['workspace_id'] as String?) ?? '',
      bindingId: (row['binding_id'] as String?) ?? '',
      lotId: (row['lot_id'] as String?) ?? '',
      eventId: (row['event_id'] as String?) ?? '',
      movementId: (row['movement_id'] as String?) ?? '',
      economicAssetKey: (row['economic_asset_key'] as String?) ?? '',
      cashboxId: (row['cashbox_id'] as String?) ?? '',
      ownership: ZarOwnershipKind.values.byName(
        (row['ownership'] as String?) ?? '',
      ),
      quantityGrams: (row['quantity_grams'] as String?) ?? '',
      kind: ZarMeltedLotBindingKind.values.byName(
        (row['kind'] as String?) ?? '',
      ),
      actorId: (row['actor_id'] as String?) ?? '',
      boundAt: DateTime.parse((row['bound_at'] as String?) ?? ''),
    );
  }
}

/// Derived C3 remaining + conservation helpers. C1 observational grams are
/// excluded from every inventory equation.
abstract final class ZarMeltedLotC3Math {
  static String remainingGrams(Iterable<ZarMeltedLotBindingRecord> bindings) {
    var sum = ZarExactDecimal.parse('0');
    for (final b in bindings) {
      final q = ZarExactDecimal.parse(b.quantityGrams);
      sum = b.increasesRemaining ? sum.add(q) : sum.addSignedNegative(q);
    }
    if (sum.unscaled < BigInt.zero) {
      throw const FormatException('مانده محمولهٔ C3 منفی است.');
    }
    return sum.toString();
  }

  static String ownedAttributedGrams({
    required Iterable<ZarMeltedLotBindingRecord> bindings,
    required Map<String, ZarMeltedLotRecord> lots,
    required String economicAssetKey,
  }) {
    final byLot = <String, List<ZarMeltedLotBindingRecord>>{};
    for (final b in bindings) {
      byLot.putIfAbsent(b.lotId, () => []).add(b);
    }
    var sum = ZarExactDecimal.parse('0');
    for (final entry in byLot.entries) {
      final lot = lots[entry.key];
      if (lot == null) continue;
      if (lot.economicAssetKey != economicAssetKey) continue;
      if (lot.ownership != ZarOwnershipKind.owned) continue;
      sum = sum.add(ZarExactDecimal.parse(remainingGrams(entry.value)));
    }
    return sum.toString();
  }

  static String ownedInventoryGrams({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity asset,
  }) {
    var sum = ZarExactDecimal.parse('0');
    for (final m in store.movements.values) {
      if (m.assetIdentity.key != asset.key) continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      if (!store.isOperationalEvent(m.eventId)) continue;
      sum = sum.add(ZarExactDecimal.parseSigned(m.quantityDelta));
    }
    return sum.toString();
  }

  /// `sum(C3 owned remaining) + legacyUnattributed = owned inventory`.
  static String disclosedLegacyUnattributed({
    required String ownedInventoryGrams,
    required String ownedAttributedGrams,
  }) {
    final inv = ZarExactDecimal.parseSigned(ownedInventoryGrams);
    final attr = ZarExactDecimal.parse(ownedAttributedGrams);
    final legacy = inv.addSignedNegative(attr);
    if (legacy.unscaled < BigInt.zero) {
      throw const FormatException(
        'مانده محموله‌های C3 از موجودی مالک‌شده بیشتر است.',
      );
    }
    return legacy.toString();
  }
}

extension on ZarExactDecimal {
  ZarExactDecimal addSignedNegative(ZarExactDecimal other) =>
      add(ZarExactDecimal.parseSigned('-${other.toString()}'));
}

/// Command-boundary quotation + melted identity gates (C3).
abstract final class ZarMeltedC3CommandGate {
  static void assertCanonicalNewMeltedKey(ZarAssetIdentity asset) {
    if (!asset.isMeltedGold) return;
    ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(asset.key);
  }

  /// Ambiguous alias vs canonical form — detect, never merge.
  static void assertNoAmbiguousAlias(String assetKey) {
    final k = assetKey.trim();
    if (!k.startsWith('gold:')) return;
    final suffix = k.substring(5);
    if (!RegExp(r'^\d{3,4}$').hasMatch(suffix)) return;
    final n = int.tryParse(suffix);
    if (n == null || n < 1 || n > 1000) return;
    final canonical =
        ZarMeltedCanonicalFineness.canonicalEconomicKeyFromFineness(n);
    if (k != canonical) {
      throw FormatException(
        'نام مستعار عیار تشخیص داده شد ($k در برابر $canonical)؛ ادغام خودکار مجاز نیست.',
      );
    }
  }

  static Map<String, Object?> bindAcceptedQuotation({
    required ZarMeltedQuotationEnvelope quotation,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
  }) {
    assertCanonicalNewMeltedKey(asset);
    if (!quotation.isAccepted || quotation.agreedConsiderationToman == null) {
      throw const FormatException(
        'مظنه پذیرفته‌شده برای ثبت معامله الزامی است.',
      );
    }
    final roundTrip = ZarMeltedQuotationEnvelope.fromMap(quotation.toMap());
    if (roundTrip.contentFingerprint != quotation.contentFingerprint) {
      throw const FormatException('محتوای مظنه با اثرانگشت هم‌خوان نیست.');
    }
    final derived = ZarMeltedQuotationEnvelope.deriveContentFingerprint(
      roundTrip,
    );
    if (derived != quotation.contentFingerprint) {
      throw const FormatException('اثرانگشت مظنه ناسازگار است.');
    }
    if (quotation.quotationTomanQ <= BigInt.zero) {
      throw const FormatException('مظنه صفر مجاز نیست.');
    }
    final agreed = quotation.agreedConsiderationToman!;
    if (agreed <= BigInt.zero) {
      throw const FormatException('مبلغ توافقی صفر مجاز نیست.');
    }
    if (amountToman != agreed) {
      throw const FormatException(
        'مبلغ معامله باید برابر ملاحظهٔ توافقی باشد؛ پیش‌نمایش مظنه مرجع نیست.',
      );
    }
    final n = ZarExactDecimal.parse(quantity.trim()).toString();
    if (n != ZarExactDecimal.parse(quotation.actualAlloyGramsN).toString()) {
      throw const FormatException('وزن معامله با مظنه هم‌خوان نیست.');
    }
    final expectedKey =
        ZarMeltedCanonicalFineness.canonicalEconomicKeyFromFineness(
          quotation.finenessF,
        );
    if (asset.key != expectedKey) {
      throw const FormatException('عیار معامله با مظنه هم‌خوان نیست.');
    }
    return {
      'meltedQuoteId': quotation.quoteId,
      'meltedQuoteFingerprint': quotation.contentFingerprint,
      'agreedConsiderationToman': agreed.toString(),
      'meltedQuotation': quotation.toMap(),
    };
  }

  static void assertPayloadQuotationMatchesTrade({
    required Map<String, Object?> payload,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
  }) {
    final raw = payload['meltedQuotation'];
    if (raw == null) return;
    if (raw is! Map) {
      throw const FormatException('پوش مظنه معامله نامعتبر است.');
    }
    final quote = ZarMeltedQuotationEnvelope.fromMap(
      Map<String, Object?>.from(raw),
    );
    bindAcceptedQuotation(
      quotation: quote,
      asset: asset,
      quantity: quantity,
      amountToman: amountToman,
    );
    if (payload['meltedQuoteId'] != quote.quoteId ||
        payload['meltedQuoteFingerprint'] != quote.contentFingerprint ||
        payload['agreedConsiderationToman'] !=
            quote.agreedConsiderationToman.toString()) {
      throw const FormatException('هویت مظنه با فرمان معامله هم‌خوان نیست.');
    }
  }
}

/// In-process C3 bind rules used by the persistent repository.
class ZarMeltedLotC3Binder {
  ZarMeltedLotC3Binder({
    required this.loadLot,
    required this.loadAssays,
    required this.loadBindings,
  });

  final ZarMeltedLotRecord? Function(String lotId) loadLot;
  final List<ZarMeltedAssayRecord> Function(String lotId) loadAssays;
  final List<ZarMeltedLotBindingRecord> Function() loadBindings;

  String remainingForLot(String lotId) => ZarMeltedLotC3Math.remainingGrams(
    loadBindings().where((b) => b.lotId == lotId),
  );

  void validateBeforePost({
    required ZarPostAccountingCommand command,
    required ZarAccountingLedgerStore store,
  }) {
    final type = command.economicType;
    final payload = command.payload;
    if (type == ZarSettlementEconomicType.tradeAgreement) {
      final key = payload['assetIdentityKey'] as String?;
      if (key != null && key.startsWith('gold:')) {
        ZarMeltedC3CommandGate.assertNoAmbiguousAlias(key);
        ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(key);
      }
      if (payload['meltedQuotation'] != null) {
        final asset = ZarAssetIdentity.parse(key ?? '');
        final qty =
            (payload['quantity'] ?? payload['goldGrams'] ?? '') as String;
        final amount = BigInt.parse('${payload['amountToman']}');
        ZarMeltedC3CommandGate.assertPayloadQuotationMatchesTrade(
          payload: payload,
          asset: asset,
          quantity: qty,
          amountToman: amount,
        );
      }
      return;
    }

    if (type == ZarSettlementEconomicType.delivery) {
      _validateDelivery(command, store);
      return;
    }
    if (type == ZarSettlementEconomicType.saleReturn ||
        type == ZarSettlementEconomicType.purchaseReturn) {
      _validateReturn(command, store);
    }
  }

  ZarMeltedLotBindingRecord? bindAfterPost({
    required ZarPostAccountingCommand command,
    required ZarPostingReceipt receipt,
    required ZarAccountingLedgerStore store,
  }) {
    if (receipt.replayed) return null;
    final lotId = _resolveLotId(command, store);
    if (lotId == null) return null;
    final goldMove = _goldMovement(receipt.movements);
    if (goldMove == null) {
      throw const FormatException('پیوند محموله نیازمند گردش طلای آب‌شده است.');
    }
    final lot = loadLot(lotId);
    if (lot == null) {
      throw const FormatException('محموله برای پیوند C3 یافت نشد.');
    }
    final kind = _kindFor(command.economicType, goldMove);
    return ZarMeltedLotBindingRecord(
      workspaceId: store.workspaceId,
      bindingId: 'mlb-${receipt.event.eventId}-${goldMove.movementId}',
      lotId: lot.lotId,
      eventId: receipt.event.eventId,
      movementId: goldMove.movementId,
      economicAssetKey: lot.economicAssetKey,
      cashboxId: goldMove.cashboxId,
      ownership: lot.ownership,
      quantityGrams: ZarExactDecimal.parse(
        goldMove.quantityDelta.replaceFirst('-', ''),
      ).toString(),
      kind: kind,
      actorId: command.actorId,
      boundAt: receipt.postedAt,
    );
  }

  void _validateDelivery(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final obligationId = command.payload['obligationId'] as String?;
    if (obligationId == null) return;
    final obl = store.obligations[obligationId];
    if (obl == null || !obl.assetIdentity.isMeltedGold) return;
    ZarMeltedC3CommandGate.assertNoAmbiguousAlias(obl.assetIdentity.key);
    final qty = ZarExactDecimal.parse(
      (command.payload['quantity'] as String).trim(),
    );
    final cashboxId = (command.payload['cashboxId'] as String).trim();
    final lotId = (command.payload['meltedLotId'] as String?)?.trim();
    final lots = _lotsById();
    final bindings = loadBindings();
    final attributed = ZarMeltedLotC3Math.ownedAttributedGrams(
      bindings: bindings,
      lots: lots,
      economicAssetKey: obl.assetIdentity.key,
    );
    final inventory = ZarMeltedLotC3Math.ownedInventoryGrams(
      store: store,
      asset: obl.assetIdentity,
    );

    if (obl.direction == ZarObligationDirection.deliver) {
      // Sale delivery consumes owned stock.
      if (lotId == null || lotId.isEmpty) {
        final legacy = ZarMeltedLotC3Math.disclosedLegacyUnattributed(
          ownedInventoryGrams: inventory,
          ownedAttributedGrams: attributed,
        );
        if (qty.unscaled > ZarExactDecimal.parse(legacy).unscaled) {
          throw const FormatException(
            'تحویل فروش از موجودی منتسب به محموله نیازمند lotId صریح است.',
          );
        }
        return;
      }
      _assertLotUsableForOwnedCogs(
        lotId: lotId,
        expectedKey: obl.assetIdentity.key,
        cashboxId: cashboxId,
        workspaceId: store.workspaceId,
        quantity: qty,
      );
      return;
    }

    // Purchase receive: lot bind optional (legacy unattributed remains valid).
    if (lotId == null || lotId.isEmpty) return;
    final lot = _requireLot(lotId, store.workspaceId);
    if (lot.economicAssetKey != obl.assetIdentity.key) {
      throw const FormatException('عیار محموله با تعهد دریافت هم‌خوان نیست.');
    }
    if (lot.cashboxId != cashboxId) {
      throw const FormatException('مکان محموله با صندوق دریافت هم‌خوان نیست.');
    }
    final transferControl = command.payload['transferControl'] != false;
    if (lot.ownership == ZarOwnershipKind.owned && !transferControl) {
      throw const FormatException(
        'دریافت امانی نمی‌تواند به محمولهٔ مالک‌شده پیوند بخورد.',
      );
    }
    if (lot.ownership == ZarOwnershipKind.consignment && transferControl) {
      throw const FormatException('محموله امانی واجد موجودی مالک‌شده نیست.');
    }
    final remaining = ZarExactDecimal.parse(remainingForLot(lotId));
    final cap = ZarExactDecimal.parse(lot.observationalAlloyGrams);
    final next = remaining.add(qty);
    if (next.unscaled > cap.unscaled) {
      throw const FormatException(
        'دریافت از ظرفیت مشاهده‌ای محموله بیشتر است.',
      );
    }
  }

  void _validateReturn(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final originalEventId = command.payload['originalEventId'] as String?;
    if (originalEventId == null) return;
    final originalBindings = loadBindings()
        .where((b) => b.eventId == originalEventId)
        .toList();
    final requested = (command.payload['meltedLotId'] as String?)?.trim();
    if (originalBindings.isEmpty) {
      if (requested != null && requested.isNotEmpty) {
        throw const FormatException(
          'برگشت به محموله‌ای که رویداد اصلی به آن پیوند نخورده رد شد.',
        );
      }
      return;
    }
    if (originalBindings.length != 1) {
      throw const FormatException('پیوند محموله رویداد اصلی مبهم است.');
    }
    final bound = originalBindings.single;
    if (requested != null && requested.isNotEmpty && requested != bound.lotId) {
      throw const FormatException(
        'برگشت باید به محمولهٔ اصلی پیوندخورده باشد.',
      );
    }
    final qty = ZarExactDecimal.parse(
      (command.payload['quantity'] as String).trim(),
    );
    if (command.economicType == ZarSettlementEconomicType.purchaseReturn) {
      final remaining = ZarExactDecimal.parse(remainingForLot(bound.lotId));
      if (qty.unscaled > remaining.unscaled) {
        throw const FormatException('برگشت خرید از مانده محموله بیشتر است.');
      }
    }
    if (command.economicType == ZarSettlementEconomicType.saleReturn) {
      final lot = _requireLot(bound.lotId, store.workspaceId);
      final remaining = ZarExactDecimal.parse(remainingForLot(bound.lotId));
      final cap = ZarExactDecimal.parse(lot.observationalAlloyGrams);
      if (remaining.add(qty).unscaled > cap.unscaled) {
        throw const FormatException('برگشت فروش از ظرفیت محموله بیشتر است.');
      }
    }
  }

  void _assertLotUsableForOwnedCogs({
    required String lotId,
    required String expectedKey,
    required String cashboxId,
    required String workspaceId,
    required ZarExactDecimal quantity,
  }) {
    final lot = _requireLot(lotId, workspaceId);
    if (lot.economicAssetKey != expectedKey) {
      throw const FormatException('عیار محموله با تعهد فروش هم‌خوان نیست.');
    }
    if (lot.cashboxId != cashboxId) {
      throw const FormatException('مکان محموله با صندوق تحویل هم‌خوان نیست.');
    }
    if (lot.ownership != ZarOwnershipKind.owned) {
      throw const FormatException(
        'موجودی امانی واجد بهای تمام‌شدهٔ مالک‌شده نیست.',
      );
    }
    final assays = loadAssays(lotId);
    final current = ZarMeltedLotContract.currentAssay(assays);
    if (current != null && current.status == ZarMeltedAssayStatus.pending) {
      throw const FormatException(
        'موجودی مشروط/در انتظار ری‌گیری برای COGS مالک‌شده آزاد نمی‌شود.',
      );
    }
    if (ZarMeltedLotContract.hasAssayMismatch(
      declaredFineness: lot.declaredFineness,
      current: current,
    )) {
      throw const FormatException(
        'ناهم‌خوانی ری‌گیری حل‌نشده؛ تخصیص COGS تازه مسدود شد.',
      );
    }
    final remaining = ZarExactDecimal.parse(remainingForLot(lotId));
    if (quantity.unscaled > remaining.unscaled) {
      throw const FormatException('تخصیص از مانده محموله بیشتر است.');
    }
    // Duplicate allocation of the same remaining grams is blocked by remaining.
    if (remaining.unscaled <= BigInt.zero) {
      throw const FormatException('مانده محموله برای تخصیص کافی نیست.');
    }
  }

  String? _resolveLotId(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final requested = (command.payload['meltedLotId'] as String?)?.trim();
    if (requested != null && requested.isNotEmpty) return requested;
    if (command.economicType == ZarSettlementEconomicType.saleReturn ||
        command.economicType == ZarSettlementEconomicType.purchaseReturn) {
      final originalEventId = command.payload['originalEventId'] as String?;
      if (originalEventId == null) return null;
      final original = loadBindings()
          .where((b) => b.eventId == originalEventId)
          .toList();
      if (original.length == 1) return original.single.lotId;
    }
    return null;
  }

  ZarMeltedLotBindingKind _kindFor(
    ZarSettlementEconomicType type,
    ZarPhysicalAssetMovement movement,
  ) {
    switch (type) {
      case ZarSettlementEconomicType.delivery:
        return ZarExactDecimal.parseSigned(movement.quantityDelta).unscaled >=
                BigInt.zero
            ? ZarMeltedLotBindingKind.receive
            : ZarMeltedLotBindingKind.deliver;
      case ZarSettlementEconomicType.saleReturn:
        return ZarMeltedLotBindingKind.saleReturn;
      case ZarSettlementEconomicType.purchaseReturn:
        return ZarMeltedLotBindingKind.purchaseReturn;
      default:
        throw const FormatException(
          'نوع رویداد برای پیوند محموله نامعتبر است.',
        );
    }
  }

  ZarPhysicalAssetMovement? _goldMovement(
    List<ZarPhysicalAssetMovement> movements,
  ) {
    final gold = movements.where((m) => m.assetIdentity.isMeltedGold).toList();
    if (gold.isEmpty) return null;
    if (gold.length != 1) {
      throw const FormatException('گردش طلای آب‌شده برای پیوند یکتا نیست.');
    }
    return gold.single;
  }

  ZarMeltedLotRecord _requireLot(String lotId, String workspaceId) {
    final lot = loadLot(lotId);
    if (lot == null) {
      throw const FormatException('محموله یافت نشد.');
    }
    if (lot.workspaceId != workspaceId) {
      throw const FormatException('محموله متعلق به فضای کاری دیگری است.');
    }
    return lot;
  }

  Map<String, ZarMeltedLotRecord> _lotsById() {
    final ids = {for (final b in loadBindings()) b.lotId};
    final out = <String, ZarMeltedLotRecord>{};
    for (final id in ids) {
      final lot = loadLot(id);
      if (lot != null) out[id] = lot;
    }
    return out;
  }
}
