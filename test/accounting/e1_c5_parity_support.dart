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
    required this.steps,
    required this.rejected,
    required this.projection,
    this.error,
  });

  final String id;
  final bool matched;
  final int steps;
  final int rejected;
  final Map<String, Object?> projection;
  final String? error;

  Map<String, Object?> toJson() => {
    'id': id,
    'matched': matched,
    'steps': steps,
    'rejected': rejected,
    'projection': projection,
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
  final body = <String, Object?>{
    'engine': 'dart',
    'dartScenarios': results.length,
    'dartSteps': steps,
    'dartMatched': matched,
    'scenarios': [for (final r in results) r.toJson()],
  };
  File('build/e1-c5/dart-results.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(body),
  );
}

E1C5ScenarioResult _runOne(Map<String, Object?> scenario) {
  final id = scenario['id']! as String;
  final db = ZarAccountingSqlite.memory();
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
    final store = repo.memoryStore;
    final expect = Map<String, Object?>.from(scenario['expect']! as Map);
    final sent = <String, ZarPostAccountingCommand>{};
    final refs = <String, String>{};
    var steps = 0;
    var rejected = 0;
    for (final raw in scenario['steps']! as List) {
      final step = Map<String, Object?>.from(raw as Map);
      steps += 1;
      final before = _projection(store, expect);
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
          return E1C5ScenarioResult(
            id: id,
            matched: false,
            steps: steps,
            rejected: rejected,
            projection: before,
            error: 'replay target missing: $replayOf',
          );
        }
        command = prior;
      } else {
        command = _command(step, store.workspaceId, refs);
      }
      final wantReject = step['expectRejected'] == true;
      try {
        final receipt = repo.post(command);
        if (wantReject) {
          return E1C5ScenarioResult(
            id: id,
            matched: false,
            steps: steps,
            rejected: rejected,
            projection: _projection(store, expect),
            error: 'expected rejection for ${command.idempotencyKey}',
          );
        }
        if (replayOf != null && !receipt.replayed) {
          return E1C5ScenarioResult(
            id: id,
            matched: false,
            steps: steps,
            rejected: rejected,
            projection: _projection(store, expect),
            error: 'replay was not idempotent: $replayOf',
          );
        }
        if (replayOf == null) {
          sent[command.idempotencyKey] = command;
        }
        _index(store, refs);
      } catch (error) {
        if (!wantReject) {
          return E1C5ScenarioResult(
            id: id,
            matched: false,
            steps: steps,
            rejected: rejected,
            projection: _projection(store, expect),
            error: '$error',
          );
        }
        rejected += 1;
        final after = _projection(store, expect);
        if (jsonEncode(before) != jsonEncode(after)) {
          return E1C5ScenarioResult(
            id: id,
            matched: false,
            steps: steps,
            rejected: rejected,
            projection: after,
            error: 'rejected command changed state: $error',
          );
        }
      }
    }
    final actual = _projection(store, expect);
    final wanted = _expectedProjection(expect);
    final same = jsonEncode(actual) == jsonEncode(wanted);
    String? error;
    if (!same) {
      error = 'projection mismatch\nactual=$actual\nexpect=$wanted';
    } else {
      error = _reports(store, expect);
    }
    return E1C5ScenarioResult(
      id: id,
      matched: error == null,
      steps: steps,
      rejected: rejected,
      projection: actual,
      error: error,
    );
  } finally {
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
