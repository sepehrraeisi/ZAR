import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_permission_gate.dart';

class ZarJewelryPieceProjection {
  const ZarJewelryPieceProjection({
    required this.pieceId,
    required this.identityKey,
    required this.owned,
    required this.consigned,
    required this.active,
    required this.cashboxId,
    required this.metalNetGrams,
    required this.stoneCarats,
    required this.metalFineness,
    required this.carryingToman,
    required this.carryingAvailable,
    this.catalogOnly = false,
    this.stateFa = '',
  });

  final String pieceId;
  final String identityKey;
  final bool owned;
  final bool consigned;
  final bool active;
  final bool catalogOnly;
  final String stateFa;
  final String cashboxId;
  final String metalNetGrams;
  final String stoneCarats;
  final String metalFineness;
  final BigInt? carryingToman;
  final bool carryingAvailable;
}

class ZarJewelryFivePathSnapshot {
  const ZarJewelryFivePathSnapshot({
    required this.available,
    required this.dashboardFa,
    required this.inventoryFa,
    required this.personFa,
    required this.reportsFa,
    required this.ownedCount,
    required this.physicalCount,
    required this.consignedCount,
    required this.carryingToman,
    required this.revenueToman,
    required this.cogsToman,
    required this.marginToman,
    required this.recognizedAr,
    required this.recognizedAp,
    required this.executoryToman,
    required this.cashToman,
    required this.pieces,
    required this.incomplete,
    required this.sensitiveVisible,
    this.denialFa,
    this.gl1430,
    this.workspaceGl1430,
    this.workspaceCashToman,
    this.custodyOpen = 0,
    this.workspaceRecognizedAr,
    this.workspaceRecognizedAp,
    this.workspaceExecutoryToman,
  });

  factory ZarJewelryFivePathSnapshot.unavailable(String reason) =>
      ZarJewelryFivePathSnapshot(
        available: false,
        dashboardFa: reason,
        inventoryFa: reason,
        personFa: reason,
        reportsFa: reason,
        ownedCount: 0,
        physicalCount: 0,
        consignedCount: 0,
        carryingToman: null,
        revenueToman: null,
        cogsToman: null,
        marginToman: null,
        recognizedAr: null,
        recognizedAp: null,
        executoryToman: null,
        cashToman: null,
        pieces: const [],
        incomplete: true,
        sensitiveVisible: false,
        denialFa: reason,
        workspaceGl1430: null,
        workspaceCashToman: null,
        custodyOpen: 0,
        workspaceRecognizedAr: null,
        workspaceRecognizedAp: null,
        workspaceExecutoryToman: null,
      );

  final bool available;
  final String dashboardFa;
  final String inventoryFa;
  final String personFa;
  final String reportsFa;
  final int ownedCount;
  final int physicalCount;
  final int consignedCount;
  final BigInt? carryingToman;
  final BigInt? revenueToman;
  final BigInt? cogsToman;
  final BigInt? marginToman;
  final BigInt? recognizedAr;
  final BigInt? recognizedAp;
  final BigInt? executoryToman;
  final BigInt? cashToman;
  final List<ZarJewelryPieceProjection> pieces;
  final bool incomplete;
  final bool sensitiveVisible;
  final String? denialFa;
  final BigInt? gl1430;
  final BigInt? workspaceGl1430;
  final BigInt? workspaceCashToman;
  final int custodyOpen;
  final BigInt? workspaceRecognizedAr;
  final BigInt? workspaceRecognizedAp;
  final BigInt? workspaceExecutoryToman;
}

/// Canonical jewelry five-path read model. One ledger, one reporting engine.
class ZarJewelryFivePathQueries {
  const ZarJewelryFivePathQueries();

  ZarJewelryFivePathSnapshot project({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    String? personId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
  }) {
    final deny = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo.workspaceId,
    );
    if (!deny.allowed) {
      return ZarJewelryFivePathSnapshot.unavailable(
        deny.denialFa ?? 'دسترسی مجاز نیست.',
      );
    }
    if (!accountingRepo.isReady) {
      return ZarJewelryFivePathSnapshot.unavailable('دفتر حسابداری آماده نیست.');
    }
    final store = accountingRepo.memoryStore;
    final engine = ZarReportingEngine(store, scope: scope);
    final asOfUtc = asOf?.toUtc() ?? DateTime.now().toUtc();
    final cashboxFilter = (cashboxId ?? '').trim();
    final personFilter = (personId ?? '').trim();
    final canSensitive = permissions.canViewSensitiveFinancial;
    var incomplete =
        store.hasUnconfirmedOrDegradedEvents ||
        store.historicalJewelryCarryingOnGoldUnproven();

