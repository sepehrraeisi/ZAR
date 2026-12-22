import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_permission_gate.dart';

/// Canonical FX five-path read model (E2-D).
///
/// Reads the one ledger, cost layers, obligations, and [ZarReportingEngine].
/// Display quotes and rounded rates post nothing and never rewrite agreed
/// consideration.
class ZarFxFivePathQueries {
  const ZarFxFivePathQueries();

  ZarFxFivePathSnapshot project({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    String? personId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
    bool usdOnlyWorkspace = false,
    bool mixedIndustryWorkspace = false,
    DateTime? now,
  }) {
    final deny = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo.workspaceId,
    );
    if (!deny.allowed) {
      return ZarFxFivePathSnapshot.unavailable(
        deny.denialFa ?? 'دسترسی مجاز نیست.',
      );
    }
    if (!accountingRepo.isReady) {
      return ZarFxFivePathSnapshot.unavailable('دفتر حسابداری آماده نیست.');
    }

    final store = accountingRepo.memoryStore;
    final engine = ZarReportingEngine(store, scope: scope);
    final clock = (now ?? DateTime.now()).toUtc();
    final cashboxFilter = (cashboxId ?? '').trim();
    final locationFiltered = cashboxFilter.isNotEmpty;
    final canSensitive = permissions.canViewSensitiveFinancial;
    final asOfUtc = asOf?.toUtc() ?? clock;

    final marketPrices = <String, BigInt>{};
    final directional = <ZarFxDirectionalQuoteRow>[];
    final keys = <String>{
      for (final m in store.movements.values)
        if (_isFx(m.assetIdentity)) m.assetIdentity.key,
      for (final layer in store.costLayers.values)
        if (layer.assetIdentityKey.startsWith('currency:') &&
            layer.assetIdentityKey != 'currency:TOMAN')
          layer.assetIdentityKey,
      for (final o in store.obligations.values)
        if (_isFx(o.assetIdentity)) o.assetIdentity.key,
    };

    for (final key in keys) {
      final buy = ZarMarketQuoteSelection.selectFxDirectional(
        quotes: quotes,
        assetKey: key,
        direction: 'buy',
        asOf: asOfUtc,
        workspaceId: workspaceId,
      );
      final sell = ZarMarketQuoteSelection.selectFxDirectional(
        quotes: quotes,
        assetKey: key,
        direction: 'sell',
        asOf: asOfUtc,
        workspaceId: workspaceId,
      );
      directional.add(
        ZarFxDirectionalQuoteRow(
          assetIdentityKey: key,
          buyAvailable: buy.isSelected,
          sellAvailable: sell.isSelected,
          buyUnitPriceToman: canSensitive ? buy.unitPriceToman : null,
          sellUnitPriceToman: canSensitive ? sell.unitPriceToman : null,
          buyQuotedAt: buy.quote?.quotedAt,
          sellQuotedAt: sell.quote?.quotedAt,
          buySource: buy.quote?.sourceLabel ?? buy.quote?.sourceKind.name,
          sellSource: sell.quote?.sourceLabel ?? sell.quote?.sourceKind.name,
        ),
      );
      final board = sell.unitPriceToman ?? buy.unitPriceToman;
      if (board != null) marketPrices[key] = board;
    }

    final valuation = engine.inventoryValuation(
      asOf: asOf,
      marketUnitPriceByAssetKey: marketPrices.isEmpty ? null : marketPrices,
    );
    final valByKey = {
      for (final row in valuation.rows)
        if (_isFx(row.asset)) row.asset.key: row,
    };

    final nativePools = <ZarFxNativePoolRow>[];
    for (final key in (keys.toList()..sort())) {
      final identity = ZarAssetIdentity.parse(key);
      final workspaceQty = _ownedAcrossCashboxes(
        store: store,
        identity: identity,
        scope: scope,
        asOf: asOf,
      );
      final locationQty = locationFiltered
          ? store.cashboxQuantity(
              cashboxId: cashboxFilter,
              identity: identity,
              ownershipFilter: ZarOwnershipKind.owned,
              asOf: asOf,
              scope: scope,
            )
          : workspaceQty;
      final val = valByKey[key];
      final carryingAvailable = val?.carryingAvailable ?? true;
      final workspaceCarrying = val?.carryingCostToman;
      nativePools.add(
        ZarFxNativePoolRow(
          assetIdentityKey: key,
          currencyCode: key.substring('currency:'.length),
          ownedQuantity: locationFiltered ? locationQty : workspaceQty,
          workspaceOwnedQuantity: workspaceQty,
          carryingToman: canSensitive && !locationFiltered && carryingAvailable
              ? workspaceCarrying
              : null,
          carryingAvailable: canSensitive && carryingAvailable,
          wacToman: canSensitive && !locationFiltered
              ? val?.weightedAverageUnitCost
              : null,
          marketValueToman: canSensitive && !locationFiltered
              ? val?.marketValueToman
              : null,
          unrealizedDifferenceToman:
              !canSensitive || locationFiltered || val == null
              ? null
              : val.unrealizedDifferenceToman,
          workspaceCarryingToman: canSensitive ? workspaceCarrying : null,
          workspaceMarketValueToman: canSensitive ? val?.marketValueToman : null,
          locationCarryingLabel: locationFiltered
              ? 'ناموجود'
              : (carryingAvailable ? 'فضای کاری' : 'ناموجود'),
        ),
      );
    }

