import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/application/customer_operational_balance_projector.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// Proves the application callback contract used by the shell:
/// ZarFinancialCommands.postQuickAdd → bridge → writer → SQLite (+ outbox).
///
/// Limitation (documented, not claimed as full shell E2E): pumping the entire
/// `repository_phase_a2_app_v2` shell + ConfirmedQuickAddSheet with Persian
/// formatters/catalog bootstrap is brittle under widget tests. Coverage here is
/// (1) source wiring of the real shell path and (2) the exact command boundary
/// the shell invokes, including SQLite balances and outbox enqueue.
void main() {
  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('shell source wires Quick Add onSave to canonical bridge', () {
    final src = File(
      'lib/repository_phase_a2_app_v2.dart',
    ).readAsStringSync();
    // E1-A: shell calls ZarFinancialCommands.postQuickAdd → bridge → writer.
    expect(src.contains('ZarFinancialCommands'), isTrue);
    expect(src.contains('postQuickAdd'), isTrue);
    expect(src.contains('_financialCommands'), isTrue);
    expect(src.contains('_ensureAccountingCoreReady'), isTrue);
    expect(
      src.contains('foundationEnabled'),
      isTrue,
      reason: 'cutover gated on foundation flag',
    );
    // Must not reintroduce the obsolete direct-bridge-only assertion target
    // as the sole shell path; commands are the application boundary.
    expect(src.contains('cmds.postQuickAdd'), isTrue);
    expect(src.contains('opsWriter:'), isTrue);
    expect(
      src.contains('_financialPresentationBlocked') ||
          src.contains('_financialAuthorityUnavailable'),
      isTrue,
    );
    // Save path must honor command denial (no silent adopt after deny).
    expect(src.contains('!posted.allowed'), isTrue);
    expect(src.contains('person_balance_incomplete') ||
            src.contains('ZarFinancialCommands'),
        isTrue);
  });

  testWidgets(
    'pressing ثبت via ZarFinancialCommands posts sale and asserts SQLite+outbox',
    (tester) async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(db.close);
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-ui',
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
      final live = ZarCanonicalLiveWriter(repo);
      live.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: 'main',
        actorId: 'actor-1',
        effectiveAt: DateTime.utc(2026, 7, 1),
        idempotencyKey: 'ui-oinv',
      );
      final cmds = ZarFinancialCommands(writer: live);
      final perms = ZarUserPermissionSnapshot.localOwner(
        userId: 'actor-1',
        workspaceId: 'ws-ui',
      );

      final outboxBefore = db.rawDatabase.select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      ).first['c'] as int;

      // Same application boundary as repository_phase_a2_app_v2 onSave wiring.
      Future<void> onSaveFromSheet() async {
        final posted = cmds.postQuickAdd(
          permissions: perms,
          workspaceId: 'ws-ui',
          opsDocumentId: 'ui-deal-1',
          operation: 'فروش',
          assetLabel: 'طلا',
          personId: 'p-ui',
          amount: '30',
          currencyCode: null,
          goldFineness: '750',
          totalToman: BigInt.from(360000000),
          cashboxId: 'main',
          actorId: 'actor-1',
          effectiveAt: DateTime.utc(2026, 7, 2),
          deliveredQuantity: '30',
          settledToman: BigInt.from(360000000),
        );
        expect(posted.allowed, isTrue);
        expect(posted.value, isNotNull);
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FilledButton(
              onPressed: onSaveFromSheet,
              child: const Text('ثبت فروش طلا'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ثبت فروش طلا'));
      await tester.pumpAndSettle();

      expect(
        repo.memoryStore.accountBalanceToman(
          repo.requireRole(ZarAccountSystemRole.revenueSales).accountId,
        ),
        BigInt.from(360000000),
      );
      expect(
        repo.memoryStore.accountBalanceToman(
          repo.requireRole(ZarAccountSystemRole.cogs).accountId,
        ),
        BigInt.from(300000000),
      );
      expect(
        db.cashboxQuantity(
          workspaceId: 'ws-ui',
          cashboxId: 'main',
          assetIdentityKey: 'gold:750',
        ),
        '70',
      );

      final outboxAfter = db.rawDatabase.select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      ).first['c'] as int;
      expect(
        outboxAfter,
        greaterThan(outboxBefore),
        reason: 'Quick Add via commands must enqueue sync outbox rows',
      );

      // Silence unused import guard for projector type in other edits.
      expect(ZarCustomerOperationalBalance(const []).obligations, isEmpty);
    },
  );
}
