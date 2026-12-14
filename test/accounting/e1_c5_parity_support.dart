import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';

/// Shared E1-C5 fixture runner. Expected amounts stay in the JSON spec.
/// This file does not invent a second accounting engine.
class E1C5Spec {
  E1C5Spec(this.raw);

  final Map<String, Object?> raw;

  List<Map<String, Object?>> get scenarios => [
    for (final item in raw['scenarios']! as List)
      Map<String, Object?>.from(item as Map),
  ];

  static E1C5Spec load([String path = 'test/fixtures/accounting_e1_c5_scenarios.json']) {
    final decoded = jsonDecode(File(path).readAsStringSync());
    return E1C5Spec(Map<String, Object?>.from(decoded as Map));
  }
}

class E1C5ScenarioResult {
  E1C5ScenarioResult({
    required this.id,
    required this.matched,
    required this.aggregateMatched,
    required this.semanticMatched,
    required this.steps,
    required this.rejected,
    required this.rejectionChecks,
    required this.projection,
    required this.semantic,
    this.error,
  });

  final String id;
  final bool matched;
  final bool aggregateMatched;
  final bool semanticMatched;
  final int steps;
  final int rejected;
  final int rejectionChecks;
  final Map<String, Object?> projection;
  final Map<String, Object?> semantic;
  final String? error;

  Map<String, Object?> toJson() => {
    'id': id,
    'matched': matched,
    'aggregateMatched': aggregateMatched,
    'semanticMatched': semanticMatched,
    'steps': steps,
    'rejected': rejected,
    'rejectionChecks': rejectionChecks,
    'projection': projection,
    'semantic': semantic,
    if (error != null) 'error': error,
  };
}

const e1c5Actor = 'owner-c5';

/// Runs every fixture on disposable SQLite through the real posting engine.
List<E1C5ScenarioResult> runE1C5DartScenarios(E1C5Spec spec) {
  final out = <E1C5ScenarioResult>[];
  for (final scenario in spec.scenarios) {
    out.add(_runOne(scenario));
  }
  return out;
}

void writeE1C5DartResults(List<E1C5ScenarioResult> results) {
  final dir = Directory('build/e1-c5');
  dir.createSync(recursive: true);
  final steps = results.fold<int>(0, (sum, r) => sum + r.steps);
  final matched = results.where((r) => r.matched).length;
  final aggregate = results.where((r) => r.aggregateMatched).length;
  final semantic = results.where((r) => r.semanticMatched).length;
  final rejectionChecks = results.fold<int>(0, (sum, r) => sum + r.rejectionChecks);
  final body = <String, Object?>{
    'engine': 'dart',
    'dartScenarios': results.length,
    'dartSteps': steps,
    'dartMatched': matched,
    'dartAggregate': aggregate,
    'dartSemantic': semantic,
    'rejectionChecks': rejectionChecks,
    'scenarios': [for (final r in results) r.toJson()],
  };
  File('build/e1-c5/dart-results.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(body),
  );
}

E1C5ScenarioResult _fail(
  String id,
  int steps,
  int rejected,
  Map<String, Object?> projection,
  String error,
) {
  return E1C5ScenarioResult(
    id: id,
    matched: false,
    aggregateMatched: false,
    semanticMatched: false,
    steps: steps,
    rejected: rejected,
    rejectionChecks: 0,
    projection: projection,
    semantic: const {},
    error: error,
  );
}

