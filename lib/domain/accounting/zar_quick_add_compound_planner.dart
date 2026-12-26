import '../zar_amount_parser.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_post_accounting_event.dart';

/// One planned child/root step of a Quick Add buy/sale compound.
class ZarQuickAddPlannedStep {
  const ZarQuickAddPlannedStep({
    required this.idempotencyKey,
    required this.economicType,
    required this.payload,
  });

  final String idempotencyKey;
  final ZarSettlementEconomicType economicType;
  final Map<String, Object?> payload;

  ZarPostAccountingCommand toCommand({
    required String workspaceId,
    required String actorId,
    required DateTime effectiveAt,
  }) =>
      ZarPostAccountingCommand(
        workspaceId: workspaceId,
        idempotencyKey: idempotencyKey,
        actorId: actorId,
        economicType: economicType,
        effectiveAt: effectiveAt,
        payload: payload,
      );
}

/// Canonical Quick Add buy/sell compound plan shared by the bridge and the
/// application industry gate — single shape + fingerprint authority.
class ZarQuickAddCompoundPlan {
  ZarQuickAddCompoundPlan._({
    required this.root,
    required this.opsDocumentId,
    required this.isBuy,
    required this.asset,
    required this.quantityExact,
    required this.amountToman,
    required this.personId,
    required this.cashboxId,
    required this.goldFineness,
    required this.deliveredQuantityExact,
    required this.settledToman,
    this.pricingSnapshotId,
    this.meltedLotId,
    this.meltedQuotationBind,
    this.jewelryAttributes,
  });

  final String root;
  final String opsDocumentId;
  final bool isBuy;
  final ZarAssetIdentity asset;
  final String quantityExact;
  final BigInt amountToman;
  final String personId;
  final String cashboxId;
  final String? goldFineness;

  /// Empty when agreement-only (no delivery child).
  final String deliveredQuantityExact;
  final BigInt settledToman;

  /// Authoritative B2 snapshot id — required for manufactured unique pieces.
  final String? pricingSnapshotId;

  /// Authoritative C3 lot id for melted gold delivery.
  final String? meltedLotId;

  /// Accepted C2/C3 quotation bind payload for melted trade agreements.
  final Map<String, Object?>? meltedQuotationBind;

  /// Unique-piece jewelry catalog attributes posted with the trade agreement.
  final Map<String, Object?>? jewelryAttributes;

  bool get hasDelivery => deliveredQuantityExact.isNotEmpty;
  bool get hasMoneyChild => !hasDelivery && settledToman > BigInt.zero;

  String get tradeKey => '$root:trade';
  String get deliveryKey => '$root:delivery';
  String get moneyKey => isBuy ? '$root:prepay' : '$root:advance';

  /// Exact intended idempotency key set for this request shape.
  Set<String> get intendedKeys => ZarQuickAddCompoundPlanner.intendedKeysForShape(
        opsDocumentId: opsDocumentId,
        operation: isBuy ? 'خرید' : 'فروش',
        deliveredQuantity: deliveredQuantityExact,
        settledToman: settledToman,
      );

  ZarQuickAddPlannedStep tradeStep() => ZarQuickAddPlannedStep(
        idempotencyKey: tradeKey,
        economicType: ZarSettlementEconomicType.tradeAgreement,
        payload: {
          'personId': personId,
          'side': isBuy ? 'buy' : 'sell',
          'assetIdentityKey': asset.key,
          'quantity': quantityExact,
          'amountToman': amountToman.toString(),
          'tradeId': opsDocumentId,
          'dealId': opsDocumentId,
          if (goldFineness != null && asset.key.startsWith('gold:'))
            'fineness': goldFineness,
          if (asset.key.startsWith('gold:')) 'goldGrams': quantityExact,
          if (pricingSnapshotId != null &&
              pricingSnapshotId!.trim().isNotEmpty)
            'pricingSnapshotId': pricingSnapshotId!.trim(),
          if (meltedQuotationBind != null) ...meltedQuotationBind!,
          if (jewelryAttributes != null) ...jewelryAttributes!,
          if (asset.isJewelryPiece) 'cashboxId': cashboxId,
          if (asset.isJewelryPiece) 'unit': 'piece',
        },
      );

