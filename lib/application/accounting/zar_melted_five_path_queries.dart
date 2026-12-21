import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_permission_gate.dart';

/// Canonical melted-gold five-path read model (E2-C5).
///
/// Reads the one ledger, C1 lot/assay overlay, C3 bindings, and
/// [ZarReportingEngine]. Display conversion posts nothing.
class ZarMeltedFivePathQueries {
  const ZarMeltedFivePathQueries();

  ZarMeltedFivePathSnapshot project({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
    bool meltedOnlyWorkspace = false,
    DateTime? now,
  }) {
    final deny = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo.workspaceId,
    );
    if (!deny.allowed) {
      return ZarMeltedFivePathSnapshot.unavailable(
        deny.denialFa ?? 'دسترسی مجاز نیست.',
      );
    }
    if (!accountingRepo.isReady) {
      return ZarMeltedFivePathSnapshot.unavailable('دفتر حسابداری آماده نیست.');
    }

    final store = accountingRepo.memoryStore;
    final engine = ZarReportingEngine(store, scope: scope);
    final reports = ZarAccountingReports(store, scope: scope);
    final marketPrices = <String, BigInt>{
      for (final q in quotes)
        if (q.assetIdentity.isMeltedGold) q.assetIdentity.key: q.unitPriceToman,
    };
    final valuation = engine.inventoryValuation(
      asOf: asOf,
      marketUnitPriceByAssetKey: marketPrices.isEmpty ? null : marketPrices,
    );
    final lots = accountingRepo.db.loadMeltedLotsInternal(workspaceId);
    final bindings = accountingRepo.db.loadMeltedLotBindings(workspaceId);
    final clock = (now ?? DateTime.now()).toUtc();

    final ownedByFineness = <String, String>{};
    final nativePools = <ZarMeltedNativePoolRow>[];
    final keys = <String>{
      for (final m in store.movements.values)
        if (m.assetIdentity.isMeltedGold) m.assetIdentity.key,
      for (final lot in lots.values) lot.economicAssetKey,
    };
    var pureTotal = ZarExactDecimal.parse('0');
    var eq750Total = ZarExactDecimal.parse('0');
    for (final key in keys.toList()..sort()) {
      final identity = ZarAssetIdentity.parse(key);
      if (!identity.isMeltedGold) continue;
      var owned = ZarExactDecimal.parse('0');
      var custody = ZarExactDecimal.parse('0');
      var physical = ZarExactDecimal.parse('0');
      final boxes = <String>{
        if (cashboxId != null && cashboxId.trim().isNotEmpty) cashboxId.trim(),
        if (cashboxId == null || cashboxId.trim().isEmpty)
          for (final m in store.movements.values)
            if (m.assetIdentity.key == key) m.cashboxId,
      };
      for (final box in boxes) {
        owned = owned.add(
          ZarExactDecimal.parseSigned(
            store.cashboxQuantity(
              cashboxId: box,
              identity: identity,
              ownershipFilter: ZarOwnershipKind.owned,
              asOf: asOf,
              scope: scope,
            ),
          ),
        );
        custody = custody.add(
          ZarExactDecimal.parseSigned(
            store.cashboxQuantity(
              cashboxId: box,
              identity: identity,
              ownershipFilter: ZarOwnershipKind.consignment,
              asOf: asOf,
              scope: scope,
            ),
          ),
        );
        physical = physical.add(
          ZarExactDecimal.parseSigned(
            store.cashboxQuantity(
              cashboxId: box,
              identity: identity,
              asOf: asOf,
              scope: scope,
            ),
          ),
        );
      }
      if (owned.unscaled == BigInt.zero &&
          custody.unscaled == BigInt.zero &&
          physical.unscaled == BigInt.zero) {
        continue;
      }
      final fineness = key.startsWith('gold:') ? key.substring(5) : key;
      ownedByFineness[fineness] = owned.toString();
      final finenessInt = int.tryParse(fineness);
      String? pure;
      String? eq750;
      if (finenessInt != null && owned.unscaled > BigInt.zero) {
        pure = ZarMeltedQuotationMath.pureGoldGrams(
          actualAlloyGrams: owned.toString(),
          fineness: finenessInt,
        );
        eq750 = ZarMeltedQuotationMath.equivalentGramsDisplay(
          actualAlloyGrams: owned.toString(),
          fineness: finenessInt,
          referenceFineness: 750,
        );
        pureTotal = pureTotal.add(ZarExactDecimal.parse(pure));
        eq750Total = eq750Total.add(ZarExactDecimal.parse(eq750));
      }
      final valRow = valuation.rows.where((r) => r.asset.key == key);
      final carryingAvailable =
          valRow.isNotEmpty && valRow.first.carryingAvailable;
      nativePools.add(
        ZarMeltedNativePoolRow(
          assetIdentityKey: key,
          fineness: fineness,
          ownedGrams: owned.toString(),
          custodyGrams: custody.toString(),
          physicalGrams: physical.toString(),
          pureGoldGrams: pure,
          equivalent750Grams: eq750,
          carryingToman: carryingAvailable
              ? valRow.first.carryingCostToman
              : null,
          carryingAvailable: carryingAvailable,
          wacToman: carryingAvailable
              ? valRow.first.weightedAverageUnitCost
              : null,
          marketValueToman: valRow.isEmpty
              ? null
              : valRow.first.marketValueToman,
          unrealizedDifferenceToman: valRow.isEmpty
              ? null
              : valRow.first.unrealizedDifferenceToman,
        ),
      );
    }