E1C5ScenarioResult _runOne(Map<String, Object?> scenario) {
  final id = scenario['id']! as String;
  final db = ZarAccountingSqlite.memory();
  final needsForeign = (scenario['steps']! as List).any(
    (raw) => raw is Map && raw['auth'] == 'crossWorkspace',
  );
  final foreignDb = needsForeign ? ZarAccountingSqlite.memory() : null;
  try {
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-$id',
      enqueueOutbox: false,
    );
    repo.bootstrapLab(
      cashboxIds: const ['cashbox-a', 'cashbox-b'],
      actorId: e1c5Actor,
    );
    if (foreignDb != null) {
      ZarPersistentAccountingRepository(
        db: foreignDb,
        workspaceId: 'ws-foreign',
        enqueueOutbox: false,
      ).bootstrapLab(
        cashboxIds: const ['cashbox-a', 'cashbox-b'],
        actorId: e1c5Actor,
      );
    }
    final store = repo.memoryStore;
    final expect = Map<String, Object?>.from(scenario['expect']! as Map);
    final sent = <String, ZarPostAccountingCommand>{};
    final refs = <String, String>{};
    var steps = 0;
    var rejected = 0;
    for (final raw in scenario['steps']! as List) {
      final step = Map<String, Object?>.from(raw as Map);
      steps += 1;
      if (step['action'] == 'lockPeriod') {
        final current = store.openPeriod!;
        store.openPeriod = ZarAccountingOpenPeriod(
          periodId: current.periodId,
          workspaceId: current.workspaceId,
          label: current.label,
          startsAt: current.startsAt,
          endsAt: current.endsAt,
          locked: true,
        );
        if (store.periods.isNotEmpty) {
          store.periods
            ..clear()
            ..add(store.openPeriod!);
        }
        continue;
      }
      final replayOf = step['replayOf'] as String?;
      final ZarPostAccountingCommand command;
      if (replayOf != null) {
        final prior = sent[replayOf];
        if (prior == null) {
          return _fail(id, steps, rejected, _projection(store, expect), 'replay target missing: $replayOf');
        }
        command = prior;
      } else {
        command = _command(step, store.workspaceId, refs);
      }
      final wantReject = step['expectRejected'] == true;
      final beforeDurable = wantReject ? e1c5DurableCanonical(db, store.workspaceId) : null;
      final beforeForeign = wantReject && foreignDb != null
          ? e1c5DurableCanonical(foreignDb, 'ws-foreign')
          : null;
      try {
        final receipt = repo.post(command);
        if (wantReject) {
          return _fail(
            id,
            steps,
            rejected,
            _projection(store, expect),
            'expected rejection for ${command.idempotencyKey}',
          );
        }
        if (replayOf != null && !receipt.replayed) {
          return _fail(
            id,
            steps,
            rejected,
            _projection(store, expect),
            'replay was not idempotent: $replayOf',
          );
        }
        if (replayOf == null) {
          sent[command.idempotencyKey] = command;
        }
        _index(store, refs);
      } catch (error) {
        if (!wantReject) {
          return _fail(id, steps, rejected, _projection(store, expect), '$error');
        }
        final category = e1c5RejectionCategory(error);
        final wanted = step['rejectCategory'] as String? ??
            ((step['auth'] == 'crossWorkspace' || step['auth'] == 'nonMember')
                ? 'forbidden'
                : 'business');
        if (category != wanted) {
          return _fail(
            id,
            steps,
            rejected,
            _projection(store, expect),
            'rejection category $category != $wanted ($error)',
          );
        }
        if (category == 'infrastructure') {
          return _fail(
            id,
            steps,
            rejected,
            _projection(store, expect),
            'infrastructure failure is not a business rejection: $error',
          );
        }
        final afterDurable = e1c5DurableCanonical(db, store.workspaceId);
        if (beforeDurable != afterDurable) {
          return _fail(
            id,
            steps,
            rejected + 1,
            _projection(store, expect),
            'rejected command changed durable rows: $error',
          );
        }
        if (foreignDb != null && step['auth'] == 'crossWorkspace') {
          final afterForeign = e1c5DurableCanonical(foreignDb, 'ws-foreign');
          if (beforeForeign != afterForeign) {
            return _fail(
              id,
              steps,
              rejected + 1,
              _projection(store, expect),
              'rejected command changed the target workspace',
            );
          }
        }
        rejected += 1;
      }
    }
    final actual = _projection(store, expect);
    final wanted = _expectedProjection(expect);
    final aggregateOk = jsonEncode(actual) == jsonEncode(wanted);
    final reportError = aggregateOk ? _reports(store, expect) : null;
    final semantic = e1c5SemanticDocument(store, db, store.workspaceId);
    final invariant = e1c5SemanticInvariant(semantic, scenario);
    final semanticOk = invariant == null;
    String? error;
    if (!aggregateOk) {
      error = 'projection mismatch\nactual=$actual\nexpect=$wanted';
    } else if (reportError != null) {
      error = reportError;
    } else if (!semanticOk) {
      error = invariant;
    }
    return E1C5ScenarioResult(
      id: id,
      matched: error == null,
      aggregateMatched: aggregateOk && reportError == null,
      semanticMatched: semanticOk,
      steps: steps,
      rejected: rejected,
      rejectionChecks: rejected,
      projection: actual,
      semantic: semantic,
      error: error,
    );
  } finally {
    foreignDb?.close();
    db.close();
  }
}

ZarPostAccountingCommand _command(
  Map<String, Object?> step,
  String workspaceId,
  Map<String, String> refs,
) {
  final auth = step['auth'] as String? ?? 'member';
  final actor = step['actorId'] as String? ??
      (auth == 'nonMember' ? 'intruder' : e1c5Actor);
  final workspace = step['workspaceId'] as String? ??
      (auth == 'crossWorkspace' ? 'ws-foreign' : workspaceId);
  final payload = _resolve(
    Map<String, Object?>.from(step['payload']! as Map),
    refs,
  );
  return ZarPostAccountingCommand(
    workspaceId: workspace,
    idempotencyKey: step['idempotencyKey']! as String,
    actorId: actor,
    economicType: ZarSettlementEconomicType.values.byName(
      step['economicType']! as String,
    ),
    effectiveAt: DateTime.parse(step['effectiveAt']! as String).toUtc(),
    payload: payload,
  );
}

Map<String, Object?> _resolve(Map<String, Object?> payload, Map<String, String> refs) {
  return payload.map((key, value) => MapEntry(key, _resolveValue(value, refs)));
}

Object? _resolveValue(Object? value, Map<String, String> refs) {
  if (value is Map && value.length == 1 && value.containsKey(r'$ref')) {
    final ref = value[r'$ref'] as String;
    final id = refs[ref];
    if (id == null) {
      throw FormatException('missing fixture ref $ref');
    }
    return id;
  }
  if (value is Map) {
    return value.map(
      (key, item) => MapEntry('$key', _resolveValue(item, refs)),
    );
  }
  if (value is List) {
    return [for (final item in value) _resolveValue(item, refs)];
  }
  return value;
}

void _index(ZarAccountingLedgerStore store, Map<String, String> refs) {
  for (final event in store.events.values) {
    refs['event:${event.idempotencyKey}'] = event.eventId;
  }
  for (final journal in store.journals.values) {
    final event = store.events[journal.eventId];
    if (event != null) {
      refs['journal:${event.idempotencyKey}'] = journal.journalId;
    }
  }
  for (final obligation in store.obligations.values) {
    final key = _obligationRef(obligation);
    final remaining = _normQty(obligation.remainingQuantity);
    if (remaining != '0' || !refs.containsKey(key)) {
      refs[key] = obligation.obligationId;
    }
  }
}

