import '../domain/zar_domain_models.dart';

enum ZarCustomerPositionSide { receive, deliver }

sealed class ZarCustomerPositionItem {
  const ZarCustomerPositionItem();
}

class ZarCustomerGoldPosition extends ZarCustomerPositionItem {
  const ZarCustomerGoldPosition({
    required this.fineness,
    required this.grams,
    this.sourceCount = 1,
  });

  /// Null means the source settlement did not record a purity value.
  final String? fineness;
  final String grams;
  final int sourceCount;
}

class ZarCustomerSilverPosition extends ZarCustomerPositionItem {
  const ZarCustomerSilverPosition({
    required this.fineness,
    required this.grams,
    this.sourceCount = 1,
  });

  final String? fineness;
  final String grams;
  final int sourceCount;
}

class ZarCustomerCurrencyPosition extends ZarCustomerPositionItem {
  const ZarCustomerCurrencyPosition({
    required this.code,
    required this.decimalAmount,
    this.sourceCount = 1,
  });

  final String code;
  final String decimalAmount;
  final int sourceCount;
}

class ZarCustomerCoinPosition extends ZarCustomerPositionItem {
  const ZarCustomerCoinPosition({
    required this.identity,
    required this.displayName,
    required this.quantity,
    this.sourceCount = 1,
  });
  final String identity;
  final String displayName;
  final int quantity;
  final int sourceCount;
}

class ZarCustomerPosition {
  const ZarCustomerPosition({
    required this.receive,
    required this.deliver,
    required this.buyCount,
    required this.sellCount,
    required this.receiveCount,
    required this.deliverCount,
    required this.lastActivityAt,
  });

  const ZarCustomerPosition.empty()
    : receive = const [],
      deliver = const [],
      buyCount = 0,
      sellCount = 0,
      receiveCount = 0,
      deliverCount = 0,
      lastActivityAt = null;

  final List<ZarCustomerPositionItem> receive;
  final List<ZarCustomerPositionItem> deliver;
  final int buyCount;
  final int sellCount;
  final int receiveCount;
  final int deliverCount;
  final DateTime? lastActivityAt;

  int get activityCount => buyCount + sellCount + receiveCount + deliverCount;
}

/// Derives an operational customer view. It never stores or offsets balances,
/// and deals never create obligations.
class ZarCustomerPositionProjector {
  const ZarCustomerPositionProjector();

  ZarCustomerPosition project({
    required String personId,
    required Iterable<ZarDeal> deals,
    required Iterable<ZarSettlement> settlements,
  }) {
    final dealNetOut = zarDealReversalNetOutIds(deals);
    final settlementNetOut = zarSettlementReversalNetOutIds(settlements);
    final personDeals = deals.where(
      (item) =>
          item.personId == personId && !dealNetOut.contains(item.id),
    );
    final personSettlements = settlements.where(
      (item) =>
          item.personId == personId && !settlementNetOut.contains(item.id),
    );
    final activeSettlements = personSettlements.where(
      (item) => item.status != ZarSettlementStatus.cancelled,
    );
    final open = activeSettlements.where((item) => item.isOpen);

    final buyCount = personDeals
        .where((item) => item.type == ZarDealType.buy)
        .length;
    final sellCount = personDeals
        .where((item) => item.type == ZarDealType.sell)
        .length;
    final receiveCount = activeSettlements
        .where((item) => item.direction == ZarSettlementDirection.receive)
        .length;
    final deliverCount = activeSettlements
        .where((item) => item.direction == ZarSettlementDirection.deliver)
        .length;

    DateTime? lastActivity;
    for (final date in <DateTime>[
      ...personDeals.map((item) => item.dealAt),
      ...personSettlements.map((item) => item.scheduledAt),
    ]) {
      if (lastActivity == null || date.isAfter(lastActivity)) {
        lastActivity = date;
      }
    }

    return ZarCustomerPosition(
      receive: _aggregate(
        open.where((item) => item.direction == ZarSettlementDirection.receive),
      ),
      deliver: _aggregate(
        open.where((item) => item.direction == ZarSettlementDirection.deliver),
      ),
      buyCount: buyCount,
      sellCount: sellCount,
      receiveCount: receiveCount,
      deliverCount: deliverCount,
      lastActivityAt: lastActivity,
    );
  }