    final lotRows = <ZarMeltedLotInventoryRow>[];
    var pendingAssayCount = 0;
    var mismatchCount = 0;
    for (final lot in lots.values) {
      if (cashboxId != null &&
          cashboxId.trim().isNotEmpty &&
          lot.cashboxId != cashboxId.trim()) {
        continue;
      }
      final assays = accountingRepo.db.loadMeltedAssaysInternal(
        workspaceId: workspaceId,
        lotId: lot.lotId,
      );
      final pending = assays.any(
        (a) => a.status == ZarMeltedAssayStatus.pending,
      );
      if (pending) pendingAssayCount += 1;
      if (lot.assayMismatchNoted) mismatchCount += 1;
      final remaining = accountingRepo.meltedLotRemainingGrams(lot.lotId);
      lotRows.add(
        ZarMeltedLotInventoryRow(
          lotId: lot.lotId,
          economicAssetKey: lot.economicAssetKey,
          declaredFineness: lot.declaredFineness,
          remainingGrams: remaining,
          cashboxId: lot.cashboxId,
          ownership: lot.ownership,
          pendingAssay: pending,
          assayMismatchNoted: lot.assayMismatchNoted,
          assayIds: [for (final a in assays) a.assayId],
          boundEventIds: [
            for (final b in bindings)
              if (b.lotId == lot.lotId) b.eventId,
          ],
        ),
      );
    }

