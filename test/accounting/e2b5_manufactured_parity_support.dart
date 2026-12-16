import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';

import 'e1_c5_parity_support.dart';

/// E2-B5 final — shared manufactured parity runner.
///
/// Observed aggregates and semantic documents come from the real posting
/// engine. Match flags are derived from comparisons against independent
/// fixture expects — never hard-coded successful declarations.
class E2B5ManufacturedScenarioResult {
  E2B5ManufacturedScenarioResult({
    required this.id,
    required this.matched,
    required this.aggregateMatched,
    required this.semanticMatched,
    required this.projection,
    required this.semantic,
    this.error,
  });

  final String id;
  final bool matched;
  final bool aggregateMatched;
  final bool semanticMatched;
  final Map<String, Object?> projection;
  final Map<String, Object?> semantic;
  final String? error;

  Map<String, Object?> toJson() => {
        'id': id,
        'matched': matched,
        'aggregateMatched': aggregateMatched,
        'semanticMatched': semanticMatched,
        'projection': projection,
        'semantic': semantic,
        if (error != null) 'error': error,
      };
}

const _ws = 'ws-gld';
const _actor = 'poster-1';
const _cash = 'main';
const _supplier = 'sup-1';
const _customer = 'cust-1';

final _day = DateTime.utc(2026, 12, 16, 16);
final _pACost = BigInt.from(12800000);
final _pBCost = BigInt.from(19200000);
final _meltedCarry = BigInt.from(200000000);

List<E2B5ManufacturedScenarioResult> runE2B5ManufacturedDartScenarios(
  Map<String, Object?> fixture,
) {
  final shared = [
    for (final item in fixture['sharedScenarios']! as List)
      Map<String, Object?>.from(item as Map),
  ];
  final out = <E2B5ManufacturedScenarioResult>[];
  for (final scenario in shared) {
    final engines = (scenario['engines'] as List?) ?? const [];
    if (!engines.contains('dart')) continue;
    out.add(_runShared(scenario));
  }
  return out;
}

void writeE2B5ManufacturedDartResults(
  List<E2B5ManufacturedScenarioResult> results, {
  required Map<String, Object?> fixtureMeta,
}) {
  final dir = Directory('build/manufactured-b5');
  dir.createSync(recursive: true);
  final semanticsDir = Directory('build/manufactured-b5/semantics');
  semanticsDir.createSync(recursive: true);
  final matched = results.where((r) => r.matched).length;
  final aggregate = results.where((r) => r.aggregateMatched).length;
  final semantic = results.where((r) => r.semanticMatched).length;
  for (final r in results) {
    File('${semanticsDir.path}/${r.id}.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(r.semantic),
    );
  }
  final body = <String, Object?>{
    'engine': 'dart',
    'sharedScenarios': results.length,
    'aggregateComparisons': aggregate,
    'semanticComparisons': semantic,
    'matched': matched,
    'applicationOnly': fixtureMeta['applicationOnly'],
    'policyBlocked': fixtureMeta['policyBlocked'],
    'scenarios': [for (final r in results) r.toJson()],
  };
  File('build/manufactured-b5/dart-results.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(body),
  );
}

E2B5ManufacturedScenarioResult _fail(
  String id,
  Map<String, Object?> projection,
  Map<String, Object?> semantic,
  String error,
) {
  return E2B5ManufacturedScenarioResult(
    id: id,
    matched: false,
    aggregateMatched: false,
    semanticMatched: false,
    projection: projection,
    semantic: semantic,
    error: error,
  );
}

E2B5ManufacturedScenarioResult _runShared(Map<String, Object?> scenario) {
  final id = scenario['id']! as String;
  ZarAccountingFeatureFlags.resetToSafeDefaults();
  ZarAccountingFeatureFlags.enableManufacturedSaleReturnsForIsolatedTests();
  final db = ZarAccountingSqlite.memory();
  try {
    switch (id) {
      case 'A-D-full':
        return _runAD(db, scenario);
      case 'M-dual-sales':
        return _runM(db, scenario);
      case 'E-weight-labour':
        return _runEFromAD(db, scenario);
      case 'F-fixed-labour':
        return _runSaleLabour(
          db,
          scenario,
          pieceId: 'pC',
          net: '5.000',
          gross: '6.000',
          stone: '1.000',
          buyCost: BigInt.from(15000000),
          labour: ZarManufacturedLabourMode.fixed,
          labourFixed: BigInt.from(1000000),
          referenceRate: BigInt.from(3000000),
          expectRevenue: '16000000',
          expectCogs: '15000000',
          expectGp: '1000000',
          expectCash: '66000000',
          seedCash: BigInt.from(65000000),
        );
      case 'G-percent-labour':
        return _runSaleLabour(
          db,
          scenario,
          pieceId: 'pD',
          net: '5.000',
          gross: '6.000',
          stone: '1.000',
          buyCost: BigInt.from(18000000),
          labour: ZarManufacturedLabourMode.percent,
          labourPercent: '10',
          labourPercentBase: ZarManufacturedPercentBase.materialRef,
          referenceRate: BigInt.from(4000000),
          expectRevenue: '22000000',
          expectCogs: '18000000',
          expectGp: '4000000',
          expectCash: '72000000',
          seedCash: BigInt.from(68000000),
        );
      case 'H-discount-tax-preview':
        return _runH(db, scenario);
      case 'I-sid-unequal':
        return _runI(db, scenario);
      case 'J-full-return':
        return _runJ(db, scenario);
      case 'K-partial-return':
        return _runK(db, scenario);
      case 'L-cancel':
        return _runLCancel(db, scenario);
      case 'L-unpaid-return':
        return _runLUnpaid(db, scenario);
      case 'L-paid-return':
        return _runLPaid(db, scenario);
      case 'Q-identity-controls':
        return _runQ(db, scenario);
      default:
        return _fail(id, const {}, const {}, 'unsupported shared scenario id');
    }
  } catch (e) {
    return _fail(id, const {}, const {}, '$e');
  } finally {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    db.close();
  }
}

