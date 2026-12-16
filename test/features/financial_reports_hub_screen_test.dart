import 'package:flutter/material.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ZarAccountingLedgerStore seededStore() {
    final store = ZarAccountingLedgerStore(workspaceId: 'ws-ui');
    store.bootstrap(cashboxIds: const ['cash-a'], actorId: 'u1');
    store.grantFinancialPosting('u1');
    final engine = ZarPostAccountingEvent(store);
    final at = DateTime.utc(2026, 8, 1, 12);
    engine.post(
      ZarPostAccountingCommand(
        workspaceId: 'ws-ui',
        idempotencyKey: 'open',
        actorId: 'u1',
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: at,
        payload: {'amountToman': '1000000', 'cashboxId': 'cash-a'},
      ),
    );
    engine.post(
      ZarPostAccountingCommand(
        workspaceId: 'ws-ui',
        idempotencyKey: 'exp',
        actorId: 'u1',
        economicType: ZarSettlementEconomicType.expense,
        effectiveAt: at.add(const Duration(hours: 1)),
        payload: {'amountToman': '100000', 'cashboxId': 'cash-a'},
      ),
    );
    return store;
  }

  testWidgets('Simple hub shows canonical profit/expense numbers', (
    tester,
  ) async {
    final store = seededStore();
    final pl = ZarAccountingReports(store).profitAndLoss();

    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: store,
          uiMode: ZarAccountingUiMode.simple,
          permissions: ZarUserPermissionSnapshot.localOwner(
            userId: 'u1',
            workspaceId: 'ws-ui',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('خلاصه ساده'), findsOneWidget);
    expect(find.textContaining('چقدر سود کردم؟'), findsOneWidget);
    // Displayed net profit must match report object (not a second calc).
    expect(
      find.byKey(ValueKey('simple-چقدر سود کردم؟')),
      findsOneWidget,
    );
    final profitText =
        tester.widget<Text>(find.byKey(ValueKey('simple-چقدر سود کردم؟')));
    expect(pl.netProfit, BigInt.from(-100000));
    expect(profitText.data, '-۱۰۰٬۰۰۰');
    expect(find.text('-۱۰۰٬۰۰۰'), findsWidgets);
    expect(find.text('۱۰۰٬۰۰۰'), findsWidgets); // operating expense
    // Manufactured summary cards lengthen the ListView; scroll to the deferred
    // P6 note so the lazy child is built before asserting.
    final p6Finder = find.byKey(const ValueKey('p6-ui-deferred-note'));
    await tester.scrollUntilVisible(p6Finder, 200);
    await tester.pumpAndSettle();
    expect(p6Finder, findsOneWidget);
    final p6 = tester.widget<Text>(p6Finder);
    expect(p6.data, contains('P6'));
    expect(find.text('گزارش‌های حرفه‌ای'), findsNothing);
  });

  testWidgets('Professional list gated without permission', (tester) async {
    ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
    addTearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

    final store = seededStore();
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: store,
          uiMode: ZarAccountingUiMode.professional,
          permissions: ZarUserPermissionSnapshot.fromMembership(
            userId: 'u1',
            workspaceId: 'ws-ui',
            expectedWorkspaceId: 'ws-ui',
            role: 'member',
            isActiveMember: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('گزارش‌های حرفه‌ای'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('گزارش‌های حرفه‌ای'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('دفتر روزنامه / کل / تراز آزمایشی / جریان نقد'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(
      find.text('دفتر روزنامه / کل / تراز آزمایشی / جریان نقد'),
    );
    await tester.pump();
    expect(
      find.text('دسترسی به گزارش‌های حرفه‌ای برای این کاربر فعال نیست.'),
      findsOneWidget,
    );
  });
}
