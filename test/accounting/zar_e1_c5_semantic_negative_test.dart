import 'dart:convert';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

/// Proves the detailed comparator sees discrepancies that aggregate balances hide.
/// The corruption case mutates a disposable ledger. It is not a recovery tool.
void main() {
  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('semantic comparison fails when person attribution changes and AR does not', () {
    final harness = _postOpeningReceivable();
    try {
      final semantic = e1c5SemanticDocument(
        harness.repo.memoryStore,
        harness.db,
        harness.repo.workspaceId,
      );
      final tampered = jsonDecode(jsonEncode(semantic)) as Map<String, Object?>;
      final journals = tampered['journals']! as List;
      var changed = false;
      for (final raw in journals) {
        final journal = Map<String, Object?>.from(raw as Map);
        final lines = journal['lines']! as List;
        for (var i = 0; i < lines.length; i++) {
          final line = Map<String, Object?>.from(lines[i] as Map);
          if (line['role'] == 'ar_control') {
            line['person'] = 'person-2';
            lines[i] = line;
            changed = true;
          }
        }
      }
      expect(changed, isTrue);
      expect(jsonEncode(semantic) == jsonEncode(tampered), isFalse);
      expect(e1c5RoleNet(semantic, 'ar_control'), e1c5RoleNet(tampered, 'ar_control'));
    } finally {
      harness.db.close();
    }
  });

  test('closed obligation without fulfilment evidence fails the history check', () {
    final harness = _postCollectedReceivable();
    try {
      final semantic = e1c5SemanticDocument(
        harness.repo.memoryStore,
        harness.db,
        harness.repo.workspaceId,
      );
      final closed = (semantic['obligations']! as List).where((raw) {
        final row = Map<String, Object?>.from(raw as Map);
        return row['open'] == false;
      });
      expect(closed, isNotEmpty);
      final tampered = jsonDecode(jsonEncode(semantic)) as Map<String, Object?>;
      (tampered['fulfilments']! as List).clear();
      final scenario = {
        'steps': harness.steps,
        'expect': {
          'obligations': <Object?>[],
        },
      };
      expect(e1c5SemanticInvariant(semantic, scenario), isNull);
      expect(e1c5SemanticInvariant(tampered, scenario), isNotNull);
      expect(e1c5RoleNet(semantic, 'ar_control'), e1c5RoleNet(tampered, 'ar_control'));
    } finally {
      harness.db.close();
    }
  });

  test('a return linked to the wrong original event fails the comparator', () {
    final harness = _postReturn();
    try {
      final semantic = e1c5SemanticDocument(
        harness.repo.memoryStore,
        harness.db,
        harness.repo.workspaceId,
      );
      final links = Map<String, Object?>.from(semantic['links']! as Map);
      final returns = links['returns']! as List;
      expect(returns, isNotEmpty);
      final tampered = jsonDecode(jsonEncode(semantic)) as Map<String, Object?>;
      final tamperedLinks = Map<String, Object?>.from(tampered['links']! as Map);
      final tamperedReturns = tamperedLinks['returns']! as List;
      final link = Map<String, Object?>.from(tamperedReturns.first as Map);
      link['originalStep'] = 'neg-open';
      tamperedReturns[0] = link;
      final scenario = {'steps': harness.steps, 'expect': harness.expect};
      expect(e1c5SemanticInvariant(semantic, scenario), isNull);
      expect(jsonEncode(semantic) == jsonEncode(tampered), isFalse);
      expect(e1c5SemanticInvariant(tampered, scenario), isNotNull);
    } finally {
      harness.db.close();
    }
  });

  test('swapped fulfilment obligation refs fail while aggregates stay equal', () {
    final harness = _postTwoSimilarObligations();
    try {
      final semantic = e1c5SemanticDocument(
        harness.repo.memoryStore,
        harness.db,
        harness.repo.workspaceId,
      );
      final fulfilments = List<Object?>.from(semantic['fulfilments']! as List);
      expect(fulfilments.length, greaterThanOrEqualTo(2));
      final first = Map<String, Object?>.from(fulfilments[0]! as Map);
      final second = Map<String, Object?>.from(fulfilments[1]! as Map);
      final swappedFirst = Map<String, Object?>.from(first);
      final swappedSecond = Map<String, Object?>.from(second);
      swappedFirst['obligationRef'] = second['obligationRef'];
      swappedSecond['obligationRef'] = first['obligationRef'];
      final tampered = jsonDecode(jsonEncode(semantic)) as Map<String, Object?>;
      tampered['fulfilments'] = [swappedFirst, swappedSecond, ...fulfilments.skip(2)];
      final scenario = {'steps': harness.steps, 'expect': harness.expect};
      expect(e1c5SemanticInvariant(semantic, scenario), isNull);
      expect(e1c5SemanticInvariant(tampered, scenario), isNotNull);
      expect(e1c5RoleNet(semantic, 'ar_control'), e1c5RoleNet(tampered, 'ar_control'));
    } finally {
      harness.db.close();
    }
  });

  test('orphan fulfilment evidence fails the comparison contract', () {
    final harness = _postCollectedReceivable();
    try {
      final semantic = e1c5SemanticDocument(
        harness.repo.memoryStore,
        harness.db,
        harness.repo.workspaceId,
      );
      final tampered = jsonDecode(jsonEncode(semantic)) as Map<String, Object?>;
      final fulfilments = List<Object?>.from(tampered['fulfilments']! as List);
      fulfilments.add({
        'eventStep': 'neg-col',
        'obligationRef': '',
        'unresolved': true,
        'quantity': '1',
        'effectiveAt': '2026-08-01T09:00:00.000Z',
      });
      tampered['fulfilments'] = fulfilments;
      final scenario = {
        'steps': harness.steps,
        'expect': {'obligations': <Object?>[]},
      };
      expect(e1c5SemanticInvariant(semantic, scenario), isNull);
      expect(e1c5SemanticInvariant(tampered, scenario), isNotNull);
      expect(e1c5RoleNet(semantic, 'ar_control'), e1c5RoleNet(tampered, 'ar_control'));
    } finally {
      harness.db.close();
    }
  });

  test('return linked to another valid delivery fails exact original check', () {
    final harness = _postTwoDeliveriesAndOneReturn();
    try {
      final semantic = e1c5SemanticDocument(
        harness.repo.memoryStore,
        harness.db,
        harness.repo.workspaceId,
      );
      final tampered = jsonDecode(jsonEncode(semantic)) as Map<String, Object?>;
      final links = Map<String, Object?>.from(tampered['links']! as Map);
      final returns = List<Object?>.from(links['returns']! as List);
      final link = Map<String, Object?>.from(returns.first! as Map);
      link['originalStep'] = 'neg-dlv-b';
      returns[0] = link;
      links['returns'] = returns;
      tampered['links'] = links;
      final scenario = {'steps': harness.steps, 'expect': harness.expect};
      expect(e1c5SemanticInvariant(semantic, scenario), isNull);
      expect(e1c5SemanticInvariant(tampered, scenario), isNotNull);
    } finally {
      harness.db.close();
    }
  });

  test('hydration semantic loss fails while aggregate balances stay equal', () {
    final harness = _postReturn();
    try {
      final semantic = e1c5SemanticDocument(
        harness.repo.memoryStore,
        harness.db,
        harness.repo.workspaceId,
      );
      final tampered = jsonDecode(jsonEncode(semantic)) as Map<String, Object?>;
      final links = Map<String, Object?>.from(tampered['links']! as Map);
      links['returns'] = <Object?>[];
      tampered['links'] = links;
      final scenario = {'steps': harness.steps, 'expect': harness.expect};
      expect(e1c5SemanticInvariant(semantic, scenario), isNull);
      expect(e1c5SemanticInvariant(tampered, scenario), isNotNull);
      expect(e1c5RoleNet(semantic, 'ar_control'), e1c5RoleNet(tampered, 'ar_control'));
      expect(e1c5RoleNet(semantic, 'inventory_gold'), e1c5RoleNet(tampered, 'inventory_gold'));
    } finally {
      harness.db.close();
    }
  });

  test('durable rows detect a change that leaves aggregate balances equal', () {
    final harness = _postOpeningReceivable();
    try {
      final store = harness.repo.memoryStore;
      final shape = {
        'eventCount': store.events.length,
        'journalCount': store.journals.length,
        'layers': <Object?>[],
        'obligations': <Object?>[],
        'positions': <Object?>[],
        'roleNets': <String, String>{},
      };
      final projection = projectE1C5(store, shape);
      final backup = harness.db.exportBackup(store.workspaceId);
      final before = e1c5CanonicalFromBackup(backup);
      final clone = jsonDecode(jsonEncode(backup)) as Map<String, Object?>;
      final audits = Map<String, Object?>.from(clone['audits']! as Map);
      final rows = List<Object?>.from(audits['rows']! as List);
      rows.add({
        'audit_id': 'injected-diagnostic',
        'workspace_id': store.workspaceId,
        'note': 'non-financial rejection diagnostic',
      });
      audits['rows'] = rows;
      clone['audits'] = audits;
      final after = e1c5CanonicalFromBackup(clone);
      expect(before == after, isFalse);
      expect(jsonEncode(projectE1C5(store, shape)), jsonEncode(projection));
      expect(projection.containsKey('audits'), isFalse);
    } finally {
      harness.db.close();
    }
  });

  test('CORRUPTION-INJECTION inconsistent original fulfilment is rejected without new rows', () {
    final harness = _postDeliveredSale();
    try {
      final store = harness.repo.memoryStore;
      final before = e1c5DurableCanonical(harness.db, store.workspaceId);
      final fulfilment = store.obligationFulfilments.lastWhere(
        (item) => store.obligations[item.obligationId]?.assetIdentity.key == 'gold:750',
      );
      store.obligationFulfilments.remove(fulfilment);
      store.obligationFulfilments.add(
        ZarObligationFulfilment(
          fulfilmentId: fulfilment.fulfilmentId,
          obligationId: fulfilment.obligationId,
          workspaceId: fulfilment.workspaceId,
          eventId: fulfilment.eventId,
          quantity: '3',
          at: fulfilment.at,
        ),
      );
      expect(
        () => harness.repo.post(
          ZarPostAccountingCommand(
            workspaceId: store.workspaceId,
            idempotencyKey: 'neg-corrupt-return',
            actorId: e1c5Actor,
            economicType: ZarSettlementEconomicType.saleReturn,
            effectiveAt: DateTime.utc(2026, 6, 15, 12),
            payload: {
              'personId': 'person-1',
              'cashboxId': 'cashbox-a',
              'quantity': '4',
              'originalEventId': store.events.values
                  .firstWhere((event) => event.idempotencyKey == 'neg-dlv')
                  .eventId,
              'reason': 'corruption injection',
            },
          ),
        ),
        throwsFormatException,
      );
      expect(e1c5DurableCanonical(harness.db, store.workspaceId), before);
    } finally {
      harness.db.close();
    }
  });
}