({
  ZarPersistentAccountingRepository repo,
  ZarCanonicalLiveWriter live,
  ZarUserPermissionSnapshot owner,
}) _boot(
  ZarAccountingSqlite db, {
  BigInt? seedCash,
  bool melted = true,
}) {
  final repo = ZarPersistentAccountingRepository(
    db: db,
    workspaceId: _ws,
    enqueueOutbox: false,
  );
  repo.bootstrapLab(cashboxIds: const [_cash], actorId: _actor);
  final live = ZarCanonicalLiveWriter(repo);
  final owner = ZarUserPermissionSnapshot.localOwner(
    userId: _actor,
    workspaceId: _ws,
  );
  live.postContribution(
    cashboxId: _cash,
    amountToman: seedCash ?? BigInt.from(50000000),
    actorId: _actor,
    effectiveAt: _day.subtract(const Duration(days: 3)),
    idempotencyKey: 'seed-cash',
  );
  if (melted) {
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100.000',
      carryingCostToman: _meltedCarry,
      cashboxId: _cash,
      actorId: _actor,
      effectiveAt: _day.subtract(const Duration(days: 2)),
      idempotencyKey: 'seed-melted',
    );
  }
  return (repo: repo, live: live, owner: owner);
}

ZarManufacturedPieceRecord _piece({
  required String pieceId,
  required String n,
  String g = '5.000',
  String s = '1.000',
}) {
  final p = ZarManufacturedPieceContract.computePureMetalGrams(
    netAlloyGrams: n,
    fineness: '750',
  );
  return ZarManufacturedPieceRecord(
    workspaceId: _ws,
    identity: ZarAssetIdentity.manufacturedPiece(pieceId),
    pieceCount: 1,
    grossGrams: g,
    nonMetalGrams: s,
    netAlloyGrams: n,
    fineness: '750',
    pureMetalGrams: p,
    ownership: ZarOwnershipKind.owned,
    cashboxId: _cash,
  );
}

void _seal({
  required ZarAccountingSqlite db,
  required ZarUserPermissionSnapshot owner,
  required ZarManufacturedPieceRecord piece,
  required String snapshotId,
  ZarManufacturedPricingInput? input,
}) {
  db.insertAuthorizedManufacturedCatalogRow(
    record: piece,
    actorId: _actor,
    trustedPermissions: owner,
    boundWorkspaceId: _ws,
  );
  final snap = zarBuildManufacturedPricingSnapshot(
    workspaceId: _ws,
    snapshotId: snapshotId,
    sealedPiece: piece,
    policyInput: input ??
        ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: piece.netAlloyGrams,
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.weight,
          labourRateTomanPerGram: BigInt.from(200000),
          pricingPolicyVersion: 'pp-v1',
        ),
    actorId: _actor,
    capturedAt: _day,
  );
  db.insertAuthorizedManufacturedPricingSnapshot(
    snapshot: snap,
    actorId: _actor,
    trustedPermissions: owner,
    boundWorkspaceId: _ws,
  );
}

void _postBuy({
  required ZarCanonicalLiveWriter live,
  required ZarAccountingSqlite db,
  required ZarUserPermissionSnapshot owner,
  required ZarManufacturedPieceRecord piece,
  required String snapshotId,
  required String tradeId,
  required BigInt consideration,
  required DateTime at,
}) {
  final snap = db
      .loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: _ws,
        snapshotId: snapshotId,
        actorId: _actor,
        trustedPermissions: owner,
      )!
      .toMap();
  final cat = db
      .loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: _ws,
        identityKey: piece.identity.key,
        actorId: _actor,
        trustedPermissions: owner,
      )!
      .toMap();
  live.postTradeAgreement(
    personId: _supplier,
    side: 'buy',
    asset: piece.identity,
    quantity: piece.netAlloyGrams,
    amountToman: consideration,
    actorId: _actor,
    effectiveAt: at,
    tradeId: tradeId,
    idempotencyKey: 'agr-$tradeId',
    pricingSnapshotId: snapshotId,
    catalogPiece: cat,
    pricingSnapshot: snap,
  );
}

ZarTradeObligation _assetObl(ZarAccountingLedgerStore store, String tradeId) {
  return store.obligations.values.firstWhere(
    (o) =>
        o.linkedTradeId == tradeId &&
        o.direction == ZarObligationDirection.receive &&
        o.economicKind == ZarObligationEconomicKind.executoryTrade,
  );
}

ZarTradeObligation _openAp(ZarAccountingLedgerStore store, String tradeId) {
  return store.obligations.values.firstWhere(
    (o) => o.linkedTradeId == tradeId && o.isRecognizedPayable && o.isOpen,
  );
}

void _acquirePaid({
  required ZarCanonicalLiveWriter live,
  required ZarAccountingSqlite db,
  required ZarUserPermissionSnapshot owner,
  required ZarManufacturedPieceRecord piece,
  required String snapshotId,
  required String tradeId,
  required BigInt consideration,
  required DateTime at,
}) {
  _postBuy(
    live: live,
    db: db,
    owner: owner,
    piece: piece,
    snapshotId: snapshotId,
    tradeId: tradeId,
    consideration: consideration,
    at: at,
  );
  final store = live.repo.memoryStore;
  live.postDelivery(
    obligationId: _assetObl(store, tradeId).obligationId,
    quantity: piece.netAlloyGrams,
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: at.add(const Duration(minutes: 1)),
    idempotencyKey: 'dlv-$tradeId',
  );
  final ap = _openAp(store, tradeId);
  live.postPayablePayment(
    personId: _supplier,
    cashboxId: _cash,
    amountToman: consideration,
    actorId: _actor,
    effectiveAt: at.add(const Duration(minutes: 2)),
    obligationId: ap.obligationId,
    idempotencyKey: 'pay-$tradeId',
  );
}