String _obligationRef(ZarTradeObligation obligation) {
  final trade = obligation.linkedTradeId ?? '';
  return 'obl:$trade:${obligation.economicKind.name}:${obligation.assetIdentity.key}';
}

Map<String, Object?> _projection(
  ZarAccountingLedgerStore store,
  Map<String, Object?> expect,
) {
  final layers = <Map<String, Object?>>[];
  for (final layer in store.costLayers.values) {
    final qty = _normQty(layer.remainingQuantity);
    final carrying = layer.carryingCostToman.toString();
    if (qty == '0' && carrying == '0') continue;
    layers.add({
      'asset': layer.assetIdentityKey,
      'quantity': qty,
      'carrying': carrying,
    });
  }
  layers.sort((a, b) => '${a['asset']}'.compareTo('${b['asset']}'));

  final sums = <String, ZarExactDecimal>{};
  for (final movement in store.movements.values) {
    final key =
        '${movement.cashboxId}|${movement.assetIdentity.key}|${movement.ownership.name}';
    final delta = ZarExactDecimal.parseSigned(movement.quantityDelta);
    sums[key] = (sums[key] ?? ZarExactDecimal.parse('0')).add(delta);
  }
  final positions = <Map<String, Object?>>[];
  for (final entry in sums.entries) {
    final qty = _normQty(entry.value.toString());
    if (qty == '0') continue;
    final parts = entry.key.split('|');
    positions.add({
      'cashbox': parts[0],
      'asset': parts[1],
      'ownership': parts[2],
      'quantity': qty,
    });
  }
  positions.sort((a, b) {
    final left = '${a['cashbox']}|${a['asset']}|${a['ownership']}';
    final right = '${b['cashbox']}|${b['asset']}|${b['ownership']}';
    return left.compareTo(right);
  });

  final obligations = <Map<String, Object?>>[];
  for (final obligation in store.obligations.values) {
    final remaining = _normQty(obligation.remainingQuantity);
    if (remaining == '0') continue;
    obligations.add({
      'kind': obligation.economicKind.name,
      'direction': obligation.direction.name,
      'asset': obligation.assetIdentity.key,
      'remaining': remaining,
      'person': obligation.personId,
      'tradeId': obligation.linkedTradeId ?? '',
    });
  }
  obligations.sort(_rowSort);

  final roleNets = <String, BigInt>{};
  for (final journal in store.journals.values) {
    if (journal.status != ZarJournalStatus.posted) {
      throw FormatException('non-posted journal ${journal.journalId}');
    }
    for (final line in journal.lines) {
      final role = _roleFor(store, line.accountId);
      roleNets[role] =
          (roleNets[role] ?? BigInt.zero) + line.debitToman - line.creditToman;
    }
  }
  final nets = <String, String>{};
  for (final entry in roleNets.entries) {
    if (entry.value == BigInt.zero) continue;
    nets[entry.key] = entry.value.toString();
  }
  final netSum = roleNets.values.fold(BigInt.zero, (a, b) => a + b);
  if (netSum != BigInt.zero) {
    throw FormatException('role nets do not balance: $nets');
  }

  final body = <String, Object?>{
    'eventCount': store.events.length,
    'journalCount': store.journals.length,
    'layers': layers,
    'obligations': obligations,
    'positions': positions,
    'roleNets': _sorted(nets),
  };
  if (expect.containsKey('orderedInventoryDebits')) {
    final journals = store.journals.values.toList()
      ..sort((a, b) {
        final byTime = a.effectiveAt.compareTo(b.effectiveAt);
        if (byTime != 0) return byTime;
        return a.documentNumber.compareTo(b.documentNumber);
      });
    final debits = <String>[];
    for (final journal in journals) {
      for (final line in journal.lines) {
        final role = _roleFor(store, line.accountId);
        if (role == ZarAccountSystemRole.inventoryGold &&
            line.debitToman > BigInt.zero) {
          debits.add(line.debitToman.toString());
        }
      }
    }
    body['orderedInventoryDebits'] = debits;
  }
  if (expect.containsKey('openDeliverToman')) {
    var total = BigInt.zero;
    for (final obligation in store.obligations.values) {
      if (_normQty(obligation.remainingQuantity) == '0') continue;
      if (obligation.direction != ZarObligationDirection.deliver) continue;
      if (obligation.assetIdentity.key != 'currency:TOMAN') continue;
      total += BigInt.parse(obligation.remainingQuantity);
    }
    body['openDeliverToman'] = total.toString();
  }
  return body;
}

Map<String, Object?> _expectedProjection(Map<String, Object?> expect) {
  final layers = [
    for (final raw in (expect['layers'] as List?) ?? const [])
      Map<String, Object?>.from(raw as Map),
  ]..sort((a, b) => '${a['asset']}'.compareTo('${b['asset']}'));
  final positions = [
    for (final raw in (expect['positions'] as List?) ?? const [])
      Map<String, Object?>.from(raw as Map),
  ]..sort((a, b) {
      final left = '${a['cashbox']}|${a['asset']}|${a['ownership']}';
      final right = '${b['cashbox']}|${b['asset']}|${b['ownership']}';
      return left.compareTo(right);
    });
  final obligations = [
    for (final raw in (expect['obligations'] as List?) ?? const [])
      Map<String, Object?>.from(raw as Map),
  ]..sort(_rowSort);
  final nets = <String, String>{};
  final rawNets = Map<String, Object?>.from(
    (expect['roleNets'] as Map?) ?? const {},
  );
  for (final entry in rawNets.entries) {
    nets[entry.key] = '${entry.value}';
  }
  final body = <String, Object?>{
    'eventCount': expect['eventCount'],
    'journalCount': expect['journalCount'],
    'layers': layers,
    'obligations': obligations,
    'positions': positions,
    'roleNets': _sorted(nets),
  };
  if (expect.containsKey('orderedInventoryDebits')) {
    body['orderedInventoryDebits'] = expect['orderedInventoryDebits'];
  }
  if (expect.containsKey('openDeliverToman')) {
    body['openDeliverToman'] = '${expect['openDeliverToman']}';
  }
  return body;
}

