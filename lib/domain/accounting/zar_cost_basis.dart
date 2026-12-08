import '../zar_domain_models.dart';
import '../zar_id_generator.dart';
import 'zar_accounting_policy.dart';
import 'zar_asset_identity.dart';

/// Durable moving-weighted-average cost layer for homogeneous assets (gold/USD).
///
/// Carrying cost and quantity are exact strings / BigInt toman — never double.
/// Partial sale allocates COGS with remainder kept on the layer until final exit.
class ZarCostBasisLayer implements ZarInventoryCostBasis {
  ZarCostBasisLayer({
    required this.layerId,
    required this.workspaceId,
    required this.assetIdentityKey,
    required this.originalQuantity,
    required this.remainingQuantity,
    required this.carryingCostToman,
    required this.method,
    required this.policyVersion,
    required this.acquisitionEventId,
    required this.effectiveAt,
    this.originalCurrencyCode = 'TOMAN',
    this.valuationRate,
  });

  final String layerId;
  final String workspaceId;
  @override
  final String assetIdentityKey;
  final String originalQuantity;
  @override
  String remainingQuantity;
  BigInt carryingCostToman;
  @override
  final String method;
  final String policyVersion;
  final String acquisitionEventId;
  final DateTime effectiveAt;
  final String originalCurrencyCode;
  final String? valuationRate;

  @override
  String get quantity => remainingQuantity;

  @override
  BigInt get unitCostToman {
    final qty = ZarExactDecimal.parse(remainingQuantity);
    if (qty.unscaled == BigInt.zero) return BigInt.zero;
    // Managerial display only — allocation uses exact proportional math.
    final cost = ZarExactDecimal.parse(carryingCostToman.toString());
    return BigInt.parse(cost.divide(qty, decimalPlaces: 0).toString());
  }

  Map<String, Object?> toMap() => {
        'layerId': layerId,
        'workspaceId': workspaceId,
        'assetIdentityKey': assetIdentityKey,
        'originalQuantity': originalQuantity,
        'remainingQuantity': remainingQuantity,
        'carryingCostToman': carryingCostToman.toString(),
        'method': method,
        'policyVersion': policyVersion,
        'acquisitionEventId': acquisitionEventId,
        'effectiveAt': effectiveAt.toUtc().toIso8601String(),
        'originalCurrencyCode': originalCurrencyCode,
        'valuationRate': valuationRate,
      };

  factory ZarCostBasisLayer.fromMap(Map<String, Object?> map) =>
      ZarCostBasisLayer(
        layerId: map['layerId']! as String,
        workspaceId: map['workspaceId']! as String,
        assetIdentityKey: map['assetIdentityKey']! as String,
        originalQuantity: map['originalQuantity']! as String,
        remainingQuantity: map['remainingQuantity']! as String,
        carryingCostToman: BigInt.parse('${map['carryingCostToman']}'),
        method: map['method']! as String,
        policyVersion: map['policyVersion']! as String,
        acquisitionEventId: map['acquisitionEventId']! as String,
        effectiveAt: DateTime.parse(map['effectiveAt']! as String).toUtc(),
        originalCurrencyCode:
            map['originalCurrencyCode'] as String? ?? 'TOMAN',
        valuationRate: map['valuationRate'] as String?,
      );
}

/// Exact MWA helpers shared by purchase recognition and sales COGS.
abstract final class ZarMovingWeightedAverage {
  /// New average carrying = (oldCost + acquisitionCost) over (oldQty + acquiredQty).
  static ZarCostBasisLayer acquireOnto({
    required ZarCostBasisLayer? existing,
    required String workspaceId,
    required ZarAssetIdentity asset,
    required String acquiredQuantity,
    required BigInt acquisitionCostToman,
    required String acquisitionEventId,
    required DateTime effectiveAt,
    required ZarAccountingPolicy policy,
    required String method,
  }) {
    if (acquisitionCostToman <= BigInt.zero) {
      throw const FormatException('بهای تمام‌شده تحصیل باید مثبت باشد.');
    }
    ZarExactDecimal.parse(acquiredQuantity);
    if (existing == null) {
      return ZarCostBasisLayer(
        layerId: zarNewId('cbl'),
        workspaceId: workspaceId,
        assetIdentityKey: asset.key,
        originalQuantity: acquiredQuantity,
        remainingQuantity: acquiredQuantity,
        carryingCostToman: acquisitionCostToman,
        method: method,
        policyVersion: policy.version,
        acquisitionEventId: acquisitionEventId,
        effectiveAt: effectiveAt,
      );
    }
    final oldQty = ZarExactDecimal.parse(existing.remainingQuantity);
    final addQty = ZarExactDecimal.parse(acquiredQuantity);
    final newQty = oldQty.add(addQty);
    existing.remainingQuantity = newQty.toString();
    existing.carryingCostToman += acquisitionCostToman;
    return existing;
  }