void _postFixtureAD({
  required ZarAccountingSqlite db,
  required ZarCanonicalLiveWriter live,
  required ZarUserPermissionSnapshot owner,
}) {
  final pieceA = _piece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
  final pieceB = _piece(pieceId: 'pB', n: '6.000', g: '7.500', s: '1.500');
  _seal(db: db, owner: owner, piece: pieceA, snapshotId: 'snap-A');
  _seal(db: db, owner: owner, piece: pieceB, snapshotId: 'snap-B');
  final store = live.repo.memoryStore;
  _postBuy(
    live: live,
    db: db,
    owner: owner,
    piece: pieceA,
    snapshotId: 'snap-A',
    tradeId: 'L1',
    consideration: _pACost,
    at: _day,
  );
  _postBuy(
    live: live,
    db: db,
    owner: owner,
    piece: pieceB,
    snapshotId: 'snap-B',
    tradeId: 'L2',
    consideration: _pBCost,
    at: _day.add(const Duration(minutes: 1)),
  );
  live.postSupplierPrepayment(
    personId: _supplier,
    cashboxId: _cash,
    amountToman: BigInt.from(5000000),
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 2)),
    tradeId: 'L1',
    idempotencyKey: 'prepay-L1',
  );
  live.postDelivery(
    obligationId: _assetObl(store, 'L1').obligationId,
    quantity: '4.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 3)),
    idempotencyKey: 'dlv-L1',
  );
  live.postDelivery(
    obligationId: _assetObl(store, 'L2').obligationId,
    quantity: '6.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 4)),
    idempotencyKey: 'dlv-L2',
  );
  final apA = _openAp(store, 'L1');
  final apB = _openAp(store, 'L2');
  live.runAtomic((postOne) {
    postOne(
      ZarPostAccountingCommand(
        workspaceId: _ws,
        idempotencyKey: 'pay-apA',
        actorId: _actor,
        economicType: ZarSettlementEconomicType.payablePayment,
        effectiveAt: _day.add(const Duration(minutes: 5)),
        payload: {
          'personId': _supplier,
          'cashboxId': _cash,
          'amountToman': '7800000',
          'obligationId': apA.obligationId,
        },
      ),
    );
    postOne(
      ZarPostAccountingCommand(
        workspaceId: _ws,
        idempotencyKey: 'pay-apB',
        actorId: _actor,
        economicType: ZarSettlementEconomicType.payablePayment,
        effectiveAt: _day.add(const Duration(minutes: 6)),
        payload: {
          'personId': _supplier,
          'cashboxId': _cash,
          'amountToman': '19200000',
          'obligationId': apB.obligationId,
        },
      ),
    );
  });
}

void _sellCollected({
  required ZarCanonicalLiveWriter live,
  required ZarAccountingSqlite db,
  required ZarUserPermissionSnapshot owner,
  required ZarManufacturedPieceRecord piece,
  required String snapshotId,
  required String tradeId,
  required BigInt revenue,
  required DateTime at,
}) {
  final snap = db
      .loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: _ws,
        snapshotId: snapshotId,
        actorId: _actor,
        trustedPermissions: owner,
      )!
      .toMap();
  final cat = db
      .loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: _ws,
        identityKey: piece.identity.key,
        actorId: _actor,
        trustedPermissions: owner,
      )!
      .toMap();
  live.postTradeAgreement(
    personId: _customer,
    side: 'sell',
    asset: piece.identity,
    quantity: piece.netAlloyGrams,
    amountToman: revenue,
    actorId: _actor,
    effectiveAt: at,
    tradeId: tradeId,
    idempotencyKey: 'sell-$tradeId',
    pricingSnapshotId: snapshotId,
    catalogPiece: cat,
    pricingSnapshot: snap,
  );
  final obl = live.repo.memoryStore.obligations.values.firstWhere(
    (o) =>
        o.linkedTradeId == tradeId &&
        o.direction == ZarObligationDirection.deliver &&
        o.isOpen,
  );
  live.postDelivery(
    obligationId: obl.obligationId,
    quantity: piece.netAlloyGrams,
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: at.add(const Duration(minutes: 1)),
    idempotencyKey: 'dlv-$tradeId',
  );
  final ar = live.repo.memoryStore.obligations.values.firstWhere(
    (o) => o.linkedTradeId == tradeId && o.isOpen && o.isRecognizedReceivable,
  );
  live.postCollection(
    personId: _customer,
    cashboxId: _cash,
    amountToman: revenue,
    actorId: _actor,
    effectiveAt: at.add(const Duration(minutes: 2)),
    obligationId: ar.obligationId,
    idempotencyKey: 'col-$tradeId',
  );
}

String _tomanQty(ZarAccountingLedgerStore store) {
  return ZarExactDecimal.parse(
    store.cashboxQuantity(
      cashboxId: _cash,
      identity: ZarAssetIdentity.currency('TOMAN'),
    ),
  ).toString();
}

BigInt _roleBalance(ZarAccountingLedgerStore store, String role) {
  return store.accountBalanceToman(store.requireRole(role).accountId);
}

int _lifecycleEventCount(ZarAccountingLedgerStore store) {
  const kinds = {
    ZarSettlementEconomicType.tradeAgreement,
    ZarSettlementEconomicType.supplierPrepayment,
    ZarSettlementEconomicType.delivery,
    ZarSettlementEconomicType.payablePayment,
  };
  return store.events.values.where((e) => kinds.contains(e.economicType)).length;
}

Map<String, Object?> _projectionAD(ZarAccountingLedgerStore store) {
  final gl = ZarManufacturedReports.goldInventoryGlReconciliation(store: store);
  final pnl = ZarAccountingReports(store).profitAndLoss();
  return {
    'lifecycleEvents': _lifecycleEventCount(store),
    'cashToman': _tomanQty(store),
    'manufacturedCarrying': gl.manufacturedCarryingToman.toString(),
    'meltedCarrying': gl.meltedCarryingToman.toString(),
    'inventoryGold': _roleBalance(store, ZarAccountSystemRole.inventoryGold)
        .toString(),
    'ap': _roleBalance(store, ZarAccountSystemRole.apControl).toString(),
    'supplierAdvances':
        _roleBalance(store, ZarAccountSystemRole.supplierAdvances).toString(),
    'revenue': pnl.revenue.toString(),
    'cogs': pnl.cogs.toString(),
    'grossProfit': pnl.grossProfit.toString(),
    'pA': store.costLayerForAsset('mgold:piece:pA')?.carryingCostToman.toString(),
    'pB': store.costLayerForAsset('mgold:piece:pB')?.carryingCostToman.toString(),
    'pAMethod': store.costLayerForAsset('mgold:piece:pA')?.method,
    'pBMethod': store.costLayerForAsset('mgold:piece:pB')?.method,
  };
}

