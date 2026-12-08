import '../../zar_domain_models.dart';
import '../zar_accounting_ledger_store.dart';
import '../zar_accounting_types.dart';
import 'zar_market_rate_quote.dart';
import 'zar_report_models.dart';
import 'zar_reporting_engine.dart';

/// A — Registered owner capital from capital/drawings journals (not revenue).
class ZarOwnerCapitalStatement {
  const ZarOwnerCapitalStatement({
    required this.openingCapitalToman,
    required this.contributionsToman,
    required this.withdrawalsToman,
    required this.closingRegisteredCapitalToman,
    required this.completeness,
  });

  final BigInt openingCapitalToman;
  final BigInt contributionsToman;
  final BigInt withdrawalsToman;
  final BigInt closingRegisteredCapitalToman;
  final ZarReportCompleteness completeness;
}

/// B — Book equity: recognized assets at carrying − liabilities (+ equity face).
class ZarBookEquity {
  const ZarBookEquity({
    required this.totalAssetsToman,
    required this.totalLiabilitiesToman,
    required this.bookEquityToman,
    required this.completeness,
  });

  final BigInt totalAssetsToman;
  final BigInt totalLiabilitiesToman;
  final BigInt bookEquityToman;
  final ZarReportCompleteness completeness;
}

/// C — Market net worth (managerial); unrealized gap outside official P&L.
class ZarMarketNetWorth {
  const ZarMarketNetWorth({
    required this.bookEquityToman,
    required this.inventoryCarryingToman,
    required this.inventoryMarketToman,
    required this.unrealizedGapToman,
    required this.marketNetWorthToman,
    required this.completeness,
    this.note,
  });

  final BigInt bookEquityToman;
  final BigInt inventoryCarryingToman;
  final BigInt inventoryMarketToman;
  final BigInt unrealizedGapToman;
  final BigInt marketNetWorthToman;
  final ZarReportCompleteness completeness;
  final String? note;
}

enum ZarGoldEquivalentDisplayUnit { toman, rial, g750, g999, usd }

/// D — Gold-equivalent display of capital concepts (display only; books unchanged).
class ZarGoldEquivalentCapital {
  const ZarGoldEquivalentCapital({
    required this.referenceRateTomanPerGram,
    required this.bookEquityGrams,
    required this.marketNetWorthGrams,
    required this.registeredCapitalGrams,
    required this.completeness,
    this.note,
  });

  final BigInt referenceRateTomanPerGram;
  final String bookEquityGrams;
  final String marketNetWorthGrams;
  final String registeredCapitalGrams;
  final ZarReportCompleteness completeness;
  final String? note;

  String display({
    required ZarGoldEquivalentDisplayUnit unit,
    required String gramsField,
  }) {
    final g = ZarExactDecimal.parse(gramsField);
    switch (unit) {
      case ZarGoldEquivalentDisplayUnit.g750:
      case ZarGoldEquivalentDisplayUnit.g999:
        return g.toString();
      case ZarGoldEquivalentDisplayUnit.toman:
        return g
            .multiply(ZarExactDecimal.parse(referenceRateTomanPerGram.toString()))
            .floorToIntString();
      case ZarGoldEquivalentDisplayUnit.rial:
        return g
            .multiply(ZarExactDecimal.parse(referenceRateTomanPerGram.toString()))
            .multiply(ZarExactDecimal.parse('10'))
            .floorToIntString();
      case ZarGoldEquivalentDisplayUnit.usd:
        return gramsField; // FX conversion requires separate USD quote — incomplete alone.
    }
  }
}

extension on ZarExactDecimal {
  String floorToIntString() {
    final s = toString();
    final i = s.indexOf('.');
    return i < 0 ? s : s.substring(0, i);
  }
}

class ZarCapitalReporting {
  ZarCapitalReporting(this.store) : _engine = ZarReportingEngine(store);

  final ZarAccountingLedgerStore store;
  final ZarReportingEngine _engine;

