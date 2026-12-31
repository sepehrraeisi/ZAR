import '../zar_domain_models.dart';
import '../zar_payment_allocation.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_obligation_scope.dart';
import 'zar_person_balance_models.dart';
import 'zar_trade_obligation.dart';

/// Maps open canonical obligations into the domain person-balance result shape.
///
/// Remaining quantities are reconstructed via [ZarObligationScope] so confirmed
/// reads ignore provisional/rejected/conflict fulfilments even when present-day
/// [ZarTradeObligation.remainingQuantity] already nets them.
class ZarCanonicalCustomerBalance {
  const ZarCanonicalCustomerBalance();

  ZarCustomerOperationalBalance project({
    required ZarAccountingLedgerStore store,
    required String personId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
  }) {
    final receivable = <ZarCustomerBalanceAssetBucket>[];
    final payable = <ZarCustomerBalanceAssetBucket>[];
    final tomanObligations = <ZarCustomerTomanObligation>[];

    final byTrade = <String, _TradeMoneyLegs>{};
    final assetLegs = <({ZarTradeObligation o, String rem})>[];
    var completeness = ZarReportCompleteness.complete;
    String? completenessNote;

    for (final o in store.obligations.values) {
      if (o.personId != personId) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
        asOf: asOf,
      );
      if (scoped.isUnsafe) {
        completeness = ZarReportCompleteness.incomplete;
        completenessNote = scoped.noteFa ?? completenessNote;
      }
      if (!scoped.isOpenForScope) continue;

      final tradeKey = o.linkedTradeId ?? o.obligationId;
      if (o.assetIdentity.key == 'currency:TOMAN') {
        byTrade
            .putIfAbsent(tradeKey, _TradeMoneyLegs.new)
            .add(o, rem: scoped.remainingUnscaled);
        continue;
      }
      assetLegs.add((o: o, rem: scoped.remainingQuantity));
    }