String? _compareExpect(
  Map<String, Object?> actual,
  Map<String, Object?> expect,
) {
  for (final entry in expect.entries) {
    if (!actual.containsKey(entry.key)) {
      return 'missing actual key ${entry.key}';
    }
    if ('${actual[entry.key]}' != '${entry.value}') {
      return 'mismatch ${entry.key}: actual=${actual[entry.key]} expect=${entry.value}';
    }
  }
  return null;
}

String? _semanticStructureOk(Map<String, Object?> semantic) {
  final journals = semantic['journals'];
  if (journals is! List) return 'journals missing';
  for (final raw in journals) {
    if (raw is! Map) continue;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final lineRaw in (raw['lines'] as List?) ?? const []) {
      if (lineRaw is! Map) continue;
      debit += BigInt.parse('${lineRaw['debit']}');
      credit += BigInt.parse('${lineRaw['credit']}');
    }
    if (debit != credit) {
      return 'journal ${raw['step']} does not balance';
    }
  }
  final refs = <String>{};
  for (final raw in (semantic['obligations'] as List?) ?? const []) {
    if (raw is! Map) continue;
    final ref = '${raw['ref'] ?? ''}';
    if (ref.isEmpty || '${raw['creationStep'] ?? ''}'.isEmpty) {
      return 'obligation missing collision-safe ref';
    }
    if (!refs.add(ref)) return 'obligation refs collide';
  }
  final byRef = {
    for (final raw in (semantic['obligations'] as List?) ?? const [])
      if (raw is Map) '${raw['ref']}': Map<String, Object?>.from(raw),
  };
  for (final raw in (semantic['fulfilments'] as List?) ?? const []) {
    if (raw is! Map) continue;
    if (raw['unresolved'] == true || '${raw['obligationRef'] ?? ''}'.isEmpty) {
      return 'unresolved fulfilment';
    }
    if (!byRef.containsKey('${raw['obligationRef']}')) {
      return 'fulfilment unknown obligation';
    }
  }
  final events = semantic['events'];
  if (events is! List || events.isEmpty) return 'events missing';
  return null;
}

E2B5ManufacturedScenarioResult _finish({
  required String id,
  required ZarAccountingSqlite db,
  required ZarAccountingLedgerStore store,
  required Map<String, Object?> projection,
  required Map<String, Object?> independentExpect,
  List<String>? requiredEventTypes,
}) {
  final semantic = e1c5SemanticDocument(store, db, store.workspaceId);
  final aggErr = _compareExpect(projection, independentExpect);
  final semErr = _semanticStructureOk(semantic);
  String? typeErr;
  if (requiredEventTypes != null) {
    final types = [
      for (final e in (semantic['events'] as List?) ?? const [])
        if (e is Map) '${e['type']}',
    ];
    for (final t in requiredEventTypes) {
      if (!types.contains(t)) {
        typeErr = 'missing event type $t in $types';
        break;
      }
    }
  }
  final aggregateOk = aggErr == null;
  final semanticOk = semErr == null && typeErr == null;
  final error = aggErr ?? semErr ?? typeErr;
  return E2B5ManufacturedScenarioResult(
    id: id,
    matched: error == null,
    aggregateMatched: aggregateOk,
    semanticMatched: semanticOk,
    projection: projection,
    semantic: semantic,
    error: error,
  );
}

E2B5ManufacturedScenarioResult _runAD(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db);
  _postFixtureAD(db: db, live: b.live, owner: b.owner);
  final store = b.repo.memoryStore;
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  final independent = <String, Object?>{
    'lifecycleEvents': expect['lifecycleEvents'],
    'cashToman': expect['cashToman'],
    'manufacturedCarrying': expect['manufacturedCarrying'],
    'inventoryGold': (expect['roleNets'] as Map)['inventory_gold'],
    'ap': (expect['roleNets'] as Map)['ap_control'],
    'supplierAdvances': (expect['roleNets'] as Map)['supplier_advances'],
    'revenue': (expect['roleNets'] as Map)['revenue_sales'],
    'cogs': (expect['roleNets'] as Map)['cogs'],
    'pA': '12800000',
    'pB': '19200000',
    'pAMethod': 'specific_identification',
    'pBMethod': 'specific_identification',
  };
  return _finish(
    id: 'A-D-full',
    db: db,
    store: store,
    projection: _projectionAD(store),
    independentExpect: independent,
    requiredEventTypes: const [
      'tradeAgreement',
      'supplierPrepayment',
      'delivery',
      'payablePayment',
    ],
  );
}

E2B5ManufacturedScenarioResult _runM(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db);
  _postFixtureAD(db: db, live: b.live, owner: b.owner);
  final pieceA = _piece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
  final pieceB = _piece(pieceId: 'pB', n: '6.000', g: '7.500', s: '1.500');
  _sellCollected(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: pieceA,
    snapshotId: 'snap-A',
    tradeId: 'SELL-A',
    revenue: BigInt.from(15000000),
    at: _day.add(const Duration(hours: 1)),
  );
  _sellCollected(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: pieceB,
    snapshotId: 'snap-B',
    tradeId: 'SELL-B',
    revenue: BigInt.from(20000000),
    at: _day.add(const Duration(hours: 2)),
  );
  final store = b.repo.memoryStore;
  final gl = ZarManufacturedReports.goldInventoryGlReconciliation(store: store);
  final pnl = ZarAccountingReports(store).profitAndLoss();
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  final projection = <String, Object?>{
    'revenue': pnl.revenue.toString(),
    'cogs': pnl.cogs.toString(),
    'grossProfit': pnl.grossProfit.toString(),
    'manufacturedCarrying': gl.manufacturedCarryingToman.toString(),
    'meltedCarrying': gl.meltedCarryingToman.toString(),
    'inventoryGold':
        _roleBalance(store, ZarAccountSystemRole.inventoryGold).toString(),
    'cashToman': _tomanQty(store),
  };
  final independent = <String, Object?>{
    'revenue': expect['revenue'],
    'cogs': expect['cogs'],
    'grossProfit': expect['grossProfit'],
    'manufacturedCarrying': expect['manufacturedCarrying'],
    'meltedCarrying': '200000000',
    'inventoryGold': '200000000',
    'cashToman': '53000000',
  };
  return _finish(
    id: 'M-dual-sales',
    db: db,
    store: store,
    projection: projection,
    independentExpect: independent,
    requiredEventTypes: const ['tradeAgreement', 'delivery', 'collection'],
  );
}