  /// Allocate carrying cost for [soldQuantity]. Updates layer in place.
  /// When remaining quantity hits zero, residual carrying cost is fully consumed
  /// (no silent inventory value left behind).
  static BigInt allocateCogs({
    required ZarCostBasisLayer layer,
    required String soldQuantity,
  }) {
    final rem = ZarExactDecimal.parse(layer.remainingQuantity);
    final take = ZarExactDecimal.parse(soldQuantity);
    if (take.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار فروش باید مثبت باشد.');
    }
    final next = rem.add(ZarExactDecimal.parseSigned('-${take.toString()}'));
    if (next.unscaled < BigInt.zero) {
      throw const FormatException('موجودی کافی برای فروش با بهای معتبر نیست.');
    }
    if (next.unscaled == BigInt.zero) {
      final cogs = layer.carryingCostToman;
      layer.remainingQuantity = '0';
      layer.carryingCostToman = BigInt.zero;
      return cogs;
    }
    // COGS = carrying * take / rem at a common non-negative scale.
    final carrying = layer.carryingCostToman;
    final scale = rem.scale > take.scale ? rem.scale : take.scale;
    final remU = rem.unscaled * _pow10(scale - rem.scale);
    final takeU = take.unscaled * _pow10(scale - take.scale);
    if (remU <= BigInt.zero) {
      throw const FormatException('موجودی مبنا برای تخصیص بهای تمام‌شده نامعتبر است.');
    }
    final cogs = (carrying * takeU) ~/ remU;
    layer.remainingQuantity = next.toString();
    layer.carryingCostToman = carrying - cogs;
    return cogs;
  }

  static BigInt _pow10(int e) {
    if (e < 0) {
      throw FormatException('مقیاس اعشاری نامعتبر: $e');
    }
    return BigInt.from(10).pow(e);
  }
}

/// Proportional monetary consideration for a partial quantity of a trade.
///
/// When [remainingQuantityAfterPortion] reaches zero, the residual
/// `totalConsiderationToman - alreadyAllocated` is assigned so cumulative
/// allocations equal the original contract total (e.g. 33+33+34=100).
BigInt zarProportionalConsideration({
  required String totalQuantity,
  required String portionQuantity,
  required BigInt totalConsiderationToman,
  BigInt? alreadyAllocated,
  String? remainingQuantityAfterPortion,
}) {
  final total = ZarExactDecimal.parse(totalQuantity);
  final portion = ZarExactDecimal.parse(portionQuantity);
  if (total.unscaled <= BigInt.zero || portion.unscaled <= BigInt.zero) {
    throw const FormatException('مقدار نسبی نامعتبر است.');
  }
  final allocated = alreadyAllocated ?? BigInt.zero;
  if (allocated < BigInt.zero || allocated > totalConsiderationToman) {
    throw const FormatException('مبلغ تخصیص‌یافته قبلی نامعتبر است.');
  }
  final remainingMoney = totalConsiderationToman - allocated;
  if (remainingQuantityAfterPortion != null) {
    final after = ZarExactDecimal.parse(remainingQuantityAfterPortion);
    if (after.unscaled == BigInt.zero) {
      return remainingMoney;
    }
  }
  final scale = total.scale > portion.scale ? total.scale : portion.scale;
  final t = total.unscaled * BigInt.from(10).pow(scale - total.scale);
  final p = portion.unscaled * BigInt.from(10).pow(scale - portion.scale);
  final floor = (totalConsiderationToman * p) ~/ t;
  return floor > remainingMoney ? remainingMoney : floor;
}