    final personGold = <ZarMeltedPersonBalanceRow>[];
    final personToman = <ZarMeltedPersonBalanceRow>[];
    for (final o in store.obligations.values) {
      if (!store.includesEvent(o.eventId, scope)) continue;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
        asOf: asOf,
      );
      if (!scoped.isOpenForScope) continue;
      if (o.assetIdentity.isMeltedGold) {
        personGold.add(
          ZarMeltedPersonBalanceRow(
            personId: o.personId,
            assetIdentityKey: o.assetIdentity.key,
            remainingQuantity: scoped.remainingQuantity,
            direction: o.direction,
            economicKind: o.economicKind,
            unitLabel: 'g',
          ),
        );
      } else if (o.assetIdentity.key == 'currency:TOMAN') {
        personToman.add(
          ZarMeltedPersonBalanceRow(
            personId: o.personId,
            assetIdentityKey: o.assetIdentity.key,
            remainingQuantity: scoped.remainingQuantity,
            direction: o.direction,
            economicKind: o.economicKind,
            unitLabel: 'TOMAN',
          ),
        );
      }
    }

    final quoteRows = <ZarMeltedQuoteVisibility>[];
    for (final q in quotes) {
      if (!q.assetIdentity.isMeltedGold) continue;
      final age = clock.difference(q.quotedAt.toUtc());
      final stale = age > const Duration(hours: 24);
      quoteRows.add(
        ZarMeltedQuoteVisibility(
          quoteId: q.quoteId,
          assetIdentityKey: q.assetIdentity.key,
          unitPriceToman: q.unitPriceToman,
          sourceKind: q.sourceKind.name,
          sourceLabel: q.sourceLabel,
          quotedAt: q.quotedAt.toUtc(),
          available: true,
          stale: stale,
          basisLabel: [
            if ((q.fineness ?? '').trim().isNotEmpty) 'عیار ${q.fineness}',
            q.unitLabel,
          ].join(' / '),
        ),
      );
    }
    if (quoteRows.isEmpty) {
      quoteRows.add(
        const ZarMeltedQuoteVisibility(
          quoteId: '',
          assetIdentityKey: '',
          unitPriceToman: null,
          sourceKind: '',
          sourceLabel: null,
          quotedAt: null,
          available: false,
          stale: false,
          basisLabel: '',
        ),
      );
    }

    final canSensitive = permissions.canViewSensitiveFinancial;
    final pl = canSensitive ? engine.profitAndLoss(asOf: asOf) : null;
    final gl = reports.manufacturedGoldGlReconciliation();
    final confirmedEngine = ZarReportingEngine(
      store,
      scope: ZarAccountingEffectScope.confirmed,
    );
    final operationalEngine = ZarReportingEngine(
      store,
      scope: ZarAccountingEffectScope.operational,
    );

    final incomplete =
        store.hasProvisionalEvents ||
        store.hasUnconfirmedOrDegradedEvents ||
        store.hasMissingSyncStatusEvents ||
        nativePools.any((p) => !p.carryingAvailable && p.ownedGrams != '0');

    return ZarMeltedFivePathSnapshot(
      available: true,
      reasonFa: incomplete
          ? 'گزارش ناقص است؛ مانده ناموجود صفر نمایش داده نمی‌شود.'
          : null,
      meltedOnlyWorkspace: meltedOnlyWorkspace,
      ownedByFineness: ownedByFineness,
      nativePools: nativePools,
      pureGoldGramsTotal: nativePools.isEmpty ? null : pureTotal.toString(),
      equivalent750GramsTotal: nativePools.isEmpty
          ? null
          : eq750Total.toString(),
      lots: lotRows,
      pendingAssayCount: pendingAssayCount,
      assayMismatchCount: mismatchCount,
      goldObligations: personGold,
      tomanObligations: personToman,
      quotes: quoteRows,
      profitAndLossToman: pl?.netProfit,
      grossProfitToman: pl?.grossProfit,
      salesRevenueToman: pl?.netSales,
      cogsToman: pl?.cogs,
      capitalVisible: canSensitive,
      inventoryGoldGlToman: gl.inventoryGoldGlToman,
      meltedCarryingToman: gl.meltedCarryingToman,
      glMatched: gl.matched,
      glAvailable: gl.available,
      confirmedCashToman: confirmedEngine.cashOnHandToman(),
      operationalCashToman: operationalEngine.cashOnHandToman(),
      incomplete: incomplete,
      scope: scope,
      dashboardFa: _dashboardFa(
        ownedByFineness: ownedByFineness,
        pure: nativePools.isEmpty ? null : pureTotal.toString(),
        eq750: nativePools.isEmpty ? null : eq750Total.toString(),
        pendingAssayCount: pendingAssayCount,
        quotes: quoteRows,
        goldObligations: personGold,
        tomanObligations: personToman,
        incomplete: incomplete,
        capitalVisible: canSensitive,
        profitAndLossToman: pl?.netProfit,
      ),
      inventoryFa: _inventoryFa(lotRows, nativePools),
      reportsFa: _reportsFa(
        nativePools: nativePools,
        goldObligations: personGold,
        tomanObligations: personToman,
        quotes: quoteRows,
        capitalVisible: canSensitive,
        salesRevenueToman: pl?.netSales,
        cogsToman: pl?.cogs,
        grossProfitToman: pl?.grossProfit,
        inventoryGoldGlToman: gl.inventoryGoldGlToman,
        meltedCarryingToman: gl.meltedCarryingToman,
        glAvailable: gl.available,
        glMatched: gl.matched,
        confirmedCashToman: confirmedEngine.cashOnHandToman(),
        operationalCashToman: operationalEngine.cashOnHandToman(),
        incomplete: incomplete,
        scope: scope,
      ),
    );
  }

  String _dashboardFa({
    required Map<String, String> ownedByFineness,
    required String? pure,
    required String? eq750,
    required int pendingAssayCount,
    required List<ZarMeltedQuoteVisibility> quotes,
    required List<ZarMeltedPersonBalanceRow> goldObligations,
    required List<ZarMeltedPersonBalanceRow> tomanObligations,
    required bool incomplete,
    required bool capitalVisible,
    required BigInt? profitAndLossToman,
  }) {
    final parts = <String>[
      for (final e in ownedByFineness.entries) '${e.value}g ${e.key}',
    ];
    if (parts.isEmpty) {
      parts.add(incomplete ? 'ناموجود' : '—');
    }
    if (eq750 != null) parts.add('معادل ۷۵۰: ${eq750}g');
    if (pure != null) parts.add('طلای خالص: ${pure}g');
    if (pendingAssayCount > 0) {
      parts.add('ری‌گیری معلق: $pendingAssayCount');
    }
    final quote = quotes.first;
    if (!quote.available) {
      parts.add('مظنه: ناموجود');
    } else if (quote.stale) {
      parts.add('مظنه کهنه');
    } else {
      parts.add(
        'مظنه ${quote.unitPriceToman} (${quote.sourceLabel ?? quote.sourceKind}'
        '${quote.basisLabel.isEmpty ? '' : ' · ${quote.basisLabel}'}'
        '${quote.quotedAt == null ? '' : ' · ${quote.quotedAt!.toIso8601String()}'})',
      );
    }
    if (goldObligations.isNotEmpty) {
      parts.add('تعهد طلا: ${goldObligations.length}');
    }
    if (tomanObligations.isNotEmpty) {
      parts.add('تعهد تومان: ${tomanObligations.length}');
    }
    if (capitalVisible && profitAndLossToman != null) {
      parts.add('سود: $profitAndLossToman');
    }
    if (incomplete) {
      parts.add('ناقص');
    }
    return parts.join(' · ');
  }

  String _inventoryFa(
    List<ZarMeltedLotInventoryRow> lots,
    List<ZarMeltedNativePoolRow> pools,
  ) {
    if (lots.isEmpty && pools.isEmpty) return '—';
    final lotBits = [
      for (final lot in lots.take(4))
        '${lot.lotId} ${lot.remainingGrams}g ${lot.declaredFineness} ${lot.cashboxId}',
    ];
    final poolBits = [
      for (final p in pools)
        'موجودی طلا ${p.ownedGrams}g / طلای امانی ${p.custodyGrams}g / موجودی فیزیکی ${p.physicalGrams}g ${p.fineness}',
    ];
    return [...poolBits, ...lotBits].join(' · ');
  }

  String _reportsFa({
    required List<ZarMeltedNativePoolRow> nativePools,
    required List<ZarMeltedPersonBalanceRow> goldObligations,
    required List<ZarMeltedPersonBalanceRow> tomanObligations,
    required List<ZarMeltedQuoteVisibility> quotes,
    required bool capitalVisible,
    required BigInt? salesRevenueToman,
    required BigInt? cogsToman,
    required BigInt? grossProfitToman,
    required BigInt? inventoryGoldGlToman,
    required BigInt? meltedCarryingToman,
    required bool glAvailable,
    required bool glMatched,
    required BigInt? confirmedCashToman,
    required BigInt? operationalCashToman,
    required bool incomplete,
    required ZarAccountingEffectScope scope,
  }) {
    final parts = <String>[
      'دامنه ${scope.name}',
      if (incomplete) 'گزارش ناقص' else 'گزارش کامل',
      for (final p in nativePools)
        'عیار ${p.fineness} موجودی طلا ${p.ownedGrams}g'
            '${p.equivalent750Grams == null ? '' : ' · معادل ۷۵۰ ${p.equivalent750Grams}g'}'
            '${p.pureGoldGrams == null ? '' : ' · خالص ${p.pureGoldGrams}g'}'
            ' · بهای دفتری ${p.carryingAvailable ? p.carryingToman : 'ناموجود'}'
            ' · میانگین موزون ${p.carryingAvailable && p.wacToman != null ? p.wacToman : 'ناموجود'}'
            ' · ارزش بازار ${p.marketValueToman ?? 'ناموجود'}',
      'تعهد طلا: ${goldObligations.length}',
      'تعهد تومان: ${tomanObligations.length}',
      quotes.first.available
          ? 'مظنه ${quotes.first.unitPriceToman}'
          : 'مظنه: ناموجود',
      'نقد قطعی ${confirmedCashToman ?? 'ناموجود'}',
      'نقد عملیاتی ${operationalCashToman ?? 'ناموجود'}',
    ];
    if (capitalVisible) {
      parts.add('فروش خالص ${salesRevenueToman ?? 'ناموجود'}');
      parts.add('بهای تمام‌شده ${cogsToman ?? 'ناموجود'}');
      parts.add('سود تحقق‌یافته ${grossProfitToman ?? 'ناموجود'}');
    }
    if (glAvailable) {
      parts.add(
        'دفترکل طلا ${inventoryGoldGlToman ?? 'ناموجود'} · بهای آب‌شده ${meltedCarryingToman ?? 'ناموجود'}'
        '${glMatched ? ' · تطبیق' : ' · مغایرت'}',
      );
    } else {
      parts.add('تطبیق دفترکل: ناموجود');
    }
    return parts.join(' · ');
  }
}