class _Harness {
  _Harness(this.db, this.repo, this.steps, this.expect);

  final ZarAccountingSqlite db;
  final ZarPersistentAccountingRepository repo;
  final List<Map<String, Object?>> steps;
  Map<String, Object?> expect;
}

_Harness _open() {
  final db = ZarAccountingSqlite.memory();
  final repo = ZarPersistentAccountingRepository(
    db: db,
    workspaceId: 'ws-semantic-negative',
    enqueueOutbox: false,
  );
  repo.bootstrapLab(
    cashboxIds: const ['cashbox-a', 'cashbox-b'],
    actorId: e1c5Actor,
  );
  return _Harness(db, repo, [], {});
}

void _send(_Harness harness, Map<String, Object?> step) {
  harness.steps.add(step);
  harness.repo.post(
    ZarPostAccountingCommand(
      workspaceId: harness.repo.workspaceId,
      idempotencyKey: step['idempotencyKey']! as String,
      actorId: e1c5Actor,
      economicType: ZarSettlementEconomicType.values.byName(
        step['economicType']! as String,
      ),
      effectiveAt: DateTime.parse(step['effectiveAt']! as String).toUtc(),
      payload: Map<String, Object?>.from(step['payload']! as Map),
    ),
  );
}

_Harness _postOpeningReceivable() {
  final harness = _open();
  _send(harness, {
    'idempotencyKey': 'neg-ar',
    'economicType': 'openingReceivable',
    'effectiveAt': '2026-08-01T08:00:00.000Z',
    'payload': {'personId': 'person-1', 'amountToman': '100'},
  });
  return harness;
}

