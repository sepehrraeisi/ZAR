import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

/// Bounded residual integrity for E1-C5 final review.
/// CORRUPTION-INJECTION only. Not recovery or repair.
void main() {
  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test(
    'CORRUPTION-INJECTION dangling fulfilment eventId rejects return without mutation',
    () {
      final harness = _saleWithPartialCollection();
      try {
        final store = harness.repo.memoryStore;
        final before = e1c5DurableCanonical(harness.db, store.workspaceId);
        final receivable = store.obligations.values.firstWhere(
          (item) => item.economicKind.name == 'recognizedReceivable',
        );
        final index = store.obligationFulfilments.indexWhere(
          (item) => item.obligationId == receivable.obligationId,
        );
        expect(index, greaterThanOrEqualTo(0));
        final fulfilment = store.obligationFulfilments[index];
        store.obligationFulfilments[index] = ZarObligationFulfilment(
          fulfilmentId: fulfilment.fulfilmentId,
          obligationId: fulfilment.obligationId,
          workspaceId: fulfilment.workspaceId,
          eventId: 'dangling-event-missing',
          quantity: fulfilment.quantity,
          at: fulfilment.at,
        );
        expect(store.events.containsKey('dangling-event-missing'), isFalse);
        expect(
          ZarExactDecimal.parse(receivable.originalQuantity).toString(),
          '300000000',
        );
        expect(
          ZarExactDecimal.parse(receivable.remainingQuantity).toString(),
          '200000000',
        );
        expect(fulfilment.quantity, '100000000');
        expect(
          () => harness.repo.post(
            ZarPostAccountingCommand(
              workspaceId: store.workspaceId,
              idempotencyKey: 'res-dangling-ret',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.saleReturn,
              effectiveAt: DateTime.utc(2026, 6, 15, 12),
              payload: {
                'personId': 'person-1',
                'cashboxId': 'cashbox-a',
                'quantity': '4',
                'originalEventId': store.events.values
                    .firstWhere((event) => event.idempotencyKey == 'res-dlv')
                    .eventId,
                'reason': 'dangling event corruption',
              },
            ),
          ),
          throwsFormatException,
        );
        expect(e1c5DurableCanonical(harness.db, store.workspaceId), before);
      } finally {
        harness.db.close();
      }
    },
  );

  test(
    'CORRUPTION-INJECTION foreign-workspace fulfilment event is unsafe for return',
    () {
      final harness = _saleWithPartialCollection();
      try {
        final store = harness.repo.memoryStore;
        final before = e1c5DurableCanonical(harness.db, store.workspaceId);
        final receivable = store.obligations.values.firstWhere(
          (item) => item.economicKind.name == 'recognizedReceivable',
        );
        final index = store.obligationFulfilments.indexWhere(
          (item) => item.obligationId == receivable.obligationId,
        );
        final fulfilment = store.obligationFulfilments[index];
        store.obligationFulfilments[index] = ZarObligationFulfilment(
          fulfilmentId: fulfilment.fulfilmentId,
          obligationId: fulfilment.obligationId,
          workspaceId: 'ws-foreign-other',
          eventId: fulfilment.eventId,
          quantity: fulfilment.quantity,
          at: fulfilment.at,
        );
        expect(
          () => harness.repo.post(
            ZarPostAccountingCommand(
              workspaceId: store.workspaceId,
              idempotencyKey: 'res-foreign-ret',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.saleReturn,
              effectiveAt: DateTime.utc(2026, 6, 15, 12),
              payload: {
                'personId': 'person-1',
                'cashboxId': 'cashbox-a',
                'quantity': '4',
                'originalEventId': store.events.values
                    .firstWhere((event) => event.idempotencyKey == 'res-dlv')
                    .eventId,
                'reason': 'foreign workspace fulfilment',
              },
            ),
          ),
          throwsFormatException,
        );
        expect(e1c5DurableCanonical(harness.db, store.workspaceId), before);
      } finally {
        harness.db.close();
      }
    },
  );

  test(
    'CORRUPTION-INJECTION fulfilment before obligation openedAt rejects return',
    () {
      final harness = _saleWithPartialCollection();
      try {
        final store = harness.repo.memoryStore;
        final before = e1c5DurableCanonical(harness.db, store.workspaceId);
        final receivable = store.obligations.values.firstWhere(
          (item) => item.economicKind.name == 'recognizedReceivable',
        );
        final index = store.obligationFulfilments.indexWhere(
          (item) => item.obligationId == receivable.obligationId,
        );
        final fulfilment = store.obligationFulfilments[index];
        store.obligationFulfilments[index] = ZarObligationFulfilment(
          fulfilmentId: fulfilment.fulfilmentId,
          obligationId: fulfilment.obligationId,
          workspaceId: fulfilment.workspaceId,
          eventId: fulfilment.eventId,
          quantity: fulfilment.quantity,
          at: receivable.openedAt.subtract(const Duration(days: 1)),
        );
        expect(
          () => harness.repo.post(
            ZarPostAccountingCommand(
              workspaceId: store.workspaceId,
              idempotencyKey: 'res-early-ret',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.saleReturn,
              effectiveAt: DateTime.utc(2026, 6, 15, 12),
              payload: {
                'personId': 'person-1',
                'cashboxId': 'cashbox-a',
                'quantity': '4',
                'originalEventId': store.events.values
                    .firstWhere((event) => event.idempotencyKey == 'res-dlv')
                    .eventId,
                'reason': 'invalid fulfilment effective date',
              },
            ),
          ),
          throwsFormatException,
        );
        expect(e1c5DurableCanonical(harness.db, store.workspaceId), before);
      } finally {
        harness.db.close();
      }
    },
  );

  test(
    'CORRUPTION-INJECTION malformed multi-dot fulfilment quantity rejects return',
    () {
      final harness = _saleWithPartialCollection();
      try {
        final store = harness.repo.memoryStore;
        final before = e1c5DurableCanonical(harness.db, store.workspaceId);
        final receivable = store.obligations.values.firstWhere(
          (item) => item.economicKind.name == 'recognizedReceivable',
        );
        final index = store.obligationFulfilments.indexWhere(
          (item) => item.obligationId == receivable.obligationId,
        );
        final fulfilment = store.obligationFulfilments[index];
        store.obligationFulfilments[index] = ZarObligationFulfilment(
          fulfilmentId: fulfilment.fulfilmentId,
          obligationId: fulfilment.obligationId,
          workspaceId: fulfilment.workspaceId,
          eventId: fulfilment.eventId,
          quantity: '100000000.0.0',
          at: fulfilment.at,
        );
        expect(
          () => ZarExactDecimal.parse('100000000.0.0'),
          throwsFormatException,
        );
        expect(
          () => harness.repo.post(
            ZarPostAccountingCommand(
              workspaceId: store.workspaceId,
              idempotencyKey: 'res-malformed-qty-ret',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.saleReturn,
              effectiveAt: DateTime.utc(2026, 6, 15, 12),
              payload: {
                'personId': 'person-1',
                'cashboxId': 'cashbox-a',
                'quantity': '4',
                'originalEventId': store.events.values
                    .firstWhere((event) => event.idempotencyKey == 'res-dlv')
                    .eventId,
                'reason': 'malformed fulfilment quantity',
              },
            ),
          ),
          throwsFormatException,
        );
        expect(e1c5DurableCanonical(harness.db, store.workspaceId), before);
      } finally {
        harness.db.close();
      }
    },
  );

  test(
    'CORRUPTION-INJECTION malformed original and remaining quantities reject return',
    () {
      final harness = _saleWithPartialCollection();
      try {
        final store = harness.repo.memoryStore;
        final before = e1c5DurableCanonical(harness.db, store.workspaceId);
        final receivable = store.obligations.values.firstWhere(
          (item) => item.economicKind.name == 'recognizedReceivable',
        );
        store.obligations[receivable.obligationId] = ZarTradeObligation(
          obligationId: receivable.obligationId,
          workspaceId: receivable.workspaceId,
          eventId: receivable.eventId,
          personId: receivable.personId,
          direction: receivable.direction,
          assetIdentity: receivable.assetIdentity,
          originalQuantity: '300000000.0.0',
          remainingQuantity: receivable.remainingQuantity,
          openedAt: receivable.openedAt,
          unitLabel: receivable.unitLabel,
          closedAt: receivable.closedAt,
          sourceDealId: receivable.sourceDealId,
          economicKind: receivable.economicKind,
          linkedTradeId: receivable.linkedTradeId,
          counterpartObligationId: receivable.counterpartObligationId,
          totalConsiderationToman: receivable.totalConsiderationToman,
          totalAssetQuantity: receivable.totalAssetQuantity,
          allocatedConsiderationToman: receivable.allocatedConsiderationToman,
        );
        expect(
          () => harness.repo.post(
            ZarPostAccountingCommand(
              workspaceId: store.workspaceId,
              idempotencyKey: 'res-malformed-opened-ret',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.saleReturn,
              effectiveAt: DateTime.utc(2026, 6, 15, 12),
              payload: {
                'personId': 'person-1',
                'cashboxId': 'cashbox-a',
                'quantity': '4',
                'originalEventId': store.events.values
                    .firstWhere((event) => event.idempotencyKey == 'res-dlv')
                    .eventId,
                'reason': 'malformed original quantity',
              },
            ),
          ),
          throwsFormatException,
        );
        expect(e1c5DurableCanonical(harness.db, store.workspaceId), before);

        store.obligations[receivable.obligationId] = ZarTradeObligation(
          obligationId: receivable.obligationId,
          workspaceId: receivable.workspaceId,
          eventId: receivable.eventId,
          personId: receivable.personId,
          direction: receivable.direction,
          assetIdentity: receivable.assetIdentity,
          originalQuantity: '300000000',
          remainingQuantity: '200000000.1.0',
          openedAt: receivable.openedAt,
          unitLabel: receivable.unitLabel,
          closedAt: receivable.closedAt,
          sourceDealId: receivable.sourceDealId,
          economicKind: receivable.economicKind,
          linkedTradeId: receivable.linkedTradeId,
          counterpartObligationId: receivable.counterpartObligationId,
          totalConsiderationToman: receivable.totalConsiderationToman,
          totalAssetQuantity: receivable.totalAssetQuantity,
          allocatedConsiderationToman: receivable.allocatedConsiderationToman,
        );
        expect(
          () => harness.repo.post(
            ZarPostAccountingCommand(
              workspaceId: store.workspaceId,
              idempotencyKey: 'res-malformed-rem-ret',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.saleReturn,
              effectiveAt: DateTime.utc(2026, 6, 15, 12),
              payload: {
                'personId': 'person-1',
                'cashboxId': 'cashbox-a',
                'quantity': '4',
                'originalEventId': store.events.values
                    .firstWhere((event) => event.idempotencyKey == 'res-dlv')
                    .eventId,
                'reason': 'malformed remaining quantity',
              },
            ),
          ),
          throwsFormatException,
        );
        expect(e1c5DurableCanonical(harness.db, store.workspaceId), before);
      } finally {
        harness.db.close();
      }
    },
  );

  test(
    'CORRUPTION-INJECTION malformed cost-layer remaining rejects sale; exact decimals preserved',
    () {
      expect(normalizeDecimal('0'), '0');
      expect(normalizeDecimal('10.50'), '10.5');
      expect(() => normalizeDecimal('1.2.3'), throwsFormatException);
      expect(() => ZarExactDecimal.parse('100.0.0'), throwsFormatException);

      final harness = _open();
      try {
        harness.repo.post(
          ZarPostAccountingCommand(
            workspaceId: harness.repo.workspaceId,
            idempotencyKey: 'mal-layer-open',
            actorId: e1c5Actor,
            economicType: ZarSettlementEconomicType.openingInventory,
            effectiveAt: DateTime.utc(2026, 6, 1, 11),
            payload: {
              'assetIdentityKey': 'gold:750',
              'quantity': '100',
              'carryingCostToman': '1000',
              'cashboxId': 'cashbox-a',
            },
          ),
        );
        harness.repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity =
            '100.0.0';
        harness.repo.post(
          ZarPostAccountingCommand(
            workspaceId: harness.repo.workspaceId,
            idempotencyKey: 'mal-layer-agr',
            actorId: e1c5Actor,
            economicType: ZarSettlementEconomicType.tradeAgreement,
            effectiveAt: DateTime.utc(2026, 6, 1, 12),
            payload: {
              'personId': 'person-1',
              'side': 'sell',
              'assetIdentityKey': 'gold:750',
              'quantity': '10',
              'amountToman': '100000000',
              'tradeId': 't-mal-layer',
            },
          ),
        );
        final obligationId = harness.repo.memoryStore.obligations.values
            .firstWhere((item) => item.assetIdentity.key == 'gold:750')
            .obligationId;
        final before = e1c5DurableCanonical(
          harness.db,
          harness.repo.workspaceId,
        );
        expect(
          () => harness.repo.post(
            ZarPostAccountingCommand(
              workspaceId: harness.repo.workspaceId,
              idempotencyKey: 'mal-layer-dlv',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.delivery,
              effectiveAt: DateTime.utc(2026, 6, 1, 13),
              payload: {
                'obligationId': obligationId,
                'quantity': '10',
                'cashboxId': 'cashbox-a',
              },
            ),
          ),
          throwsFormatException,
        );
        expect(
          e1c5DurableCanonical(harness.db, harness.repo.workspaceId),
          before,
        );
      } finally {
        harness.db.close();
      }
    },
  );

  test(
    'typed cost-layer ingestion rejects missing carryingCostToman',
    () {
      // Dart's ZarCostBasisLayer stores BigInt, so a missing field cannot be
      // represented in-memory. The structural boundary is ingestion/fromMap.
      expect(
        () => ZarCostBasisLayer.fromMap({
          'layerId': 'layer-missing-carry',
          'workspaceId': 'ws-residual',
          'assetIdentityKey': 'gold:750',
          'originalQuantity': '100',
          'remainingQuantity': '100',
          'method': 'movingWeightedAverage',
          'policyVersion': 'lab-default',
          'acquisitionEventId': 'evt-1',
          'effectiveAt': '2026-06-01T11:00:00.000Z',
        }),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test(
    'explicit zero carryingCostToman remains sellable; opening still requires positive cost',
    () {
      // Opening inventory requires positive toman on both engines. Explicit zero
      // is tested by setting the authoritative layer field to "0" after create.
      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-zero-carry',
        enqueueOutbox: false,
      );
      try {
        repo.bootstrapLab(
          cashboxIds: const ['cashbox-a', 'cashbox-b'],
          actorId: e1c5Actor,
        );
        expect(
          () => repo.post(
            ZarPostAccountingCommand(
              workspaceId: repo.workspaceId,
              idempotencyKey: 'zero-open-rejected',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.openingInventory,
              effectiveAt: DateTime.utc(2026, 6, 1, 11),
              payload: {
                'assetIdentityKey': 'gold:750',
                'quantity': '100',
                'carryingCostToman': '0',
                'cashboxId': 'cashbox-a',
              },
            ),
          ),
          throwsFormatException,
        );
        repo.post(
          ZarPostAccountingCommand(
            workspaceId: repo.workspaceId,
            idempotencyKey: 'zero-open',
            actorId: e1c5Actor,
            economicType: ZarSettlementEconomicType.openingInventory,
            effectiveAt: DateTime.utc(2026, 6, 1, 11),
            payload: {
              'assetIdentityKey': 'gold:750',
              'quantity': '100',
              'carryingCostToman': '1000',
              'cashboxId': 'cashbox-a',
            },
          ),
        );
        repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman =
            BigInt.zero;
        repo.post(
          ZarPostAccountingCommand(
            workspaceId: repo.workspaceId,
            idempotencyKey: 'zero-agr',
            actorId: e1c5Actor,
            economicType: ZarSettlementEconomicType.tradeAgreement,
            effectiveAt: DateTime.utc(2026, 6, 1, 12),
            payload: {
              'personId': 'person-1',
              'side': 'sell',
              'assetIdentityKey': 'gold:750',
              'quantity': '10',
              'amountToman': '100000000',
              'tradeId': 't-zero',
            },
          ),
        );
        final obligationId = repo.memoryStore.obligations.values
            .firstWhere((item) => item.assetIdentity.key == 'gold:750')
            .obligationId;
        expect(
          () => repo.post(
            ZarPostAccountingCommand(
              workspaceId: repo.workspaceId,
              idempotencyKey: 'zero-dlv',
              actorId: e1c5Actor,
              economicType: ZarSettlementEconomicType.delivery,
              effectiveAt: DateTime.utc(2026, 6, 1, 13),
              payload: {
                'obligationId': obligationId,
                'quantity': '10',
                'cashboxId': 'cashbox-a',
              },
            ),
          ),
          returnsNormally,
        );
        expect(
          repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.zero,
        );
      } finally {
        db.close();
      }
    },
  );
}

class _Harness {
  _Harness(this.db, this.repo);

  final ZarAccountingSqlite db;
  final ZarPersistentAccountingRepository repo;
}

_Harness _open() {
  final db = ZarAccountingSqlite.memory();
  final repo = ZarPersistentAccountingRepository(
    db: db,
    workspaceId: 'ws-residual-integrity',
    enqueueOutbox: false,
  );
  repo.bootstrapLab(
    cashboxIds: const ['cashbox-a', 'cashbox-b'],
    actorId: e1c5Actor,
  );
  return _Harness(db, repo);
}

void _send(_Harness harness, Map<String, Object?> step) {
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

_Harness _saleWithPartialCollection() {
  final harness = _open();
  _send(harness, {
    'idempotencyKey': 'res-open',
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
    'idempotencyKey': 'res-agr',
    'economicType': 'tradeAgreement',
    'effectiveAt': '2026-06-01T12:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'side': 'sell',
      'assetIdentityKey': 'gold:750',
      'quantity': '10',
      'amountToman': '300000000',
      'tradeId': 't-res',
    },
  });
  final obligationId = harness.repo.memoryStore.obligations.values
      .firstWhere((item) => item.assetIdentity.key == 'gold:750')
      .obligationId;
  _send(harness, {
    'idempotencyKey': 'res-dlv',
    'economicType': 'delivery',
    'effectiveAt': '2026-06-01T13:00:00.000Z',
    'payload': {
      'obligationId': obligationId,
      'quantity': '10',
      'cashboxId': 'cashbox-a',
    },
  });
  final receivable = harness.repo.memoryStore.obligations.values.firstWhere(
    (item) => item.economicKind.name == 'recognizedReceivable',
  );
  _send(harness, {
    'idempotencyKey': 'res-col',
    'economicType': 'collection',
    'effectiveAt': '2026-06-10T12:00:00.000Z',
    'payload': {
      'personId': 'person-1',
      'cashboxId': 'cashbox-a',
      'amountToman': '100000000',
      'obligationId': receivable.obligationId,
    },
  });
  return harness;
}