    final nativeObligations = <ZarFxPersonObligationRow>[];
    final tomanObligations = <ZarFxPersonObligationRow>[];
    var receiveNativeOpen = ZarExactDecimal.parse('0');
    var deliverNativeOpen = ZarExactDecimal.parse('0');
    var recognizedAr = BigInt.zero;
    var recognizedAp = BigInt.zero;
    final personFilter = (personId ?? '').trim();
    var incomplete = store.hasUnconfirmedOrDegradedEvents;

    for (final o in store.obligations.values) {
      if (personFilter.isNotEmpty && o.personId != personFilter) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
        asOf: asOf,
      );
      if (scoped.isUnsafe) incomplete = true;
      if (!scoped.isOpenForScope) continue;
      final row = ZarFxPersonObligationRow(
        personId: o.personId,
        assetIdentityKey: o.assetIdentity.key,
        remainingQuantity: scoped.remainingQuantity,
        direction: o.direction,
        economicKind: o.economicKind,
        obligationId: o.obligationId,
        eventId: o.eventId,
      );
      if (_isFx(o.assetIdentity)) {
        nativeObligations.add(row);
        final qty = ZarExactDecimal.parseSigned(scoped.remainingQuantity);
        if (o.direction == ZarObligationDirection.receive) {
          receiveNativeOpen = receiveNativeOpen.add(qty);
        } else {
          deliverNativeOpen = deliverNativeOpen.add(qty);
        }
      } else if (o.assetIdentity.key == 'currency:TOMAN') {
        tomanObligations.add(row);
        if (o.economicKind == ZarObligationEconomicKind.recognizedReceivable) {
          recognizedAr += BigInt.parse(scoped.remainingQuantity);
        } else if (o.economicKind ==
            ZarObligationEconomicKind.recognizedPayable) {
          recognizedAp += BigInt.parse(scoped.remainingQuantity);
        }
      }
    }

    final agreedRates = <ZarFxAgreedRateRatio>[];
    for (final o in store.obligations.values) {
      if (!_isFx(o.assetIdentity)) continue;
      if (o.economicKind != ZarObligationEconomicKind.executoryTrade &&
          o.totalConsiderationToman == null) {
        continue;
      }
      final consideration = BigInt.tryParse(o.totalConsiderationToman ?? '');
      final qty = (o.totalAssetQuantity ?? o.originalQuantity).trim();
      if (consideration == null || consideration <= BigInt.zero) continue;
      if (qty.isEmpty) continue;
      final event = store.events[o.eventId];
      try {
        agreedRates.add(
          ZarFxAgreedRateRatio(
            numeratorToman: consideration,
            quantity: qty,
            direction: o.direction == ZarObligationDirection.receive
                ? 'buy'
                : 'sell',
            source: event?.actorId ?? o.eventId,
            timestamp: (event?.effectiveAt ?? o.openedAt).toUtc(),
            assetIdentityKey: o.assetIdentity.key,
          ),
        );
      } on FormatException {
        incomplete = true;
      }
    }

    final cashConfirmed = _workspaceCash(
      store: store,
      scope: ZarAccountingEffectScope.confirmed,
      asOf: asOf,
      cashboxId: locationFiltered ? cashboxFilter : null,
    );
    final cashOperational = _workspaceCash(
      store: store,
      scope: ZarAccountingEffectScope.operational,
      asOf: asOf,
      cashboxId: locationFiltered ? cashboxFilter : null,
    );

    final fxRevenue = canSensitive
        ? store.accountBalanceToman(
            'acct-4400',
            asOf: asOf,
            scope: scope,
          )
        : null;
    final fxCogs = canSensitive
        ? _fxAllocatedCogs(store: store, scope: scope, asOf: asOf)
        : null;
    final managerial = (fxRevenue != null && fxCogs != null)
        ? fxRevenue - fxCogs
        : null;

    final recon = engine.controlReconciliation(asOf: asOf);
    ZarControlReconciliationPair? fxPair;
    for (final pair in recon.pairs) {
      if (pair.name.contains('acct-1300') || pair.name.contains('1300')) {
        fxPair = pair;
        break;
      }
    }
    final fxCarryingSum = nativePools.fold<BigInt>(
      BigInt.zero,
      (sum, p) => sum + (p.workspaceCarryingToman ?? BigInt.zero),
    );
    final invFx = store.findRole(ZarAccountSystemRole.inventoryFx);
    final fxGl = invFx == null
        ? null
        : store.accountBalanceToman(invFx.accountId, asOf: asOf, scope: scope);
    final glAvailable = canSensitive && fxGl != null;
    final glMatched =
        glAvailable &&
        nativePools.every((p) => p.carryingAvailable) &&
        fxGl == fxCarryingSum;

    if (valuation.completeness != ZarReportCompleteness.complete) {
      incomplete = true;
    }

    final dashboardFa = _dashboardFa(
      usdOnly: usdOnlyWorkspace,
      mixed: mixedIndustryWorkspace,
      pools: nativePools,
      receiveOpen: receiveNativeOpen.toString(),
      deliverOpen: deliverNativeOpen.toString(),
      recognizedAr: canSensitive ? recognizedAr : null,
      recognizedAp: canSensitive ? recognizedAp : null,
      directional: directional,
      managerial: managerial,
      capitalVisible: canSensitive,
      cashConfirmed: canSensitive ? cashConfirmed : null,
      cashOperational: canSensitive ? cashOperational : null,
      incomplete: incomplete,
    );
    final inventoryFa = _inventoryFa(
      pools: nativePools,
      capitalVisible: canSensitive,
      locationFiltered: locationFiltered,
    );
    final reportsFa = _reportsFa(
      pools: nativePools,
      nativeObligations: nativeObligations,
      tomanObligations: tomanObligations,
      managerial: managerial,
      fxRevenue: fxRevenue,
      fxCogs: fxCogs,
      agreedRates: agreedRates,
      directional: directional,
      capitalVisible: canSensitive,
      glAvailable: glAvailable,
      glMatched: glMatched,
      fxGl: canSensitive ? fxGl : null,
      fxCarrying: canSensitive ? fxCarryingSum : null,
      incomplete: incomplete,
      scope: scope,
    );

    return ZarFxFivePathSnapshot(
      available: true,
      reasonFa: null,
      usdOnlyWorkspace: usdOnlyWorkspace,
      mixedIndustryWorkspace: mixedIndustryWorkspace,
      nativePools: nativePools,
      nativeObligations: nativeObligations,
      tomanObligations: tomanObligations,
      directionalQuotes: directional,
      agreedRates: agreedRates,
      receiveNativeOpenQuantity: receiveNativeOpen.toString(),
      deliverNativeOpenQuantity: deliverNativeOpen.toString(),
      recognizedArToman: canSensitive ? recognizedAr : null,
      recognizedApToman: canSensitive ? recognizedAp : null,
      fxRevenueToman: fxRevenue,
      fxAllocatedCogsToman: fxCogs,
      managerialMarginToman: managerial,
      officialFxProfitAvailable: false,
      officialFxProfitNoteFa:
          'سود رسمی ارز نیازمند سیاست FX-04 است و اعلام نمی‌شود.',
      capitalVisible: canSensitive,
      inventoryFxGlToman: canSensitive ? fxGl : null,
      fxCarryingToman: canSensitive ? fxCarryingSum : null,
      glMatched: glMatched,
      glAvailable: glAvailable,
      confirmedCashToman: canSensitive ? cashConfirmed : null,
      operationalCashToman: canSensitive ? cashOperational : null,
      incomplete: incomplete,
      scope: scope,
      dashboardFa: dashboardFa,
      inventoryFa: inventoryFa,
      reportsFa: reportsFa,
      inventoryFxControlMatched: fxPair?.matched ?? glMatched,
    );
  }

  static bool _isFx(ZarAssetIdentity identity) =>
      identity.assetType == ZarAssetType.currency &&
      identity.key != 'currency:TOMAN';

  static String _ownedAcrossCashboxes({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity identity,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    final boxes = <String>{
      for (final m in store.movements.values)
        if (m.assetIdentity.key == identity.key) m.cashboxId,
    };
    var sum = ZarExactDecimal.parse('0');
    for (final box in boxes) {
      sum = sum.add(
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
    }
    return sum.toString();
  }

  static BigInt _workspaceCash({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
    String? cashboxId,
  }) {
    final identity = ZarAssetIdentity.currency('TOMAN');
    final boxes = cashboxId != null && cashboxId.isNotEmpty
        ? {cashboxId}
        : {
            for (final m in store.movements.values)
              if (m.assetIdentity.key == 'currency:TOMAN') m.cashboxId,
          };
    var sum = BigInt.zero;
    for (final box in boxes) {
      sum += BigInt.from(
        ZarExactDecimal.parseSigned(
          store.cashboxQuantity(
            cashboxId: box,
            identity: identity,
            ownershipFilter: ZarOwnershipKind.owned,
            asOf: asOf,
            scope: scope,
          ),
        ).roundToWhole(),
      );
    }
    return sum;
  }

  static BigInt _fxAllocatedCogs({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    final inv = store.findRole(ZarAccountSystemRole.inventoryFx)?.accountId;
    if (inv == null) return BigInt.zero;
    var cogs = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.workspaceId != store.workspaceId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      if (asOf != null && j.effectiveAt.toUtc().isAfter(asOf.toUtc())) continue;
      final event = store.events[j.eventId];
      final isReturn =
          event?.economicType == ZarSettlementEconomicType.saleReturn;
      for (final line in j.lines) {
        if (line.accountId != inv) continue;
        if (!isReturn && line.creditToman > BigInt.zero) {
          cogs += line.creditToman;
        } else if (isReturn && line.debitToman > BigInt.zero) {
          cogs -= line.debitToman;
        }
      }
    }
    return cogs;
  }

  static String _dashboardFa({
    required bool usdOnly,
    required bool mixed,
    required List<ZarFxNativePoolRow> pools,
    required String receiveOpen,
    required String deliverOpen,
    required BigInt? recognizedAr,
    required BigInt? recognizedAp,
    required List<ZarFxDirectionalQuoteRow> directional,
    required BigInt? managerial,
    required bool capitalVisible,
    required BigInt? cashConfirmed,
    required BigInt? cashOperational,
    required bool incomplete,
  }) {
    if (pools.isEmpty && recognizedAr == null) return 'ناموجود';
    final parts = <String>[
      usdOnly
          ? 'پروفایل فقط دلار'
          : (mixed ? 'پروفایل ترکیبی ارز' : 'پروفایل چندارزی'),
      for (final p in pools)
        '${p.currencyCode} ${p.ownedQuantity}'
            '${capitalVisible ? ' · بهای تاریخی ${p.carryingToman ?? p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
            '${capitalVisible ? ' · ارزش بازار ${p.marketValueToman ?? p.workspaceMarketValueToman ?? 'ناموجود'}' : ''}',
      'تعهد دریافت ارز $receiveOpen',
      'تعهد تحویل ارز $deliverOpen',
    ];
    if (capitalVisible) {
      parts.add('دریافتنی تومانی شناسایی‌شده ${recognizedAr ?? 'ناموجود'}');
      parts.add('پرداختنی تومانی شناسایی‌شده ${recognizedAp ?? 'ناموجود'}');
      parts.add('سود مدیریتی تحقق‌یافته ارز ${managerial ?? 'ناموجود'}');
      parts.add('سود رسمی ارز: ناموجود');
      parts.add('نقد قطعی ${cashConfirmed ?? 'ناموجود'}');
      parts.add('نقد عملیاتی ${cashOperational ?? 'ناموجود'}');
    }
    for (final q in directional) {
      parts.add(
        q.buyAvailable || q.sellAvailable
            ? 'نقل‌قول ${q.assetIdentityKey} خرید ${q.buyUnitPriceToman ?? 'ناموجود'} فروش ${q.sellUnitPriceToman ?? 'ناموجود'}'
            : 'نقل‌قول ${q.assetIdentityKey}: ناموجود',
      );
    }
    if (incomplete) parts.add('وضعیت: ناقص');
    return parts.join(' · ');
  }

  static String _inventoryFa({
    required List<ZarFxNativePoolRow> pools,
    required bool capitalVisible,
    required bool locationFiltered,
  }) {
    if (pools.isEmpty) return 'ناموجود';
    return [
      for (final p in pools)
        '${p.currencyCode} ${p.ownedQuantity}'
            '${capitalVisible ? ' · بهای محل ${p.locationCarryingLabel}' : ''}'
            '${capitalVisible && !locationFiltered ? ' · بهای فضای کاری ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
            '${capitalVisible && locationFiltered ? ' · بهای فضای کاری ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}',
    ].join(' · ');
  }

  static String _reportsFa({
    required List<ZarFxNativePoolRow> pools,
    required List<ZarFxPersonObligationRow> nativeObligations,
    required List<ZarFxPersonObligationRow> tomanObligations,
    required BigInt? managerial,
    required BigInt? fxRevenue,
    required BigInt? fxCogs,
    required List<ZarFxAgreedRateRatio> agreedRates,
    required List<ZarFxDirectionalQuoteRow> directional,
    required bool capitalVisible,
    required bool glAvailable,
    required bool glMatched,
    required BigInt? fxGl,
    required BigInt? fxCarrying,
    required bool incomplete,
    required ZarAccountingEffectScope scope,
  }) {
    final parts = <String>[
      scope == ZarAccountingEffectScope.confirmed ? 'دامنه قطعی' : 'دامنه عملیاتی',
      for (final p in pools)
        'مانده ${p.currencyCode} ${p.workspaceOwnedQuantity}'
            '${capitalVisible ? ' · بهای تاریخی ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}',
      for (final o in nativeObligations)
        'مانده ارز ${o.personId} ${o.assetIdentityKey} ${o.remainingQuantity} ${o.direction.name} ${o.economicKind.name}',
      for (final o in tomanObligations)
        'مانده تومان ${o.personId} ${o.remainingQuantity} ${o.direction.name} ${o.economicKind.name}',
    ];
    if (capitalVisible) {
      parts.add('فروش ارز ${fxRevenue ?? 'ناموجود'}');
      parts.add('بهای تخصیص‌یافته ارز ${fxCogs ?? 'ناموجود'}');
      parts.add('سود مدیریتی تحقق‌یافته ارز ${managerial ?? 'ناموجود'}');
      parts.add('سود رسمی ارز: ناموجود');
      for (final r in agreedRates) {
        parts.add(
          'نرخ توافقی ${r.assetIdentityKey} ${r.direction} ${r.exactRatioLabel} · نمایش گرد ${r.displayRoundedTomanPerUnit}',
        );
      }
    }
    if (capitalVisible && glAvailable) {
      parts.add(
        'دفترکل ارز ${fxGl ?? 'ناموجود'} · بهای ارز ${fxCarrying ?? 'ناموجود'}'
        '${glMatched ? ' · تطبیق' : ' · مغایرت'}',
      );
    } else if (capitalVisible) {
      parts.add('تطبیق دفترکل: ناموجود');
    }
    if (incomplete) parts.add('گزارش ناقص است و نتیجه قطعی اعلام نمی‌شود.');
    return parts.join(' · ');
  }
}

