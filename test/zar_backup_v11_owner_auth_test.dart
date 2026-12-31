import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/zar_backup_manager.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/zar_domain_backup_codec.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/features/backup/backup_file_service.dart';
import 'package:flutter_app/features/backup/backup_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, Object?> completeAccounting(String ws) => {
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
        },
      };

  test('manager refuses v11 accounting restore without owner secret', () async {
    const ws = 'ws-auth';
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(db.close);
    final repo = InMemoryZarDomainRepository();
    final manager = ZarBackupManager(
      repository: repo,
      store: ZarPhaseA2Store(
        repository: repo,
        bridge: ZarLegacyPresentationBridge(businessId: ws, userId: 'u1'),
      ),
      businessId: ws,
      reconcileRemindersAfterRestore: () async {},
      accountingDb: db,
      requireAccountingComplete: true,
      requireOwnerConfirmation: true,
    );
    final json = const ZarDomainBackupCodec().encodeJson(
      ZarDomainBackupBundle(
        businessId: ws,
        generatedAt: DateTime.utc(2026, 12, 8),
        people: const [],
        deals: const [],
        settlements: const [],
        accounting: completeAccounting(ws),
        accountingComplete: true,
      ),
    );
    final preview = manager.preview(json);
    expect(preview.accountingComplete, isTrue);
    expect(
      () => manager.restore(preview),
      throwsA(isA<ZarCloudRestoreException>()),
    );
    await manager.restore(preview, confirmationSecret: 'owner-secret');
  });

  testWidgets(
    'accountingComplete v11 still requires owner password when signed in',
    (tester) async {
      const ws = 'ws-auth-ui';
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(db.close);
      var confirmCalls = 0;
      final repo = InMemoryZarDomainRepository();
      final manager = ZarBackupManager(
        repository: repo,
        store: ZarPhaseA2Store(
          repository: repo,
          bridge: ZarLegacyPresentationBridge(businessId: ws, userId: 'u1'),
        ),
        businessId: ws,
        reconcileRemindersAfterRestore: () async {},
        accountingDb: db,
        requireAccountingComplete: true,
        requireOwnerConfirmation: true,
      );
      final backup = const ZarDomainBackupCodec().encodeJson(
        ZarDomainBackupBundle(
          businessId: ws,
          generatedAt: DateTime.utc(2026, 12, 8),
          people: const [],
          deals: const [],
          settlements: const [],
          accounting: completeAccounting(ws),
          accountingComplete: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BackupScreen(
            manager: manager,
            files: _Picked(backup),
            account: ZarAccountSection(
              email: 'owner@zarplus.lab',
              onSignOut: () async {},
              confirmPassword: (password) async {
                confirmCalls += 1;
                if (password != 'correct-owner') {
                  throw Exception('bad password');
                }
              },
            ),
          ),
        ),
      );

      await tester.ensureVisible(find.text('انتخاب و بررسی فایل پشتیبان'));
      await tester.tap(find.text('انتخاب و بررسی فایل پشتیبان'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('حسابداری: کامل'), findsOneWidget);

      await tester.tap(find.text('جایگزینی و بازیابی'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // Format-complete must NOT skip owner auth.
      expect(find.text('تأیید هویت برای بازیابی'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'correct-owner');
      await tester.tap(find.text('تأیید و بازیابی'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(confirmCalls, 1);
      expect(find.textContaining('بازیابی کامل شد'), findsOneWidget);
    },
  );
}

class _Picked implements BackupFileService {
  _Picked(this.contents);
  final String contents;
  @override
  Future<String?> pickJson() async => contents;
  @override
  Future<bool> saveJson({required String fileName, required String contents}) async =>
      true;
  @override
  Future<void> shareJson({required String fileName, required String contents}) async {}
  @override
  Future<bool> saveCsv({required String fileName, required String contents}) async =>
      true;
  @override
  Future<void> shareCsv({required String fileName, required String contents}) async {}
}
