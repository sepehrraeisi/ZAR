import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/domain/zar_cashbox.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/editors/confirmed_editors.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
void main() {
  final cashboxes = [
  ZarCashbox(
    id: zarDefaultCashboxId,
    name: zarDefaultCashboxName,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  ),
  ZarCashbox(
    id: 'cb-isf',
    name: 'اصفهان',
    createdAt: DateTime.utc(2026, 1, 2),
    updatedAt: DateTime.utc(2026, 1, 2),
  ),
  ];

  test('bridge persists cashboxId on deal save', () {
  final bridge = ZarLegacyPresentationBridge(businessId: 'b1', userId: 'u1');
  final record = AppRecord(
    id: 'd1',
    type: RecordType.deal,
    operationLabel: 'خرید',
    personId: 'p1',
    amountDisplay: r'$100',
    assetLabel: 'ارز',
    currencyCode: 'USD',
    date: Jalali(1405, 6, 5),
    time: const TimeOfDay(hour: 12, minute: 0),
    cashboxId: 'cb-isf',
    tomanRate: '92000',
    totalToman: 9200000,
  );
    final deal = bridge.dealFromUi(record);
    expect(deal.cashboxId, 'cb-isf');
    expect(bridge.dealToUi(deal).cashboxId, 'cb-isf');
  });

  test('bridge preserves settlement cashboxId on edit', () {
  final bridge = ZarLegacyPresentationBridge(businessId: 'b1', userId: 'u1');
  final existing = ZarSettlement(
      id: 's1',
      businessId: 'b1',
      personId: 'p1',
      direction: ZarSettlementDirection.deliver,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'TOMAN', minorUnits: 1000),
      ),
      scheduledAt: DateTime.utc(2026, 6, 1),
      hasTime: true,
      cashboxId: 'cb-isf',
      createdBy: 'u1',
      createdAt: DateTime.utc(2026, 5, 1),
      updatedAt: DateTime.utc(2026, 5, 1),
    );
    final edited = AppRecord(
      id: 's1',
      type: RecordType.settlement,
      operationLabel: 'تحویل',
      personId: 'p1',
      amountDisplay: '۱٬۰۰۰',
      assetLabel: 'وجه نقد',
      currencyCode: 'TOMAN',
      date: Jalali(1405, 6, 5),
      time: const TimeOfDay(hour: 10, minute: 0),
    );
    final next = bridge.settlementFromUi(edited, existing: existing);
    expect(next.cashboxId, 'cb-isf');
  });

  testWidgets('quick add dropdown picks cashbox for currency when multiple tills', (
    tester,
  ) async {
    QuickAddDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmedQuickAddSheet(
            people: [AppPerson(id: 'p1', name: 'مهیار')],
            cashboxes: cashboxes,
            preferenceStore: InMemoryQuickEntryPreferenceStore(),
            onSave: (draft) async => saved = draft,
          ),
        ),
      ),
    );
    await tester.tap(find.text('خرید'));
    await tester.pump();
    await tester.tap(find.text('ارز'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اصفهان').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('انتخاب طرف حساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مهیار'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '100');
    await tester.enterText(find.byType(TextField).at(1), '92000');
    await tester.pump();
    await tester.tap(find.text('ثبت خرید ارز').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saved?.cashboxId, 'cb-isf');
  });

  testWidgets('record editor saves selected cashbox', (tester) async {
    AppRecord? saved;
    final record = AppRecord(
      id: 's1',
      type: RecordType.settlement,
      operationLabel: 'تحویل',
      personId: 'p1',
      amountDisplay: r'$10,000',
      assetLabel: 'ارز',
      currencyCode: 'USD',
      date: Jalali(1405, 6, 5),
      time: const TimeOfDay(hour: 11, minute: 0),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmedRecordEditorSheet(
            record: record,
            personName: 'علی',
            cashboxes: cashboxes,
            onSave: (updated) async => saved = updated,
          ),
        ),
      ),
    );
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اصفهان').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذخیره'));
    await tester.pumpAndSettle();
    expect(saved?.cashboxId, 'cb-isf');
  });
}