  ZarQuickAddPlannedStep deliveryStep({required String obligationId}) =>
      ZarQuickAddPlannedStep(
        idempotencyKey: deliveryKey,
        economicType: ZarSettlementEconomicType.delivery,
        payload: {
          'obligationId': obligationId,
          'quantity': deliveredQuantityExact,
          'cashboxId': cashboxId,
          'transferControl': true,
          if (settledToman > BigInt.zero)
            'settleAmountToman': settledToman.toString(),
          'settleCashboxId': cashboxId,
          if (meltedLotId != null && meltedLotId!.trim().isNotEmpty)
            'meltedLotId': meltedLotId!.trim(),
          if (jewelryAttributes != null) ...jewelryAttributes!,
          if (asset.isJewelryPiece) 'unit': 'piece',
        },
      );

  ZarQuickAddPlannedStep moneyStep() => ZarQuickAddPlannedStep(
        idempotencyKey: moneyKey,
        economicType: isBuy
            ? ZarSettlementEconomicType.supplierPrepayment
            : ZarSettlementEconomicType.customerAdvance,
        payload: {
          'personId': personId,
          'cashboxId': cashboxId,
          'amountToman': settledToman.toString(),
          'tradeId': opsDocumentId,
        },
      );

  /// Build fingerprintable commands. [deliveryObligationId] required when
  /// [hasDelivery] for identity comparison / posting after trade.
  List<ZarPostAccountingCommand> materialize({
    required String workspaceId,
    required String actorId,
    required DateTime effectiveAt,
    String? deliveryObligationId,
  }) {
    final out = <ZarPostAccountingCommand>[
      tradeStep().toCommand(
        workspaceId: workspaceId,
        actorId: actorId,
        effectiveAt: effectiveAt,
      ),
    ];
    if (hasDelivery) {
      final obl = deliveryObligationId?.trim() ?? '';
      if (obl.isEmpty) {
        throw const FormatException(
          'شناسه تعهد تحویل برای برنامه مرکب Quick Add الزامی است.',
        );
      }
      out.add(
        deliveryStep(obligationId: obl).toCommand(
          workspaceId: workspaceId,
          actorId: actorId,
          effectiveAt: effectiveAt,
        ),
      );
    } else if (hasMoneyChild) {
      out.add(
        moneyStep().toCommand(
          workspaceId: workspaceId,
          actorId: actorId,
          effectiveAt: effectiveAt,
        ),
      );
    }
    return out;
  }
}

