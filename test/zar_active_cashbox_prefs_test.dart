import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/domain/zar_cashbox.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_app/features/inventory/cashbox_catalog_screen.dart';
import 'package:flutter_app/features/inventory/zar_active_cashbox_prefs.dart';
import 'package:flutter_app/features/inventory/zar_cashbox_picker_field.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/zar_cash_projector.dart';
import 'package:flutter_app/domain/zar_cash_entry.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';

void main() {
  final cashboxes = [
    ZarCashbox(
      id: zarDefaultCashboxId,
      name: zarDefaultCashboxName,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
    ZarCashbox(
      id: 'cb-2',
      name: 'صندوق ۲',
      createdAt: DateTime.utc(2026, 1, 2),
      updatedAt: DateTime.utc(2026, 1, 2),
    ),
  ];

  test('active till prefs persist and resolve against catalog', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = ZarActiveCashboxPrefs(
      prefs: await SharedPreferences.getInstance(),
    );
    expect(
      await prefs.resolve('ws-1', cashboxes),
      zarDefaultCashboxId,
    );
    await prefs.write('ws-1', 'cb-2');
    expect(await prefs.read('ws-1'), 'cb-2');
    expect(await prefs.resolve('ws-1', cashboxes), 'cb-2');
    expect(
      await prefs.resolve('ws-1', [
        cashboxes.first,
        cashboxes[1].copyWith(archived: true),
      ]),
      zarDefaultCashboxId,
    );
  });

  test('initial selection prefers active till for every document type', () {
    expect(
      zarInitialCashboxSelection(cashboxes, preferredId: 'cb-2'),
      'cb-2',
    );
    expect(zarRecordSupportsCashboxAttribution(assetLabel: 'طلا'), isTrue);
    expect(zarRecordSupportsCashboxAttribution(assetLabel: 'سکه'), isTrue);
    expect(zarShowsCashboxPicker(cashboxes), isTrue);
  });

  test('gold transfer pair moves the same metal between tills', () {
    final at = DateTime.utc(2026, 6, 1);
    final amount = ZarGoldAssetAmount(
      ZarGoldQuantity(decimal: '12.5', purity: '750'),
    );
    final pair = zarBuildCashTransferPair(
      transferId: 'xfer-g',
      outId: 'out-g',
      inId: 'in-g',
      businessId: 'b',
      fromCashboxId: zarDefaultCashboxId,
      toCashboxId: 'cb-2',
      amount: amount,
      occurredAt: at,
      note: 'انتقال طلا',
    );
    validateCashEntries(
      entries: [pair.out, pair.inEntry],
      deals: [],
      settlements: [],
    );
    final main = const ZarCashProjector().project(
      entries: [pair.out, pair.inEntry],
      settlements: [],
      cashboxId: zarDefaultCashboxId,
    );
    final branch = const ZarCashProjector().project(
      entries: [pair.out, pair.inEntry],
      settlements: [],
      cashboxId: 'cb-2',
    );
    expect(main.balances.single.quantity, '-12.5');
    expect(branch.balances.single.quantity, '12.5');
  });

  testWidgets('quick add defaults to preferred till on gold', (tester) async {
    QuickAddDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmedQuickAddSheet(
            people: [AppPerson(id: 'p1', name: 'مهیار')],
            cashboxes: cashboxes,
            preferredCashboxId: 'cb-2',
            preferenceStore: InMemoryQuickEntryPreferenceStore(),
            onSave: (draft) async => saved = draft,
          ),
        ),
      ),
    );
    await tester.tap(find.text('خرید'));
    await tester.pump();
    await tester.tap(find.text('طلا'));
    await tester.pumpAndSettle();
    expect(find.text('صندوق ۲'), findsWidgets);
    final cashboxField = tester.widget<DropdownButtonFormField<String>>(
      find.byType(DropdownButtonFormField<String>),
    );
    expect(cashboxField.initialValue, 'cb-2');
    await tester.tap(find.text('انتخاب طرف حساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مهیار'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '1');
    await tester.enterText(find.byType(TextField).at(1), '5000000');
    await tester.pump();
    await tester.tap(find.textContaining('ثبت خرید').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saved?.cashboxId, 'cb-2');
  });

  testWidgets('cashbox catalog lists and adds a till', (tester) async {
    final items = [...cashboxes];
    await tester.pumpWidget(
      MaterialApp(
        home: CashboxCatalogScreen(
          cashboxes: items,
          onSave: (row) async {
            items.add(row);
          },
          onArchive: (_) async {},
          onRestore: (_) async {},
        ),
      ),
    );
    expect(find.text('صندوق ۲'), findsOneWidget);
    await tester.tap(find.text('افزودن صندوق'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'صندوق ۳');
    await tester.tap(find.text('افزودن'));
    await tester.pumpAndSettle();
    expect(find.text('صندوق ۳'), findsOneWidget);
  });
}
