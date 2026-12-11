import 'package:flutter_app/application/canonical_home_obligations_projector.dart';
import 'package:flutter_app/application/operational_dashboard_projector.dart';
import 'package:flutter_app/application/operational_inventory_projector.dart';
import 'package:flutter_app/domain/accounting/zar_accounting_ledger_store.dart';
import 'package:flutter_app/domain/accounting/zar_accounting_types.dart';
import 'package:flutter_app/domain/accounting/zar_asset_identity.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_customer_balance.dart';
import 'package:flutter_app/domain/accounting/zar_trade_obligation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Home overlay shows recognized AP + uncovered executory TOMAN', () {
    final store = ZarAccountingLedgerStore(workspaceId: 'ws');
    final opened = DateTime.utc(2026, 12, 6);
    // E1-A: customer balance is scope-filtered; missing sync status is excluded.
    store.eventSyncStatus['e1'] = ZarAccountingLedgerStore.syncAcknowledged;
    void put(ZarTradeObligation o) => store.obligations[o.obligationId] = o;
    put(
      ZarTradeObligation(
        obligationId: 'ap1',
        workspaceId: 'ws',
        eventId: 'e1',
        personId: 'p1',
        direction: ZarObligationDirection.deliver,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        originalQuantity: '533280000',
        remainingQuantity: '527280000',
        openedAt: opened,
        economicKind: ZarObligationEconomicKind.recognizedPayable,
        linkedTradeId: 'deal1',
        totalConsiderationToman: '1333200000',
      ),
    );
    put(
      ZarTradeObligation(
        obligationId: 'ex1',
        workspaceId: 'ws',
        eventId: 'e1',
        personId: 'p1',
        direction: ZarObligationDirection.deliver,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        originalQuantity: '1333200000',
        remainingQuantity: '799920000',
        openedAt: opened,
        economicKind: ZarObligationEconomicKind.executoryTrade,
        linkedTradeId: 'deal1',
        totalConsiderationToman: '1333200000',
        totalAssetQuantity: '100',
      ),
    );
    put(
      ZarTradeObligation(
        obligationId: 'g1',
        workspaceId: 'ws',
        eventId: 'e1',
        personId: 'p1',
        direction: ZarObligationDirection.receive,
        assetIdentity: ZarAssetIdentity.gold(fineness: '999.9'),
        originalQuantity: '100',
        remainingQuantity: '60',
        openedAt: opened,
        economicKind: ZarObligationEconomicKind.executoryTrade,
        linkedTradeId: 'deal1',
        unitLabel: 'gram',
        totalConsiderationToman: '1333200000',
        totalAssetQuantity: '100',
      ),
    );

    final bal = const ZarCanonicalCustomerBalance().project(
      store: store,
      personId: 'p1',
    );
    expect(bal.payableToman, BigInt.from(527280000 + 799920000));

    const emptyOps = ZarOperationalDashboardProjection(
      todaySettlementIds: [],
      overdueSettlementIds: [],
      pendingReceiveCount: 0,
      pendingDeliverCount: 0,
      inventory: ZarOperationalInventoryProjection(
        goldInventory: [],
        silverInventory: [],
        coinInventory: [],
        currencyInventory: [],
        cashInventory: [],
        pendingReceive: [],
        pendingDeliver: [],
      ),
      recentActivities: [],
    );
    final home = const ZarCanonicalHomeObligationsProjector().overlay(
      ops: emptyOps,
      store: store,
    );
    expect(home.pendingDeliverCount, greaterThan(0));
    expect(home.pendingReceiveCount, greaterThan(0));
    final tomanDeliver = home.inventory.pendingDeliver
        .whereType<ZarCurrencyInventoryItem>()
        .where((i) => i.code == 'TOMAN')
        .fold<BigInt>(
          BigInt.zero,
          (s, i) => s + BigInt.parse(i.decimalAmount),
        );
    expect(tomanDeliver, bal.payableToman);
  });
}