int _rowSort(Map<String, Object?> a, Map<String, Object?> b) {
  final left =
      '${a['kind']}|${a['direction']}|${a['asset']}|${a['person']}|${a['tradeId']}|${a['remaining']}';
  final right =
      '${b['kind']}|${b['direction']}|${b['asset']}|${b['person']}|${b['tradeId']}|${b['remaining']}';
  return left.compareTo(right);
}

String _roleFor(ZarAccountingLedgerStore store, String accountId) {
  final role = store.accounts[accountId]?.systemRole;
  if (role != null && role.isNotEmpty) return role;
  return 'id:$accountId';
}

Map<String, String> _sorted(Map<String, String> values) {
  final keys = values.keys.toList()..sort();
  return {for (final key in keys) key: values[key]!};
}

String _normQty(String raw) {
  var text = raw.trim();
  if (text.startsWith('+')) text = text.substring(1);
  final negative = text.startsWith('-');
  if (negative) text = text.substring(1);
  if (!text.contains('.')) {
    text = text.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  } else {
    final parts = text.split('.');
    var whole = parts[0].replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (whole.isEmpty) whole = '0';
    final frac = parts.sublist(1).join().replaceFirst(RegExp(r'0+$'), '');
    text = frac.isEmpty ? whole : '$whole.$frac';
  }
  if (text.isEmpty) text = '0';
  if (text == '0') return '0';
  return negative ? '-$text' : text;
}

String? _reports(ZarAccountingLedgerStore store, Map<String, Object?> expect) {
  final raw = expect['reports'];
  if (raw is! Map) return null;
  final wanted = Map<String, Object?>.from(raw);
  final reports = ZarAccountingReports(store);
  final pl = reports.profitAndLoss();
  final bs = reports.balanceSheet();
  String? mismatch(String key, BigInt actual) {
    if (!wanted.containsKey(key)) return null;
    if (actual.toString() != '${wanted[key]}') {
      return '$key actual=$actual expect=${wanted[key]}';
    }
    return null;
  }

  final checks = <String?>[
    mismatch('netProfit', pl.netProfit),
    mismatch('revenue', pl.revenue),
    mismatch('netSales', pl.netSales),
    mismatch('cogs', pl.cogs),
    mismatch('grossProfit', pl.grossProfit),
    mismatch('operatingExpenses', pl.operatingExpenses),
    mismatch('totalAssets', bs.totalAssets),
    mismatch('totalLiabilities', bs.totalLiabilities),
    mismatch('totalEquity', bs.totalEquity),
    mismatch('difference', bs.difference),
  ];
  if (wanted.containsKey('ownerCapital')) {
    checks.add(
      mismatch(
        'ownerCapital',
        reports.ownerCapitalStatement().closingRegisteredCapitalToman,
      ),
    );
  }
  if (wanted.containsKey('bookEquity')) {
    checks.add(mismatch('bookEquity', reports.bookEquity().bookEquityToman));
  }
  if (wanted['completeness'] == 'complete') {
    if (pl.completeness != ZarReportCompleteness.complete) {
      return 'profit completeness ${pl.completeness.name}';
    }
    final recon = reports.controlReconciliation();
    if (!recon.subledgersReconciled ||
        recon.completeness != ZarReportCompleteness.complete) {
      return 'subledgers not reconciled';
    }
  }
  if (wanted.containsKey('recognizedAr')) {
    final recon = reports.controlReconciliation();
    final ar = recon.pairs.singleWhere((p) => p.name == 'recognized_ar');
    checks.add(mismatch('recognizedAr', ar.subledgerToman ?? BigInt.zero));
  }
  if (wanted.containsKey('depositLiability')) {
    final recon = reports.controlReconciliation();
    final dep = recon.pairs.singleWhere((p) => p.name == 'customer_deposits');
    checks.add(mismatch('depositLiability', dep.subledgerToman ?? BigInt.zero));
  }
  final periodRaw = wanted['reportPeriod'];
  final flowRaw = wanted['cashFlow'];
  if (periodRaw is Map && flowRaw is Map) {
    final period = ZarReportPeriod.custom(
      fromInclusive: DateTime.parse('${periodRaw['from']}').toUtc(),
      toInclusive: DateTime.parse('${periodRaw['to']}').toUtc(),
      label: 'e1-c5',
    );
    final flow = reports.cashFlow(period: period);
    final flowExpect = Map<String, Object?>.from(flowRaw);
    String? flowCheck(String key, BigInt actual) {
      if (!flowExpect.containsKey(key)) return null;
      if (actual.toString() != '${flowExpect[key]}') {
        return 'cashFlow.$key actual=$actual expect=${flowExpect[key]}';
      }
      return null;
    }

    checks.addAll([
      flowCheck('operating', flow.operating),
      flowCheck('investing', flow.investing),
      flowCheck('financing', flow.financing),
      flowCheck('netMovement', flow.netMovement),
      flowCheck('openingCash', flow.openingCash),
      flowCheck('closingCash', flow.closingCash),
      flowCheck('transferEliminated', flow.transferEliminated),
    ]);
  }
  final marketRaw = wanted['market'];
  if (marketRaw is Map) {
    final marketExpect = Map<String, Object?>.from(marketRaw);
    final quote = ZarMarketRateQuote(
      quoteId: 'q-e1-c5',
      workspaceId: store.workspaceId,
      assetIdentity: ZarAssetIdentity.gold(
        fineness: '${marketExpect['fineness']}',
      ),
      unitPriceToman: BigInt.parse('${marketExpect['quoteTomanPerGram']}'),
      quotedAt: DateTime.utc(2026, 8, 1, 17),
      sourceKind: ZarMarketRateSourceKind.manual,
      fineness: '${marketExpect['fineness']}',
      sourceLabel: 'synthetic',
    );
    final market = reports.marketNetWorth(quotes: [quote]);
    if ('${market.marketNetWorthToman}' != '${marketExpect['marketNetWorth']}') {
      return 'marketNetWorth ${market.marketNetWorthToman}';
    }
    if ('${market.unrealizedGapToman}' != '${marketExpect['unrealized']}') {
      return 'unrealized ${market.unrealizedGapToman}';
    }
    if (reports.profitAndLoss().netProfit.toString() !=
        '${marketExpect['officialNetProfit']}') {
      return 'official profit changed after the quote';
    }
  }
  for (final item in checks) {
    if (item != null) return item;
  }
  return null;
}

