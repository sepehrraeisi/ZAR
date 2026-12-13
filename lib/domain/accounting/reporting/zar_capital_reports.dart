import '../../zar_domain_models.dart';
import '../zar_accounting_ledger_store.dart';
import '../zar_accounting_types.dart';
import 'zar_market_quote_selection.dart';
import 'zar_market_rate_quote.dart';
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

enum ZarMarketValuationStatus { complete, partial, unavailable }

/// C — Market net worth (managerial); unrealized gap outside official P&L.
///
/// Missing quotes must **not** silently substitute carrying cost into the
/// market total. Prefer [status] + [missingAssetKeys] + [bookValueSubtotalToman].
class ZarMarketNetWorth {
  const ZarMarketNetWorth({
    required this.bookEquityToman,
    required this.inventoryCarryingToman,
    required this.inventoryMarketToman,
    required this.unrealizedGapToman,
    required this.marketNetWorthToman,
    required this.completeness,
    required this.status,
    required this.carryingAttributed,
    this.missingAssetKeys = const [],
    this.bookValueSubtotalToman,
    this.quotedAssets = const [],
    this.note,
  });

  final BigInt bookEquityToman;
  /// Disclosed layer carrying. Zero here is not a measured carrying amount
  /// when [carryingAttributed] is false.
  final BigInt inventoryCarryingToman;
  final BigInt inventoryMarketToman;
  /// Disclosed only when [status] is complete. Otherwise zero is withheld,
  /// not a measured gap of zero.
  final BigInt unrealizedGapToman;
  /// Disclosed only when [status] is complete. Otherwise zero is withheld,
  /// not an authoritative market net worth.
  final BigInt marketNetWorthToman;
  final bool carryingAttributed;
  final ZarReportCompleteness completeness;
  final ZarMarketValuationStatus status;
  final List<String> missingAssetKeys;
  /// Book equity (carrying) subtotal clearly labeled when market is partial.
  final BigInt? bookValueSubtotalToman;
  final List<ZarMarketQuotedAsset> quotedAssets;
  final String? note;
}

class ZarMarketQuotedAsset {
  const ZarMarketQuotedAsset({
    required this.assetKey,
    required this.unitPriceToman,
    required this.quotedAt,
    required this.sourceKind,
    required this.unitLabel,
    this.fineness,
    this.sourceLabel,
    required this.marketValueToman,
  });

  final String assetKey;
  final BigInt unitPriceToman;
  final DateTime quotedAt;
  final ZarMarketRateSourceKind sourceKind;
  final String unitLabel;
  final String? fineness;
  final String? sourceLabel;
  final BigInt marketValueToman;
}

enum ZarGoldEquivalentDisplayUnit { toman, rial, g750, g999, usd }

/// Positive reference quotes for display conversion (never mutate books).
class ZarCapitalConversionQuotes {
  const ZarCapitalConversionQuotes({
    this.gold750TomanPerGram,
    this.gold999TomanPerGram,
    this.usdTomanPerUnit,
  });

  final BigInt? gold750TomanPerGram;
  final BigInt? gold999TomanPerGram;
  final BigInt? usdTomanPerUnit;
}

/// D — Gold/FX-equivalent display of capital concepts (display only).
class ZarGoldEquivalentCapital {
  const ZarGoldEquivalentCapital({
    required this.sourceTomanBook,
    required this.sourceTomanRegistered,
    required this.quotes,
    required this.completeness,
    this.sourceTomanMarket,
    this.marketAvailable = true,
    this.note,
  });

  /// Original TOMAN values preserved — never reconstructed from rounded grams.
  final BigInt sourceTomanBook;
  /// Null when market net worth is unavailable/partial — never substituted
  /// with book equity.
  final BigInt? sourceTomanMarket;
  final bool marketAvailable;
  final BigInt sourceTomanRegistered;
  final ZarCapitalConversionQuotes quotes;
  final ZarReportCompleteness completeness;
  final String? note;

  /// Backward-compatible field: grams at 750 reference when available.
  BigInt get referenceRateTomanPerGram =>
      quotes.gold750TomanPerGram ?? BigInt.zero;

  String get bookEquityGrams =>
      display(unit: ZarGoldEquivalentDisplayUnit.g750, toman: sourceTomanBook);

  String get marketNetWorthGrams {
    if (!marketAvailable || sourceTomanMarket == null) return 'unavailable';
    return display(
      unit: ZarGoldEquivalentDisplayUnit.g750,
      toman: sourceTomanMarket!,
    );
  }

  String get registeredCapitalGrams => display(
        unit: ZarGoldEquivalentDisplayUnit.g750,
        toman: sourceTomanRegistered,
      );

