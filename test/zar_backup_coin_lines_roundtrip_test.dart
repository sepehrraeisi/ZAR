import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/domain/zar_reminder_plan.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('v11 ops export/restore round-trips deal and settlement coin lines',
      () async {
    const ws = 'ws-coin-rt';
    final now = DateTime.utc(2026, 12, 8, 12);
    final line = ZarCoinLine(
      id: 'line-1',
      coinTypeId: 'coin-emami',
      coinTypeNameSnapshot: 'سکه امامی',
      quantity: 2,
    );
    final pricing = ZarCoinDealPricing(
      lines: [
        ZarCoinLinePricing.calculate(
          line: line,
          method: ZarCoinPricingMethod.perPiece,
          unitPriceToman: ZarTomanAmount(500000),
        ),
      ],
    );

    final src = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(src.close);
    final srcRepo = ZarLocalRepository(src.local!);
    await srcRepo.ensureReady();

    await srcRepo.savePerson(
      ZarPerson(
        id: 'p1',
        displayName: 'مشتری',
        createdAt: now,
        updatedAt: now,
        createdBy: 'u1',
      ),
    );
    await srcRepo.saveDeal(
      ZarDeal(
        id: 'deal-coin-1',
        businessId: ws,
        type: ZarDealType.sell,
        personId: 'p1',
        amount: ZarCoinBundleAmount([line]),
        pricing: pricing,
        dealAt: now,
        status: ZarDealStatus.active,
        createdBy: 'u1',
        createdAt: now,
        updatedAt: now,
        cashboxId: 'main',
      ),
    );
    await srcRepo.saveSettlement(
      ZarSettlement(
        id: 'set-coin-1',
        businessId: ws,
        dealId: 'deal-coin-1',
        personId: 'p1',
        direction: ZarSettlementDirection.receive,
        amount: ZarCoinBundleAmount([
          ZarCoinLine(
            id: 's-line-1',
            coinTypeId: 'coin-emami',
            coinTypeNameSnapshot: 'سکه امامی',
            quantity: 1,
          ),
        ]),
        coinValuation: ZarCoinSettlementValuation(
          lines: [
            ZarCoinLinePricing.calculate(
              line: ZarCoinLine(
                id: 's-line-1',
                coinTypeId: 'coin-emami',
                coinTypeNameSnapshot: 'سکه امامی',
                quantity: 1,
              ),
              method: ZarCoinPricingMethod.perPiece,
              unitPriceToman: ZarTomanAmount(500000),
            ),
          ],
        ),
        scheduledAt: now,
        hasTime: false,
        status: ZarSettlementStatus.open,
        reminderPlan: const ZarReminderPlan(),
        createdBy: 'u1',
        createdAt: now,
        updatedAt: now,
        cashboxId: 'main',
      ),
    );

    src.rawDatabase.execute(
      '''
INSERT INTO zar_acct_periods(period_id, workspace_id, label, starts_at, ends_at, locked)
VALUES ('period-open', ?, 'open', '2026-01-01T00:00:00.000Z', '2026-12-31T23:59:59.000Z', 0)
''',
      [ws],
    );

    final exported = src.exportBackup(ws, includeUserPrefs: true);
    final ops = Map<String, Object?>.from(exported['ops'] as Map);
    expect(ops['dealCoinLines'], isA<List>());
    expect(ops['settlementCoinLines'], isA<List>());
    expect(
      (ops['dealCoinLines'] as List)
          .any((r) => (r as Map)['deal_id'] == 'deal-coin-1'),
      isTrue,
    );
    expect(
      (ops['settlementCoinLines'] as List)
          .any((r) => (r as Map)['settlement_id'] == 'set-coin-1'),
      isTrue,
    );

    final dst = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(dst.close);
    final dstRepo = ZarLocalRepository(dst.local!);
    await dstRepo.ensureReady();
    await dstRepo.savePerson(
      ZarPerson(
        id: 'p-old',
        displayName: 'قدیمی',
        createdAt: now,
        updatedAt: now,
        createdBy: 'u1',
      ),
    );
    final oldLine = ZarCoinLine(
      id: 'gone',
      coinTypeId: 'coin-emami',
      coinTypeNameSnapshot: 'سکه امامی',
      quantity: 9,
    );
    await dstRepo.saveDeal(
      ZarDeal(
        id: 'deal-old',
        businessId: ws,
        type: ZarDealType.sell,
        personId: 'p-old',
        amount: ZarCoinBundleAmount([oldLine]),
        pricing: ZarCoinDealPricing(
          lines: [
            ZarCoinLinePricing.calculate(
              line: oldLine,
              method: ZarCoinPricingMethod.perPiece,
              unitPriceToman: ZarTomanAmount(1),
            ),
          ],
        ),
        dealAt: now,
        status: ZarDealStatus.active,
        createdBy: 'u1',
        createdAt: now,
        updatedAt: now,
      ),
    );

    dst.restoreBackup(exported, targetWorkspaceId: ws, restoreUserPrefs: true);

    final restoredDealLines = dst.rawDatabase.select(
      'SELECT deal_id, line_id, quantity FROM zar_deal_coin_lines',
    );
    final restoredSetLines = dst.rawDatabase.select(
      'SELECT settlement_id, line_id FROM zar_settlement_coin_lines',
    );
    expect(
      restoredDealLines.any((r) => r['deal_id'] == 'deal-coin-1'),
      isTrue,
    );
    expect(
      restoredSetLines.any((r) => r['settlement_id'] == 'set-coin-1'),
      isTrue,
    );
    expect(restoredDealLines.any((r) => r['deal_id'] == 'deal-old'), isFalse);
  });
}