    for (final entry in byTrade.entries) {
      final legs = entry.value;

      if (legs.supplierAdvance > BigInt.zero) {
        receivable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.receive,
            assetType: ZarAssetType.currency,
            amount: legs.supplierAdvance.toString(),
            currencyCode: 'TOMAN',
            displayName: 'پیش‌پرداخت',
            sourceCount: 1,
          ),
        );
      }
      if (legs.customerAdvance > BigInt.zero) {
        payable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.deliver,
            assetType: ZarAssetType.currency,
            amount: legs.customerAdvance.toString(),
            currencyCode: 'TOMAN',
            displayName: 'پیش‌دریافت',
            sourceCount: 1,
          ),
        );
      }
      if (legs.customerDeposit > BigInt.zero) {
        payable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.deliver,
            assetType: ZarAssetType.currency,
            amount: legs.customerDeposit.toString(),
            currencyCode: 'TOMAN',
            displayName: 'بیعانه',
            sourceCount: 1,
          ),
        );
      }

      if (legs.recognizedAp > BigInt.zero) {
        payable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.deliver,
            assetType: ZarAssetType.currency,
            amount: legs.recognizedAp.toString(),
            currencyCode: 'TOMAN',
            displayName: 'بدهی شناسایی‌شده',
            sourceCount: 1,
          ),
        );
      }
      if (legs.recognizedAr > BigInt.zero) {
        receivable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.receive,
            assetType: ZarAssetType.currency,
            amount: legs.recognizedAr.toString(),
            currencyCode: 'TOMAN',
            displayName: 'طلب شناسایی‌شده',
            sourceCount: 1,
          ),
        );
      }

      final uncoveredExecPay = legs.executoryDeliver > legs.supplierAdvance
          ? legs.executoryDeliver - legs.supplierAdvance
          : BigInt.zero;
      final remainingPay = legs.remainingContractualPayment;
      if (remainingPay == BigInt.zero && legs.executoryDeliver > BigInt.zero) {
        // Full advance against undelivered trade.
      } else if (uncoveredExecPay > BigInt.zero &&
          legs.recognizedAp == BigInt.zero) {
        payable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.deliver,
            assetType: ZarAssetType.currency,
            amount: uncoveredExecPay.toString(),
            currencyCode: 'TOMAN',
            displayName: 'مانده پرداخت قراردادی',
            sourceCount: 1,
          ),
        );
      } else if (legs.recognizedAp > BigInt.zero &&
          uncoveredExecPay > BigInt.zero) {
        payable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.deliver,
            assetType: ZarAssetType.currency,
            amount: uncoveredExecPay.toString(),
            currencyCode: 'TOMAN',
            displayName: 'مانده پرداخت قراردادی',
            sourceCount: 1,
          ),
        );
      }

      final uncoveredExecRecv = legs.executoryReceive > legs.customerAdvance
          ? legs.executoryReceive - legs.customerAdvance
          : BigInt.zero;
      final remainingRecv = legs.remainingContractualReceipt;
      if (remainingRecv == BigInt.zero && legs.executoryReceive > BigInt.zero) {
        // Full customer advance.
      } else if (uncoveredExecRecv > BigInt.zero &&
          legs.recognizedAr == BigInt.zero) {
        receivable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.receive,
            assetType: ZarAssetType.currency,
            amount: uncoveredExecRecv.toString(),
            currencyCode: 'TOMAN',
            displayName: 'مانده دریافت قراردادی',
            sourceCount: 1,
          ),
        );
      } else if (legs.recognizedAr > BigInt.zero &&
          uncoveredExecRecv > BigInt.zero) {
        receivable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.receive,
            assetType: ZarAssetType.currency,
            amount: uncoveredExecRecv.toString(),
            currencyCode: 'TOMAN',
            displayName: 'مانده دریافت قراردادی',
            sourceCount: 1,
          ),
        );
      }

      if (remainingPay > BigInt.zero) {
        tomanObligations.add(
          ZarCustomerTomanObligation(
            targetType: ZarPaymentAllocationTarget.deal,
            targetId: entry.key,
            direction: ZarSettlementDirection.deliver,
            originalToman: legs.contractConsiderationHint,
            allocatedToman: legs.contractConsiderationHint - remainingPay,
          ),
        );
      }
      if (remainingRecv > BigInt.zero) {
        tomanObligations.add(
          ZarCustomerTomanObligation(
            targetType: ZarPaymentAllocationTarget.deal,
            targetId: entry.key,
            direction: ZarSettlementDirection.receive,
            originalToman: legs.contractConsiderationHint,
            allocatedToman: legs.contractConsiderationHint - remainingRecv,
          ),
        );
      }
    }

    for (final leg in assetLegs) {
      final bucket = _bucketFromObligation(leg.o, remaining: leg.rem);
      if (leg.o.direction == ZarObligationDirection.receive) {
        receivable.add(bucket);
      } else {
        payable.add(bucket);
      }
    }

    return ZarCustomerOperationalBalance(
      tomanObligations,
      receivableAssetBuckets: receivable,
      payableAssetBuckets: payable,
      projectedAssetBuckets: true,
      completeness: completeness,
      completenessNoteFa: completenessNote,
    );
  }

  ZarCustomerBalanceAssetBucket _bucketFromObligation(
    ZarTradeObligation o, {
    required String remaining,
  }) {
    final key = o.assetIdentity.key;
    if (key.startsWith('currency:')) {
      return ZarCustomerBalanceAssetBucket(
        direction: o.direction == ZarObligationDirection.receive
            ? ZarSettlementDirection.receive
            : ZarSettlementDirection.deliver,
        assetType: ZarAssetType.currency,
        amount: remaining,
        currencyCode: key.substring('currency:'.length),
        sourceCount: 1,
      );
    }
    if (key.startsWith('gold:')) {
      return ZarCustomerBalanceAssetBucket(
        direction: o.direction == ZarObligationDirection.receive
            ? ZarSettlementDirection.receive
            : ZarSettlementDirection.deliver,
        assetType: ZarAssetType.gold,
        amount: remaining,
        goldFineness: key.substring('gold:'.length),
        sourceCount: 1,
      );
    }
    if (key.startsWith('coin:')) {
      return ZarCustomerBalanceAssetBucket(
        direction: o.direction == ZarObligationDirection.receive
            ? ZarSettlementDirection.receive
            : ZarSettlementDirection.deliver,
        assetType: ZarAssetType.coin,
        amount: remaining,
        coinIdentity: key.substring('coin:'.length),
        sourceCount: 1,
      );
    }
    if (key.startsWith('silver:')) {
      return ZarCustomerBalanceAssetBucket(
        direction: o.direction == ZarObligationDirection.receive
            ? ZarSettlementDirection.receive
            : ZarSettlementDirection.deliver,
        assetType: ZarAssetType.silver,
        amount: remaining,
        silverFineness: key.substring('silver:'.length),
        sourceCount: 1,
      );
    }
    if (key.startsWith('jewelry:piece:')) {
      return ZarCustomerBalanceAssetBucket(
        direction: o.direction == ZarObligationDirection.receive
            ? ZarSettlementDirection.receive
            : ZarSettlementDirection.deliver,
        assetType: ZarAssetType.jewelry,
        amount: remaining,
        displayName: key.substring('jewelry:piece:'.length),
        sourceCount: 1,
      );
    }
    return ZarCustomerBalanceAssetBucket(
      direction: o.direction == ZarObligationDirection.receive
          ? ZarSettlementDirection.receive
          : ZarSettlementDirection.deliver,
      assetType: ZarAssetType.currency,
      amount: remaining,
      currencyCode: key,
      sourceCount: 1,
    );
  }
}