  String display({
    required ZarGoldEquivalentDisplayUnit unit,
    required BigInt toman,
    String? gramsField,
  }) {
    // Preserve signed TOMAN / IRR exactly — do not round-trip via grams.
    switch (unit) {
      case ZarGoldEquivalentDisplayUnit.toman:
        return toman.toString();
      case ZarGoldEquivalentDisplayUnit.rial:
        return (toman * BigInt.from(10)).toString();
      case ZarGoldEquivalentDisplayUnit.g750:
        return _divideExact(toman, quotes.gold750TomanPerGram);
      case ZarGoldEquivalentDisplayUnit.g999:
        return _divideExact(toman, quotes.gold999TomanPerGram);
      case ZarGoldEquivalentDisplayUnit.usd:
        return _divideExact(toman, quotes.usdTomanPerUnit);
    }
  }

  static String _divideExact(BigInt toman, BigInt? rate) {
    if (rate == null || rate <= BigInt.zero) return 'unavailable';
    final neg = toman < BigInt.zero;
    final abs = toman.abs();
    final t = ZarExactDecimal.parse(abs.toString());
    final r = ZarExactDecimal.parse(rate.toString());
    final g = t.divide(r, decimalPlaces: 6).toString();
    return neg ? '-$g' : g;
  }
}

class ZarCapitalReporting {
  ZarCapitalReporting(
    this.store, {
    this.scope = ZarAccountingEffectScope.confirmed,
  }) : _engine = ZarReportingEngine(store, scope: scope);

  final ZarAccountingLedgerStore store;
  final ZarAccountingEffectScope scope;
  final ZarReportingEngine _engine;

  ZarReportCompleteness get _scopeCompleteness {
    if (scope == ZarAccountingEffectScope.operational) {
      return ZarReportCompleteness.incomplete;
    }
    if (store.hasProvisionalEvents ||
        store.hasUnconfirmedOrDegradedEvents ||
        store.hasMissingSyncStatusEvents) {
      return ZarReportCompleteness.incomplete;
    }
    return ZarReportCompleteness.complete;
  }