class ZarFxFivePathSnapshot {
  const ZarFxFivePathSnapshot({
    required this.available,
    required this.reasonFa,
    required this.usdOnlyWorkspace,
    required this.mixedIndustryWorkspace,
    required this.nativePools,
    required this.nativeObligations,
    required this.tomanObligations,
    required this.directionalQuotes,
    required this.agreedRates,
    required this.receiveNativeOpenQuantity,
    required this.deliverNativeOpenQuantity,
    required this.recognizedArToman,
    required this.recognizedApToman,
    required this.fxRevenueToman,
    required this.fxAllocatedCogsToman,
    required this.managerialMarginToman,
    required this.officialFxProfitAvailable,
    required this.officialFxProfitNoteFa,
    required this.capitalVisible,
    required this.inventoryFxGlToman,
    required this.fxCarryingToman,
    required this.glMatched,
    required this.glAvailable,
    required this.confirmedCashToman,
    required this.operationalCashToman,
    required this.incomplete,
    required this.scope,
    required this.dashboardFa,
    required this.inventoryFa,
    required this.reportsFa,
    required this.inventoryFxControlMatched,
  });

  factory ZarFxFivePathSnapshot.unavailable(String reasonFa) =>
      ZarFxFivePathSnapshot(
        available: false,
        reasonFa: reasonFa,
        usdOnlyWorkspace: false,
        mixedIndustryWorkspace: false,
        nativePools: const [],
        nativeObligations: const [],
        tomanObligations: const [],
        directionalQuotes: const [],
        agreedRates: const [],
        receiveNativeOpenQuantity: '0',
        deliverNativeOpenQuantity: '0',
        recognizedArToman: null,
        recognizedApToman: null,
        fxRevenueToman: null,
        fxAllocatedCogsToman: null,
        managerialMarginToman: null,
        officialFxProfitAvailable: false,
        officialFxProfitNoteFa:
            'سود رسمی ارز نیازمند سیاست FX-04 است و اعلام نمی‌شود.',
        capitalVisible: false,
        inventoryFxGlToman: null,
        fxCarryingToman: null,
        glMatched: false,
        glAvailable: false,
        confirmedCashToman: null,
        operationalCashToman: null,
        incomplete: true,
        scope: ZarAccountingEffectScope.operational,
        dashboardFa: 'ناموجود',
        inventoryFa: 'ناموجود',
        reportsFa: 'ناموجود',
        inventoryFxControlMatched: false,
      );