E2B5ManufacturedScenarioResult _runEFromAD(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db);
  _postFixtureAD(db: db, live: b.live, owner: b.owner);
  final pieceA = _piece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
  _sellCollected(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: pieceA,
    snapshotId: 'snap-A',
    tradeId: 'SELL-E',
    revenue: BigInt.from(12800000),
    at: _day.add(const Duration(hours: 1)),
  );
  final store = b.repo.memoryStore;
  final pnl = ZarAccountingReports(store).profitAndLoss();
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'E-weight-labour',
    db: db,
    store: store,
    projection: {
      'revenue': pnl.revenue.toString(),
      'cogs': pnl.cogs.toString(),
      'grossProfit': pnl.grossProfit.toString(),
      'cashToman': _tomanQty(store),
      'remainingCarrying':
          store.costLayerForAsset('mgold:piece:pB')!.carryingCostToman.toString(),
    },
    independentExpect: {
      'revenue': expect['revenue'] ?? '12800000',
      'cogs': expect['cogs'] ?? '12800000',
      'grossProfit': expect['grossProfit'] ?? '0',
      'cashToman': expect['cashToman'] ?? '30800000',
      'remainingCarrying': expect['remainingCarrying'] ?? '19200000',
    },
    requiredEventTypes: const ['tradeAgreement', 'delivery', 'collection'],
  );
}

E2B5ManufacturedScenarioResult _runSaleLabour(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario, {
  required String pieceId,
  required String net,
  required String gross,
  required String stone,
  required BigInt buyCost,
  required ZarManufacturedLabourMode labour,
  BigInt? labourRate,
  BigInt? labourFixed,
  String? labourPercent,
  ZarManufacturedPercentBase? labourPercentBase,
  required BigInt referenceRate,
  required String expectRevenue,
  required String expectCogs,
  required String expectGp,
  required String expectCash,
  BigInt? seedCash,
}) {
  final b = _boot(db, seedCash: seedCash ?? BigInt.from(50000000));
  final piece = _piece(pieceId: pieceId, n: net, g: gross, s: stone);
  final snapId = 'snap-$pieceId';
  _seal(
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: snapId,
    input: ZarManufacturedPricingInput(
      identity: piece.identity,
      netAlloyGrams: net,
      fineness: '750',
      referenceFineness: '750',
      referenceRateTomanPerGram: referenceRate,
      labourMode: labour,
      labourRateTomanPerGram: labourRate,
      labourFixedToman: labourFixed,
      labourPercent: labourPercent == null
          ? null
          : ZarExactDecimal.parse(labourPercent),
      labourPercentBase: labourPercentBase,
      pricingPolicyVersion: 'pp-$pieceId',
    ),
  );
  _acquirePaid(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: snapId,
    tradeId: 'BUY-$pieceId',
    consideration: buyCost,
    at: _day.subtract(const Duration(hours: 1)),
  );
  final sealed = db.loadAuthorizedManufacturedPricingSnapshot(
    boundWorkspaceId: _ws,
    snapshotId: snapId,
    actorId: _actor,
    trustedPermissions: b.owner,
  )!;
  final revenue = sealed.pricing.preTaxCommercialToman;
  _sellCollected(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: snapId,
    tradeId: 'SELL-$pieceId',
    revenue: revenue,
    at: _day,
  );
  final store = b.repo.memoryStore;
  final pnl = ZarAccountingReports(store).profitAndLoss();
  final projection = <String, Object?>{
    'revenue': pnl.revenue.toString(),
    'cogs': pnl.cogs.toString(),
    'grossProfit': pnl.grossProfit.toString(),
    'cashToman': _tomanQty(store),
    'manufacturedCarrying': ZarManufacturedReports.goldInventoryGlReconciliation(
      store: store,
    ).manufacturedCarryingToman.toString(),
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  final independent = <String, Object?>{
    'revenue': expect['revenue'] ?? expectRevenue,
    'cogs': expect['cogs'] ?? expectCogs,
    'grossProfit': expect['grossProfit'] ?? expectGp,
    'cashToman': expect['cashToman'] ?? expectCash,
    'manufacturedCarrying': expect['manufacturedCarrying'] ?? '0',
  };
  return _finish(
    id: scenario['id']! as String,
    db: db,
    store: store,
    projection: projection,
    independentExpect: independent,
    requiredEventTypes: const ['tradeAgreement', 'delivery', 'collection'],
  );
}

E2B5ManufacturedScenarioResult _runH(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db, seedCash: BigInt.from(60000000));
  final piece = _piece(pieceId: 'pE', n: '4.000');
  _seal(
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-E',
    input: ZarManufacturedPricingInput(
      identity: piece.identity,
      netAlloyGrams: '4.000',
      fineness: '750',
      referenceFineness: '750',
      referenceRateTomanPerGram: BigInt.from(5000000),
      labourMode: ZarManufacturedLabourMode.none,
      discountToman: BigInt.from(2000000),
      taxPreviewMode: ZarManufacturedTaxPreviewMode.percent,
      taxPreviewPercent: ZarExactDecimal.parse('10'),
      taxPolicyVersion: 'tax-preview-vH1',
      pricingPolicyVersion: 'pp-vH1',
    ),
  );
  _acquirePaid(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-E',
    tradeId: 'BUY-E',
    consideration: BigInt.from(10000000),
    at: _day.subtract(const Duration(hours: 1)),
  );
  // Day-1 posts I_pre_tax only (ACC-21 tax GL deferred).
  _sellCollected(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-E',
    tradeId: 'SELL-E',
    revenue: BigInt.from(18000000),
    at: _day,
  );
  final store = b.repo.memoryStore;
  final pnl = ZarAccountingReports(store).profitAndLoss();
  final hasTaxRole = store.accounts.values
      .any((a) => (a.systemRole ?? '').contains('tax'));
  final projection = <String, Object?>{
    'revenue': pnl.revenue.toString(),
    'cogs': pnl.cogs.toString(),
    'grossProfit': pnl.grossProfit.toString(),
    'cashToman': _tomanQty(store),
    'taxGlPresent': hasTaxRole,
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'H-discount-tax-preview',
    db: db,
    store: store,
    projection: projection,
    independentExpect: {
      'revenue': expect['revenue'] ?? '18000000',
      'cogs': expect['cogs'] ?? '10000000',
      'grossProfit': expect['grossProfit'] ?? '8000000',
      'cashToman': expect['cashToman'] ?? '68000000',
      'taxGlPresent': false,
    },
    requiredEventTypes: const ['tradeAgreement', 'delivery', 'collection'],
  );
}