  ZarOwnerCapitalStatement ownerCapitalStatement({DateTime? asOf}) {
    final capital = store.findRole(ZarAccountSystemRole.capital);
    final drawings = store.findRole(ZarAccountSystemRole.drawings);
    final openingEquity = store.findRole(ZarAccountSystemRole.openingEquity);

    BigInt roleBal(String? id) => id == null
        ? BigInt.zero
        : store.accountBalanceToman(id, asOf: asOf, scope: scope);

    final capitalBal = roleBal(capital?.accountId);
    final openingBal = roleBal(openingEquity?.accountId);

    var contributions = BigInt.zero;
    var withdrawals = BigInt.zero;
    for (final e in store.events.values) {
      if (asOf != null && e.effectiveAt.isAfter(asOf)) continue;
      if (!store.includesEvent(e.eventId, scope)) continue;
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
      openingCapitalToman: openingRegistered,
      contributionsToman: contributions,
      withdrawalsToman: withdrawals,
      closingRegisteredCapitalToman: closing,
      completeness: _scopeCompleteness,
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
    final reportDate = asOf ?? DateTime.now().toUtc();

    // Latest eligible quote at-or-before report date per asset.
    // Gold requires canonical gram units (no mithqal-as-grams).
    final byAsset = <String, ZarMarketRateQuote>{};
    for (final q in quotes) {
      final key = q.assetIdentity.key;
      if (!ZarMarketQuoteSelection.isEligibleForValuation(
        quote: q,
        assetKey: key,
        asOf: reportDate,
        workspaceId: store.workspaceId,
      )) {
        continue;
      }
      final prev = byAsset[key];
      if (prev == null || q.quotedAt.isAfter(prev.quotedAt)) {
        byAsset[key] = q;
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
    final missing = <String>[];
    final quotedAssets = <ZarMarketQuotedAsset>[];
    var carryingAttributed = true;

    for (final row in inv.rows) {
      if (row.asset.key == 'currency:TOMAN') continue;
      if (ZarExactDecimal.parse(row.ownedQuantity).unscaled == BigInt.zero) {
        continue;
      }
      if (!row.carryingAvailable) {
        carryingAttributed = false;
      } else {
        carrying += row.carryingCostToman;
      }
      final q = byAsset[row.asset.key];
      if (q == null || row.marketValueToman == null) {
        missing.add(row.asset.key);
        continue;
      }
      market += row.marketValueToman!;
      quotedAssets.add(
        ZarMarketQuotedAsset(
          assetKey: row.asset.key,
          unitPriceToman: q.unitPriceToman,
          quotedAt: q.quotedAt,
          sourceKind: q.sourceKind,
          unitLabel: q.unitLabel,
          fineness: q.fineness,
          sourceLabel: q.sourceLabel,
          marketValueToman: row.marketValueToman!,
        ),
      );
    }

    // A full quote set is not a valuation. The adjustment is book equity
    // plus market minus the carrying already inside that equity. Missing
    // carrying must not become zero, and a layer that does not match the
    // inventory control account must not be subtracted.
    final quotesCovered = missing.isEmpty;
    final inventoryReconciled = _inventoryCarryingReconciled(asOf);
    final adjustmentDisclosed =
        quotesCovered && carryingAttributed && inventoryReconciled;
    final gap = adjustmentDisclosed ? market - carrying : BigInt.zero;
    final ZarMarketValuationStatus status;
    if (adjustmentDisclosed) {
      status = ZarMarketValuationStatus.complete;
    } else if (quotedAssets.isEmpty) {
      status = ZarMarketValuationStatus.unavailable;
    } else {
      status = ZarMarketValuationStatus.partial;
    }

    final completeMarket =
        adjustmentDisclosed ? book.bookEquityToman + gap : BigInt.zero;

    final ledgerOk = book.completeness == ZarReportCompleteness.complete &&
        inv.completeness == ZarReportCompleteness.complete;

    final String? note;
    if (!quotesCovered) {
      note = 'نرخ بازار برای ${missing.join(', ')} در تاریخ گزارش موجود نیست — '
          'جمع بازار کامل ارائه نمی‌شود؛ زیرجمع دفتری جداگانه است.';
    } else if (!carryingAttributed) {
      note = 'نرخ‌ها پوشش داده شده‌اند، ولی بهای قابل انتساب در دسترس نیست. '
          'تعدیل و خالص ارزش روز اعلام نمی‌شود و صفر به‌جای بها گذاشته نشده است.';
    } else if (!inventoryReconciled) {
      note = 'نرخ‌ها پوشش داده شده‌اند، ولی بهای موجودی با حساب کنترل سازگار نیست. '
          'تعدیل بازار و خالص ارزش روز اعلام نمی‌شود.';
    } else if (!ledgerOk) {
      note = 'ارقام بازار با این دامنه سازگارند ولی نتیجه قطعی نیست.';
    } else {
      note = null;
    }

    return ZarMarketNetWorth(
      bookEquityToman: book.bookEquityToman,
      inventoryCarryingToman: carryingAttributed ? carrying : BigInt.zero,
      inventoryMarketToman: market,
      unrealizedGapToman: gap,
      marketNetWorthToman: completeMarket,
      carryingAttributed: carryingAttributed,
      completeness: adjustmentDisclosed && ledgerOk
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      status: status,
      missingAssetKeys: missing,
      bookValueSubtotalToman: book.bookEquityToman,
      quotedAssets: quotedAssets,
      note: note,
    );
  }

  bool _inventoryCarryingReconciled(DateTime? asOf) {
    final recon = _engine.controlReconciliation(asOf: asOf);
    for (final pair in recon.pairs) {
      if (!pair.name.startsWith('inventory:')) continue;
      if (!pair.available || !pair.matched) return false;
    }
    for (final row in recon.inventory) {
      final owned = ZarExactDecimal.parse(row.ownedQuantity).unscaled;
      if (row.contaminated || !row.quantityMatched) return false;
      if (!row.carryingAvailable && owned != BigInt.zero) return false;
    }
    return true;
  }

  ZarGoldEquivalentCapital goldEquivalent({
    required ZarBookEquity book,
    required ZarMarketNetWorth market,
    required ZarOwnerCapitalStatement registered,
    BigInt? referenceRateTomanPerGram,
    ZarCapitalConversionQuotes? quotes,
  }) {
    final q = quotes ??
        ZarCapitalConversionQuotes(
          gold750TomanPerGram: referenceRateTomanPerGram,
        );
    final missingRate = (q.gold750TomanPerGram == null ||
            q.gold750TomanPerGram! <= BigInt.zero) &&
        (q.gold999TomanPerGram == null || q.gold999TomanPerGram! <= BigInt.zero) &&
        (q.usdTomanPerUnit == null || q.usdTomanPerUnit! <= BigInt.zero);

    final marketOk = market.status == ZarMarketValuationStatus.complete;
    final basisComplete = market.completeness == ZarReportCompleteness.complete &&
        book.completeness == ZarReportCompleteness.complete &&
        registered.completeness == ZarReportCompleteness.complete;
    return ZarGoldEquivalentCapital(
      sourceTomanBook: book.bookEquityToman,
      sourceTomanMarket: marketOk ? market.marketNetWorthToman : null,
      marketAvailable: marketOk,
      sourceTomanRegistered: registered.closingRegisteredCapitalToman,
      quotes: q,
      completeness: marketOk && basisComplete && !missingRate
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: !marketOk
          ? 'ارزش روز بازار در دسترس نیست — معادل طلای بازار از حقوق دفتری یا از جمع ناقص ساخته نمی‌شود.'
          : (!basisComplete
              ? 'معادل طلا از ارقام همین دامنه است و نتیجه قطعی نیست.'
              : (missingRate ? 'نرخ مرجع تبدیل موجود نیست.' : null)),
    );
  }
}
