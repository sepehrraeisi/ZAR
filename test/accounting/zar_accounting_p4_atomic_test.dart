import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_asset_identity.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_app/domain/accounting/zar_quick_add_canonical_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.foundationEnabled = true;
    ZarAccountingFeatureFlags.legacyFinancialWritersActive = false;
  });

  tearDown(() {
    ZarAccountingFeatureFlags.foundationEnabled = false;
    ZarAccountingFeatureFlags.legacyFinancialWritersActive = true;
  });

  test('P4 compound trade+delivery is atomic — failure after trade leaves nothing', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');

    final gold = ZarAssetIdentity.gold(fineness: '750');
    expect(
      () => repo.runAtomic((postOne) {
        postOne(
          ZarPostAccountingCommand(
            workspaceId: 'ws-p4',
            idempotencyKey: 'atomic:trade',
            actorId: 'actor-1',
            economicType: ZarSettlementEconomicType.tradeAgreement,
            effectiveAt: DateTime.utc(2026, 4, 1),
            payload: {
              'personId': 'p1',
              'side': 'buy',
              'assetIdentityKey': gold.key,
              'quantity': '10',
              'amountToman': '100',
              'tradeId': 't-atomic',
              'dealId': 't-atomic',
            },
          ),
        );
        throw const FormatException('شبیه‌سازی شکست پس از توافق');
      }),
      throwsA(isA<FormatException>()),
    );

    expect(repo.memoryStore.events, isEmpty);
    expect(repo.memoryStore.obligations, isEmpty);
    expect(db.eventCount('ws-p4'), 0);
    expect(db.journalCount('ws-p4'), 0);

    db.close();
  });

  test('P4 bridge retry with same ops id is idempotent', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    final bridge = ZarQuickAddCanonicalBridge(ZarCanonicalLiveWriter(repo));
    final at = DateTime.utc(2026, 4, 2);

    ZarQuickAddPostingSummary once() => bridge.postFromQuickAddDraft(
          opsDocumentId: 'stable-ops-1',
          operation: 'خرید',
          assetLabel: 'طلا',
          personId: 'p1',
          amount: '100',
          currencyCode: null,
          goldFineness: '750',
          totalToman: BigInt.parse('1000000000'),
          cashboxId: 'main',
          actorId: 'actor-1',
          effectiveAt: at,
          deliveredQuantity: '',
          settledToman: BigInt.zero,
        );

    final a = once();
    final b = once();
    expect(a.receipts.length, b.receipts.length);
    expect(a.receipts.first.event.eventId, b.receipts.first.event.eventId);
    expect(a.receipts.first.replayed, isFalse);
    expect(b.receipts.first.replayed, isTrue);
    expect(db.eventCount('ws-p4'), 1);

    db.close();
  });
}