Map<String, Object?> projectE1C5(
  ZarAccountingLedgerStore store,
  Map<String, Object?> expect,
) => _projection(store, expect);

Map<String, Object?> expectedE1C5(Map<String, Object?> expect) =>
    _expectedProjection(expect);

String? reportsE1C5(
  ZarAccountingLedgerStore store,
  Map<String, Object?> expect,
) => _reports(store, expect);

String e1c5Iso(DateTime value) {
  final text = value.toUtc().toIso8601String();
  if (text.endsWith('Z') && !text.contains('.')) {
    return text.replaceFirst('Z', '.000Z');
  }
  return text;
}

String e1c5RejectionCategory(Object error) {
  if (error is! FormatException) return 'infrastructure';
  final text = error.message;
  if (text.contains('فضای کاری') ||
      text.contains('عضو فضای کاری') ||
      text.contains('مجوز ثبت مالی')) {
    return 'forbidden';
  }
  return 'business';
}

String e1c5DurableCanonical(ZarAccountingSqlite db, String workspaceId) {
  return e1c5CanonicalFromBackup(db.exportBackup(workspaceId));
}

String e1c5CanonicalFromBackup(Map<String, Object?> backup) {
  const keys = [
    'events',
    'journals',
    'lines',
    'movements',
    'obligations',
    'fulfilments',
    'costBasis',
    'receipts',
    'audits',
  ];
  final body = <String, Object?>{};
  for (final key in keys) {
    final block = backup[key];
    final rows = <Object?>[];
    if (block is Map && block['rows'] is List) {
      for (final raw in block['rows'] as List) {
        rows.add(_sortedJson(raw));
      }
    }
    final encoded = [for (final row in rows) jsonEncode(row)]..sort();
    body[key] = encoded;
  }
  final ops = backup['ops'];
  if (ops is Map && ops['syncOutbox'] != null) {
    body['syncOutbox'] = _sortedJson(ops['syncOutbox']);
  }
  return jsonEncode(body);
}

Object? _sortedJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList()..sort();
    return {for (final key in keys) key: _sortedJson(value[key])};
  }
  if (value is List) {
    return [for (final item in value) _sortedJson(item)];
  }
  return value;
}

