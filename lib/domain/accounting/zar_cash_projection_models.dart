import '../zar_cash_entry.dart';
import '../zar_domain_models.dart';

/// One cash movement line in a cashbox projection (domain-owned shape).
class ZarCashLine {
  const ZarCashLine({
    required this.id,
    required this.asset,
    required this.quantity,
    required this.direction,
    required this.at,
    required this.label,
    required this.cashboxId,
    this.personId,
    this.entry,
    this.settlement,
    this.running = '0',
  });

  final String id;
  final ZarAssetAmount asset;
  final String quantity;
  final ZarSettlementDirection direction;
  final DateTime at;
  final String label;
  final String cashboxId;
  final String? personId;
  final ZarCashEntry? entry;
  final ZarSettlement? settlement;
  final String running;

  String get key => cashQuantities(asset).keys.single;
}

class ZarCashBalance {
  ZarCashBalance(this.asset);

  final ZarAssetAmount asset;
  String quantity = '0';
  final List<ZarCashLine> lines = [];

  String get key => cashQuantities(asset).keys.single;
}

/// Domain cashbox projection result (canonical or legacy-shaped).
class ZarCashProjection {
  const ZarCashProjection(this.balances, this.lines);

  final List<ZarCashBalance> balances;
  final List<ZarCashLine> lines;
}
