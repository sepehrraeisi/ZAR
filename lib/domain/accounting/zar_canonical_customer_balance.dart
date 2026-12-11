import '../../application/customer_operational_balance_projector.dart';
import '../zar_domain_models.dart';
import '../zar_payment_allocation.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_trade_obligation.dart';

/// Maps open canonical obligations into the existing customer balance UI shape.
///
/// Simple Mode remaining contractual payment per trade:
///   (recognized AP + unrecognized executory money) − supplier advances
/// Advances already paid are never presented as an extra amount still payable.
///
/// Professional Mode still sees advance / AP / AR buckets distinctly; asset
/// delivery legs (gold/USD) remain independent of monetary settlement.
class ZarCanonicalCustomerBalance {
  const ZarCanonicalCustomerBalance();

  ZarCustomerOperationalBalance project({
    required ZarAccountingLedgerStore store,
    required String personId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final receivable = <ZarCustomerBalanceAssetBucket>[];
    final payable = <ZarCustomerBalanceAssetBucket>[];
    final tomanObligations = <ZarCustomerTomanObligation>[];

    final byTrade = <String, _TradeMoneyLegs>{};
    final assetLegs = <ZarTradeObligation>[];

    for (final o in store.obligations.values) {
      if (o.personId != personId || !o.isOpen) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      final tradeKey = o.linkedTradeId ?? o.obligationId;
      if (o.assetIdentity.key == 'currency:TOMAN') {
        byTrade.putIfAbsent(tradeKey, _TradeMoneyLegs.new).add(o);
        continue;
      }
      assetLegs.add(o);
    }

    for (final entry in byTrade.entries) {
      final legs = entry.value;

      // Professional advance / deposit gross buckets.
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

      // Professional recognized AP/AR (already net of applied advances at recognition).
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

      // Simple Mode: one remaining contractual payment/receipt figure.
      // Unrecognized executory only — AP/AR already bucketed above — after advances.
      final uncoveredExecPay = legs.executoryDeliver > legs.supplierAdvance
          ? legs.executoryDeliver - legs.supplierAdvance
          : BigInt.zero;
      // When advances exceed executory, surplus sits in advance bucket only.
      final simpleRemainingPay = uncoveredExecPay;
      // If advances were applied against AP at recognition, supplierAdvance may
      // be lower; remaining contractual payment overall:
      final remainingPay = legs.remainingContractualPayment;
      if (remainingPay == BigInt.zero && legs.executoryDeliver > BigInt.zero) {
        // Full advance against undelivered trade: financial settlement complete.
        // Do not emit executory as still payable.
      } else if (simpleRemainingPay > BigInt.zero &&
          legs.recognizedAp == BigInt.zero) {
        // Pure executory (partial advance): show net remaining only once.
        payable.add(
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.deliver,
            assetType: ZarAssetType.currency,
            amount: simpleRemainingPay.toString(),
            currencyCode: 'TOMAN',
            displayName: 'مانده پرداخت قراردادی',
            sourceCount: 1,
          ),
        );
      } else if (legs.recognizedAp > BigInt.zero &&
          uncoveredExecPay > BigInt.zero) {
        // Partial delivery: AP already shown; add only uncovered executory.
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
        // Full customer advance: no additional receivable.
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

    for (final o in assetLegs) {
      final bucket = _bucketFromObligation(o);
      if (o.direction == ZarObligationDirection.receive) {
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
    );
  }

  ZarCustomerBalanceAssetBucket _bucketFromObligation(ZarTradeObligation o) {
    final key = o.assetIdentity.key;
    if (key.startsWith('currency:')) {
      return ZarCustomerBalanceAssetBucket(
        direction: o.direction == ZarObligationDirection.receive
            ? ZarSettlementDirection.receive
            : ZarSettlementDirection.deliver,
        assetType: ZarAssetType.currency,
        amount: o.remainingQuantity,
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
        amount: o.remainingQuantity,
        goldFineness: key.substring('gold:'.length),
        sourceCount: 1,
      );
    }
    if (key.startsWith('silver:')) {
      return ZarCustomerBalanceAssetBucket(
        direction: o.direction == ZarObligationDirection.receive
            ? ZarSettlementDirection.receive
            : ZarSettlementDirection.deliver,
        assetType: ZarAssetType.silver,
        amount: o.remainingQuantity,
        silverFineness: key.substring('silver:'.length),
        sourceCount: 1,
      );
    }
    return ZarCustomerBalanceAssetBucket(
      direction: o.direction == ZarObligationDirection.receive
          ? ZarSettlementDirection.receive
          : ZarSettlementDirection.deliver,
      assetType: ZarAssetType.currency,
      amount: o.remainingQuantity,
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

  void add(ZarTradeObligation o) {
    final rem = BigInt.parse(o.remainingQuantity);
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
        // Physical custody obligations are asset legs, not TOMAN settlement.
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