Map<String, Object?> e1c5SemanticDocument(
  ZarAccountingLedgerStore store,
  ZarAccountingSqlite db,
  String workspaceId,
) {
  final stepOfEvent = <String, String>{
    for (final event in store.events.values) event.eventId: event.idempotencyKey,
  };
  final events = [
    for (final event in store.events.values)
      {
        'step': event.idempotencyKey,
        'type': event.economicType.name,
        'effectiveAt': e1c5Iso(event.effectiveAt),
      },
  ]..sort((a, b) => '${a['effectiveAt']}|${a['step']}'.compareTo('${b['effectiveAt']}|${b['step']}'));

  final journalStep = <String, String>{};
  final journals = <Map<String, Object?>>[];
  final returns = <Map<String, Object?>>[];
  final reversals = <Map<String, Object?>>[];
  final orderedJournals = store.journals.values.toList()
    ..sort((a, b) {
      final byDate = a.effectiveAt.compareTo(b.effectiveAt);
      if (byDate != 0) return byDate;
      return (stepOfEvent[a.eventId] ?? a.eventId).compareTo(stepOfEvent[b.eventId] ?? b.eventId);
    });
  for (final journal in orderedJournals) {
    final step = stepOfEvent[journal.eventId] ?? '';
    journalStep[journal.journalId] = step;
    final lines = [
      for (final line in journal.lines)
        {
          'role': _roleFor(store, line.accountId),
          'debit': line.debitToman.toString(),
          'credit': line.creditToman.toString(),
          'person': line.personId ?? '',
          'cashbox': line.cashboxId ?? '',
        },
    ]..sort((a, b) => '${a['role']}|${a['debit']}|${a['credit']}|${a['person']}|${a['cashbox']}'.compareTo(
        '${b['role']}|${b['debit']}|${b['credit']}|${b['person']}|${b['cashbox']}',
      ));
    journals.add({
      'step': step,
      'effectiveAt': e1c5Iso(journal.effectiveAt),
      'status': journal.status.name,
      'lines': lines,
    });
    final memo = journal.memo ?? '';
    final match = RegExp(r'returnOf=([^;]+)').firstMatch(memo);
    if (match != null) {
      returns.add({
        'step': step,
        'originalStep': stepOfEvent[match.group(1)!] ?? '',
      });
    }
  }
  final backup = db.exportBackup(workspaceId);
  final linkedReturnSteps = {for (final link in returns) link['step'] as String};
  final eventBlock = backup['events'];
  if (eventBlock is Map && eventBlock['rows'] is List) {
    for (final raw in eventBlock['rows'] as List) {
      if (raw is! Map) continue;
      final step = '${raw['idempotency_key'] ?? ''}';
      final type = '${raw['economic_type'] ?? ''}';
      if (type != 'saleReturn' && type != 'purchaseReturn') continue;
      if (step.isEmpty || linkedReturnSteps.contains(step)) continue;
      final payloadRaw = raw['payload_json'];
      if (payloadRaw is! String || payloadRaw.isEmpty) continue;
      final payload = jsonDecode(payloadRaw);
      if (payload is! Map) continue;
      final original = payload['originalEventId'];
      if (original is! String || original.isEmpty) continue;
      returns.add({
        'step': step,
        'originalStep': stepOfEvent[original] ?? '',
      });
      linkedReturnSteps.add(step);
    }
  }
  for (final journal in orderedJournals) {
    final target = journal.reversesJournalId;
    if (target == null || target.isEmpty) continue;
    reversals.add({
      'step': stepOfEvent[journal.eventId] ?? '',
      'originalStep': journalStep[target] ?? '',
    });
  }
  returns.sort((a, b) => '${a['step']}'.compareTo('${b['step']}'));
  reversals.sort((a, b) => '${a['step']}'.compareTo('${b['step']}'));

  final movements = [
    for (final movement in store.movements.values)
      {
        'step': stepOfEvent[movement.eventId] ?? '',
        'cashbox': movement.cashboxId,
        'asset': movement.assetIdentity.key,
        'quantity': _normQty(movement.quantityDelta),
        'ownership': movement.ownership.name,
        'effectiveAt': e1c5Iso(movement.effectiveAt),
      },
  ]..sort((a, b) => '${a['effectiveAt']}|${a['step']}|${a['cashbox']}|${a['asset']}|${a['quantity']}'.compareTo(
      '${b['effectiveAt']}|${b['step']}|${b['cashbox']}|${b['asset']}|${b['quantity']}',
    ));

  final obligations = <Map<String, Object?>>[];
  final obligationById = <String, ZarTradeObligation>{};
  final obligationRefById = <String, String>{};
  for (final obligation in store.obligations.values) {
    obligationById[obligation.obligationId] = obligation;
    obligations.add({
      'creationStep': stepOfEvent[obligation.eventId] ?? '',
      'kind': obligation.economicKind.name,
      'direction': obligation.direction.name,
      'asset': obligation.assetIdentity.key,
      'original': _normQty(obligation.originalQuantity),
      'remaining': _normQty(obligation.remainingQuantity),
      'person': obligation.personId,
      'tradeId': obligation.linkedTradeId ?? '',
      'openedAt': e1c5Iso(obligation.openedAt),
      'open': _normQty(obligation.remainingQuantity) != '0',
      '_id': obligation.obligationId,
    });
  }
  obligations.sort((a, b) => _semanticObligationKey(a).compareTo(_semanticObligationKey(b)));
  _assignSemanticObligationRefs(obligations, obligationRefById);

  final fulfilments = <Map<String, Object?>>[];
  for (final fulfilment in store.obligationFulfilments) {
    final obligation = obligationById[fulfilment.obligationId];
    final eventStep = stepOfEvent[fulfilment.eventId] ?? '';
    if (obligation == null) {
      fulfilments.add({
        'eventStep': eventStep,
        'obligationRef': '',
        'unresolved': true,
        'quantity': _normQty(fulfilment.quantity),
        'effectiveAt': e1c5Iso(fulfilment.at),
      });
      continue;
    }
    fulfilments.add({
      'eventStep': eventStep,
      'obligationRef': obligationRefById[fulfilment.obligationId] ?? '',
      'kind': obligation.economicKind.name,
      'direction': obligation.direction.name,
      'asset': obligation.assetIdentity.key,
      'person': obligation.personId,
      'tradeId': obligation.linkedTradeId ?? '',
      'openedAt': e1c5Iso(obligation.openedAt),
      'original': _normQty(obligation.originalQuantity),
      'quantity': _normQty(fulfilment.quantity),
      'effectiveAt': e1c5Iso(fulfilment.at),
    });
  }
  fulfilments.sort(
    (a, b) =>
        '${a['effectiveAt']}|${a['eventStep']}|${a['obligationRef']}|${a['quantity']}'
            .compareTo(
              '${b['effectiveAt']}|${b['eventStep']}|${b['obligationRef']}|${b['quantity']}',
            ),
  );

  final layers = [
    for (final layer in store.costLayers.values)
      {
        'asset': layer.assetIdentityKey,
        'quantity': _normQty(layer.remainingQuantity),
        'carrying': layer.carryingCostToman.toString(),
        'acquisitionStep': stepOfEvent[layer.acquisitionEventId] ?? '',
      },
  ]..sort((a, b) => '${a['asset']}'.compareTo('${b['asset']}'));

  final receipts = <Map<String, Object?>>[];
  final receiptBlock = backup['receipts'];
  if (receiptBlock is Map && receiptBlock['rows'] is List) {
    for (final raw in receiptBlock['rows'] as List) {
      if (raw is! Map) continue;
      final step = '${raw['idempotency_key'] ?? raw['idempotencyKey'] ?? ''}';
      final replayed = raw['replayed'] == 1 || raw['replayed'] == true;
      receipts.add({'step': step, 'replayed': replayed});
    }
  }
  receipts.sort((a, b) => '${a['step']}'.compareTo('${b['step']}'));

  return {
    'events': events,
    'journals': journals,
    'movements': movements,
    'obligations': obligations,
    'fulfilments': fulfilments,
    'layers': layers,
    'receipts': receipts,
    'links': {'returns': returns, 'reversals': reversals},
  };
}