E2B5ManufacturedScenarioResult _runI(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db, seedCash: BigInt.from(74000000));
  final p1 = _piece(pieceId: 'pI1', n: '8.000', g: '9.000', s: '1.000');
  final p2 = _piece(pieceId: 'pI2', n: '8.000', g: '9.000', s: '1.000');
  _seal(db: db, owner: b.owner, piece: p1, snapshotId: 'snap-I1');
  _seal(db: db, owner: b.owner, piece: p2, snapshotId: 'snap-I2');
  _acquirePaid(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: p1,
    snapshotId: 'snap-I1',
    tradeId: 'BUY-I1',
    consideration: BigInt.from(10000000),
    at: _day.subtract(const Duration(hours: 2)),
  );
  _acquirePaid(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: p2,
    snapshotId: 'snap-I2',
    tradeId: 'BUY-I2',
    consideration: BigInt.from(14000000),
    at: _day.subtract(const Duration(hours: 1)),
  );
  _sellCollected(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: p1,
    snapshotId: 'snap-I1',
    tradeId: 'SELL-I1',
    revenue: BigInt.from(10000000),
    at: _day,
  );
  final store = b.repo.memoryStore;
  final projection = <String, Object?>{
    'cashToman': _tomanQty(store),
    'remainingPiece': 'mgold:piece:pI2',
    'remainingCarrying':
        store.costLayerForAsset('mgold:piece:pI2')!.carryingCostToman.toString(),
    'soldGone': store.costLayerForAsset('mgold:piece:pI1') == null ||
        store.costLayerForAsset('mgold:piece:pI1')!.carryingCostToman ==
            BigInt.zero,
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'I-sid-unequal',
    db: db,
    store: store,
    projection: {
      'cashToman': projection['cashToman'],
      'remainingCarrying': projection['remainingCarrying'],
      'soldGone': projection['soldGone'],
    },
    independentExpect: {
      'cashToman': expect['cashToman'] ?? '60000000',
      'remainingCarrying': expect['remainingCarrying'] ?? '14000000',
      'soldGone': true,
    },
    requiredEventTypes: const ['tradeAgreement', 'delivery', 'collection'],
  );
}

E2B5ManufacturedScenarioResult _runJ(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db, seedCash: BigInt.from(59000000));
  final piece = _piece(pieceId: 'pJ', n: '6.000', g: '7.000', s: '1.000');
  _seal(db: db, owner: b.owner, piece: piece, snapshotId: 'snap-J');
  _acquirePaid(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-J',
    tradeId: 'BUY-J',
    consideration: BigInt.from(9000000),
    at: _day.subtract(const Duration(hours: 2)),
  );
  final snap = db
      .loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: _ws,
        snapshotId: 'snap-J',
        actorId: _actor,
        trustedPermissions: b.owner,
      )!
      .toMap();
  final cat = db
      .loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: _ws,
        identityKey: piece.identity.key,
        actorId: _actor,
        trustedPermissions: b.owner,
      )!
      .toMap();
  b.live.postTradeAgreement(
    personId: _customer,
    side: 'sell',
    asset: piece.identity,
    quantity: '6.000',
    amountToman: BigInt.from(11000000),
    actorId: _actor,
    effectiveAt: _day,
    tradeId: 'SELL-J',
    pricingSnapshotId: 'snap-J',
    catalogPiece: cat,
    pricingSnapshot: snap,
    idempotencyKey: 'sell-J',
  );
  final obl = b.repo.memoryStore.obligations.values.firstWhere(
    (o) =>
        o.linkedTradeId == 'SELL-J' &&
        o.direction == ZarObligationDirection.deliver,
  );
  final dlv = b.live.postDelivery(
    obligationId: obl.obligationId,
    quantity: '6.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 1)),
    idempotencyKey: 'dlv-J',
  );
  final ar = b.repo.memoryStore.obligations.values.firstWhere(
    (o) => o.linkedTradeId == 'SELL-J' && o.isOpen && o.isRecognizedReceivable,
  );
  b.live.postCollection(
    personId: _customer,
    cashboxId: _cash,
    amountToman: BigInt.from(11000000),
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 2)),
    obligationId: ar.obligationId,
    idempotencyKey: 'col-J',
  );
  b.live.postSaleReturn(
    originalEventId: dlv.event.eventId,
    personId: _customer,
    quantity: '6.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 3)),
    reason: 'full-return',
    assetIdentityKey: piece.identity.key,
    idempotencyKey: 'sret-J',
  );
  final refund = b.repo.memoryStore.obligations.values.firstWhere(
    (o) =>
        o.isOpen &&
        o.isRecognizedPayable &&
        o.personId == _customer &&
        o.remainingQuantity == '11000000',
  );
  b.live.postPayablePayment(
    personId: _customer,
    cashboxId: _cash,
    amountToman: BigInt.from(11000000),
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 4)),
    obligationId: refund.obligationId,
    idempotencyKey: 'refund-J',
  );
  final store = b.repo.memoryStore;
  final projection = <String, Object?>{
    'cashToman': _tomanQty(store),
    'ap': _roleBalance(store, ZarAccountSystemRole.apControl).toString(),
    'restoredCarrying':
        store.costLayerForAsset('mgold:piece:pJ')!.carryingCostToman.toString(),
    'returnLinks': ((e1c5SemanticDocument(store, db, _ws)['links']
            as Map)['returns'] as List)
        .length,
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'J-full-return',
    db: db,
    store: store,
    projection: projection,
    independentExpect: {
      'cashToman': expect['cashToman'] ?? '50000000',
      'ap': expect['ap'] ?? '0',
      'restoredCarrying': expect['restoredCarrying'] ?? '9000000',
      'returnLinks': expect['returnLinks'] ?? 1,
    },
    requiredEventTypes: const ['saleReturn', 'collection', 'payablePayment'],
  );
}

