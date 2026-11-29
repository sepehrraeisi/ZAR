import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_app/data/local/zar_local_database.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ZarLocalDatabase db;
  late ZarSyncOutbox outbox;

  setUp(() {
    db = ZarLocalDatabase(NativeDatabase.memory());
    outbox = ZarSyncOutbox(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('enqueue then pending returns FIFO rows', () async {
    final first = await outbox.enqueue(
      entityType: 'zar_people',
      entityId: 'p1',
      op: 'upsert',
      payload: {'displayName': 'آرش'},
      baseRevision: 1,
      idempotencyKey: 'key-1',
    );
    final second = await outbox.enqueue(
      entityType: 'zar_deals',
      entityId: 'd1',
      op: 'upsert',
      payload: {'type': 'buy'},
      baseRevision: 0,
      idempotencyKey: 'key-2',
    );

    expect(first, 'key-1');
    expect(second, 'key-2');
    expect(await outbox.pendingCount(), 2);

    final pending = await outbox.pending();
    expect(pending.map((row) => row.id), ['key-1', 'key-2']);
    expect(jsonDecode(pending.first.payloadJson), {'displayName': 'آرش'});
  });

  test('enqueue with same idempotency key updates payload', () async {
    await outbox.enqueue(
      entityType: 'zar_people',
      entityId: 'p1',
      op: 'upsert',
      payload: {'displayName': 'قدیم'},
      baseRevision: 1,
      idempotencyKey: 'same',
    );
    await outbox.enqueue(
      entityType: 'zar_people',
      entityId: 'p1',
      op: 'upsert',
      payload: {'displayName': 'جدید'},
      baseRevision: 2,
      idempotencyKey: 'same',
    );

    final pending = await outbox.pending();
    expect(pending, hasLength(1));
    expect(pending.single.baseRevision, 2);
    expect(jsonDecode(pending.single.payloadJson), {'displayName': 'جدید'});
  });

  test('remove and park clear the pending queue', () async {
    await outbox.enqueue(
      entityType: 'zar_people',
      entityId: 'p1',
      op: 'upsert',
      payload: const {},
      baseRevision: 0,
      idempotencyKey: 'a',
    );
    await outbox.enqueue(
      entityType: 'zar_people',
      entityId: 'p2',
      op: 'upsert',
      payload: const {},
      baseRevision: 0,
      idempotencyKey: 'b',
    );

    await outbox.remove('a');
    await outbox.markParked('b', lastError: 'conflict');

    expect(await outbox.pendingCount(), 0);
    final parked = await (db.select(
      db.zarSyncOutboxEntries,
    )..where((row) => row.status.equals(ZarSyncOutbox.statusParked))).get();
    expect(parked.single.lastError, 'conflict');
  });
}