String _semanticObligationKey(Map<String, Object?> row) {
  return '${row['creationStep']}|${row['openedAt']}|${row['kind']}|${row['direction']}|${row['asset']}|${row['person']}|${row['tradeId']}|${row['original']}|${row['remaining']}';
}

String _semanticObligationIdentity(Map<String, Object?> row) {
  return '${row['creationStep']}|${row['kind']}|${row['direction']}|${row['asset']}|${row['person']}|${row['tradeId']}|${row['original']}';
}

void _assignSemanticObligationRefs(
  List<Map<String, Object?>> obligations,
  Map<String, String> obligationRefById,
) {
  final counts = <String, int>{};
  for (final row in obligations) {
    final identity = _semanticObligationIdentity(row);
    counts[identity] = (counts[identity] ?? 0) + 1;
  }
  final seen = <String, int>{};
  for (final row in obligations) {
    final identity = _semanticObligationIdentity(row);
    final total = counts[identity] ?? 1;
    final index = (seen[identity] ?? 0) + 1;
    seen[identity] = index;
    final ref = total == 1 ? identity : '$identity#$index';
    row['ref'] = ref;
    final id = row.remove('_id');
    if (id is String && id.isNotEmpty) {
      obligationRefById[id] = ref;
    }
  }
}

String? _fixtureRefStep(Object? raw) {
  if (raw is Map && raw['\$ref'] is String) {
    final ref = raw['\$ref']! as String;
    final parts = ref.split(':');
    if (parts.length >= 2) {
      return parts.sublist(1).join(':');
    }
    return ref;
  }
  if (raw is String && raw.isNotEmpty) return raw;
  return null;
}