E2B5ManufacturedScenarioResult _runK(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db, seedCash: BigInt.from(59000000));
  final piece = _piece(pieceId: 'pPart', n: '6.000', g: '7.000', s: '1.000');
  _seal(db: db, owner: b.owner, piece: piece, snapshotId: 'snap-part');
  _acquirePaid(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-part',
    tradeId: 'BUY-part',
    consideration: BigInt.from(9000000),
    at: _day.subtract(const Duration(hours: 2)),
  );
  final snap = db
      .loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: _ws,
        snapshotId: 'snap-part',
        actorId: _actor,
        trustedPermissions: b.owner,
      )!
      .toMap();
  final cat = db
      .loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: _ws,
        identityKey: piece.identity.key,
        actorId: _actor,
        trustedPermissions: b.owner,
      )!
      .toMap();
  b.live.postTradeAgreement(
    personId: _customer,
    side: 'sell',
    asset: piece.identity,
    quantity: '6.000',
    amountToman: BigInt.from(11000000),
    actorId: _actor,
    effectiveAt: _day,
    tradeId: 'SELL-part',
    pricingSnapshotId: 'snap-part',
    catalogPiece: cat,
    pricingSnapshot: snap,
    idempotencyKey: 'sell-part',
  );
  final obl = b.repo.memoryStore.obligations.values.firstWhere(
    (o) =>
        o.linkedTradeId == 'SELL-part' &&
        o.direction == ZarObligationDirection.deliver,
  );
  final dlv = b.live.postDelivery(
    obligationId: obl.obligationId,
    quantity: '6.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 1)),
    idempotencyKey: 'dlv-part',
  );
  final ar = b.repo.memoryStore.obligations.values.firstWhere(
    (o) =>
        o.linkedTradeId == 'SELL-part' &&
        o.isOpen &&
        o.isRecognizedReceivable,
  );
  b.live.postCollection(
    personId: _customer,
    cashboxId: _cash,
    amountToman: BigInt.from(4000000),
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 2)),
    obligationId: ar.obligationId,
    idempotencyKey: 'col-part',
  );
  b.live.postSaleReturn(
    originalEventId: dlv.event.eventId,
    personId: _customer,
    quantity: '6.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 3)),
    reason: 'partial-collected',
    assetIdentityKey: piece.identity.key,
    idempotencyKey: 'sret-part',
  );
  final store = b.repo.memoryStore;
  final openAr = store.obligations.values.where(
    (o) =>
        o.linkedTradeId == 'SELL-part' &&
        o.isOpen &&
        o.isRecognizedReceivable,
  );
  final refund = store.obligations.values.singleWhere(
    (o) => o.isOpen && o.isRecognizedPayable && o.personId == _customer,
  );
  final projection = <String, Object?>{
    'cashToman': _tomanQty(store),
    'openArCount': openAr.length,
    'refundPayable': refund.remainingQuantity,
    'ap': _roleBalance(store, ZarAccountSystemRole.apControl).toString(),
    'restoredCarrying':
        store.costLayerForAsset(piece.identity.key)!.carryingCostToman.toString(),
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'K-partial-return',
    db: db,
    store: store,
    projection: projection,
    independentExpect: {
      'cashToman': expect['cashToman'] ?? '54000000',
      'openArCount': expect['openArCount'] ?? 0,
      'refundPayable': expect['refundPayable'] ?? '4000000',
      'ap': expect['ap'] ?? '4000000',
      'restoredCarrying': expect['restoredCarrying'] ?? '9000000',
    },
    requiredEventTypes: const ['saleReturn', 'collection'],
  );
}

E2B5ManufacturedScenarioResult _runLCancel(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db);
  final piece = _piece(pieceId: 'pL0', n: '3.000', g: '4.000', s: '1.000');
  _seal(db: db, owner: b.owner, piece: piece, snapshotId: 'snap-L0');
  _postBuy(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-L0',
    tradeId: 'L0',
    consideration: BigInt.from(5000000),
    at: _day,
  );
  b.live.postAgreementCancellation(
    tradeId: 'L0',
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 1)),
    reason: 'executory-cancel',
    idempotencyKey: 'cancel-L0',
  );
  final store = b.repo.memoryStore;
  final openExec = store.obligations.values.where(
    (o) =>
        o.linkedTradeId == 'L0' &&
        o.isOpen &&
        o.economicKind == ZarObligationEconomicKind.executoryTrade,
  );
  final projection = <String, Object?>{
    'cashToman': _tomanQty(store),
    'openExecutory': openExec.length,
    'eventTypes': store.events.values.map((e) => e.economicType.name).toList()
      ..sort(),
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'L-cancel',
    db: db,
    store: store,
    projection: {
      'cashToman': projection['cashToman'],
      'openExecutory': projection['openExecutory'],
    },
    independentExpect: {
      'cashToman': expect['cashToman'] ?? '50000000',
      'openExecutory': expect['openExecutory'] ?? 0,
    },
    requiredEventTypes: const ['tradeAgreement', 'agreementCancellation'],
  );
}

