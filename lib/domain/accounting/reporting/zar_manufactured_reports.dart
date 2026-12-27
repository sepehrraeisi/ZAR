import '../../zar_domain_models.dart';
import '../zar_accounting_ledger_store.dart';
import '../zar_accounting_types.dart';
import '../zar_asset_identity.dart';
import '../zar_cost_layer_reconciliation.dart';
import '../zar_manufactured_piece.dart';
import '../zar_obligation_scope.dart';
import 'zar_report_models.dart';
import 'zar_report_period.dart';
import 'zar_reporting_engine.dart';

/// Manufactured-gold projections over the one E1 ledger (B5.1).
///
/// Does **not** invent a second reporting engine. Commercial worksheet values
/// are never treated as accounting gross profit.
abstract final class ZarManufacturedReports {
  /// Dashboard projections for unique-piece manufactured activity.
  static ZarManufacturedDashboardReport dashboard({
    required ZarAccountingLedgerStore store,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    Map<String, ZarManufacturedPieceRecord>? catalogByIdentityKey,
    DateTime? asOf,
  }) {
    final inv = inventory(
      store: store,
      scope: scope,
      catalogByIdentityKey: catalogByIdentityKey,
      asOf: asOf,
    );
    final profitability = pieceProfitability(
      store: store,
      scope: scope,
      period: null,
      asOf: asOf,
    );

    var ownedCount = 0;
    var netAlloy = ZarExactDecimal.parse('0');
    var carrying = BigInt.zero;
    var carryingAvailable = true;
    for (final row in inv.rows) {
      if (!row.isOwned) continue;
      ownedCount += row.pieceCount;
      if (row.netAlloyGrams != null) {
        netAlloy = netAlloy.add(ZarExactDecimal.parse(row.netAlloyGrams!));
      }
      if (!row.carryingAvailable) {
        carryingAvailable = false;
      } else {
        carrying += row.carryingCostToman;
      }
    }

    var openPurchase = 0;
    var openSale = 0;
    var ar = BigInt.zero;
    var ap = BigInt.zero;
    var obligationIncomplete = false;
    for (final o in store.obligations.values) {
      if (o.workspaceId != store.workspaceId) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      final linkedMfg = _linkedManufacturedTrade(store, o.linkedTradeId);
      final assetIsMfg = o.assetIdentity.isManufacturedGold;
      if (!assetIsMfg && !linkedMfg) continue;

      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
        asOf: asOf,
      );
      if (scoped.isUnsafe) {
        obligationIncomplete = true;
        continue;
      }
      if (scoped.remainingUnscaled == BigInt.zero) continue;

      // Open purchase/sale counts use the physical manufactured asset direction —
      // never the TOMAN counterpart of the same trade.
      if (assetIsMfg &&
          o.economicKind == ZarObligationEconomicKind.executoryTrade) {
        if (o.direction == ZarObligationDirection.receive) {
          openPurchase++;
        } else if (o.direction == ZarObligationDirection.deliver) {
          openSale++;
        }
      }
      if (o.assetIdentity.key == 'currency:TOMAN' && linkedMfg) {
        if (o.isRecognizedReceivable) ar += scoped.remainingUnscaled;
        if (o.isRecognizedPayable) ap += scoped.remainingUnscaled;
      }
    }

    final sold = profitability.soldPieceCount;
    final returned = profitability.returnedPieceCount;
    final incomplete = !carryingAvailable ||
        obligationIncomplete ||
        inv.completeness != ZarReportCompleteness.complete ||
        profitability.completeness != ZarReportCompleteness.complete ||
        store.hasProvisionalEvents;