String? e1c5SemanticInvariant(
  Map<String, Object?> semantic,
  Map<String, Object?> scenario,
) {
  final events = [
    for (final item in semantic['events']! as List)
      Map<String, Object?>.from(item as Map),
  ];
  final eventSteps = {for (final event in events) event['step'] as String};
  final successfulKeys = <String>{
    for (final raw in scenario['steps']! as List)
      if (raw is Map &&
          raw['action'] != 'lockPeriod' &&
          raw['replayOf'] == null &&
          raw['expectRejected'] != true &&
          raw['idempotencyKey'] != null)
        raw['idempotencyKey'] as String,
  };
  final expected = <Map<String, Object?>>[];
  for (final raw in scenario['steps']! as List) {
    final step = Map<String, Object?>.from(raw as Map);
    if (step['action'] == 'lockPeriod' || step['replayOf'] != null) continue;
    final key = step['idempotencyKey'] as String?;
    if (key == null) continue;
    if (step['expectRejected'] == true) {
      if (eventSteps.contains(key) && !successfulKeys.contains(key)) {
        return 'rejected step $key persisted an economic event';
      }
      continue;
    }
    expected.add({
      'step': key,
      'type': step['economicType'],
      'effectiveAt': e1c5Iso(DateTime.parse(step['effectiveAt']! as String)),
    });
  }
  expected.sort((a, b) => '${a['effectiveAt']}|${a['step']}'.compareTo('${b['effectiveAt']}|${b['step']}'));
  if (jsonEncode(events) != jsonEncode(expected)) {
    return 'semantic events differ from fixture steps';
  }
  for (final raw in semantic['journals']! as List) {
    final journal = Map<String, Object?>.from(raw as Map);
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final lineRaw in journal['lines']! as List) {
      final line = Map<String, Object?>.from(lineRaw as Map);
      debit += BigInt.parse('${line['debit']}');
      credit += BigInt.parse('${line['credit']}');
    }
    if (debit != credit) {
      return 'journal ${journal['step']} does not balance';
    }
  }
  final obligationsByRef = <String, Map<String, Object?>>{};
  final refs = <String>{};
  for (final raw in semantic['obligations']! as List) {
    final obligation = Map<String, Object?>.from(raw as Map);
    final ref = '${obligation['ref'] ?? ''}';
    if (ref.isEmpty || '${obligation['creationStep'] ?? ''}'.isEmpty) {
      return 'obligation is missing a collision-safe semantic reference';
    }
    if (!refs.add(ref)) {
      return 'obligation semantic references collide';
    }
    obligationsByRef[ref] = obligation;
  }
  for (final raw in semantic['fulfilments']! as List) {
    final fulfilment = Map<String, Object?>.from(raw as Map);
    if (fulfilment['unresolved'] == true ||
        '${fulfilment['obligationRef'] ?? ''}'.isEmpty) {
      return 'orphan or unresolved fulfilment evidence is present';
    }
    final obligation = obligationsByRef['${fulfilment['obligationRef']}'];
    if (obligation == null) {
      return 'fulfilment refers to an unknown obligation';
    }
    if (fulfilment['kind'] != obligation['kind'] ||
        fulfilment['direction'] != obligation['direction'] ||
        fulfilment['asset'] != obligation['asset'] ||
        fulfilment['person'] != obligation['person'] ||
        fulfilment['tradeId'] != obligation['tradeId'] ||
        fulfilment['openedAt'] != obligation['openedAt'] ||
        fulfilment['original'] != obligation['original']) {
      return 'fulfilment obligation identity does not match its reference';
    }
  }
  final consumed = <String, ZarExactDecimal>{};
  for (final raw in semantic['fulfilments']! as List) {
    final fulfilment = Map<String, Object?>.from(raw as Map);
    final key = '${fulfilment['obligationRef']}';
    final qty = ZarExactDecimal.parse('${fulfilment['quantity']}');
    consumed[key] = (consumed[key] ?? ZarExactDecimal.parse('0')).add(qty);
  }
  final openActual = <Map<String, Object?>>[];
  for (final obligation in obligationsByRef.values) {
    final ref = '${obligation['ref']}';
    final taken = consumed[ref] ?? ZarExactDecimal.parse('0');
    final explained = ZarExactDecimal.parse('${obligation['original']}').add(
      ZarExactDecimal.parseSigned('-${taken.toString()}'),
    );
    if (_normQty(explained.toString()) != '${obligation['remaining']}') {
      return 'obligation history does not explain ${obligation['kind']} ${obligation['tradeId']}';
    }
    if (obligation['open'] == true) {
      openActual.add({
        'kind': obligation['kind'],
        'direction': obligation['direction'],
        'asset': obligation['asset'],
        'remaining': obligation['remaining'],
        'person': obligation['person'],
        'tradeId': obligation['tradeId'],
      });
    }
  }
  final expect = Map<String, Object?>.from(scenario['expect']! as Map);
  final openWanted = [
    for (final item in (expect['obligations'] as List?) ?? const [])
      Map<String, Object?>.from(item as Map),
  ]..sort(_rowSort);
  openActual.sort(_rowSort);
  if (jsonEncode(openActual) != jsonEncode(openWanted)) {
    return 'open semantic obligations differ from the independent aggregate list';
  }
  final links = Map<String, Object?>.from(semantic['links']! as Map);
  final intendedReturns = <String, String>{};
  final intendedReversals = <String, String>{};
  for (final raw in scenario['steps']! as List) {
    final step = Map<String, Object?>.from(raw as Map);
    if (step['expectRejected'] == true || step['replayOf'] != null) continue;
    final key = step['idempotencyKey'] as String?;
    if (key == null) continue;
    final payload = Map<String, Object?>.from(
      (step['payload'] as Map?) ?? const {},
    );
    final type = step['economicType'] as String?;
    if (type == 'saleReturn' || type == 'purchaseReturn') {
      final intended = _fixtureRefStep(payload['originalEventId']);
      if (intended == null || intended.isEmpty) {
        return 'return $key is missing the intended original delivery reference';
      }
      intendedReturns[key] = intended;
    }
    if (type == 'adjustment' && payload['kind'] == 'journal_reversal') {
      final intended = _fixtureRefStep(payload['reversesJournalId']);
      if (intended == null || intended.isEmpty) {
        return 'reversal $key is missing the intended original journal reference';
      }
      intendedReversals[key] = intended;
    }
  }
  final linkedReturns = <String, String>{};
  for (final raw in links['returns']! as List) {
    final link = Map<String, Object?>.from(raw as Map);
    final step = '${link['step']}';
    final original = '${link['originalStep'] ?? ''}';
    if (original.isEmpty) {
      return 'return $step lost its original delivery reference';
    }
    final intended = intendedReturns[step];
    if (intended == null) {
      return 'return $step has no fixture-intended original reference';
    }
    if (original != intended) {
      return 'return $step links to $original instead of intended $intended';
    }
    linkedReturns[step] = original;
  }
  for (final raw in links['reversals']! as List) {
    final link = Map<String, Object?>.from(raw as Map);
    final step = '${link['step']}';
    final original = '${link['originalStep'] ?? ''}';
    if (original.isEmpty) {
      return 'reversal $step lost its original journal reference';
    }
    final intended = intendedReversals[step];
    if (intended == null) {
      return 'reversal $step has no fixture-intended original reference';
    }
    if (original != intended) {
      return 'reversal $step links to $original instead of intended $intended';
    }
  }
  if (!intendedReturns.keys.toSet().containsAll(linkedReturns.keys) ||
      !linkedReturns.keys.toSet().containsAll(intendedReturns.keys)) {
    return 'return events and original-event links do not match';
  }
  return null;
}

int e1c5RoleNet(Map<String, Object?> semantic, String role) {
  var net = 0;
  for (final raw in semantic['journals']! as List) {
    final journal = Map<String, Object?>.from(raw as Map);
    for (final lineRaw in journal['lines']! as List) {
      final line = Map<String, Object?>.from(lineRaw as Map);
      if (line['role'] != role) continue;
      net += int.parse('${line['debit']}') - int.parse('${line['credit']}');
    }
  }
  return net;
}