class ZarMeltedFivePathSnapshot {
  const ZarMeltedFivePathSnapshot({
    required this.available,
    required this.reasonFa,
    required this.meltedOnlyWorkspace,
    required this.ownedByFineness,
    required this.nativePools,
    required this.pureGoldGramsTotal,
    required this.equivalent750GramsTotal,
    required this.lots,
    required this.pendingAssayCount,
    required this.assayMismatchCount,
    required this.goldObligations,
    required this.tomanObligations,
    required this.quotes,
    required this.profitAndLossToman,
    required this.grossProfitToman,
    required this.salesRevenueToman,
    required this.cogsToman,
    required this.capitalVisible,
    required this.inventoryGoldGlToman,
    required this.meltedCarryingToman,
    required this.glMatched,
    required this.glAvailable,
    required this.confirmedCashToman,
    required this.operationalCashToman,
    required this.incomplete,
    required this.scope,
    required this.dashboardFa,
    required this.inventoryFa,
    required this.reportsFa,
  });

  factory ZarMeltedFivePathSnapshot.unavailable(String reasonFa) =>
      ZarMeltedFivePathSnapshot(
        available: false,
        reasonFa: reasonFa,
        meltedOnlyWorkspace: false,
        ownedByFineness: const {},
        nativePools: const [],
        pureGoldGramsTotal: null,
        equivalent750GramsTotal: null,
        lots: const [],
        pendingAssayCount: 0,
        assayMismatchCount: 0,
        goldObligations: const [],
        tomanObligations: const [],
        quotes: const [],
        profitAndLossToman: null,
        grossProfitToman: null,
        salesRevenueToman: null,
        cogsToman: null,
        capitalVisible: false,
        inventoryGoldGlToman: null,
        meltedCarryingToman: null,
        glMatched: false,
        glAvailable: false,
        confirmedCashToman: null,
        operationalCashToman: null,
        incomplete: true,
        scope: ZarAccountingEffectScope.operational,
        dashboardFa: 'ناموجود',
        inventoryFa: 'ناموجود',
        reportsFa: 'ناموجود',
      );

