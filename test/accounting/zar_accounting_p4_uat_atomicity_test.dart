import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_asset_identity.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  test('P4-UAT ops+acct+outbox single txn — fail before ops rolls back all',
      () async {
    final dir = await Directory.systemTemp.createTemp('zar-uat-atom-');
    final path = '${dir.path}${Platform.pathSeparator}u.sqlite';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-uat',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');

    // Person FK for ops deal.
    db.rawDatabase.execute(
      '''
INSERT INTO zar_people (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('p1', 'P', 0, 1, 1, 'actor-1')
''',
    );

    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    expect(
      () => writer.runAtomic(
        (postOne) {
          postOne(
            ZarPostAccountingCommand(
              workspaceId: 'ws-uat',
              idempotencyKey: 'uat-fail-ops',
              actorId: 'actor-1',
              economicType: ZarSettlementEconomicType.openingInventory,
              effectiveAt: DateTime.utc(2026, 6, 1),
              payload: {
                'assetIdentityKey': gold.key,
                'quantity': '10',
                'carryingCostToman': '100',
                'cashboxId': 'main',
              },
            ),
          );
        },
        opsWriter: () {
          repo.insertOpsDealRaw(
            id: 'deal-1',
            businessId: 'ws-uat',
            type: 'buy',
            personId: 'p1',
            assetType: 'gold',
            goldDecimal: '10',
            goldUnit: 'gram',
            goldPurity: '750',
            pricingKind: 'gold',
            dealAtMicros: 1,
            status: 'active',
            createdBy: 'actor-1',
            createdAtMicros: 1,
            updatedAtMicros: 1,
          );
        },
        debugFailAt: 'before_ops',
      ),
      throwsA(isA<FormatException>()),
    );

    expect(repo.memoryStore.costLayerForAsset(gold.key), isNull);
    final deals = db.rawDatabase.select('SELECT id FROM zar_deals');
    expect(deals, isEmpty);
    final events = db.rawDatabase.select('SELECT * FROM zar_acct_events');
    expect(events, isEmpty);

    await db.closeAsync();
    await dir.delete(recursive: true);
  });

  test('P4-UAT ops+acct co-commit succeeds together', () async {
    final dir = await Directory.systemTemp.createTemp('zar-uat-atom-ok-');
    final path = '${dir.path}${Platform.pathSeparator}u.sqlite';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-uat',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    db.rawDatabase.execute(
      '''
INSERT INTO zar_people (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('p1', 'P', 0, 1, 1, 'actor-1')
''',
    );
    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    writer.runAtomic(
      (postOne) {
        postOne(
          ZarPostAccountingCommand(
            workspaceId: 'ws-uat',
            idempotencyKey: 'uat-ok',
            actorId: 'actor-1',
            economicType: ZarSettlementEconomicType.openingInventory,
            effectiveAt: DateTime.utc(2026, 6, 1),
            payload: {
              'assetIdentityKey': gold.key,
              'quantity': '10',
              'carryingCostToman': '100',
              'cashboxId': 'main',
            },
          ),
        );
      },
      opsWriter: () {
        repo.insertOpsDealRaw(
          id: 'deal-ok',
          businessId: 'ws-uat',
          type: 'buy',
          personId: 'p1',
          assetType: 'gold',
          goldDecimal: '10',
          goldUnit: 'gram',
          goldPurity: '750',
          pricingKind: 'gold',
          dealAtMicros: 1,
          status: 'active',
          createdBy: 'actor-1',
          createdAtMicros: 1,
          updatedAtMicros: 1,
        );
      },
    );
    expect(repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity, '10');
    final deals = db.rawDatabase.select('SELECT id FROM zar_deals');
    expect(deals.single['id'], 'deal-ok');
    await db.closeAsync();
    await dir.delete(recursive: true);
  });

  test('P4-UAT settlement ops+acct — fail after_ops rolls back settlement',
      () async {
    final dir = await Directory.systemTemp.createTemp('zar-uat-set-');
    final path = '${dir.path}${Platform.pathSeparator}u.sqlite';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-uat',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    db.rawDatabase.execute(
      '''
INSERT INTO zar_people (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('p1', 'P', 0, 1, 1, 'actor-1')
''',
    );
    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    expect(
      () => writer.runAtomic(
        (postOne) {
          postOne(
            ZarPostAccountingCommand(
              workspaceId: 'ws-uat',
              idempotencyKey: 'uat-set-fail',
              actorId: 'actor-1',
              economicType: ZarSettlementEconomicType.openingInventory,
              effectiveAt: DateTime.utc(2026, 6, 1),
              payload: {
                'assetIdentityKey': gold.key,
                'quantity': '5',
                'carryingCostToman': '50',
                'cashboxId': 'main',
              },
            ),
          );
        },
        opsWriter: () {
          repo.insertOpsSettlementRaw(
            id: 'set-1',
            businessId: 'ws-uat',
            personId: 'p1',
            direction: 'receive',
            assetType: 'gold',
            goldDecimal: '5',
            goldUnit: 'gram',
            goldPurity: '750',
            scheduledAtMicros: 1,
            hasTime: true,
            status: 'open',
            createdBy: 'actor-1',
            createdAtMicros: 1,
            updatedAtMicros: 1,
          );
        },
        debugFailAt: 'after_ops',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(repo.memoryStore.costLayerForAsset(gold.key), isNull);
    expect(db.rawDatabase.select('SELECT id FROM zar_settlements'), isEmpty);
    expect(db.rawDatabase.select('SELECT * FROM zar_acct_events'), isEmpty);
    await db.closeAsync();
    await dir.delete(recursive: true);
  });

  test('P4-UAT settlement ops+acct co-commit succeeds', () async {
    final dir = await Directory.systemTemp.createTemp('zar-uat-set-ok-');
    final path = '${dir.path}${Platform.pathSeparator}u.sqlite';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-uat',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    db.rawDatabase.execute(
      '''
INSERT INTO zar_people (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('p1', 'P', 0, 1, 1, 'actor-1')
''',
    );
    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    writer.runAtomic(
      (postOne) {
        postOne(
          ZarPostAccountingCommand(
            workspaceId: 'ws-uat',
            idempotencyKey: 'uat-set-ok',
            actorId: 'actor-1',
            economicType: ZarSettlementEconomicType.openingInventory,
            effectiveAt: DateTime.utc(2026, 6, 1),
            payload: {
              'assetIdentityKey': gold.key,
              'quantity': '5',
              'carryingCostToman': '50',
              'cashboxId': 'main',
            },
          ),
        );
      },
      opsWriter: () {
        repo.insertOpsSettlementRaw(
          id: 'set-ok',
          businessId: 'ws-uat',
          personId: 'p1',
          direction: 'receive',
          assetType: 'gold',
          goldDecimal: '5',
          goldUnit: 'gram',
          goldPurity: '750',
          scheduledAtMicros: 1,
          hasTime: true,
          status: 'open',
          createdBy: 'actor-1',
          createdAtMicros: 1,
          updatedAtMicros: 1,
        );
      },
    );
    expect(
      db.rawDatabase.select('SELECT id FROM zar_settlements').single['id'],
      'set-ok',
    );
    expect(repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity, '5');
    await db.closeAsync();
    await dir.delete(recursive: true);
  });
}