_Harness _postCollectedReceivable() {
  final harness = _postOpeningReceivable();
  final store = harness.repo.memoryStore;
  final obligationId = store.obligations.values
      .firstWhere((item) => item.economicKind.name == 'recognizedReceivable')
      .obligationId;
  _send(harness, {
    'idempotencyKey': 'neg-col',
    'economicType': 'collection',
    'effectiveAt': '2026-08-01T09:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'amountToman': '100',
      'obligationId': obligationId,
    },
  });
  return harness;
}

_Harness _postDeliveredSale() {
  final harness = _open();
  _send(harness, {
    'idempotencyKey': 'neg-open',
    'economicType': 'openingInventory',
    'effectiveAt': '2026-06-01T11:00:00.000Z',
    'payload': {
      'assetIdentityKey': 'gold:750',
      'quantity': '10',
      'carryingCostToman': '50000000',
      'cashboxId': 'cashbox-a',
    },
  });
  _send(harness, {
    'idempotencyKey': 'neg-agr',
    'economicType': 'tradeAgreement',
    'effectiveAt': '2026-06-01T12:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'side': 'sell',
      'assetIdentityKey': 'gold:750',
      'quantity': '10',
      'amountToman': '100000000',
      'tradeId': 't-neg',
    },
  });
  final obligationId = harness.repo.memoryStore.obligations.values
      .firstWhere((item) => item.assetIdentity.key == 'gold:750')
      .obligationId;
  _send(harness, {
    'idempotencyKey': 'neg-dlv',
    'economicType': 'delivery',
    'effectiveAt': '2026-06-01T13:00:00.000Z',
    'payload': {
      'obligationId': obligationId,
      'quantity': '10',
      'cashboxId': 'cashbox-a',
    },
  });
  return harness;
}