    bool eventVisible(String eventId) {
      if (!store.includesEvent(eventId, scope)) return false;
      final event = store.events[eventId];
      if (event == null) return false;
      if (asOf != null && event.effectiveAt.toUtc().isAfter(asOfUtc)) {
        return false;
      }
      return true;
    }

    final pieces = <ZarJewelryPieceProjection>[];
    final jewelryLocations = <String, String>{};
    var ownedCount = 0;
    var physicalCount = 0;
    var consignedCount = 0;
    var carrying = BigInt.zero;
    var carryingAvailable = true;
    for (final piece in store.jewelryCatalog.pieces.values) {
      final identity = piece.identity;
      var qty = ZarExactDecimal.parse('0');
      var ownedQty = ZarExactDecimal.parse('0');
      var consignedQty = ZarExactDecimal.parse('0');
      String location = '';
      DateTime? lastAt;
      var sawVisibleMovement = false;
      for (final m in store.movements.values) {
        if (m.assetIdentity.key != identity.key) continue;
        if (!eventVisible(m.eventId)) continue;
        sawVisibleMovement = true;
        final delta = ZarExactDecimal.parseSigned(m.quantityDelta);
        qty = qty.add(delta);
        if (m.ownership == ZarOwnershipKind.owned) {
          ownedQty = ownedQty.add(delta);
        } else {
          consignedQty = consignedQty.add(delta);
        }
        final event = store.events[m.eventId];
        if (delta.unscaled > BigInt.zero &&
            (lastAt == null ||
                (event != null && !event.effectiveAt.toUtc().isBefore(lastAt)))) {
          location = m.cashboxId;
          lastAt = event?.effectiveAt.toUtc();
        }
      }
      final catalogOnly = !sawVisibleMovement;
      if (sawVisibleMovement) {
        jewelryLocations[identity.key] = location;
      }
      if (catalogOnly) {
        if (cashboxFilter.isNotEmpty || personFilter.isNotEmpty) {
          continue;
        }
        pieces.add(
          ZarJewelryPieceProjection(
            pieceId: piece.pieceId,
            identityKey: identity.key,
            owned: false,
            consigned: false,
            active: false,
            catalogOnly: true,
            stateFa: 'کاتالوگ',
            cashboxId: '',
            metalNetGrams: piece.metalNetGrams,
            stoneCarats: piece.stoneCarats,
            metalFineness: piece.metalFineness,
            carryingToman: null,
            carryingAvailable: true,
          ),
        );
        continue;
      }
      if (cashboxFilter.isNotEmpty &&
          (qty.unscaled <= BigInt.zero || location.trim() != cashboxFilter)) {
        continue;
      }
      final active = qty.unscaled > BigInt.zero;
      final ownedNow = ownedQty.unscaled > BigInt.zero;
      final consignedNow = consignedQty.unscaled > BigInt.zero;
      if (active) {
        physicalCount += 1;
        if (ownedNow) {
          ownedCount += 1;
        } else if (consignedNow) {
          consignedCount += 1;
        }
      }
      BigInt? pieceCarry;
      var pieceCarryOk = true;
      if (ownedNow && active) {
        pieceCarry = _historicalJewelryCarrying(
          store: store,
          identityKey: identity.key,
          eventVisible: eventVisible,
        );
        if (pieceCarry == null || pieceCarry <= BigInt.zero) {
          pieceCarryOk = false;
          carryingAvailable = false;
          incomplete = true;
          pieceCarry = null;
        } else {
          carrying += pieceCarry;
        }
      }
      final stateFa = !active
          ? 'غیرفعال'
          : (ownedNow ? 'مالک' : (consignedNow ? 'امانی' : 'غیرفعال'));
      pieces.add(
        ZarJewelryPieceProjection(
          pieceId: piece.pieceId,
          identityKey: identity.key,
          owned: ownedNow,
          consigned: consignedNow,
          active: active,
          catalogOnly: false,
          stateFa: stateFa,
          cashboxId: location,
          metalNetGrams: piece.metalNetGrams,
          stoneCarats: piece.stoneCarats,
          metalFineness: piece.metalFineness,
          carryingToman: canSensitive ? pieceCarry : null,
          carryingAvailable: pieceCarryOk,
        ),
      );
    }

