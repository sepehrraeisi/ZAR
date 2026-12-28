import '../zar_domain_models.dart';
import '../zar_payment_allocation.dart';
import 'zar_accounting_types.dart';

/// Domain-owned person balance bucket (exact asset identity + quantity string).
///
/// Presentation may display [displayName]; it is a business label, not a
/// Flutter formatting concern.
class ZarCustomerBalanceAssetBucket {
  const ZarCustomerBalanceAssetBucket({
    required this.direction,
    required this.assetType,
    required this.amount,
    this.currencyCode,
    this.goldFineness,
    this.silverFineness,
    this.coinIdentity,
    this.displayName,
    this.sourceCount = 0,
  });

  final ZarSettlementDirection direction;
  final ZarAssetType assetType;
  final String amount;
  final String? currencyCode;
  final String? goldFineness;
  final String? silverFineness;
  final String? coinIdentity;
  final String? displayName;
  final int sourceCount;

  /// Stable key shared with the canonical ledger so a bucket can be opened
  /// without reconstructing its identity in presentation code.
  String get assetKey => switch (assetType) {
        ZarAssetType.currency =>
          'currency:${(currencyCode ?? 'OTHER').toUpperCase()}',
        ZarAssetType.gold => 'gold:${goldFineness ?? 'unknown'}',
        ZarAssetType.manufacturedGold =>
          'mgold:piece:${coinIdentity ?? goldFineness ?? 'unknown'}',
        ZarAssetType.silver =>
          'silver:${silverFineness ?? zarDefaultSilverFineness}',
        ZarAssetType.coin => 'coin:${coinIdentity ?? ''}',
        ZarAssetType.jewelry => 'jewelry:piece:${displayName ?? ''}',
      };

  bool get isToman =>
      assetType == ZarAssetType.currency && currencyCode == 'TOMAN';
}

class ZarCustomerTomanObligation {
  const ZarCustomerTomanObligation({
    required this.targetType,
    required this.targetId,
    required this.direction,
    required this.originalToman,
    required this.allocatedToman,
  });

  final ZarPaymentAllocationTarget targetType;
  final String targetId;
  final ZarSettlementDirection direction;
  final BigInt originalToman;
  final BigInt allocatedToman;
  BigInt get remainingToman => originalToman - allocatedToman;
}

/// Domain person-balance projection result (canonical or legacy-shaped).
class ZarCustomerOperationalBalance {
  ZarCustomerOperationalBalance(
    Iterable<ZarCustomerTomanObligation> values, {
    Iterable<ZarCustomerBalanceAssetBucket> receivableAssetBuckets = const [],
    Iterable<ZarCustomerBalanceAssetBucket> payableAssetBuckets = const [],
    bool projectedAssetBuckets = false,
    this.completeness = ZarReportCompleteness.complete,
    this.completenessNoteFa,
  })  : obligations = List.unmodifiable(values),
        receivableAssetBuckets = List.unmodifiable(receivableAssetBuckets),
        payableAssetBuckets = List.unmodifiable(payableAssetBuckets),
        _projectedAssetBuckets = projectedAssetBuckets;

  final List<ZarCustomerTomanObligation> obligations;
  final List<ZarCustomerBalanceAssetBucket> receivableAssetBuckets;
  final List<ZarCustomerBalanceAssetBucket> payableAssetBuckets;
  final bool _projectedAssetBuckets;

  /// Incomplete when fulfilment history / reconstruction is unsafe.
  final ZarReportCompleteness completeness;
  final String? completenessNoteFa;

  /// Returns the net Toman position when this instance came from the
  /// canonical projector. Hand-built presentation fixtures without projected
  /// buckets retain the historical obligation-based behavior.
  BigInt get receivableToman => _projectedAssetBuckets
      ? _sumTomanBucket(receivableAssetBuckets)
      : _sum(ZarSettlementDirection.receive);
  BigInt get payableToman => _projectedAssetBuckets
      ? _sumTomanBucket(payableAssetBuckets)
      : _sum(ZarSettlementDirection.deliver);

  List<ZarCustomerBalanceAssetBucket> bucketsFor(
    ZarSettlementDirection direction,
  ) =>
      direction == ZarSettlementDirection.receive
          ? receivableAssetBuckets
          : payableAssetBuckets;

  BigInt _sum(ZarSettlementDirection direction) => obligations
      .where((item) => item.direction == direction)
      .fold(BigInt.zero, (sum, item) => sum + item.remainingToman);

  BigInt _sumTomanBucket(List<ZarCustomerBalanceAssetBucket> buckets) {
    var sum = BigInt.zero;
    for (final bucket in buckets) {
      if (!bucket.isToman) continue;
      sum += BigInt.parse(bucket.amount);
    }
    return sum;
  }
}