    return ZarManufacturedDashboardReport(
      ownedPieceCount: ownedCount,
      ownedNetAlloyGrams: netAlloy.toString(),
      ownedCarryingCostToman: carryingAvailable ? carrying : null,
      carryingAvailable: carryingAvailable,
      soldPieceCount: sold,
      returnedPieceCount: returned,
      openPurchaseObligations: openPurchase,
      openSaleObligations: openSale,
      recognizedReceivableToman: ar,
      recognizedPayableToman: ap,
      recognizedRevenueToman: profitability.totalRevenueToman,
      recognizedGoodsRevenueToman: _netComponentRevenue(
        store,
        scope: scope,
        asOf: asOf,
        wage: false,
      ),
      recognizedWageRevenueToman: _netComponentRevenue(
        store,
        scope: scope,
        asOf: asOf,
        wage: true,
      ),
      actualSidCogsToman: profitability.totalCogsToman,
      grossProfitToman: profitability.totalGrossProfitToman,
      completeness: incomplete
          ? ZarReportCompleteness.incomplete
          : ZarReportCompleteness.complete,
      note: incomplete
          ? 'شواهد مصنوعات ناقص است؛ صفر پولی به‌جای مقدار ناموجود گذاشته نشده است.'
          : null,
    );
  }

  static BigInt _accountNetCredit(
    ZarAccountingLedgerStore store, {
    required String code,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    final ids = store.accounts.values
        .where((a) => a.workspaceId == store.workspaceId && a.code == code)
        .map((a) => a.accountId)
        .toSet();
    var credit = BigInt.zero;
    var debit = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.workspaceId != store.workspaceId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
      for (final line in j.lines) {
        if (!ids.contains(line.accountId)) continue;
        credit += line.creditToman;
        debit += line.debitToman;
      }
    }
    return credit - debit;
  }

  /// Net goods/wage after the accepted contra-revenue return convention.
  ///
  /// Original 4100/4500 credits stay on those accounts. Full unique-piece
  /// returns debit 4190 for the original consideration. Net component oracles
  /// allocate that return using the original sale journal lineage.
  static BigInt _netComponentRevenue(
    ZarAccountingLedgerStore store, {
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
    required bool wage,
  }) {
    final code = wage ? '4500' : '4100';
    var net = _accountNetCredit(
      store,
      code: code,
      scope: scope,
      asOf: asOf,
    );
    for (final event in store.events.values) {
      if (event.economicType != ZarSettlementEconomicType.saleReturn) continue;
      if (!store.includesEvent(event.eventId, scope)) continue;
      if (asOf != null && event.effectiveAt.isAfter(asOf)) continue;
      final originalId = _returnOfOriginalEventId(store, event.eventId);
      if (originalId == null) continue;
      var goods = BigInt.zero;
      var wageAmt = BigInt.zero;
      var tx14 = false;
      for (final j in store.journals.values) {
        if (j.eventId != originalId) continue;
        if ((j.memo ?? '').contains('tx14:1')) tx14 = true;
        for (final line in j.lines) {
          final acct = store.accounts[line.accountId];
          if (acct?.code == '4100') goods += line.creditToman;
          if (acct?.code == '4500') wageAmt += line.creditToman;
        }
      }
      if (!tx14 && wageAmt == BigInt.zero) {
        // Accepted B4 one-amount posting: the whole return belongs to goods.
        if (!wage) {
          for (final j in store.journals.values) {
            if (j.eventId != event.eventId) continue;
            for (final line in j.lines) {
              final acct = store.accounts[line.accountId];
              if (acct?.code == '4190') net -= line.debitToman;
            }
          }
        }
        continue;
      }
      net -= wage ? wageAmt : goods;
    }
    return net;
  }

  /// Cashbox/inventory rows for manufactured identities only.
  static ZarManufacturedInventoryReport inventory({
    required ZarAccountingLedgerStore store,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    Map<String, ZarManufacturedPieceRecord>? catalogByIdentityKey,
    DateTime? asOf,
  }) {
    final rows = <ZarManufacturedInventoryRow>[];
    var incomplete = store.hasProvisionalEvents;
    final keys = <String>{};
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey.startsWith(ZarAssetIdentity.manufacturedPiecePrefix) ||
          layer.assetIdentityKey.startsWith(ZarAssetIdentity.manufacturedSkuPrefix)) {
        keys.add(layer.assetIdentityKey);
      }
    }
    for (final m in store.movements.values) {
      if (m.assetIdentity.isManufacturedGold) {
        keys.add(m.assetIdentity.key);
      }
    }
    // Historical / disabled assets with movements stay visible.
    for (final key in keys.toList()..sort()) {
      final identity = ZarAssetIdentity.parse(key);
      final catalog = catalogByIdentityKey?[key];
      var ownedQty = ZarExactDecimal.parse('0');
      var custodyQty = ZarExactDecimal.parse('0');
      String? location;
      ZarOwnershipKind? ownership;
      final boxes = <String>{};
      for (final m in store.movements.values) {
        if (m.assetIdentity.key != key) continue;
        boxes.add(m.cashboxId);
      }
      for (final box in boxes) {
        final o = store.cashboxQuantity(
          cashboxId: box,
          identity: identity,
          ownershipFilter: ZarOwnershipKind.owned,
          asOf: asOf,
          scope: scope,
        );
        final c = store.cashboxQuantity(
          cashboxId: box,
          identity: identity,
          ownershipFilter: ZarOwnershipKind.consignment,
          asOf: asOf,
          scope: scope,
        );
        final oDec = ZarExactDecimal.parseSigned(o);
        final cDec = ZarExactDecimal.parseSigned(c);
        if (oDec.unscaled != BigInt.zero) {
          ownedQty = ownedQty.add(oDec);
          location ??= box;
          ownership = ZarOwnershipKind.owned;
        }
        if (cDec.unscaled != BigInt.zero) {
          custodyQty = custodyQty.add(cDec);
          location ??= box;
          ownership ??= ZarOwnershipKind.consignment;
        }
      }

      final reconciled = ZarCostLayerReconciliation.reconcile(
        store: store,
        asset: identity,
        scope: scope,
      );
      final disclose = reconciled.carryingCostToman != null &&
          reconciled.quantityMatched &&
          !reconciled.contaminated;
      var carryingAvailable = true;
      var carrying = BigInt.zero;
      if (asOf != null) {
        // Historical as-of for shared inventory_gold is incomplete when mixed.
        carryingAvailable = false;
        incomplete = true;
      } else if (disclose) {
        carrying = reconciled.carryingCostToman!;
      } else if (ownedQty.unscaled != BigInt.zero ||
          custodyQty.unscaled != BigInt.zero ||
          reconciled.contaminated) {
        carryingAvailable = false;
        incomplete = true;
      }

      final isOwned = ownedQty.unscaled != BigInt.zero;
      // Do not list zero-owned sold pieces as inventory rows unless custody.
      if (!isOwned && custodyQty.unscaled == BigInt.zero) {
        continue;
      }

      // Unique-piece day-1 is SID only. A persisted non-SID method is corrupt
      // evidence: do not disclose its carrying as a complete zero or a usable cost.
      final method = store.costLayerForAsset(key)?.method;
      if ((identity.isManufacturedPiece || identity.isManufacturedSku) &&
          method != null &&
          method != 'specific_identification') {
        carryingAvailable = false;
        carrying = BigInt.zero;
        incomplete = true;
      }

      rows.add(
        ZarManufacturedInventoryRow(
          asset: identity,
          locationCashboxId: location,
          ownership: ownership ?? ZarOwnershipKind.owned,
          isOwned: isOwned,
          ownedQuantity: ownedQty.toString(),
          custodyQuantity: custodyQty.toString(),
          pieceCount: identity.isManufacturedPiece
              ? (isOwned ? 1 : 0)
              : int.tryParse(ownedQty.toString().split('.').first) ?? 0,
          netAlloyGrams: catalog?.netAlloyGrams,
          grossGrams: catalog?.grossGrams,
          nonMetalGrams: catalog?.nonMetalGrams,
          fineness: catalog?.fineness,
          pureMetalGrams: catalog?.pureMetalGrams,
          carryingCostToman: carrying,
          carryingAvailable: carryingAvailable,
          costMethod: store.costLayerForAsset(key)?.method,
          catalogBound: catalog != null,
        ),
      );
      if (catalog == null && identity.isManufacturedPiece) {
        incomplete = true;
      }
    }

    return ZarManufacturedInventoryReport(
      rows: rows,
      completeness: incomplete
          ? ZarReportCompleteness.incomplete
          : ZarReportCompleteness.complete,
      note: incomplete
          ? 'کاتالوگ یا بهای تاریخی ناقص — موجودی فروخته‌شده به‌عنوان ملکی شمارش نشده است.'
          : null,
    );
  }

  /// Piece-level attributable revenue / SID COGS / returns / GP.
  static ZarManufacturedProfitabilityReport pieceProfitability({
    required ZarAccountingLedgerStore store,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    ZarReportPeriod? period,
    DateTime? asOf,
  }) {
    final engine = ZarReportingEngine(store, scope: scope);
    final revenueIds = store.accounts.values
        .where((a) => a.accountType == ZarAccountType.revenue && a.postingAllowed)
        .map((a) => a.accountId)
        .toSet();
    final cogsIds = store.accounts.values
        .where((a) => a.accountType == ZarAccountType.cogs && a.postingAllowed)
        .map((a) => a.accountId)
        .toSet();

    final byPiece = <String, _PieceAgg>{};
    var incomplete = store.hasProvisionalEvents;

    final orderedEvents = store.events.values.toList()
      ..sort((a, b) => a.effectiveAt.compareTo(b.effectiveAt));
    for (final event in orderedEvents) {
      if (!store.includesEvent(event.eventId, scope)) continue;
      if (asOf != null && event.effectiveAt.isAfter(asOf)) continue;
      if (period != null && !period.contains(event.effectiveAt)) {
        continue;
      }

      final mfgKeys = <String>{};
      for (final m in store.movements.values) {
        if (m.eventId != event.eventId) continue;
        if (m.assetIdentity.isManufacturedGold) {
          mfgKeys.add(m.assetIdentity.key);
        }
      }
      if (mfgKeys.isEmpty) continue;

      var rev = BigInt.zero;
      var cogs = BigInt.zero;
      for (final j in store.journals.values) {
        if (j.eventId != event.eventId) continue;
        if (j.status != ZarJournalStatus.posted) continue;
        if (!store.includesEvent(j.eventId, scope)) continue;
        for (final line in j.lines) {
          if (revenueIds.contains(line.accountId)) {
            rev += line.creditToman - line.debitToman;
          }
          if (cogsIds.contains(line.accountId)) {
            cogs += line.debitToman - line.creditToman;
          }
        }
      }

      // Attribute whole-event economics to the single unique piece when clear.
      if (mfgKeys.length != 1) {
        incomplete = true;
        continue;
      }
      final key = mfgKeys.single;
      final agg = byPiece.putIfAbsent(key, _PieceAgg.new);
      if (event.economicType == ZarSettlementEconomicType.delivery &&
          rev > BigInt.zero) {
        agg.revenue += rev;
        agg.cogs += cogs;
        agg.sold = true;
        agg.saleEventIds.add(event.eventId);
        agg.effectiveAt = event.effectiveAt;
      } else if (event.economicType == ZarSettlementEconomicType.saleReturn) {
        // Exact canonical linkage: journal memo returnOf=<original delivery id>.
        final originalId = _returnOfOriginalEventId(store, event.eventId);
        if (originalId == null || originalId.isEmpty) {
          incomplete = true;
          continue;
        }
        final original = store.events[originalId];
        if (original == null ||
            original.economicType != ZarSettlementEconomicType.delivery) {
          incomplete = true;
          continue;
        }
        // Returns reverse revenue (debit) and COGS (credit) → signed into rev/cogs.
        agg.salesReturns += rev < BigInt.zero ? -rev : rev;
        agg.cogsReversals += cogs < BigInt.zero ? -cogs : cogs;
        agg.returned = true;
        agg.returnEventIds.add(event.eventId);
        agg.originalEventIds.add(originalId);
      }
    }

    final rows = <ZarManufacturedPieceProfitabilityRow>[];
    var totalRev = BigInt.zero;
    var totalCogs = BigInt.zero;
    var totalReturns = BigInt.zero;
    var totalCogsRev = BigInt.zero;
    var soldCount = 0;
    var returnedCount = 0;

    for (final e in byPiece.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key))) {
      final a = e.value;
      if (a.sold) soldCount++;
      if (a.returned) returnedCount++;
      final netRev = a.revenue - a.salesReturns;
      final netCogs = a.cogs - a.cogsReversals;
      final gp = netRev - netCogs;
      double? margin;
      if (netRev > BigInt.zero) {
        margin = gp.toDouble() / netRev.toDouble() * 100.0;
      }
      totalRev += a.revenue;
      totalCogs += a.cogs;
      totalReturns += a.salesReturns;
      totalCogsRev += a.cogsReversals;
      rows.add(
        ZarManufacturedPieceProfitabilityRow(
          asset: ZarAssetIdentity.parse(e.key),
          recognizedRevenueToman: a.revenue,
          salesReturnsToman: a.salesReturns,
          netRevenueToman: netRev,
          historicalSidCogsToman: a.cogs,
          cogsReversalsToman: a.cogsReversals,
          grossProfitToman: gp,
          grossMarginPercent: margin,
          saleEventIds: a.saleEventIds.toList(growable: false),
          returnEventIds: a.returnEventIds.toList(growable: false),
          originalEventIds: a.originalEventIds.toList(growable: false),
          effectiveAt: a.effectiveAt,
        ),
      );
    }

    final netSales = totalRev - totalReturns;
    final netCogs = totalCogs - totalCogsRev;
    final gp = netSales - netCogs;

    // Cross-check aggregate P&L manufactured attribution vs global COGS completeness.
    final cogsLines = engine.profitAndLoss(period: period, asOf: asOf).cogsSales;
    if (cogsLines.any((s) => s.status == ZarCogsSaleStatus.missing)) {
      incomplete = true;
    }

    return ZarManufacturedProfitabilityReport(
      rows: rows,
      soldPieceCount: soldCount,
      returnedPieceCount: returnedCount,
      totalRevenueToman: totalRev,
      totalSalesReturnsToman: totalReturns,
      totalNetRevenueToman: netSales,
      totalCogsToman: totalCogs,
      totalCogsReversalsToman: totalCogsRev,
      totalGrossProfitToman: gp,
      completeness: incomplete
          ? ZarReportCompleteness.incomplete
          : ZarReportCompleteness.complete,
      note: incomplete
          ? 'انتساب درآمد/بهای تمام‌شده به قطعه ناقص است؛ سود تجاری فاکتور به‌عنوان سود حسابداری استفاده نشده است.'
          : null,
    );
  }

  /// Shared inventory_gold GL = owned melted carrying + owned manufactured carrying.
  static ZarManufacturedGlReconciliationReport goldInventoryGlReconciliation({
    required ZarAccountingLedgerStore store,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
  }) {
    final engine = ZarReportingEngine(store, scope: scope);
    if (store.historicalSilverCarryingOnGoldUnproven()) {
      return const ZarManufacturedGlReconciliationReport(
        inventoryGoldGlToman: null,
        meltedCarryingToman: null,
        manufacturedCarryingToman: null,
        subledgerTotalToman: null,
        differenceToman: null,
        matched: false,
        available: false,
        completeness: ZarReportCompleteness.incomplete,
        note:
            'بهای تاریخی نقره روی حساب ۱۴۰۰ با موجودی طلا مخلوط است؛ تطبیق طلا ادعا نمی‌شود.',
      );
    }
    final invAcct = store.findRole(ZarAccountSystemRole.inventoryGold);
    BigInt? gl;
    if (invAcct != null) {
      gl = engine.controlReconciliation().pairs
          .where((p) => p.name == 'inventory:${invAcct.accountId}')
          .map((p) => p.generalLedgerToman)
          .firstWhere((v) => true, orElse: () => null);
      gl ??= _signedGl(store, invAcct.accountId, scope);
    }

    var melted = BigInt.zero;
    var manufactured = BigInt.zero;
    var available = invAcct != null;
    String? note;

    // Authoritative union: every owned melted/manufactured identity from
    // movements OR cost layers must have attributable carrying evidence.
    final identityKeys = <String>{};
    for (final layer in store.costLayers.values) {
      identityKeys.add(layer.assetIdentityKey);
    }
    for (final m in store.movements.values) {
      if (!store.includesEvent(m.eventId, scope)) continue;
      if (m.assetIdentity.isMeltedGold || m.assetIdentity.isManufacturedGold) {
        identityKeys.add(m.assetIdentity.key);
      }
    }
    for (final key in identityKeys) {
      ZarAssetIdentity identity;
      try {
        identity = ZarAssetIdentity.parse(key);
      } catch (_) {
        available = false;
        note = 'شناسه دارایی نامعتبر در لایه بها.';
        continue;
      }
      if (!identity.isMeltedGold && !identity.isManufacturedGold) continue;
      final layer = store.costLayerForAsset(key);
      if ((identity.isManufacturedPiece || identity.isManufacturedSku) &&
          layer != null &&
          layer.method != 'specific_identification' &&
          ZarExactDecimal.parse(layer.remainingQuantity).unscaled !=
              BigInt.zero) {
        available = false;
        note =
            'روش بهای مصنوعات شناسایی ویژه نیست؛ تطبیق GL موجود نیست.';
        continue;
      }
      final reconciled = ZarCostLayerReconciliation.reconcile(
        store: store,
        asset: identity,
        scope: scope,
      );
      final owned = ZarExactDecimal.parse(reconciled.scopedQuantity).unscaled;
      final disclosed = reconciled.carryingCostToman != null &&
          reconciled.quantityMatched &&
          !reconciled.contaminated;
      if (!disclosed) {
        if (owned != BigInt.zero || reconciled.contaminated || layer == null) {
          available = false;
          note = 'بهای زیرمجموعه برای تطبیق GL موجود نیست.';
        }
        continue;
      }
      final c = reconciled.carryingCostToman!;
      if (identity.isManufacturedGold) {
        manufactured += c;
      } else if (identity.isMeltedGold) {
        melted += c;
      }
    }

    final subtotal = melted + manufactured;
    final difference = (available && gl != null) ? gl - subtotal : null;
    final matched = available && gl != null && difference == BigInt.zero;

    return ZarManufacturedGlReconciliationReport(
      inventoryGoldGlToman: available ? gl : null,
      meltedCarryingToman: available ? melted : null,
      manufacturedCarryingToman: available ? manufactured : null,
      subledgerTotalToman: available ? subtotal : null,
      differenceToman: difference,
      matched: matched,
      available: available,
      completeness: available && matched
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: !available
          ? (note ??
              'اختلاف تطبیق موجودی طلا توضیح‌نشده — نتیجه ناقص اعلام می‌شود.')
          : (matched
              ? null
              : 'مانده GL inventory_gold با جمع آب‌شده + مصنوعات برابر نیست.'),
    );
  }

  static bool _linkedManufacturedTrade(
    ZarAccountingLedgerStore store,
    String? tradeId,
  ) {
    if (tradeId == null || tradeId.isEmpty) return false;
    for (final o in store.obligations.values) {
      if (o.linkedTradeId != tradeId) continue;
      if (o.assetIdentity.isManufacturedGold) return true;
      for (final m in store.movements.values) {
        if (m.eventId == o.eventId && m.assetIdentity.isManufacturedGold) {
          return true;
        }
      }
    }
    return false;
  }

  /// Durable sale-return linkage from correction journal memo `returnOf=…`.
  static String? _returnOfOriginalEventId(
    ZarAccountingLedgerStore store,
    String returnEventId,
  ) {
    for (final j in store.journals.values) {
      if (j.eventId != returnEventId) continue;
      final memo = j.memo ?? '';
      final match = RegExp(r'returnOf=([^;]+)').firstMatch(memo);
      if (match != null) {
        final id = match.group(1)?.trim() ?? '';
        if (id.isNotEmpty) return id;
      }
    }
    return null;
  }

  static BigInt _signedGl(
    ZarAccountingLedgerStore store,
    String accountId,
    ZarAccountingEffectScope scope,
  ) {
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      for (final line in j.lines) {
        if (line.accountId != accountId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return debit - credit;
  }
}

class _PieceAgg {
  BigInt revenue = BigInt.zero;
  BigInt cogs = BigInt.zero;
  BigInt salesReturns = BigInt.zero;
  BigInt cogsReversals = BigInt.zero;
  bool sold = false;
  bool returned = false;
  final saleEventIds = <String>{};
  final returnEventIds = <String>{};
  final originalEventIds = <String>{};
  DateTime? effectiveAt;
}

class ZarManufacturedDashboardReport {
  const ZarManufacturedDashboardReport({
    required this.ownedPieceCount,
    required this.ownedNetAlloyGrams,
    required this.ownedCarryingCostToman,
    required this.carryingAvailable,
    required this.soldPieceCount,
    required this.returnedPieceCount,
    required this.openPurchaseObligations,
    required this.openSaleObligations,
    required this.recognizedReceivableToman,
    required this.recognizedPayableToman,
    required this.recognizedRevenueToman,
    required this.actualSidCogsToman,
    required this.grossProfitToman,
    required this.completeness,
    this.recognizedGoodsRevenueToman,
    this.recognizedWageRevenueToman,
    this.note,
  });

  final int ownedPieceCount;
  final String ownedNetAlloyGrams;
  final BigInt? ownedCarryingCostToman;
  final bool carryingAvailable;
  final int soldPieceCount;
  final int returnedPieceCount;
  final int openPurchaseObligations;
  final int openSaleObligations;
  final BigInt recognizedReceivableToman;
  final BigInt recognizedPayableToman;
  final BigInt recognizedRevenueToman;
  /// Goods revenue on 4100. Not legal margin.
  final BigInt? recognizedGoodsRevenueToman;
  /// Wage income on 4500. Distinct from managerial gross profit.
  final BigInt? recognizedWageRevenueToman;
  final BigInt actualSidCogsToman;
  final BigInt grossProfitToman;
  final ZarReportCompleteness completeness;
  final String? note;
}

class ZarManufacturedInventoryRow {
  const ZarManufacturedInventoryRow({
    required this.asset,
    required this.locationCashboxId,
    required this.ownership,
    required this.isOwned,
    required this.ownedQuantity,
    required this.custodyQuantity,
    required this.pieceCount,
    required this.carryingCostToman,
    required this.carryingAvailable,
    required this.catalogBound,
    this.netAlloyGrams,
    this.grossGrams,
    this.nonMetalGrams,
    this.fineness,
    this.pureMetalGrams,
    this.costMethod,
  });

  final ZarAssetIdentity asset;
  final String? locationCashboxId;
  final ZarOwnershipKind ownership;
  final bool isOwned;
  final String ownedQuantity;
  final String custodyQuantity;
  final int pieceCount;
  final String? netAlloyGrams;
  final String? grossGrams;
  final String? nonMetalGrams;
  final String? fineness;
  final String? pureMetalGrams;
  final BigInt carryingCostToman;
  final bool carryingAvailable;
  final String? costMethod;
  final bool catalogBound;
}

class ZarManufacturedInventoryReport {
  const ZarManufacturedInventoryReport({
    required this.rows,
    required this.completeness,
    this.note,
  });

  final List<ZarManufacturedInventoryRow> rows;
  final ZarReportCompleteness completeness;
  final String? note;
}

class ZarManufacturedPieceProfitabilityRow {
  const ZarManufacturedPieceProfitabilityRow({
    required this.asset,
    required this.recognizedRevenueToman,
    required this.salesReturnsToman,
    required this.netRevenueToman,
    required this.historicalSidCogsToman,
    required this.cogsReversalsToman,
    required this.grossProfitToman,
    required this.grossMarginPercent,
    required this.saleEventIds,
    required this.returnEventIds,
    required this.originalEventIds,
    this.effectiveAt,
  });

  final ZarAssetIdentity asset;
  final BigInt recognizedRevenueToman;
  final BigInt salesReturnsToman;
  final BigInt netRevenueToman;
  final BigInt historicalSidCogsToman;
  final BigInt cogsReversalsToman;
  final BigInt grossProfitToman;
  final double? grossMarginPercent;
  final List<String> saleEventIds;
  final List<String> returnEventIds;
  final List<String> originalEventIds;
  final DateTime? effectiveAt;
}

class ZarManufacturedProfitabilityReport {
  const ZarManufacturedProfitabilityReport({
    required this.rows,
    required this.soldPieceCount,
    required this.returnedPieceCount,
    required this.totalRevenueToman,
    required this.totalSalesReturnsToman,
    required this.totalNetRevenueToman,
    required this.totalCogsToman,
    required this.totalCogsReversalsToman,
    required this.totalGrossProfitToman,
    required this.completeness,
    this.note,
  });

  final List<ZarManufacturedPieceProfitabilityRow> rows;
  final int soldPieceCount;
  final int returnedPieceCount;
  final BigInt totalRevenueToman;
  final BigInt totalSalesReturnsToman;
  final BigInt totalNetRevenueToman;
  final BigInt totalCogsToman;
  final BigInt totalCogsReversalsToman;
  final BigInt totalGrossProfitToman;
  final ZarReportCompleteness completeness;
  final String? note;
}

class ZarManufacturedGlReconciliationReport {
  const ZarManufacturedGlReconciliationReport({
    required this.inventoryGoldGlToman,
    required this.meltedCarryingToman,
    required this.manufacturedCarryingToman,
    required this.subledgerTotalToman,
    required this.differenceToman,
    required this.matched,
    required this.available,
    required this.completeness,
    this.note,
  });

  final BigInt? inventoryGoldGlToman;
  final BigInt? meltedCarryingToman;
  final BigInt? manufacturedCarryingToman;
  final BigInt? subledgerTotalToman;
  final BigInt? differenceToman;
  final bool matched;
  final bool available;
  final ZarReportCompleteness completeness;
  final String? note;
}