  final bool available;
  final String? reasonFa;
  final bool meltedOnlyWorkspace;
  final Map<String, String> ownedByFineness;
  final List<ZarMeltedNativePoolRow> nativePools;
  final String? pureGoldGramsTotal;
  final String? equivalent750GramsTotal;
  final List<ZarMeltedLotInventoryRow> lots;
  final int pendingAssayCount;
  final int assayMismatchCount;
  final List<ZarMeltedPersonBalanceRow> goldObligations;
  final List<ZarMeltedPersonBalanceRow> tomanObligations;
  final List<ZarMeltedQuoteVisibility> quotes;
  final BigInt? profitAndLossToman;
  final BigInt? grossProfitToman;
  final BigInt? salesRevenueToman;
  final BigInt? cogsToman;
  final bool capitalVisible;
  final BigInt? inventoryGoldGlToman;
  final BigInt? meltedCarryingToman;
  final bool glMatched;
  final bool glAvailable;
  final BigInt? confirmedCashToman;
  final BigInt? operationalCashToman;
  final bool incomplete;
  final ZarAccountingEffectScope scope;
  final String dashboardFa;
  final String inventoryFa;
  final String reportsFa;
}

class ZarMeltedNativePoolRow {
  const ZarMeltedNativePoolRow({
    required this.assetIdentityKey,
    required this.fineness,
    required this.ownedGrams,
    required this.custodyGrams,
    required this.physicalGrams,
    required this.pureGoldGrams,
    required this.equivalent750Grams,
    required this.carryingToman,
    required this.carryingAvailable,
    required this.wacToman,
    required this.marketValueToman,
    required this.unrealizedDifferenceToman,
  });