  List<ZarCustomerPositionItem> _aggregate(
    Iterable<ZarSettlement> settlements,
  ) {
    final gold = <String?, _GoldAccumulator>{};
    final silver = <String?, _GoldAccumulator>{};
    final currencies = <String, _CurrencyAccumulator>{};
    final coins = <String, _CoinAccumulator>{};
    for (final settlement in settlements) {
      switch (settlement.amount) {
        case ZarGoldAssetAmount(:final value):
          // Numeric fineness is normalized by the domain constructor. Retain
          // legacy textual labels losslessly instead of guessing a conversion.
          final fineness = value.purity;
          final grams = ZarExactDecimal.parse(
            zarGoldWeightInGrams(value.decimal, value.unit),
          );
          final accumulator = gold.putIfAbsent(
            fineness,
            () => _GoldAccumulator(),
          );
          accumulator.grams = accumulator.grams.add(grams);
          accumulator.sourceCount++;
        case ZarSilverAssetAmount(:final value):
          final fineness = value.purity ?? zarDefaultSilverFineness;
          final grams = ZarExactDecimal.parse(
            zarGoldWeightInGrams(value.decimal, value.unit),
          );
          final accumulator = silver.putIfAbsent(
            fineness,
            () => _GoldAccumulator(),
          );
          accumulator.grams = accumulator.grams.add(grams);
          accumulator.sourceCount++;
        case ZarCurrencyAssetAmount(:final value):
          currencies
              .putIfAbsent(value.code, _CurrencyAccumulator.new)
              .add(value.minorUnits, value.minorUnitScale);
        case ZarCoinBundleAmount(:final lines):
          for (final line in lines) {
            final identity =
                '${line.coinTypeId}|${line.weightPerPieceGrams ?? ''}|${line.fineness ?? ''}';
            coins
                    .putIfAbsent(
                      identity,
                      () => _CoinAccumulator(
                        line.coinTypeNameSnapshot,
                        line.weightPerPieceGrams,
                        line.fineness,
                      ),
                    )
                    .quantity +=
                line.quantity;
            coins[identity]!.sourceCount++;
          }
        case ZarJewelryAssetAmount():
          break;
      }
    }

    final result = <ZarCustomerPositionItem>[
      ...gold.entries.map(
        (entry) => ZarCustomerGoldPosition(
          fineness: entry.key,
          grams: entry.value.grams.toString(),
          sourceCount: entry.value.sourceCount,
        ),
      ),
      ...silver.entries.map(
        (entry) => ZarCustomerSilverPosition(
          fineness: entry.key,
          grams: entry.value.grams.toString(),
          sourceCount: entry.value.sourceCount,
        ),
      ),
      ...currencies.entries.map(
        (entry) => ZarCustomerCurrencyPosition(
          code: entry.key,
          decimalAmount: entry.value.decimal,
          sourceCount: entry.value.sourceCount,
        ),
      ),
      ...coins.entries.map(
        (entry) => ZarCustomerCoinPosition(
          identity: entry.key,
          displayName: entry.value.label,
          quantity: entry.value.quantity,
          sourceCount: entry.value.sourceCount,
        ),
      ),
    ];
    result.sort((a, b) => _sortKey(a).compareTo(_sortKey(b)));
    return List.unmodifiable(result);
  }

  String _sortKey(ZarCustomerPositionItem item) => switch (item) {
    ZarCustomerGoldPosition(:final fineness) => '0-${fineness ?? 'unknown'}',
    ZarCustomerSilverPosition(:final fineness) => '0s-${fineness ?? 'unknown'}',
    ZarCustomerCurrencyPosition(:final code) => '1-$code',
    ZarCustomerCoinPosition(:final identity) => '2-$identity',
  };
}

class _CoinAccumulator {
  _CoinAccumulator(this.name, this.weight, this.fineness);
  final String name;
  final String? weight;
  final String? fineness;
  int quantity = 0;
  int sourceCount = 0;
  String get label => [
    name,
    if (weight != null) '$weight گرم',
    if (fineness != null) 'عیار $fineness',
  ].join(' ');
}

class _CurrencyAccumulator {
  BigInt _minorUnits = BigInt.zero;
  int _scale = 0;
  int sourceCount = 0;

  void add(int minorUnits, int scale) {
    sourceCount++;
    if (scale > _scale) {
      _minorUnits *= BigInt.from(10).pow(scale - _scale);
      _scale = scale;
    }
    _minorUnits +=
        BigInt.from(minorUnits) * BigInt.from(10).pow(_scale - scale);
  }

  String get decimal {
    if (_scale == 0) return _minorUnits.toString();
    final digits = _minorUnits.toString().padLeft(_scale + 1, '0');
    final split = digits.length - _scale;
    final fraction = digits.substring(split).replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty
        ? digits.substring(0, split)
        : '${digits.substring(0, split)}.$fraction';
  }
}

class _GoldAccumulator {
  ZarExactDecimal grams = ZarExactDecimal.parse('0');
  int sourceCount = 0;
}