  final bool available;
  final String? reasonFa;
  final bool usdOnlyWorkspace;
  final bool mixedIndustryWorkspace;
  final List<ZarFxNativePoolRow> nativePools;
  final List<ZarFxPersonObligationRow> nativeObligations;
  final List<ZarFxPersonObligationRow> tomanObligations;
  final List<ZarFxDirectionalQuoteRow> directionalQuotes;
  final List<ZarFxAgreedRateRatio> agreedRates;
  final String receiveNativeOpenQuantity;
  final String deliverNativeOpenQuantity;
  final BigInt? recognizedArToman;
  final BigInt? recognizedApToman;
  final BigInt? fxRevenueToman;
  final BigInt? fxAllocatedCogsToman;
  final BigInt? managerialMarginToman;
  final bool officialFxProfitAvailable;
  final String officialFxProfitNoteFa;
  final bool capitalVisible;
  final BigInt? inventoryFxGlToman;
  final BigInt? fxCarryingToman;
  final bool glMatched;
  final bool glAvailable;
  final BigInt? confirmedCashToman;
  final BigInt? operationalCashToman;
  final bool incomplete;
  final ZarAccountingEffectScope scope;
  final String dashboardFa;
  final String inventoryFa;
  final String reportsFa;
  final bool inventoryFxControlMatched;