  final String assetIdentityKey;
  final String fineness;
  final String ownedGrams;
  final String custodyGrams;
  final String physicalGrams;
  final String? pureGoldGrams;
  final String? equivalent750Grams;
  final BigInt? carryingToman;
  final bool carryingAvailable;
  final BigInt? wacToman;
  final BigInt? marketValueToman;
  final BigInt? unrealizedDifferenceToman;
}

class ZarMeltedLotInventoryRow {
  const ZarMeltedLotInventoryRow({
    required this.lotId,
    required this.economicAssetKey,
    required this.declaredFineness,
    required this.remainingGrams,
    required this.cashboxId,
    required this.ownership,
    required this.pendingAssay,
    required this.assayMismatchNoted,
    required this.assayIds,
    required this.boundEventIds,
  });

  final String lotId;
  final String economicAssetKey;
  final String declaredFineness;
  final String remainingGrams;
  final String cashboxId;
  final ZarOwnershipKind ownership;
  final bool pendingAssay;
  final bool assayMismatchNoted;
  final List<String> assayIds;
  final List<String> boundEventIds;
}

class ZarMeltedPersonBalanceRow {
  const ZarMeltedPersonBalanceRow({
    required this.personId,
    required this.assetIdentityKey,
    required this.remainingQuantity,
    required this.direction,
    required this.economicKind,
    required this.unitLabel,
  });

  final String personId;
  final String assetIdentityKey;
  final String remainingQuantity;
  final ZarObligationDirection direction;
  final ZarObligationEconomicKind economicKind;
  final String unitLabel;
}

class ZarMeltedQuoteVisibility {
  const ZarMeltedQuoteVisibility({
    required this.quoteId,
    required this.assetIdentityKey,
    required this.unitPriceToman,
    required this.sourceKind,
    required this.sourceLabel,
    required this.quotedAt,
    required this.available,
    required this.stale,
    required this.basisLabel,
  });

  final String quoteId;
  final String assetIdentityKey;
  final BigInt? unitPriceToman;
  final String sourceKind;
  final String? sourceLabel;
  final DateTime? quotedAt;
  final bool available;
  final bool stale;
  final String basisLabel;
}
