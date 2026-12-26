import '../domain/accounting/zar_accounting_ledger_store.dart';
import '../domain/accounting/zar_accounting_types.dart';
import '../domain/accounting/zar_canonical_customer_balance.dart';
import '../domain/zar_domain_models.dart';
import 'customer_operational_balance_projector.dart';
import 'operational_dashboard_projector.dart';
import 'operational_inventory_projector.dart';

/// Overlays Home دریافتنی/پرداختنی cards with open canonical obligations so
/// they stay consistent with person-level بدهی/طلب when foundation is on.
class ZarCanonicalHomeObligationsProjector {
  const ZarCanonicalHomeObligationsProjector();

  ZarOperationalDashboardProjection overlay({
    required ZarOperationalDashboardProjection ops,
    required ZarAccountingLedgerStore store,
  }) {
    final receive = <ZarOperationalInventoryItem>[];
    final deliver = <ZarOperationalInventoryItem>[];

    // Reuse person projector buckets so Home TOMAN totals match اشخاص.
    final people = <String>{
      for (final o in store.obligations.values)
        if (o.isOpen) o.personId,
    };
    for (final personId in people) {
      final bal = const ZarCanonicalCustomerBalance().project(
        store: store,
        personId: personId,
      );
      for (final bucket in bal.receivableAssetBuckets) {
        receive.add(_itemFromBucket(bucket, personId));
      }
      for (final bucket in bal.payableAssetBuckets) {
        deliver.add(_itemFromBucket(bucket, personId));
      }
    }

    // Prefer canonical when any open money/asset obligation exists.
    if (receive.isEmpty && deliver.isEmpty) return ops;

    return ZarOperationalDashboardProjection(
      todaySettlementIds: ops.todaySettlementIds,
      overdueSettlementIds: ops.overdueSettlementIds,
      pendingReceiveCount: receive.length,
      pendingDeliverCount: deliver.length,
      inventory: ZarOperationalInventoryProjection(
        goldInventory: ops.inventory.goldInventory,
        silverInventory: ops.inventory.silverInventory,
        coinInventory: ops.inventory.coinInventory,
        currencyInventory: ops.inventory.currencyInventory,
        cashInventory: ops.inventory.cashInventory,
        pendingReceive: List.unmodifiable(receive),
        pendingDeliver: List.unmodifiable(deliver),
      ),
      recentActivities: ops.recentActivities,
    );
  }

  /// Deal/settlement ids linked to open obligations (for pending list screens).
  Set<String> openLinkedRecordIds({
    required ZarAccountingLedgerStore store,
    required ZarSettlementDirection direction,
  }) {
    final wantReceive = direction == ZarSettlementDirection.receive;
    final ids = <String>{};
    for (final o in store.obligations.values) {
      if (!o.isOpen) continue;
      final isReceive = o.direction == ZarObligationDirection.receive;
      // Recognized AP is deliver-side money; AR is receive-side.
      if (o.economicKind == ZarObligationEconomicKind.recognizedPayable ||
          o.economicKind == ZarObligationEconomicKind.customerAdvance ||
          o.economicKind == ZarObligationEconomicKind.customerDeposit) {
        if (wantReceive) continue;
      } else if (o.economicKind ==
              ZarObligationEconomicKind.recognizedReceivable ||
          o.economicKind == ZarObligationEconomicKind.supplierPrepayment) {
        if (!wantReceive) continue;
      } else if (isReceive != wantReceive) {
        continue;
      }
      final id = o.linkedTradeId ?? o.sourceDealId ?? o.obligationId;
      ids.add(id);
    }
    return ids;
  }

  ZarOperationalInventoryItem _itemFromBucket(
    ZarCustomerBalanceAssetBucket bucket,
    String personId,
  ) {
    final movement = ZarInventoryMovement(
      recordId: 'acct:$personId:${bucket.assetKey}:${bucket.displayName ?? ''}',
      source: ZarInventoryMovementSource.settlement,
      personId: personId,
      occurredAt: DateTime.now().toUtc(),
      quantityLabel: bucket.amount,
      direction: bucket.direction,
    );
    switch (bucket.assetType) {
      case ZarAssetType.gold:
      case ZarAssetType.manufacturedGold:
        return ZarGoldInventoryItem(
          identity: bucket.assetKey,
          fineness: bucket.goldFineness,
          grams: bucket.amount,
          movements: [movement],
        );
      case ZarAssetType.silver:
        return ZarSilverInventoryItem(
          identity: bucket.assetKey,
          fineness: bucket.silverFineness,
          grams: bucket.amount,
          movements: [movement],
        );
      case ZarAssetType.coin:
        return ZarCoinInventoryItem(
          identity: bucket.assetKey,
          displayName: bucket.displayName ?? bucket.coinIdentity ?? 'سکه',
          quantity: int.tryParse(bucket.amount) ?? 0,
          movements: [movement],
        );
      case ZarAssetType.currency:
        return ZarCurrencyInventoryItem(
          identity: bucket.assetKey,
          code: bucket.currencyCode ?? 'OTHER',
          decimalAmount: bucket.amount,
          movements: [movement],
        );
      case ZarAssetType.jewelry:
        throw const FormatException(
          'تعهد جواهر در پروژکتور موجودی قدیمی پشتیبانی نشده.',
        );
    }
  }
}