  ZarFxNativePoolRow? pool(String key) {
    for (final p in nativePools) {
      if (p.assetIdentityKey == key) return p;
    }
    return null;
  }
}

class ZarFxNativePoolRow {
  const ZarFxNativePoolRow({
    required this.assetIdentityKey,
    required this.currencyCode,
    required this.ownedQuantity,
    required this.workspaceOwnedQuantity,
    required this.carryingToman,
    required this.carryingAvailable,
    required this.wacToman,
    required this.marketValueToman,
    required this.unrealizedDifferenceToman,
    required this.workspaceCarryingToman,
    required this.workspaceMarketValueToman,
    required this.locationCarryingLabel,
  });

  final String assetIdentityKey;
  final String currencyCode;
  final String ownedQuantity;
  final String workspaceOwnedQuantity;
  final BigInt? carryingToman;
  final bool carryingAvailable;
  final BigInt? wacToman;
  final BigInt? marketValueToman;
  final BigInt? unrealizedDifferenceToman;
  final BigInt? workspaceCarryingToman;
  final BigInt? workspaceMarketValueToman;
  final String locationCarryingLabel;
}

class ZarFxPersonObligationRow {
  const ZarFxPersonObligationRow({
    required this.personId,
    required this.assetIdentityKey,
    required this.remainingQuantity,
    required this.direction,
    required this.economicKind,
    required this.obligationId,
    required this.eventId,
  });

  final String personId;
  final String assetIdentityKey;
  final String remainingQuantity;
  final ZarObligationDirection direction;
  final ZarObligationEconomicKind economicKind;
  final String obligationId;
  final String eventId;
}

class ZarFxDirectionalQuoteRow {
  const ZarFxDirectionalQuoteRow({
    required this.assetIdentityKey,
    required this.buyAvailable,
    required this.sellAvailable,
    required this.buyUnitPriceToman,
    required this.sellUnitPriceToman,
    required this.buyQuotedAt,
    required this.sellQuotedAt,
    required this.buySource,
    required this.sellSource,
  });

  final String assetIdentityKey;
  final bool buyAvailable;
  final bool sellAvailable;
  final BigInt? buyUnitPriceToman;
  final BigInt? sellUnitPriceToman;
  final DateTime? buyQuotedAt;
  final DateTime? sellQuotedAt;
  final String? buySource;
  final String? sellSource;
}