_Harness _postReturn() {
  final harness = _postDeliveredSale();
  final store = harness.repo.memoryStore;
  final receivable = store.obligations.values.firstWhere(
    (item) => item.economicKind.name == 'recognizedReceivable',
  );
  _send(harness, {
    'idempotencyKey': 'neg-col',
    'economicType': 'collection',
    'effectiveAt': '2026-06-10T12:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'amountToman': '100000000',
      'obligationId': receivable.obligationId,
    },
  });
  final deliveryId = store.events.values
      .firstWhere((event) => event.idempotencyKey == 'neg-dlv')
      .eventId;
  _send(harness, {
    'idempotencyKey': 'neg-ret',
    'economicType': 'saleReturn',
    'effectiveAt': '2026-06-15T12:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'quantity': '4',
      'originalEventId': deliveryId,
      'reason': 'chronological return',
    },
  });
  // Fixture-shaped reference for the exact-original semantic invariant.
  final last = Map<String, Object?>.from(harness.steps.last);
  final payload = Map<String, Object?>.from(last['payload']! as Map);
  payload['originalEventId'] = {'\$ref': 'event:neg-dlv'};
  last['payload'] = payload;
  harness.steps[harness.steps.length - 1] = last;
  harness.expect = {
    'obligations': [
      {
        'kind': 'recognizedPayable',
        'direction': 'deliver',
        'asset': 'currency:TOMAN',
        'remaining': '40000000',
        'person': 'person-1',
        'tradeId': 't-neg',
      },
    ],
  };
  return harness;
}

_Harness _postTwoSimilarObligations() {
  final harness = _open();
  _send(harness, {
    'idempotencyKey': 'neg-ar-a',
    'economicType': 'openingReceivable',
    'effectiveAt': '2026-08-01T08:00:00.000Z',
    'payload': {'personId': 'person-1', 'amountToman': '100'},
  });
  _send(harness, {
    'idempotencyKey': 'neg-ar-b',
    'economicType': 'openingReceivable',
    'effectiveAt': '2026-08-01T08:05:00.000Z',
    'payload': {'personId': 'person-1', 'amountToman': '100'},
  });
  final store = harness.repo.memoryStore;
  final receivables = store.obligations.values
      .where((item) => item.economicKind.name == 'recognizedReceivable')
      .toList();
  expect(receivables.length, 2);
  _send(harness, {
    'idempotencyKey': 'neg-col-a',
    'economicType': 'collection',
    'effectiveAt': '2026-08-01T09:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'amountToman': '100',
      'obligationId': receivables[0].obligationId,
    },
  });
  _send(harness, {
    'idempotencyKey': 'neg-col-b',
    'economicType': 'collection',
    'effectiveAt': '2026-08-01T09:05:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'amountToman': '100',
      'obligationId': receivables[1].obligationId,
    },
  });
  harness.expect = {'obligations': <Object?>[]};
  return harness;
}

