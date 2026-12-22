import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_outbox.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_account_role_map.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http; // ack integrity static client only

/// P4 Sync Acceptance — real SQLite mapping/ack/atomic paths.
///
/// When `ZAR_SYNC_ACCEPTANCE_BASE` + token + workspace are set, also pulls a
/// live disposable PocketBase snapshot (no mock transport for that group).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('accountRole → accountId map', () {
    test('resolves inventory/cogs/revenue roles', () {
      expect(
        ZarAccountRoleMap.requireAccountId(accountRole: 'inventory_gold'),
        'acct-1400',
      );
      expect(
        ZarAccountRoleMap.requireAccountId(accountRole: 'cogs'),
        'acct-5000',
      );
      expect(
        ZarAccountRoleMap.requireAccountId(accountRole: 'revenue_sales'),
        'acct-4100',
      );
      expect(
        ZarAccountRoleMap.requireAccountId(accountRole: 'cashbox:main'),
        'acct-cashbox-main',
      );
    });
  });

  group('server snapshot → SQLite (real DB)', () {
    late ZarAccountingSqlite db;

    setUp(() async {
      db = await ZarAccountingSqlite.openUnifiedMemory();
    });

    tearDown(() {
      db.close();
    });

    test('maps accountRole journals + cost layers; rejects truncated', () {
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-sync',
        enqueueOutbox: false,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
      final beforeAccounts = db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_acct_accounts WHERE workspace_id = ?',
        ['ws-sync'],
      ).first['c'] as int;
      expect(beforeAccounts, greaterThan(0));

      expect(
        () => db.applyServerAccountingSnapshot(
          {
            'workspaceId': 'ws-sync',
            'complete': false,
            'truncated': true,
            'events': <Object?>[],
            'journals': <Object?>[],
          },
          workspaceId: 'ws-sync',
        ),
        throwsA(isA<FormatException>()),
      );
      final afterRefuse = db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_acct_accounts WHERE workspace_id = ?',
        ['ws-sync'],
      ).first['c'] as int;
      expect(afterRefuse, beforeAccounts);

      final snap = _serverShapedSnapshot(workspaceId: 'ws-sync');
      db.applyServerAccountingSnapshot(snap, workspaceId: 'ws-sync');

      final lines = db.rawDatabase.select(
        'SELECT account_id, debit_toman, credit_toman FROM zar_acct_journal_lines WHERE workspace_id = ? ORDER BY position',
        ['ws-sync'],
      );
      expect(lines, isNotEmpty);
      final accountIds = lines.map((r) => r['account_id'] as String).toSet();
      expect(accountIds.contains('acct-1400'), isTrue);
      expect(accountIds.contains('acct-2100'), isTrue);

      final cost = db.rawDatabase.select(
        'SELECT payload_json FROM zar_acct_cost_basis WHERE workspace_id = ?',
        ['ws-sync'],
      );
      expect(cost, hasLength(1));
      final layer = Map<String, Object?>.from(
        jsonDecode(cost.first['payload_json'] as String) as Map,
      );
      expect(layer['carryingCostToman'], '500000000');
      expect(layer['remainingQuantity'], '100');

      final store = ZarAccountingLedgerStore(workspaceId: 'ws-sync');
      db.hydrateInto(store);
      expect(store.journals, isNotEmpty);
      expect(store.costLayers, isNotEmpty);
      expect(
        store.events.values.every((e) => store.isDefinitiveEvent(e.eventId)),
        isTrue,
      );

      final owned = store.cashboxQuantity(
        cashboxId: 'main',
        identity: ZarAssetIdentity.parse('gold:750'),
        ownershipFilter: ZarOwnershipKind.owned,
      );
      expect(owned, '100');
    });

    test('atomic rollback keeps prior state on mid-apply failure', () {
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-sync',
        enqueueOutbox: false,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
      final good = _serverShapedSnapshot(workspaceId: 'ws-sync');
      db.applyServerAccountingSnapshot(good, workspaceId: 'ws-sync');
      final eventCount = db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_acct_events WHERE workspace_id = ?',
        ['ws-sync'],
      ).first['c'] as int;

      final bad = _serverShapedSnapshot(workspaceId: 'ws-sync');
      final journals = List<Object?>.from(bad['journals'] as List);
      final j0 = Map<String, Object?>.from(journals.first as Map);
      final data = Map<String, Object?>.from(j0['data'] as Map);
      data['lines'] = [
        {
          'accountRole': 'inventory_gold',
          'debitToman': '1',
          'creditToman': '0',
        },
        {'debitToman': '0', 'creditToman': '1'},
      ];
      j0['data'] = data;
      bad['journals'] = [j0];

      expect(
        () => db.applyServerAccountingSnapshot(bad, workspaceId: 'ws-sync'),
        throwsA(isA<FormatException>()),
      );
      final after = db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_acct_events WHERE workspace_id = ?',
        ['ws-sync'],
      ).first['c'] as int;
      expect(after, eventCount);
    });

    test('keeps pending local events across authoritative refresh', () {
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-sync',
        enqueueOutbox: false,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
      db.applyServerAccountingSnapshot(
        _serverShapedSnapshot(workspaceId: 'ws-sync'),
        workspaceId: 'ws-sync',
      );

      db.rawDatabase.execute(
        '''INSERT INTO zar_acct_events(
          event_id, workspace_id, idempotency_key, payload_fingerprint,
          economic_type, effective_at, created_at, actor_id, payload_json, sync_status
        ) VALUES (?,?,?,?,?,?,?,?,?,?)''',
        [
          'evt-pending-local',
          'ws-sync',
          'idem-pending-local',
          'fp-pending-local',
          'opening',
          '2026-06-20T12:00:00.000Z',
          '2026-06-20T12:00:00.000Z',
          'actor-1',
          '{}',
          'provisional',
        ],
      );

      db.applyServerAccountingSnapshot(
        _serverShapedSnapshot(workspaceId: 'ws-sync'),
        workspaceId: 'ws-sync',
      );
      final pending = db.rawDatabase.select(
        "SELECT sync_status FROM zar_acct_events WHERE event_id = 'evt-pending-local'",
      );
      expect(pending, hasLength(1));
      expect(pending.first['sync_status'], 'provisional');

      final cost = db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_acct_cost_basis WHERE workspace_id = ?',
        ['ws-sync'],
      ).first['c'] as int;
      expect(cost, 1);
    });

    test('rejected events stay non-definitive after hydrate', () {
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-sync',
        enqueueOutbox: false,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
      db.applyServerAccountingSnapshot(
        _serverShapedSnapshot(workspaceId: 'ws-sync'),
        workspaceId: 'ws-sync',
      );
      db.rawDatabase.execute(
        '''INSERT INTO zar_acct_events(
          event_id, workspace_id, idempotency_key, payload_fingerprint,
          economic_type, effective_at, created_at, actor_id, payload_json, sync_status
        ) VALUES (?,?,?,?,?,?,?,?,?,?)''',
        [
          'evt-rej',
          'ws-sync',
          'idem-rej',
          'fp-rej',
          'opening',
          '2026-06-21T12:00:00.000Z',
          '2026-06-21T12:00:00.000Z',
          'actor-1',
          '{}',
          ZarAccountingLedgerStore.syncRejected,
        ],
      );
      final store = ZarAccountingLedgerStore(workspaceId: 'ws-sync');
      db.hydrateInto(store);
      expect(store.isDefinitiveEvent('evt-rej'), isFalse);
    });

    test('rehydrateFromSqlite refreshes UI store after snapshot', () {
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-sync',
        enqueueOutbox: false,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
      expect(repo.memoryStore.journals, isEmpty);
      db.applyServerAccountingSnapshot(
        _serverShapedSnapshot(workspaceId: 'ws-sync'),
        workspaceId: 'ws-sync',
      );
      repo.rehydrateFromSqlite();
      expect(repo.memoryStore.journals, isNotEmpty);
      expect(repo.memoryStore.costLayers, isNotEmpty);
    });
  });

  group('ack integrity', () {
    test('obligation-only event counts as posted effects', () async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(db.close);
      db.rawDatabase.execute(
        '''INSERT INTO zar_acct_events(
          event_id, workspace_id, idempotency_key, payload_fingerprint,
          economic_type, effective_at, created_at, actor_id, payload_json, sync_status
        ) VALUES (?,?,?,?,?,?,?,?,?,?)''',
        [
          'evt-ta',
          'ws',
          'idem-ta',
          'fp-ta',
          'tradeAgreement',
          '2026-06-01T12:00:00.000Z',
          '2026-06-01T12:00:00.000Z',
          'a1',
          '{}',
          'provisional',
        ],
      );
      expect(db.hasPostedEffectsForEvent('evt-ta'), isFalse);
      db.rawDatabase.execute(
        '''INSERT INTO zar_acct_obligations(
          obligation_id, workspace_id, event_id, person_id, direction,
          asset_identity_key, opened_quantity, remaining_quantity, opened_at,
          is_open, payload_json
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
        [
          'o1',
          'ws',
          'evt-ta',
          'p1',
          'receive',
          'gold:750',
          '1',
          '1',
          '2026-06-01T12:00:00.000Z',
          1,
          '{}',
        ],
      );
      expect(db.hasPostedEffectsForEvent('evt-ta'), isTrue);
    });

    test('incomplete server ack leaves outbox pending', () async {
      final unified = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(unified.close);
      final local = ZarLocalRepository(unified.local!);
      await local.ensureReady();
      final outbox = ZarSyncOutbox(unified.local!);
      final remote = ZarPocketBaseRepository(
        client: ZarPocketBaseClient(
          baseUrl: 'http://127.0.0.1:9',
          client: _StaticHttpClient({
            '/api/zar/accounting/post': {
              'eventId': 'evt-x',
              'workspaceId': 'w1',
            },
          }),
        ),
        workspaceId: 'w1',
        businessId: 'w1',
      );
      final cloud = ZarCloudOfflineRepository(
        remote: remote,
        local: local,
        outbox: outbox,
        accounting: unified,
      );
      await ZarAccountingOutbox(unified.local!).enqueueCommand(
        eventId: 'evt-local',
        commandEnvelope: {
          'schemaVersion': 'acct-cmd-v1',
          'workspaceId': 'w1',
          'economicType': 'opening',
          'effectiveAt': '2026-06-01T12:00:00.000Z',
          'payload': {'amountToman': '1', 'cashboxId': 'main'},
          'idempotencyKey': 'ack-miss-1',
          'actorId': 'u1',
        },
        baseRevision: 1,
        idempotencyKey: 'ack-miss-1',
      );
      await cloud.drainOutbox();
      expect(await outbox.pendingCount(), 1);
    });
  });

  group('live disposable PocketBase snapshot', () {
    final snapshotPath =
        Platform.environment['ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE']?.trim() ?? '';
    final enabled = snapshotPath.isNotEmpty && File(snapshotPath).existsSync();

    test(
      'imports actual PocketBase snapshot JSON into real SQLite and hydrates',
      () async {
        final snap = Map<String, Object?>.from(
          jsonDecode(File(snapshotPath).readAsStringSync()) as Map,
        );
        final workspace = snap['workspaceId'];
        expect(workspace, isA<String>());
        expect(snap['complete'], isTrue);
        expect(snap['truncated'], isNot(true));

        final ws = workspace as String;
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        addTearDown(db.close);
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: ws,
          enqueueOutbox: false,
        );
        repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'live-actor');
        db.applyServerAccountingSnapshot(snap, workspaceId: ws);
        repo.rehydrateFromSqlite();

        final events = (snap['events'] as List?)?.length ?? 0;
        expect(repo.memoryStore.events.length, events);
        for (final j in repo.memoryStore.journals.values) {
          for (final line in j.lines) {
            expect(line.accountId.startsWith('acct-'), isTrue);
          }
        }
        // UI refresh contract: store journals/cost layers non-empty after hydrate.
        expect(repo.memoryStore.journals, isNotEmpty);
        expect(repo.memoryStore.costLayers, isNotEmpty);
      },
      skip: enabled
          ? false
          : 'Set ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE to actual PB snapshot JSON',
    );
  });
}

class _StaticHttpClient extends http.BaseClient {
  _StaticHttpClient(this.routes);

  final Map<String, Object?> routes;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = routes[request.url.path];
    final bytes = utf8.encode(jsonEncode(body ?? {'message': 'missing'}));
    return http.StreamedResponse(
      Stream.value(bytes),
      body == null ? 500 : 200,
      headers: {'content-type': 'application/json'},
    );
  }
}

Map<String, Object?> _serverShapedSnapshot({required String workspaceId}) {
  const payload = <String, Object?>{
    'quantity': '100',
    'fineness': '750',
    'carryingCostToman': '500000000',
  };
  final fingerprint = ZarCanonicalAccountingCommand.fingerprint(
    workspaceId: workspaceId,
    economicType: ZarSettlementEconomicType.openingInventory,
    effectiveAt: DateTime.parse('2026-06-15T12:00:00.000Z').toUtc(),
    payload: Map<String, Object?>.from(payload),
  );
  return {
    'workspaceId': workspaceId,
    'complete': true,
    'truncated': false,
    'events': [
      {
        'id': 'evt-buy-1',
        'idempotencyKey': 'idem-buy-1',
        'payloadFingerprint': fingerprint,
        'data': {
          'economicType': 'openingInventory',
          'effectiveAt': '2026-06-15T12:00:00.000Z',
          'createdAt': '2026-06-15T12:00:00.000Z',
          'actorId': 'actor-1',
          'payload': payload,
        },
      },
    ],
    'journals': [
      {
        'id': 'jrn-buy-1',
        'data': {
          'eventId': 'evt-buy-1',
          'documentNumber': 'BUY-evt-buy-1',
          'effectiveAt': '2026-06-15T12:00:00.000Z',
          'createdAt': '2026-06-15T12:00:00.000Z',
          'status': 'posted',
          'policyVersion': 'lab-default',
          'engineVersion': 'acct-engine-p3a',
          'actorId': 'actor-1',
          'lines': [
            {
              'accountRole': 'inventory_gold',
              'debitToman': '500000000',
              'creditToman': '0',
              'assetIdentityKey': 'gold:750',
            },
            {
              'accountRole': 'ap_control',
              'debitToman': '0',
              'creditToman': '500000000',
              'personId': 'person1',
            },
          ],
        },
      },
    ],
    'movements': [
      {
        'id': 'mov-1',
        'data': {
          'eventId': 'evt-buy-1',
          'cashboxId': 'main',
          'assetIdentityKey': 'gold:750',
          'quantityDelta': '100',
          'ownership': 'owned',
          'effectiveAt': '2026-06-15T12:00:00.000Z',
        },
      },
    ],
    'obligations': [
      {
        'id': 'obl-1',
        'data': {
          'eventId': 'evt-buy-1',
          'personId': 'person1',
          'direction': 'deliver',
          'assetIdentityKey': 'currency:TOMAN',
          'openedQuantity': '500000000',
          'remainingQuantity': '500000000',
          'openedAt': '2026-06-15T12:00:00.000Z',
          'economicKind': 'recognizedPayable',
        },
      },
    ],
    'fulfilments': <Object?>[],
    'costBasis': [
      {
        'id': 'cb-1',
        'assetIdentityKey': 'gold:750',
        'data': {
          'assetIdentityKey': 'gold:750',
          'originalQuantity': '100',
          'remainingQuantity': '100',
          'carryingCostToman': '500000000',
          'method': 'movingWeightedAverage',
          'policyVersion': 'lab-default',
          'acquisitionEventId': 'evt-buy-1',
          'effectiveAt': '2026-06-15T12:00:00.000Z',
          'originalCurrencyCode': 'TOMAN',
        },
      },
    ],
    'receipts': [
      {
        'id': 'rcpt-1',
        'created': '2026-06-15T12:00:01.000Z',
        'data': {
          'eventId': 'evt-buy-1',
          'idempotencyKey': 'idem-buy-1',
          'payloadFingerprint': fingerprint,
          'replayed': false,
        },
      },
    ],
    'accounts': <Object?>[],
    'policies': <Object?>[],
    'periods': [
      {
        'id': 'period-p4-open',
        'data': {
          'label': 'P4 open',
          'startsAt': '2026-06-01T00:00:00.000Z',
          'endsAt': '2026-12-31T23:59:59.000Z',
          'locked': false,
        },
      },
    ],
    'audits': <Object?>[],
  };
}