  ZarOwnerCapitalStatement ownerCapitalStatement({DateTime? asOf}) {
    final capital = store.findRole(ZarAccountSystemRole.capital);
    final drawings = store.findRole(ZarAccountSystemRole.drawings);
    final openingEquity = store.findRole(ZarAccountSystemRole.openingEquity);

    BigInt roleBal(String? id) =>
        id == null ? BigInt.zero : store.accountBalanceToman(id, asOf: asOf);

    final capitalBal = roleBal(capital?.accountId);
    final openingBal = roleBal(openingEquity?.accountId);
    final drawingsBal = roleBal(drawings?.accountId);

    // Contributions ≈ capital credits beyond opening seed tracked via events.
    var contributions = BigInt.zero;
    var withdrawals = BigInt.zero;
    for (final e in store.events.values) {
      if (asOf != null && e.effectiveAt.isAfter(asOf)) continue;
      if (!store.isDefinitiveEvent(e.eventId)) continue;
      if (e.economicType == ZarSettlementEconomicType.contribution) {
        for (final j in store.journals.values) {
          if (j.eventId != e.eventId || j.status != ZarJournalStatus.posted) {
            continue;
          }
          for (final line in j.lines) {
            if (capital != null && line.accountId == capital.accountId) {
              contributions += line.creditToman;
            }
          }
        }
      }
      if (e.economicType == ZarSettlementEconomicType.withdrawal) {
        for (final j in store.journals.values) {
          if (j.eventId != e.eventId || j.status != ZarJournalStatus.posted) {
            continue;
          }
          for (final line in j.lines) {
            if (drawings != null && line.accountId == drawings.accountId) {
              withdrawals += line.debitToman;
            }
          }
        }
      }
    }

    final openingRegistered = capitalBal + openingBal - contributions;
    final closing = openingRegistered + contributions - withdrawals;

    return ZarOwnerCapitalStatement(
      openingCapitalToman: openingRegistered < BigInt.zero
          ? BigInt.zero
          : openingRegistered,
      contributionsToman: contributions,
      withdrawalsToman: withdrawals,
      closingRegisteredCapitalToman: closing,
      completeness: store.hasProvisionalEvents
          ? ZarReportCompleteness.incomplete
          : ZarReportCompleteness.complete,
    );
  }

  ZarBookEquity bookEquity({DateTime? asOf}) {
    final bs = _engine.balanceSheet(asOf: asOf);
    return ZarBookEquity(
      totalAssetsToman: bs.totalAssets,
      totalLiabilitiesToman: bs.totalLiabilities,
      bookEquityToman: bs.totalEquity,
      completeness: bs.completeness,
    );
  }

  ZarMarketNetWorth marketNetWorth({
    DateTime? asOf,
    required Iterable<ZarMarketRateQuote> quotes,
  }) {
    final book = bookEquity(asOf: asOf);
    // Prefer latest by quotedAt.
    final byAsset = <String, ZarMarketRateQuote>{};
    for (final q in quotes) {
      final prev = byAsset[q.assetIdentity.key];
      if (prev == null || q.quotedAt.isAfter(prev.quotedAt)) {
        byAsset[q.assetIdentity.key] = q;
      }
    }
    final prices = {
      for (final e in byAsset.entries) e.key: e.value.unitPriceToman,
    };

    final inv = _engine.inventoryValuation(
      asOf: asOf,
      marketUnitPriceByAssetKey: prices,
    );

    var carrying = BigInt.zero;
    var market = BigInt.zero;
    var missing = false;
    for (final row in inv.rows) {
      if (row.asset.key == 'currency:TOMAN') continue;
      carrying += row.carryingCostToman;
      if (row.marketValueToman == null) {
        if (ZarExactDecimal.parse(row.ownedQuantity).unscaled != BigInt.zero) {
          missing = true;
        }
        continue;
      }
      market += row.marketValueToman!;
    }

    final gap = market - carrying;
    final mnw = book.bookEquityToman + gap;
    return ZarMarketNetWorth(
      bookEquityToman: book.bookEquityToman,
      inventoryCarryingToman: carrying,
      inventoryMarketToman: market,
      unrealizedGapToman: gap,
      marketNetWorthToman: mnw,
      completeness: missing ||
              inv.completeness != ZarReportCompleteness.complete ||
              book.completeness != ZarReportCompleteness.complete
          ? ZarReportCompleteness.incomplete
          : ZarReportCompleteness.complete,
      note: missing
          ? 'نرخ بازار برای حداقل یک دارایی مالکانه موجود نیست — صفر فرض نشد.'
          : null,
    );
  }

  ZarGoldEquivalentCapital goldEquivalent({
    required ZarBookEquity book,
    required ZarMarketNetWorth market,
    required ZarOwnerCapitalStatement registered,
    required BigInt referenceRateTomanPerGram,
  }) {
    if (referenceRateTomanPerGram <= BigInt.zero) {
      return ZarGoldEquivalentCapital(
        referenceRateTomanPerGram: referenceRateTomanPerGram,
        bookEquityGrams: '0',
        marketNetWorthGrams: '0',
        registeredCapitalGrams: '0',
        completeness: ZarReportCompleteness.incomplete,
        note: 'نرخ مرجع طلا موجود نیست.',
      );
    }
    String grams(BigInt toman) {
      final t = ZarExactDecimal.parse(toman.toString());
      final r = ZarExactDecimal.parse(referenceRateTomanPerGram.toString());
      return t.divide(r, decimalPlaces: 6).toString();
    }

    return ZarGoldEquivalentCapital(
      referenceRateTomanPerGram: referenceRateTomanPerGram,
      bookEquityGrams: grams(book.bookEquityToman),
      marketNetWorthGrams: grams(market.marketNetWorthToman),
      registeredCapitalGrams: grams(registered.closingRegisteredCapitalToman),
      completeness: market.completeness,
    );
  }
}