_Harness _postTwoDeliveriesAndOneReturn() {
  final harness = _open();
  _send(harness, {
    'idempotencyKey': 'neg-open',
    'economicType': 'openingInventory',
    'effectiveAt': '2026-06-01T11:00:00.000Z',
    'payload': {
      'assetIdentityKey': 'gold:750',
      'quantity': '20',
      'carryingCostToman': '100000000',
      'cashboxId': 'cashbox-a',
    },
  });
  for (final entry in [
    ('a', 't-neg-a', 'neg-agr-a', 'neg-dlv-a'),
    ('b', 't-neg-b', 'neg-agr-b', 'neg-dlv-b'),
  ]) {
    final tradeId = entry.$2;
    final agr = entry.$3;
    final dlv = entry.$4;
    _send(harness, {
      'idempotencyKey': agr,
      'economicType': 'tradeAgreement',
      'effectiveAt': '2026-06-01T12:00:00.000Z',
      'payload': {
        'personId': 'person-1',
        'side': 'sell',
        'assetIdentityKey': 'gold:750',
        'quantity': '10',
        'amountToman': '100000000',
        'tradeId': tradeId,
      },
    });
    final obligationId = harness.repo.memoryStore.obligations.values
        .firstWhere(
          (item) =>
              item.linkedTradeId == tradeId &&
              item.assetIdentity.key == 'gold:750',
        )
        .obligationId;
    _send(harness, {
      'idempotencyKey': dlv,
      'economicType': 'delivery',
      'effectiveAt': '2026-06-01T13:00:00.000Z',
      'payload': {
        'obligationId': obligationId,
        'quantity': '10',
        'cashboxId': 'cashbox-a',
      },
    });
  }
  final store = harness.repo.memoryStore;
  final receivable = store.obligations.values.firstWhere(
    (item) =>
        item.economicKind.name == 'recognizedReceivable' &&
        item.linkedTradeId == 't-neg-a',
  );
  _send(harness, {
    'idempotencyKey': 'neg-col',
    'economicType': 'collection',
    'effectiveAt': '2026-06-10T12:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'amountToman': '100000000',
      'obligationId': receivable.obligationId,
    },
  });
  final deliveryId = store.events.values
      .firstWhere((event) => event.idempotencyKey == 'neg-dlv-a')
      .eventId;
  harness.repo.post(
    ZarPostAccountingCommand(
      workspaceId: harness.repo.workspaceId,
      idempotencyKey: 'neg-ret',
      actorId: e1c5Actor,
      economicType: ZarSettlementEconomicType.saleReturn,
      effectiveAt: DateTime.utc(2026, 6, 15, 12),
      payload: {
        'personId': 'person-1',
        'cashboxId': 'cashbox-a',
        'quantity': '4',
        'originalEventId': deliveryId,
        'reason': 'intended delivery a',
      },
    ),
  );
  harness.steps.add({
    'idempotencyKey': 'neg-ret',
    'economicType': 'saleReturn',
    'effectiveAt': '2026-06-15T12:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'quantity': '4',
      'originalEventId': {'\$ref': 'event:neg-dlv-a'},
      'reason': 'intended delivery a',
    },
  });
  harness.expect = {
    'obligations': [
      {
        'kind': 'recognizedReceivable',
        'direction': 'receive',
        'asset': 'currency:TOMAN',
        'remaining': '100000000',
        'person': 'person-1',
        'tradeId': 't-neg-b',
      },
      {
        'kind': 'recognizedPayable',
        'direction': 'deliver',
        'asset': 'currency:TOMAN',
        'remaining': '40000000',
        'person': 'person-1',
        'tradeId': 't-neg-a',
      },
    ],
  };
  return harness;
}
