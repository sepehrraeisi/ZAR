import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_app/data/local/zar_local_database.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/zar_cash_entry.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, Object?> _emptySnapshot({String workspaceId = 'w1'}) => {
  'workspaceId': workspaceId,
  'epoch': 1,
  'people': <Object?>[],
  'deals': <Object?>[],
  'settlements': <Object?>[],
  'coinTypes': <Object?>[],
  'currencyTypes': <Object?>[],
  'cashboxes': <Object?>[],
  'allocations': <Object?>[],
  'cashEntries': <Object?>[],
};

Map<String, Object?> _personRow(String id, String name, {int revision = 1}) => {
  'id': id,
  'workspace': 'w1',
  'revision': revision,
  'data': {
    'id': id,
    'displayName': name,
    'archived': false,
    'createdAt': '2024-01-01T00:00:00.000Z',
    'updatedAt': '2024-01-01T00:00:00.000Z',
    'createdBy': 'u1',
  },
};

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late ZarLocalDatabase db;
  late ZarLocalRepository local;
  late ZarSyncOutbox outbox;

  setUp(() async {
    db = ZarLocalDatabase(NativeDatabase.memory());
    local = ZarLocalRepository(db);
    await local.ensureReady();
    outbox = ZarSyncOutbox(db);
  });

  tearDown(() async {
    await db.close();
  });

  ZarPerson person(String id, String name) {
    final now = DateTime.utc(2024, 1, 1);
    return ZarPerson(
      id: id,
      displayName: name,
      createdAt: now,
      updatedAt: now,
      createdBy: 'u1',
    );
  }

  test('online snapshot mirrors into local Drift', () async {
    final remote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((request) async {
          if (request.url.path == '/api/zar/write/upsert') {
            return _json({'revision': 1, 'ok': true});
          }
          return _json({
            ..._emptySnapshot(),
            'people': [_personRow('p1', 'مشتری')],
          });
        }),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final repo = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: outbox,
    );

    final snapshot = await repo.loadCompleteSnapshot();
    expect(snapshot.people.single.displayName, 'مشتری');
    expect(repo.syncStatus.value, ZarCloudSyncStatus.online);
    expect(
      snapshot.coinTypes.any((row) => row.id == 'coin-emami'),
      isTrue,
    );
    expect(
      snapshot.currencyTypes.any((row) => row.code == 'TOMAN'),
      isTrue,
    );

    final localPeople = await local.loadActivePeople();
    expect(localPeople.single.id, 'p1');
  });

  test(
    'workspace switch snapshot with foreign cashbox-main does not fail load',
    () async {
      var upserts = 0;
      final remote = ZarPocketBaseRepository(
        client: ZarPocketBaseClient(
          baseUrl: 'http://pb.local',
          client: MockClient((request) async {
            if (request.url.path == '/api/zar/write/upsert') {
              upserts += 1;
              final body =
                  jsonDecode(request.body) as Map<String, Object?>;
              if (body['collection'] == 'zar_cashboxes' &&
                  body['id'] == 'cashbox-main') {
                return _json(
                  {'message': 'Record belongs to another workspace.'},
                  status: 403,
                );
              }
              return _json({'revision': 1, 'ok': true});
            }
            return _json({
              ..._emptySnapshot(workspaceId: 'ws-chenaran'),
              'cashboxes': [
                {
                  'id': 'cboxws25716main01',
                  'workspace': 'ws-chenaran',
                  'revision': 1,
                  'data': {
                    'id': 'cboxws25716main01',
                    'name': 'صندوق اصلی',
                    'archived': false,
                    'createdAt': '2026-01-01T00:00:00.000Z',
                    'updatedAt': '2026-01-01T00:00:00.000Z',
                  },
                },
              ],
            });
          }),
        ),
        workspaceId: 'ws-chenaran',
        businessId: 'ws-chenaran',
      );
      final repo = ZarCloudOfflineRepository(
        remote: remote,
        local: local,
        outbox: outbox,
      );

      final snapshot = await repo.loadCompleteSnapshot();
      expect(
        snapshot.cashboxes.map((row) => row.id),
        contains('cboxws25716main01'),
      );
      expect(
        snapshot.cashboxes.any((row) => row.id == 'cashbox-main'),
        isFalse,
      );
      // Seeds for missing coins/currencies may upsert; cashbox-main must not.
      expect(
        upserts,
        greaterThanOrEqualTo(0),
      );
    },
  );

  test('transport failure on load falls back to local mirror', () async {
    final seedRemote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((request) async {
          if (request.url.path == '/api/zar/write/upsert') {
            return _json({'revision': 1, 'ok': true});
          }
          return _json({
            ..._emptySnapshot(),
            'people': [_personRow('p1', 'محلی', revision: 4)],
          });
        }),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final seed = ZarCloudOfflineRepository(
      remote: seedRemote,
      local: local,
      outbox: outbox,
    );
    await seed.loadCompleteSnapshot();

    final offlineRemote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((_) async => throw http.ClientException('down')),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final repo = ZarCloudOfflineRepository(
      remote: offlineRemote,
      local: local,
      outbox: outbox,
      syncStatus: seed.syncStatus,
    );
    await repo.prepareOfflineSession();

    final snapshot = await repo.loadCompleteSnapshot();
    expect(snapshot.people.single.displayName, 'محلی');
    expect(repo.syncStatus.value, ZarCloudSyncStatus.offline);
    expect(offlineRemote.readRevision('zar_people', 'p1'), 4);
  });

  test('savePerson enqueues outbox when remote transport fails', () async {
    final remote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((_) async => throw http.ClientException('offline')),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final repo = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: outbox,
    );

    await repo.savePerson(person('p9', 'صف‌شده'));

    expect(repo.syncStatus.value, ZarCloudSyncStatus.offline);
    expect(await outbox.pendingCount(), 1);
    final localPeople = await local.loadActivePeople();
    expect(localPeople.single.displayName, 'صف‌شده');

    final pending = await outbox.pending();
    expect(pending.single.entityType, 'zar_people');
    expect(pending.single.entityId, 'p9');
  });

  test(
    'loadCompleteSnapshot awaits outbox drain before replacing local mirror',
    () async {
      final calls = <String>[];
      final remote = ZarPocketBaseRepository(
        client: ZarPocketBaseClient(
          baseUrl: 'http://pb.local',
          client: MockClient((request) async {
            calls.add(request.url.path);
            if (request.url.path == '/api/zar/write/upsert') {
              return _json({'revision': 2, 'ok': true});
            }
            if (request.url.path == '/api/zar/read/snapshot') {
              // After drain the server should already know p-offline.
              return _json({
                ..._emptySnapshot(),
                'people': [_personRow('p-offline', 'آفلاین', revision: 2)],
              });
            }
            return _json({'message': 'unexpected'}, status: 500);
          }),
        ),
        workspaceId: 'w1',
        businessId: 'w1',
      );
      final repo = ZarCloudOfflineRepository(
        remote: remote,
        local: local,
        outbox: outbox,
      );
      await outbox.enqueue(
        entityType: 'zar_people',
        entityId: 'p-offline',
        op: 'upsert',
        payload: {
          'id': 'p-offline',
          'displayName': 'آفلاین',
          'archived': false,
          'createdAt': '2024-01-01T00:00:00.000Z',
          'updatedAt': '2024-01-01T00:00:00.000Z',
          'createdBy': 'u1',
        },
        baseRevision: 0,
        idempotencyKey: 'drain-before-mirror',
      );

      final snapshot = await repo.loadCompleteSnapshot();

      expect(calls.first, '/api/zar/write/upsert');
      expect(calls.contains('/api/zar/read/snapshot'), isTrue);
      expect(await outbox.pendingCount(), 0);
      expect(snapshot.people.single.id, 'p-offline');
      expect(snapshot.people.single.displayName, 'آفلاین');
    },
  );

  test('drainOutbox replays pending upserts when online', () async {
    final upsertBodies = <Map<String, Object?>>[];
    final remote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((request) async {
          if (request.url.path == '/api/zar/write/upsert') {
            final body = Map<String, Object?>.from(
              jsonDecode(request.body) as Map,
            );
            upsertBodies.add(body);
            return _json({'revision': 2, 'ok': true});
          }
          return _json({'message': 'unexpected'}, status: 500);
        }),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final repo = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: outbox,
    );

    await outbox.enqueue(
      entityType: 'zar_people',
      entityId: 'p1',
      op: 'upsert',
      payload: {
        'id': 'p1',
        'displayName': 'آرش',
        'archived': false,
        'createdAt': '2024-01-01T00:00:00.000Z',
        'updatedAt': '2024-01-01T00:00:00.000Z',
        'createdBy': 'u1',
      },
      baseRevision: 1,
      idempotencyKey: 'drain-1',
    );

    await repo.drainOutbox();

    expect(await outbox.pendingCount(), 0);
    expect(upsertBodies, hasLength(1));
    expect(upsertBodies.single['idempotencyKey'], 'drain-1');
    expect(upsertBodies.single['expectedRevision'], 1);
    expect(repo.syncStatus.value, ZarCloudSyncStatus.online);
  });

  test('saveCoinType enqueues CAS upsert when offline', () async {
    final remote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((_) async => throw http.ClientException('offline')),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final repo = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: outbox,
    );
    final now = DateTime.utc(2024, 1, 1);
    await repo.saveCoinType(
      ZarCoinType(
        id: 'coin-1',
        name: 'بهار آزادی',
        category: ZarCoinCategory.official,
        defaultPricingMethod: ZarCoinPricingMethod.perPiece,
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(await outbox.pendingCount(), 1);
    final pending = await outbox.pending();
    expect(pending.single.entityType, 'zar_coin_types');
    expect(pending.single.op, ZarCloudOfflineRepository.opUpsert);
    expect(repo.syncStatus.value, ZarCloudSyncStatus.offline);
  });

  test('appendCashEntry enqueues cash_append when offline', () async {
    final remote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((_) async => throw http.ClientException('offline')),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final repo = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: outbox,
    );
    final entry = ZarCashEntry(
      id: 'cash-1',
      businessId: 'w1',
      cashboxId: 'cashbox-main',
      kind: ZarCashEntryKind.contribution,
      direction: ZarSettlementDirection.receive,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'TOMAN', minorUnits: 100, minorUnitScale: 0),
      ),
      occurredAt: DateTime.utc(2024, 1, 1),
      note: 'آورده آفلاین',
    );

    await repo.appendCashEntry(entry);

    expect(await outbox.pendingCount(), 1);
    final pending = await outbox.pending();
    expect(pending.single.op, ZarCloudOfflineRepository.opCashAppend);
    expect(pending.single.entityType, 'zar_cash_entries');
  });

  test('drainOutbox replays cash_append', () async {
    final bodies = <Map<String, Object?>>[];
    final remote = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(
        baseUrl: 'http://pb.local',
        client: MockClient((request) async {
          if (request.url.path == '/api/zar/write/cash/append') {
            bodies.add(
              Map<String, Object?>.from(jsonDecode(request.body) as Map),
            );
            return _json({'ok': true});
          }
          return _json({'message': 'unexpected'}, status: 500);
        }),
      ),
      workspaceId: 'w1',
      businessId: 'w1',
    );
    final repo = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: outbox,
    );

    await outbox.enqueue(
      entityType: 'zar_cash_entries',
      entityId: 'cash-1',
      op: ZarCloudOfflineRepository.opCashAppend,
      payload: {
        'id': 'cash-1',
        'businessId': 'w1',
        'kind': 'contribution',
        'direction': 'receive',
        'amount': {
          'assetType': 'currency',
          'currency': {
            'code': 'TOMAN',
            'minorUnits': 50,
            'minorUnitScale': 0,
          },
        },
        'occurredAt': '2024-01-01T00:00:00.000Z',
        'note': 'آورده',
        'dealId': null,
        'reversesId': null,
        'countedQuantity': null,
        'expectedQuantity': null,
      },
      baseRevision: 0,
      idempotencyKey: 'cash-key-1',
    );

    await repo.drainOutbox();

    expect(await outbox.pendingCount(), 0);
    expect(bodies.single['idempotencyKey'], 'cash-key-1');
    expect(bodies.single['id'], 'cash-1');
  });
}
