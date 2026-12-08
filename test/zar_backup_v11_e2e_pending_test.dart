import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/zar_backup_manager.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/zar_domain_backup_codec.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';

/// Independent-env restore: export v11 from DB A (with pending) → restore into DB B.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('v11 backup JSON restores pending into a fresh unified DB', () async {
    const ws = 'wsx0hutqseq4xdub3';
    final now = DateTime.utc(2026, 12, 8, 9);

    final src = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(src.close);
    src.rawDatabase.execute(
      '''
INSERT INTO zar_acct_periods(period_id, workspace_id, label, starts_at, ends_at, locked)
VALUES ('period-open', ?, 'open', '2026-01-01T00:00:00.000Z', '2026-12-31T23:59:59.000Z', 0)
''',
      [ws],
    );
    src.rawDatabase.execute(
      '''
INSERT INTO zar_people(id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('person1', 'Lab Counterparty', 0, 1, 1, 'u1')
''',
    );
    src.rawDatabase.execute(
      '''
INSERT INTO zar_acct_events(
  event_id, workspace_id, idempotency_key, payload_fingerprint, economic_type,
  effective_at, created_at, actor_id, payload_json, sync_status)
VALUES (
  'aev-pending-1', ?, 'qa:n-v11:trade', 'fp-v11', 'tradeAgreement',
  '2026-12-08T09:00:00.000Z', '2026-12-08T09:00:00.000Z', 'u1', '{}', 'provisional')
''',
      [ws],
    );
    src.rawDatabase.execute(
      '''
INSERT INTO zar_sync_outbox_entries
(id, entity_type, entity_id, op, payload_json, base_revision, attempts, status, created_at_micros, updated_at_micros)
VALUES ('qa:n-v11:trade', 'accounting_event', 'aev-pending-1', 'post', '{"status":"pending"}', 0, 0, 'pending', 1, 1)
''',
    );

    final repo = InMemoryZarDomainRepository(
      people: [
        ZarPerson(
          id: 'person1',
          displayName: 'Lab Counterparty',
          createdAt: now,
          updatedAt: now,
          createdBy: 'u1',
        ),
      ],
    );
    final store = ZarPhaseA2Store(
      repository: repo,
      bridge: ZarLegacyPresentationBridge(businessId: ws, userId: 'u1'),
    );
    final manager = ZarBackupManager(
      repository: repo,
      store: store,
      businessId: ws,
      reconcileRemindersAfterRestore: () async {},
      accountingDb: src,
      requireAccountingComplete: true,
      loadLocalSnapshotForBackup: repo.loadCompleteSnapshot,
      clock: () => now,
    );

    final json = await manager.createJson();
    expect(json, contains('"exportVersion": 11'));
    expect(json, contains('"accountingComplete": true'));
    expect(json, contains('qa:n-v11:trade'));
    final outFile = File(
      '${Directory.systemTemp.path}/zar-p4-v11-backup.json',
    );
    outFile.writeAsStringSync(json);

    final preview = manager.preview(json);
    expect(preview.accountingComplete, isTrue);
    expect(preview.pendingOutboxCount, 1);

    final dst = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(dst.close);
    final restoreManager = ZarBackupManager(
      repository: InMemoryZarDomainRepository(),
      store: ZarPhaseA2Store(
        repository: InMemoryZarDomainRepository(),
        bridge: ZarLegacyPresentationBridge(businessId: ws, userId: 'u1'),
      ),
      businessId: ws,
      reconcileRemindersAfterRestore: () async {},
      accountingDb: dst,
      requireAccountingComplete: true,
      clock: () => now,
    );
    await restoreManager.restore(preview);

    final restored = dst.exportBackup(ws);
    final events = ((restored['events'] as Map)['rows'] as List);
    expect(
      events.any(
        (r) =>
            (r as Map)['idempotency_key'] == 'qa:n-v11:trade' &&
            r['sync_status'] == 'provisional',
      ),
      isTrue,
    );
    final outbox = ((restored['ops'] as Map)['syncOutbox'] as List);
    expect(
      outbox.any(
        (r) => (r as Map)['id'] == 'qa:n-v11:trade' && r['status'] == 'pending',
      ),
      isTrue,
    );

    expect(
      () => const ZarDomainBackupCodec().decodeJson(
        json.replaceFirst('"kind": "workspace-financial"', '"kind": "broken"'),
      ),
      throwsA(isA<FormatException>()),
    );
    final still = dst.exportBackup(ws);
    expect(((still['ops'] as Map)['syncOutbox'] as List), isNotEmpty);
  });
}