E2B5ManufacturedScenarioResult _runLUnpaid(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db);
  final piece = _piece(pieceId: 'pL1', n: '4.000', g: '5.000', s: '1.000');
  _seal(db: db, owner: b.owner, piece: piece, snapshotId: 'snap-L1');
  _postBuy(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-L1',
    tradeId: 'L1u',
    consideration: BigInt.from(7000000),
    at: _day,
  );
  final store0 = b.live.repo.memoryStore;
  final dlv = b.live.postDelivery(
    obligationId: _assetObl(store0, 'L1u').obligationId,
    quantity: '4.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 1)),
    idempotencyKey: 'dlv-L1u',
  );
  b.live.postPurchaseReturn(
    originalEventId: dlv.event.eventId,
    personId: _supplier,
    quantity: '4.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 2)),
    reason: 'unpaid-return',
    assetIdentityKey: piece.identity.key,
    idempotencyKey: 'pret-L1u',
  );
  final store = b.repo.memoryStore;
  final projection = <String, Object?>{
    'cashToman': _tomanQty(store),
    'ap': _roleBalance(store, ZarAccountSystemRole.apControl).toString(),
    'manufacturedCarrying': ZarManufacturedReports.goldInventoryGlReconciliation(
      store: store,
    ).manufacturedCarryingToman.toString(),
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'L-unpaid-return',
    db: db,
    store: store,
    projection: projection,
    independentExpect: {
      'cashToman': expect['cashToman'] ?? '50000000',
      'ap': expect['ap'] ?? '0',
      'manufacturedCarrying': expect['manufacturedCarrying'] ?? '0',
    },
    requiredEventTypes: const ['purchaseReturn'],
  );
}

E2B5ManufacturedScenarioResult _runLPaid(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db);
  final piece = _piece(pieceId: 'pL2', n: '4.000', g: '5.000', s: '1.000');
  _seal(db: db, owner: b.owner, piece: piece, snapshotId: 'snap-L2');
  _acquirePaid(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-L2',
    tradeId: 'L2p',
    consideration: BigInt.from(7000000),
    at: _day.subtract(const Duration(hours: 1)),
  );
  final buyDlv = b.repo.memoryStore.events.values.firstWhere(
    (e) =>
        e.economicType == ZarSettlementEconomicType.delivery &&
        e.idempotencyKey == 'dlv-L2p',
  );
  b.live.postPurchaseReturn(
    originalEventId: buyDlv.eventId,
    personId: _supplier,
    quantity: '4.000',
    cashboxId: _cash,
    actorId: _actor,
    effectiveAt: _day,
    reason: 'paid-return',
    assetIdentityKey: piece.identity.key,
    idempotencyKey: 'pret-L2p',
  );
  final ar = b.repo.memoryStore.obligations.values.firstWhere(
    (o) => o.isOpen && o.isRecognizedReceivable && o.personId == _supplier,
  );
  b.live.postCollection(
    personId: _supplier,
    cashboxId: _cash,
    amountToman: BigInt.from(7000000),
    actorId: _actor,
    effectiveAt: _day.add(const Duration(minutes: 1)),
    obligationId: ar.obligationId,
    idempotencyKey: 'col-L2p',
  );
  final store = b.repo.memoryStore;
  final projection = <String, Object?>{
    'cashToman': _tomanQty(store),
    'ar': _roleBalance(store, ZarAccountSystemRole.arControl).toString(),
    'manufacturedCarrying': ZarManufacturedReports.goldInventoryGlReconciliation(
      store: store,
    ).manufacturedCarryingToman.toString(),
  };
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  return _finish(
    id: 'L-paid-return',
    db: db,
    store: store,
    projection: projection,
    independentExpect: {
      'cashToman': expect['cashToman'] ?? '50000000',
      'ar': expect['ar'] ?? '0',
      'manufacturedCarrying': expect['manufacturedCarrying'] ?? '0',
    },
    requiredEventTypes: const ['purchaseReturn', 'collection'],
  );
}

E2B5ManufacturedScenarioResult _runQ(
  ZarAccountingSqlite db,
  Map<String, Object?> scenario,
) {
  final b = _boot(db);
  var rejects = 0;
  try {
    b.live.postTradeAgreement(
      personId: _supplier,
      side: 'buy',
      asset: ZarAssetIdentity.manufacturedSku('sku1'),
      quantity: '2',
      amountToman: BigInt.from(1000),
      actorId: _actor,
      effectiveAt: _day,
      tradeId: 'Q-sku',
      idempotencyKey: 'q-sku',
    );
  } on FormatException {
    rejects += 1;
  }
  try {
    b.live.postTradeAgreement(
      personId: _supplier,
      side: 'buy',
      asset: ZarAssetIdentity.manufacturedPiece('pMissing'),
      quantity: '4.000',
      amountToman: _pACost,
      actorId: _actor,
      effectiveAt: _day,
      tradeId: 'Q-nosnap',
      idempotencyKey: 'q-nosnap',
    );
  } on FormatException {
    rejects += 1;
  }
  final piece = _piece(pieceId: 'pQ', n: '4.000');
  _seal(db: db, owner: b.owner, piece: piece, snapshotId: 'snap-Q');
  _postBuy(
    live: b.live,
    db: db,
    owner: b.owner,
    piece: piece,
    snapshotId: 'snap-Q',
    tradeId: 'Q-frac',
    consideration: _pACost,
    at: _day,
  );
  try {
    b.live.postDelivery(
      obligationId: _assetObl(b.repo.memoryStore, 'Q-frac').obligationId,
      quantity: '2.000',
      cashboxId: _cash,
      actorId: _actor,
      effectiveAt: _day.add(const Duration(minutes: 1)),
      idempotencyKey: 'q-frac',
    );
  } on FormatException {
    rejects += 1;
  }
  final store = b.repo.memoryStore;
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  final projection = <String, Object?>{'rejects': rejects};
  final semantic = e1c5SemanticDocument(store, db, store.workspaceId);
  final aggErr = _compareExpect(projection, {
    'rejects': expect['rejects'] ?? 3,
  });
  final semErr = _semanticStructureOk(semantic);
  final error = aggErr ?? semErr;
  return E2B5ManufacturedScenarioResult(
    id: 'Q-identity-controls',
    matched: error == null,
    aggregateMatched: aggErr == null,
    semanticMatched: semErr == null,
    projection: projection,
    semantic: semantic,
    error: error,
  );
}