    var recognizedAr = BigInt.zero;
    var recognizedAp = BigInt.zero;
    var executoryToman = BigInt.zero;
    var workspaceRecognizedAr = BigInt.zero;
    var workspaceRecognizedAp = BigInt.zero;
    var workspaceExecutoryToman = BigInt.zero;
    var nativeOpen = 0;
    var custodyOpen = 0;
    for (final o in store.obligations.values) {
      if (!eventVisible(o.eventId)) continue;
      if (asOf != null && o.openedAt.toUtc().isAfter(asOfUtc)) continue;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
        asOf: asOf,
      );
      if (scoped.isUnsafe) incomplete = true;
      if (!scoped.isOpenForScope) continue;
      final jewelryNative = o.assetIdentity.isJewelryPiece;
      final jewelryMoney = o.assetIdentity.key == 'currency:TOMAN' &&
          _jewelryLinkedMoney(store, o);
      final rem = BigInt.tryParse(scoped.remainingQuantity) ?? BigInt.zero;
      if (jewelryMoney) {
        if (o.economicKind == ZarObligationEconomicKind.recognizedReceivable) {
          workspaceRecognizedAr += rem;
        } else if (o.economicKind ==
            ZarObligationEconomicKind.recognizedPayable) {
          workspaceRecognizedAp += rem;
        } else if (o.economicKind == ZarObligationEconomicKind.executoryTrade) {
          workspaceExecutoryToman += rem;
        }
      }
      if (personFilter.isNotEmpty && o.personId != personFilter) continue;
      if (cashboxFilter.isNotEmpty) {
        if (jewelryNative) {
          final loc = (jewelryLocations[o.assetIdentity.key] ??
                  o.intendedCashboxId ??
                  '')
              .trim();
          if (loc != cashboxFilter) continue;
        } else if (jewelryMoney) {
          // Monetary jewelry AP/AR/executory remain workspace-level.
          continue;
        } else {
          final intended = (o.intendedCashboxId ?? '').trim();
          if (intended.isNotEmpty && intended != cashboxFilter) continue;
        }
      }
      if (jewelryNative && o.economicKind == ZarObligationEconomicKind.custody) {
        custodyOpen += 1;
        continue;
      }
      if (jewelryNative) {
        nativeOpen += 1;
        continue;
      }
      if (!jewelryMoney) continue;
      if (o.economicKind == ZarObligationEconomicKind.recognizedReceivable) {
        recognizedAr += rem;
      } else if (o.economicKind ==
          ZarObligationEconomicKind.recognizedPayable) {
        recognizedAp += rem;
      } else if (o.economicKind == ZarObligationEconomicKind.executoryTrade) {
        executoryToman += rem;
      }
    }

    final pl = engine.profitAndLoss(asOf: asOf);
    var jewelryRevenue = BigInt.zero;
    var jewelryCogs = BigInt.zero;
    final revAcct = store.findRole(ZarAccountSystemRole.revenueJewelry);
    final returnsAcct = store.findRole(ZarAccountSystemRole.salesReturns);
    final cogsAcct = store.findRole(ZarAccountSystemRole.cogs);
    final invAcct = store.findRole(ZarAccountSystemRole.inventoryJewelry);
    for (final j in store.journals.values) {
      if (!eventVisible(j.eventId)) continue;
      final jewelryMove = store.movements.values.any(
        (m) => m.eventId == j.eventId && m.assetIdentity.isJewelryPiece,
      );
      if (cashboxFilter.isNotEmpty &&
          !store.movements.values.any(
            (m) =>
                m.eventId == j.eventId &&
                m.assetIdentity.isJewelryPiece &&
                m.cashboxId == cashboxFilter,
          )) {
        continue;
      }
      if (personFilter.isNotEmpty &&
          !store.obligations.values.any(
            (o) => o.eventId == j.eventId && o.personId == personFilter,
          )) {
        continue;
      }
      for (final line in j.lines) {
        if (revAcct != null && line.accountId == revAcct.accountId) {
          jewelryRevenue += line.creditToman - line.debitToman;
        }
        if (returnsAcct != null &&
            jewelryMove &&
            line.accountId == returnsAcct.accountId) {
          jewelryRevenue -= line.debitToman - line.creditToman;
        }
        if (cogsAcct != null && line.accountId == cogsAcct.accountId) {
          // Attribute COGS only when the journal also moved a jewelry piece.
          if (jewelryMove) {
            jewelryCogs += line.debitToman - line.creditToman;
          }
        }
      }
    }
    final margin = jewelryRevenue - jewelryCogs;
    final workspaceGl = invAcct == null
        ? null
        : store.accountBalanceToman(invAcct.accountId, asOf: asOf, scope: scope);
    final scopedView = cashboxFilter.isNotEmpty || personFilter.isNotEmpty;
    final gl = scopedView ? null : workspaceGl;
    if (!scopedView &&
        canSensitive &&
        ownedCount > 0 &&
        (workspaceGl == null || workspaceGl != carrying)) {
      incomplete = true;
    }
    if (scopedView &&
        canSensitive &&
        pieces.any((p) => p.owned && p.active && !p.carryingAvailable)) {
      incomplete = true;
    }

    BigInt workspaceCash = BigInt.zero;
    BigInt cash = BigInt.zero;
    for (final box in store.accounts.values) {
      if ((box.systemRole ?? '').startsWith(ZarAccountSystemRole.cashboxPrefix)) {
        final bal = store.accountBalanceToman(
          box.accountId,
          asOf: asOf,
          scope: scope,
        );
        workspaceCash += bal;
        final roleBox = (box.systemRole ?? '').substring(
          ZarAccountSystemRole.cashboxPrefix.length,
        );
        if (cashboxFilter.isEmpty || roleBox == cashboxFilter) {
          if (personFilter.isEmpty || cashboxFilter.isNotEmpty) {
            cash += bal;
          }
        }
      }
    }
    if (personFilter.isNotEmpty && cashboxFilter.isEmpty) {
      cash = BigInt.zero;
    }

    String money(BigInt? v) => !canSensitive
        ? '—'
        : (v == null ? 'ناموجود' : v.toString());
    final marketLines = <String>[];
    for (final piece in pieces.where((p) => p.active && p.owned)) {
      ZarMarketRateQuote? match;
      for (final q in quotes) {
        if (q.assetIdentity.key != piece.identityKey) continue;
        if (q.quotedAt.toUtc().isAfter(asOfUtc)) continue;
        match = q;
      }
      marketLines.add(
        match == null
            ? '${piece.pieceId}: بازار ناموجود'
            : '${piece.pieceId}: بازار ${match.unitPriceToman}',
      );
    }

    final cashLabel = cashboxFilter.isNotEmpty
        ? 'نقد این صندوق'
        : (personFilter.isNotEmpty ? 'نقد شخص' : 'نقد تومان');
    final dashboardFa = [
      'جواهر مالک‌شده: $ownedCount',
      'جواهر فیزیکی: $physicalCount',
      'جواهر امانی: $consignedCount',
      'بهای تاریخی جواهر: ${money(carryingAvailable ? carrying : null)}',
      '$cashLabel: ${canSensitive ? (personFilter.isNotEmpty && cashboxFilter.isEmpty ? '—' : cash.toString()) : '—'}',
      if (scopedView)
        'نقد کل فضای کاری: ${canSensitive ? workspaceCash.toString() : '—'}',
      if (cashboxFilter.isNotEmpty)
        'تعهد اجرایی تومان این صندوق: ${money(executoryToman)}'
      else
        'تعهد اجرایی تومان: ${money(executoryToman)}',
      if (cashboxFilter.isNotEmpty)
        'AR فضای کاری: ${money(workspaceRecognizedAr)}',
      if (cashboxFilter.isNotEmpty)
        'AP فضای کاری: ${money(workspaceRecognizedAp)}',
      if (cashboxFilter.isNotEmpty)
        'تعهد اجرایی فضای کاری: ${money(workspaceExecutoryToman)}',
      'تعهد بومی قطعه: $nativeOpen',
      'تعهد امانی: $custodyOpen',
    ].join(' · ');
    final inventoryFa = pieces
        .map(
          (p) =>
              '${p.identityKey} ${p.catalogOnly ? 'کاتالوگ' : (p.active ? 'فعال' : 'غیرفعال')} '
              '${p.stateFa} ${p.cashboxId} '
              'فلز ${p.metalNetGrams}g سنگ ${p.stoneCarats}ct '
              'عیار ${p.metalFineness}'
              '${canSensitive && p.carryingToman != null ? ' بها ${p.carryingToman}' : ''}',
        )
        .join('\n');
    final personFa = [
      'تعهد بومی جواهر: $nativeOpen',
      'تعهد امانی جواهر: $custodyOpen',
      if (cashboxFilter.isNotEmpty) ...[
        'AR این صندوق: ${money(recognizedAr)}',
        'AP این صندوق: ${money(recognizedAp)}',
        'AR فضای کاری: ${money(workspaceRecognizedAr)}',
        'AP فضای کاری: ${money(workspaceRecognizedAp)}',
      ] else ...[
        'AR: ${money(recognizedAr)}',
        'AP: ${money(recognizedAp)}',
      ],
    ].join(' · ');
    final reportsFa = [
      dashboardFa,
      'درآمد جواهر: ${money(canSensitive ? jewelryRevenue : null)}',
      'بهای تمام‌شده جواهر: ${money(canSensitive ? jewelryCogs : null)}',
      'حاشیه مدیریتی: ${money(canSensitive ? margin : null)}',
      if (!scopedView) 'GL 1430: ${money(workspaceGl)}',
      if (scopedView) 'بهای این دامنه: ${money(carryingAvailable ? carrying : null)}',
      if (scopedView) 'GL 1430 فضای کاری: ${money(workspaceGl)}',
      'وضعیت: ${incomplete ? 'ناقص' : (scope == ZarAccountingEffectScope.confirmed ? 'تأییدشده' : 'عملیاتی')}',
      ...marketLines,
      if (pl.completeness != ZarReportCompleteness.complete)
        'گزارش ناقص است و نتیجه قطعی اعلام نمی‌شود.',
    ].join('\n');

    return ZarJewelryFivePathSnapshot(
      available: true,
      dashboardFa: dashboardFa,
      inventoryFa: inventoryFa.isEmpty ? 'قطعه جواهر ثبت نشده است.' : inventoryFa,
      personFa: personFa,
      reportsFa: reportsFa,
      ownedCount: ownedCount,
      physicalCount: physicalCount,
      consignedCount: consignedCount,
      carryingToman: canSensitive && carryingAvailable ? carrying : null,
      revenueToman: canSensitive ? jewelryRevenue : null,
      cogsToman: canSensitive ? jewelryCogs : null,
      marginToman: canSensitive ? margin : null,
      recognizedAr: canSensitive ? recognizedAr : null,
      recognizedAp: canSensitive ? recognizedAp : null,
      executoryToman: canSensitive ? executoryToman : null,
      cashToman: canSensitive ? cash : null,
      pieces: pieces,
      incomplete: incomplete,
      sensitiveVisible: canSensitive,
      gl1430: canSensitive ? (scopedView ? workspaceGl : gl) : null,
      workspaceGl1430: canSensitive ? workspaceGl : null,
      workspaceCashToman: canSensitive ? workspaceCash : null,
      custodyOpen: custodyOpen,
      workspaceRecognizedAr: canSensitive ? workspaceRecognizedAr : null,
      workspaceRecognizedAp: canSensitive ? workspaceRecognizedAp : null,
      workspaceExecutoryToman: canSensitive ? workspaceExecutoryToman : null,
    );
  }

  bool _jewelryLinkedMoney(
    ZarAccountingLedgerStore store,
    ZarTradeObligation obligation,
  ) {
    final tradeId = (obligation.linkedTradeId ?? '').trim();
    if (tradeId.isEmpty) return false;
    for (final other in store.obligations.values) {
      if ((other.linkedTradeId ?? '').trim() != tradeId) continue;
      if (other.assetIdentity.isJewelryPiece) return true;
    }
    return false;
  }

  BigInt? _historicalJewelryCarrying({
    required ZarAccountingLedgerStore store,
    required String identityKey,
    required bool Function(String eventId) eventVisible,
  }) {
    final inv = store.findRole(ZarAccountSystemRole.inventoryJewelry);
    if (inv == null) return null;
    var carrying = BigInt.zero;
    var saw = false;
    for (final journal in store.journals.values) {
      if (!eventVisible(journal.eventId)) continue;
      final moved = store.movements.values.any(
        (m) =>
            m.eventId == journal.eventId && m.assetIdentity.key == identityKey,
      );
      if (!moved) continue;
      for (final line in journal.lines) {
        if (line.accountId != inv.accountId) continue;
        carrying += line.debitToman - line.creditToman;
        saw = true;
      }
    }
    if (!saw) return null;
    return carrying;
  }
}