/// Shared planner for Quick Add buy/sale compounds.
abstract final class ZarQuickAddCompoundPlanner {
  /// Rejects empty / colon-bearing ids so `persistedKeys` prefix
  /// `qa:<opsDocumentId>:` cannot span another document's child keys.
  ///
  /// Supported production sources (`zarNewId`, Quick Add `operationIdentity`)
  /// already exclude `:`. This asserts the namespace boundary at the planner.
  static void assertOpsDocumentIdNamespaceSafe(String opsDocumentId) {
    final id = opsDocumentId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه سند عملیات Quick Add خالی است.');
    }
    if (id.contains(':')) {
      throw const FormatException(
        'شناسه سند عملیات Quick Add نباید شامل جداکنندهٔ دو نقطه باشد.',
      );
    }
  }

  static String rootFor(String opsDocumentId) {
    assertOpsDocumentIdNamespaceSafe(opsDocumentId);
    return 'qa:${opsDocumentId.trim()}';
  }

  /// Key-set shape only (no payload). Shared by gate helpers and tests.
  static Set<String> intendedKeysForShape({
    required String opsDocumentId,
    required String operation,
    required String deliveredQuantity,
    BigInt? settledToman,
  }) {
    final root = rootFor(opsDocumentId);
    final keys = <String>{'$root:trade'};
    final settled = settledToman ?? BigInt.zero;
    if (deliveredQuantity.trim().isNotEmpty) {
      keys.add('$root:delivery');
    } else if (settled > BigInt.zero) {
      keys.add(operation == 'خرید' ? '$root:prepay' : '$root:advance');
    }
    return keys;
  }

  static ZarQuickAddCompoundPlan planBuySell({
    required String opsDocumentId,
    required String operation,
    required ZarAssetIdentity asset,
    required String personId,
    required String amount,
    required String? goldFineness,
    required BigInt totalToman,
    required String? cashboxId,
    String deliveredQuantity = '',
    BigInt? settledToman,
    String? pricingSnapshotId,
    String? meltedLotId,
    Map<String, Object?>? meltedQuotationBind,
    Map<String, Object?>? jewelryAttributes,
  }) {
    final isBuy = operation == 'خرید';
    final isSell = operation == 'فروش';
    if (!isBuy && !isSell) {
      throw FormatException(
        'عملیات Quick Add پشتیبانی‌نشده برای Core: $operation',
      );
    }
    if (totalToman <= BigInt.zero) {
      throw const FormatException('مبلغ معامله برای ثبت مالی الزامی است.');
    }
    if (asset.isManufacturedSku) {
      throw const FormatException(
        'Quick Add برای SKU-WAC ساخته‌شده پشتیبانی نمی‌شود.',
      );
    }
    final snap = pricingSnapshotId?.trim();
    if (asset.isManufacturedPiece && (snap == null || snap.isEmpty)) {
      throw const FormatException(
        'اسنپ‌شات قیمت مهرشده برای Quick Add قطعه ساخته‌شده الزامی است.',
      );
    }
    final qtyExact = ZarAmountParser.normalizeExactDecimal(amount);
    final qtyToDeliver = deliveredQuantity.trim().isEmpty
        ? ''
        : ZarAmountParser.normalizeExactDecimal(deliveredQuantity.trim());
    return ZarQuickAddCompoundPlan._(
      root: rootFor(opsDocumentId),
      opsDocumentId: opsDocumentId,
      isBuy: isBuy,
      asset: asset,
      quantityExact: qtyExact,
      amountToman: totalToman,
      personId: personId,
      cashboxId: cashboxId ?? 'main',
      goldFineness: goldFineness,
      deliveredQuantityExact: qtyToDeliver,
      settledToman: settledToman ?? BigInt.zero,
      pricingSnapshotId: asset.isManufacturedPiece ? snap : null,
      meltedLotId: meltedLotId,
      meltedQuotationBind: asset.isMeltedGold ? meltedQuotationBind : null,
      jewelryAttributes: asset.isJewelryPiece ? jewelryAttributes : null,
    );
  }

  /// Authoritative persisted keys for this ops document root.
  static Set<String> persistedKeys(
    ZarAccountingLedgerStore store,
    String opsDocumentId,
  ) {
    final prefix = '${rootFor(opsDocumentId)}:';
    return {
      for (final k in store.idempotencyToEventId.keys)
        if (k.startsWith(prefix)) k,
    };
  }

  static String? deliveryObligationIdForTrade({
    required ZarAccountingLedgerStore store,
    required ZarQuickAddCompoundPlan plan,
  }) {
    final tradeEventId = store.idempotencyToEventId[plan.tradeKey];
    if (tradeEventId == null) return null;
    for (final o in store.obligations.values) {
      if (o.eventId != tradeEventId) continue;
      if (o.assetIdentity.key != plan.asset.key) continue;
      if (o.direction !=
          (plan.isBuy
              ? ZarObligationDirection.receive
              : ZarObligationDirection.deliver)) {
        continue;
      }
      return o.obligationId;
    }
    return null;
  }

  /// Exact compound identity: key-set equality vs persisted root keys **and**
  /// per-command canonical fingerprint equality.
  static bool isExactIdenticalReplay({
    required ZarAccountingLedgerStore store,
    required String workspaceId,
    required String actorId,
    required DateTime effectiveAt,
    required ZarQuickAddCompoundPlan plan,
  }) {
    final intended = plan.intendedKeys;
    final persisted = persistedKeys(store, plan.opsDocumentId);
    if (intended.length != persisted.length ||
        !intended.containsAll(persisted)) {
      return false;
    }
    String? oblId;
    if (plan.hasDelivery) {
      oblId = deliveryObligationIdForTrade(store: store, plan: plan);
      if (oblId == null || oblId.isEmpty) return false;
    }
    late final List<ZarPostAccountingCommand> cmds;
    try {
      cmds = plan.materialize(
        workspaceId: workspaceId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        deliveryObligationId: oblId,
      );
    } on FormatException {
      return false;
    }
    for (final c in cmds) {
      final prior = store.idempotencyFingerprint[c.idempotencyKey];
      if (prior == null || prior != c.fingerprint()) {
        return false;
      }
    }
    return true;
  }
}