class _TradeMoneyLegs {
  BigInt recognizedAp = BigInt.zero;
  BigInt recognizedAr = BigInt.zero;
  BigInt executoryDeliver = BigInt.zero;
  BigInt executoryReceive = BigInt.zero;
  BigInt supplierAdvance = BigInt.zero;
  BigInt customerAdvance = BigInt.zero;
  BigInt customerDeposit = BigInt.zero;
  BigInt contractConsiderationHint = BigInt.zero;

  void add(ZarTradeObligation o, {required BigInt rem}) {
    final total = o.totalConsiderationToman != null
        ? BigInt.parse(o.totalConsiderationToman!)
        : BigInt.parse(o.originalQuantity);
    if (total > contractConsiderationHint) {
      contractConsiderationHint = total;
    }
    switch (o.economicKind) {
      case ZarObligationEconomicKind.recognizedPayable:
        recognizedAp += rem;
      case ZarObligationEconomicKind.recognizedReceivable:
        recognizedAr += rem;
      case ZarObligationEconomicKind.supplierPrepayment:
        supplierAdvance += rem;
      case ZarObligationEconomicKind.customerAdvance:
        customerAdvance += rem;
      case ZarObligationEconomicKind.customerDeposit:
        customerDeposit += rem;
      case ZarObligationEconomicKind.executoryTrade:
        if (o.direction == ZarObligationDirection.deliver) {
          executoryDeliver += rem;
        } else {
          executoryReceive += rem;
        }
      case ZarObligationEconomicKind.custody:
        break;
    }
  }

  BigInt get remainingContractualPayment {
    final gross = recognizedAp + executoryDeliver;
    final net = gross - supplierAdvance;
    return net > BigInt.zero ? net : BigInt.zero;
  }

  BigInt get remainingContractualReceipt {
    final gross = recognizedAr + executoryReceive;
    final net = gross - customerAdvance;
    return net > BigInt.zero ? net : BigInt.zero;
  }
}
