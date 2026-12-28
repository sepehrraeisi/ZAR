import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/zar_backup_manager.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/zar_domain_backup_codec.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';

void main() {
  const codec = ZarDomainBackupCodec();
  const ws = 'ws-bak-v11';
  final now = DateTime.utc(2026, 12, 8, 8);

  Map<String, Object?> completeAccounting() => {
        'schemaVersion': ZarAccountingSqlite.schemaVersion,
        'workspaceId': ws,
        'kind': 'workspace-financial',
        for (final key in [
          'policies',
          'periods',
          'accounts',
          'events',
          'journals',
          'lines',
          'movements',
          'obligations',
          'fulfilments',
          'receipts',
          'audits',
          'costBasis',
          'industry',
          // E2-C1 schema-7: melted provenance blocks required (may be empty).
          'meltedLots',
          'meltedAssays',
          // E2-C3 schema-8: movement-bound lot allocations (may be empty).
          'meltedLotBindings',
          // E2-C4 schema-9: isolated lab auth + policy provenance (may be empty).
          'c4LabPermit',
          'c4PolicyProvenance',
          'stocktakeObservations',
        ])
          key: {'rows': <Map<String, Object?>>[]},
        'ops': {
          for (final key in ZarDomainBackupCodec.opsRequiredKeys)
            key: <Map<String, Object?>>[],
          'syncOutbox': [
            {
              'id': 'qa:pending-1',
              'entity_type': 'accounting_event',
              'entity_id': 'aev-1',
              'op': 'post',
              'payload_json': '{"password":"SHOULD_STRIP","status":"pending"}',
              'base_revision': 0,
              'attempts': 0,
              'status': 'pending',
              'last_error': null,
              'created_at_micros': 1,
              'updated_at_micros': 1,
            },
          ],
        },
        'userPrefs': {
          'rows': [
            {
              'workspace_id': ws,
              'user_id': 'u1',
              'payload_json': jsonEncode({
                'theme': 'light',
                'password': 'leak',
                'token': 'leak',
              }),
              'updated_at': now.toIso8601String(),
            },
          ],
        },
      };

  test('v11 round-trip keeps accountingComplete and pending outbox', () {
    final bundle = ZarDomainBackupBundle(
      businessId: ws,
      generatedAt: now,
      people: const [],
      deals: const [],
      settlements: const [],
      accounting: completeAccounting(),
      accountingComplete: true,
      uiPreferences: {'password': 'nope', 'homeActiveCashboxId': 'main'},
    );
    final json = codec.encodeJson(bundle);
    expect(json, isNot(contains('leak')));
    expect(json, isNot(contains('"password"')));
    final decoded = codec.decodeJson(json);
    expect(decoded.exportVersion, 11);
    expect(decoded.accountingComplete, isTrue);
    expect(decoded.uiPreferences.containsKey('password'), isFalse);
    expect(decoded.uiPreferences['homeActiveCashboxId'], 'main');
    final outbox =
        ((decoded.accounting!['ops'] as Map)['syncOutbox'] as List);
    expect(outbox, hasLength(1));
    expect((outbox.first as Map)['status'], 'pending');
  });

  test('v10 decode is ops-only and not accountingComplete', () {
    final v10 = jsonEncode({
      'app': 'ZAR+',
      'format': 'domain-backup',
      'exportVersion': 10,
      'businessId': ws,
      'generatedAt': now.toIso8601String(),
      'people': <Object?>[],
      'deals': <Object?>[],
      'settlements': <Object?>[],
      'coinTypes': <Object?>[],
      'currencyTypes': <Object?>[],
      'cashboxes': [
        {
          'id': 'main',
          'name': 'صندوق اصلی',
          'archived': false,
          'createdAt': now.toIso8601String(),
          'updatedAt': now.toIso8601String(),
          'createdBy': 'u1',
        },
      ],
      'periods': <Object?>[],
      'paymentAllocations': <Object?>[],
      'cashEntries': <Object?>[],
    });
    final decoded = codec.decodeJson(v10);
    expect(decoded.accountingComplete, isFalse);
    expect(decoded.compatibilityNote, contains('not a complete accounting'));
  });

  test('incomplete v11 accounting is rejected at decode when flagged complete',
      () {
    expect(
      () => codec.decodeJson(
        jsonEncode({
          'app': 'ZAR+',
          'format': 'domain-backup',
          'exportVersion': 11,
          'businessId': ws,
          'generatedAt': now.toIso8601String(),
          'people': <Object?>[],
          'deals': <Object?>[],
          'settlements': <Object?>[],
          'coinTypes': <Object?>[],
          'currencyTypes': <Object?>[],
          'cashboxes': [
            {
              'id': 'main',
              'name': 'صندوق اصلی',
              'archived': false,
              'createdAt': now.toIso8601String(),
              'updatedAt': now.toIso8601String(),
              'createdBy': 'u1',
            },
          ],
          'periods': <Object?>[],
          'paymentAllocations': <Object?>[],
          'cashEntries': <Object?>[],
          'accountingComplete': true,
          'accounting': {
            'schemaVersion': 3,
            'workspaceId': ws,
            'kind': 'workspace-financial',
          },
        }),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('manager refuses incomplete backup when accounting is required', () {
    final repo = InMemoryZarDomainRepository();
    final store = ZarPhaseA2Store(
      repository: repo,
      bridge: ZarLegacyPresentationBridge(businessId: ws, userId: 'u1'),
    );
    final manager = ZarBackupManager(
      repository: repo,
      store: store,
      businessId: ws,
      reconcileRemindersAfterRestore: () async {},
      requireAccountingComplete: true,
      clock: () => now,
    );
    final v10 = jsonEncode({
      'app': 'ZAR+',
      'format': 'domain-backup',
      'exportVersion': 10,
      'businessId': ws,
      'generatedAt': now.toIso8601String(),
      'people': <Object?>[],
      'deals': <Object?>[],
      'settlements': <Object?>[],
      'coinTypes': <Object?>[],
      'currencyTypes': <Object?>[],
      'cashboxes': [
        {
          'id': 'main',
          'name': 'صندوق اصلی',
          'archived': false,
          'createdAt': now.toIso8601String(),
          'updatedAt': now.toIso8601String(),
          'createdBy': 'u1',
        },
      ],
      'periods': <Object?>[],
      'paymentAllocations': <Object?>[],
      'cashEntries': <Object?>[],
    });
    expect(() => manager.preview(v10), throwsA(isA<FormatException>()));
  });

  test('unified export/restore keeps pending outbox atomically', () async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(db.close);
    // Seed one pending outbox row via raw SQL on unified file.
    db.rawDatabase.execute(
      '''
INSERT INTO zar_sync_outbox_entries
(id, entity_type, entity_id, op, payload_json, base_revision, attempts, status, created_at_micros, updated_at_micros)
VALUES (?, ?, ?, ?, ?, 0, 0, 'pending', 1, 1)
''',
      [
        'qa:n-atomic:trade',
        'accounting_event',
        'aev-atomic',
        'post',
        '{"status":"pending"}',
      ],
    );
    db.rawDatabase.execute(
      '''
INSERT INTO zar_acct_periods(period_id, workspace_id, label, starts_at, ends_at, locked)
VALUES ('p-open', ?, 'open', '2026-01-01T00:00:00.000Z', '2026-12-31T23:59:59.000Z', 0)
''',
      [ws],
    );

    final backup = db.exportBackup(ws, includeUserPrefs: true);
    ZarDomainBackupCodec.validateAccountingBlock(backup, businessId: ws);
    expect(
      ((backup['ops'] as Map)['syncOutbox'] as List),
      isNotEmpty,
    );

    // Corrupt-path: incomplete map must not mutate when restoreBackup validates.
    final before = db.exportBackup(ws);
    expect(
      () => db.restoreBackup(
        {'schemaVersion': 3, 'workspaceId': ws},
        targetWorkspaceId: ws,
      ),
      throwsA(isA<FormatException>()),
    );
    final afterReject = db.exportBackup(ws);
    expect(
      ((afterReject['ops'] as Map)['syncOutbox'] as List).length,
      ((before['ops'] as Map)['syncOutbox'] as List).length,
    );

    // Wipe then restore complete backup.
    db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
    db.restoreBackup(backup, targetWorkspaceId: ws);
    final restored = db.exportBackup(ws);
    final outbox = (restored['ops'] as Map)['syncOutbox'] as List;
    expect(
      outbox.any((r) => (r as Map)['id'] == 'qa:n-atomic:trade'),
      isTrue,
    );
  });
}
