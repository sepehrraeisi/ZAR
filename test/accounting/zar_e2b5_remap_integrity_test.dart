import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5 final F3 — bounded compound remap integrity regressions.
///
/// A: covered by Fixture P HTTP compound (marker under REQUIRE_SYNC).
/// B–E: isolated SQLite (and optional lab) regressions below.
void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('B — recover half-applied delivery remap after reopen', () async {
    final dir = await Directory.systemTemp.createTemp('e2b5-remap-b-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    var db = await ZarAccountingSqlite.openUnifiedFile(path);
    final ws = 'ws-remap-b';
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor');
    final live = ZarCanonicalLiveWriter(repo);
    final at = DateTime.utc(2026, 6, 15, 12);

    live.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10.000',
      amountToman: BigInt.from(5000000),
      actorId: 'actor',
      effectiveAt: at,
      tradeId: 'T-B',
      idempotencyKey: 'agr-B',
    );
    final localObl = repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'T-B' &&
          o.direction == ZarObligationDirection.receive,
    );
    final dlv = live.postDelivery(
      obligationId: localObl.obligationId,
      quantity: '10.000',
      cashboxId: 'main',
      actorId: 'actor',
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-B',
    );

    final pending = db.rawDatabase.select(
      "SELECT id, payload_json FROM zar_sync_outbox_entries WHERE status='pending'",
    );
    expect(pending.length, greaterThanOrEqualTo(2));
    final dlvOut = pending.firstWhere((r) {
      final env = jsonDecode(r['payload_json'] as String) as Map;
      final cmd = env['command'] as Map;
      return cmd['economicType'] == 'delivery';
    });
    final outboxId = dlvOut['id'] as String;
    final serverObl = 'obl-server-B';
    final remapped = <String, Object?>{
      'obligationId': serverObl,
      'quantity': '10.000',
      'cashboxId': 'main',
      'transferControl': true,
    };
    final fp = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: ws,
      economicType: ZarSettlementEconomicType.delivery,
      effectiveAt: at.add(const Duration(minutes: 1)),
      payload: remapped,
    );

    // Simulate crash mid-remap: outbox updated, event still local.
    final envelope = Map<String, Object?>.from(
      jsonDecode(dlvOut['payload_json'] as String) as Map,
    );
    final command = Map<String, Object?>.from(envelope['command'] as Map);
    final payload = Map<String, Object?>.from(command['payload'] as Map);
    payload['obligationId'] = serverObl;
    command['payload'] = payload;
    envelope['command'] = command;
    envelope['localObligationIdPrior'] = localObl.obligationId;
    db.rawDatabase.execute(
      'UPDATE zar_sync_outbox_entries SET payload_json = ? WHERE id = ?',
      [jsonEncode(envelope), outboxId],
    );

    await db.closeAsync();
    db = await ZarAccountingSqlite.openUnifiedFile(path);

    final recovered = db.recoverPendingDeliveryRemapIfNeeded(
      outboxId: outboxId,
      eventId: dlv.event.eventId,
    );
    expect(recovered, isTrue);

    final ev = db.rawDatabase.select(
      'SELECT payload_json, payload_fingerprint FROM zar_acct_events WHERE event_id = ?',
      [dlv.event.eventId],
    ).single;
    final evPayload = jsonDecode(ev['payload_json'] as String) as Map;
    expect(evPayload['obligationId'], serverObl);
    expect(evPayload.containsKey('localObligationIdPrior'), isFalse);
    expect(ev['payload_fingerprint'], fp);

    final out = db.rawDatabase.select(
      'SELECT payload_json FROM zar_sync_outbox_entries WHERE id = ?',
      [outboxId],
    ).single;
    final outEnv = jsonDecode(out['payload_json'] as String) as Map;
    final outCmd = outEnv['command'] as Map;
    final outPayload = outCmd['payload'] as Map;
    expect(outPayload['obligationId'], serverObl);
    expect(outEnv['localObligationIdPrior'], localObl.obligationId);
  });

  test('C — ambiguous/missing correlation stays unresolved; unique trade binds',
      () async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(db.closeAsync);
    final ws = 'ws-remap-c';
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor');
    final live = ZarCanonicalLiveWriter(repo);
    final at = DateTime.utc(2026, 6, 15, 12);

    live.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '5.000',
      amountToman: BigInt.from(1000000),
      actorId: 'actor',
      effectiveAt: at,
      tradeId: 'T-C1',
      idempotencyKey: 'agr-C1',
    );
    live.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '7.000',
      amountToman: BigInt.from(2000000),
      actorId: 'actor',
      effectiveAt: at.add(const Duration(minutes: 1)),
      tradeId: 'T-C2',
      idempotencyKey: 'agr-C2',
    );

    final o1 = repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'T-C1' &&
          o.direction == ZarObligationDirection.receive,
    );
    final o2 = repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'T-C2' &&
          o.direction == ZarObligationDirection.receive,
    );
    final keys1 = db.obligationCorrelationKeys(o1.obligationId)!;
    expect(keys1.linkedTradeId, 'T-C1');
    expect(
      db.findObligationIdByCorrelation(
        workspaceId: ws,
        linkedTradeId: 'T-C1',
        assetIdentityKey: keys1.assetIdentityKey,
        direction: keys1.direction,
      ),
      o1.obligationId,
    );
    expect(
      db.findObligationIdByCorrelation(
        workspaceId: ws,
        linkedTradeId: 'T-C2',
        assetIdentityKey: o2.assetIdentity.key,
        direction: o2.direction.name,
      ),
      o2.obligationId,
    );
    // Missing trade linkage stays unresolved (no asset+direction guess).
    expect(
      db.findObligationIdByCorrelation(
        workspaceId: ws,
        linkedTradeId: 'MISSING',
        assetIdentityKey: keys1.assetIdentityKey,
        direction: keys1.direction,
      ),
      isNull,
    );
    expect(db.obligationCorrelationKeys('no-such-obl'), isNull);
  });

  // Unit-level D: agreement replay after local remap. Full manufactured Quick Add
  // replay after authoritative HTTP sync lives in
  // zar_e2b5_fixture_p_compound_http_sync_test.dart (replayAfterSync marker).
  test('D — identical compound replay after remap keeps receipts stable', () async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(db.closeAsync);
    final ws = 'ws-remap-d';
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor');
    final live = ZarCanonicalLiveWriter(repo);
    final at = DateTime.utc(2026, 6, 15, 12);

    final agr = live.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '3.000',
      amountToman: BigInt.from(3000000),
      actorId: 'actor',
      effectiveAt: at,
      tradeId: 'T-D',
      idempotencyKey: 'agr-D',
    );
    final localObl = repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'T-D' &&
          o.direction == ZarObligationDirection.receive,
    );
    final dlv = live.postDelivery(
      obligationId: localObl.obligationId,
      quantity: '3.000',
      cashboxId: 'main',
      actorId: 'actor',
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-D',
    );

    final pending = db.rawDatabase.select(
      "SELECT id, payload_json FROM zar_sync_outbox_entries WHERE status='pending'",
    );
    final dlvOut = pending.firstWhere((r) {
      final env = jsonDecode(r['payload_json'] as String) as Map;
      return (env['command'] as Map)['economicType'] == 'delivery';
    });
    final serverObl = 'obl-server-D';
    final remapped = <String, Object?>{
      'obligationId': serverObl,
      'quantity': '3.000',
      'cashboxId': 'main',
      'transferControl': true,
    };
    final fp = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: ws,
      economicType: ZarSettlementEconomicType.delivery,
      effectiveAt: at.add(const Duration(minutes: 1)),
      payload: remapped,
    );
    db.remapPendingDeliveryAtomically(
      outboxId: dlvOut['id'] as String,
      eventId: dlv.event.eventId,
      localObligationId: localObl.obligationId,
      serverObligationId: serverObl,
      newFingerprint: fp,
    );

    final eventsBefore = repo.memoryStore.events.length;
    final outboxBefore = db.rawDatabase.select(
      'SELECT COUNT(*) AS c FROM zar_sync_outbox_entries',
    ).first['c'] as int;

    // Identical replay of the original agreement command — idempotent.
    final replayAgr = live.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '3.000',
      amountToman: BigInt.from(3000000),
      actorId: 'actor',
      effectiveAt: at,
      tradeId: 'T-D',
      idempotencyKey: 'agr-D',
    );
    expect(replayAgr.replayed, isTrue);
    expect(repo.memoryStore.events.length, eventsBefore);
    final outboxAfter = db.rawDatabase.select(
      'SELECT COUNT(*) AS c FROM zar_sync_outbox_entries',
    ).first['c'] as int;
    expect(outboxAfter, outboxBefore);

    // Changed compound payload remains a conflict / rejection path.
    expect(
      () => live.postTradeAgreement(
        personId: 'sup-1',
        side: 'buy',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '9.000',
        amountToman: BigInt.from(3000000),
        actorId: 'actor',
        effectiveAt: at,
        tradeId: 'T-D',
        idempotencyKey: 'agr-D',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(agr.event.eventId, isNotEmpty);
  });

  test('E — rejected/conflict provisional delivery is not remapped or confirmed',
      () async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(db.closeAsync);
    final ws = 'ws-remap-e';
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor');
    final live = ZarCanonicalLiveWriter(repo);
    final at = DateTime.utc(2026, 6, 15, 12);

    live.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '2.000',
      amountToman: BigInt.from(2000000),
      actorId: 'actor',
      effectiveAt: at,
      tradeId: 'T-E',
      idempotencyKey: 'agr-E',
    );
    final localObl = repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'T-E' &&
          o.direction == ZarObligationDirection.receive,
    );
    final dlv = live.postDelivery(
      obligationId: localObl.obligationId,
      quantity: '2.000',
      cashboxId: 'main',
      actorId: 'actor',
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-E',
    );

    db.markEventSyncStatus(
      dlv.event.eventId,
      ZarAccountingLedgerStore.syncRejected,
    );
    final pending = db.rawDatabase.select(
      "SELECT id, payload_json FROM zar_sync_outbox_entries WHERE status='pending'",
    );
    final dlvOut = pending.firstWhere((r) {
      final env = jsonDecode(r['payload_json'] as String) as Map;
      return (env['command'] as Map)['economicType'] == 'delivery';
    });
    final fp = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: ws,
      economicType: ZarSettlementEconomicType.delivery,
      effectiveAt: at.add(const Duration(minutes: 1)),
      payload: {
        'obligationId': 'server-E',
        'quantity': '2.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    expect(
      () => db.remapPendingDeliveryAtomically(
        outboxId: dlvOut['id'] as String,
        eventId: dlv.event.eventId,
        localObligationId: localObl.obligationId,
        serverObligationId: 'server-E',
        newFingerprint: fp,
      ),
      throwsA(isA<FormatException>()),
    );
    final status = db.rawDatabase.select(
      'SELECT sync_status FROM zar_acct_events WHERE event_id = ?',
      [dlv.event.eventId],
    ).single['sync_status'];
    expect(status, ZarAccountingLedgerStore.syncRejected);
    // Still-provisional is not treated as completed authoritative rejection.
    expect(status, isNot(ZarAccountingLedgerStore.syncAcknowledged));
  });

  test('A — Fixture P compound marker required under REQUIRE_SYNC', () async {
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
    final marker = File('build/e2b5/compound-sync-result.json');
    if (!marker.existsSync()) {
      if (require) {
        fail('Fixture P compound marker missing under REQUIRE_SYNC');
      }
      markTestSkipped(
        'Fixture P HTTP compound not executed in this run '
        '(covered by zar_e2b5_fixture_p_compound_http_sync_test)',
      );
      return;
    }
    final body = jsonDecode(marker.readAsStringSync()) as Map;
    expect(body['status'], 'PASS');
    expect(body['bothConfirmed'], isTrue);
  });
}
