import 'package:flutter_app/application/zar_cash_journal_csv.dart';
import 'package:flutter_app/application/zar_people_balance_csv.dart';
import 'package:flutter_app/domain/zar_cash_entry.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('build emits BOM and labeled cash rows', () {
    final at = DateTime.utc(2026, 6, 1, 12);
    final entry = ZarCashEntry(
      id: 'c1',
      businessId: 'w1',
      cashboxId: 'cashbox-main',
      kind: ZarCashEntryKind.contribution,
      direction: ZarSettlementDirection.receive,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'TOMAN', minorUnits: 100000, minorUnitScale: 0),
      ),
      occurredAt: at,
      note: 'آورده تست',
    );
    final csv = const ZarCashJournalCsv().build(
      entries: [entry],
      cashboxName: (_) => 'صندوق اصلی',
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('c1'), isTrue);
    expect(csv.contains('آورده به صندوق'), isTrue);
    expect(csv.contains('ورود'), isTrue);
    expect(csv.contains('صندوق اصلی'), isTrue);
    expect(csv.contains('آورده تست'), isTrue);
  });

  test('empty list still emits header and placeholder note', () {
    final csv = const ZarCashJournalCsv().build(entries: const []);
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('شناسه'), isTrue);
    expect(csv.contains('بدون ثبت صندوق'), isTrue);
  });
}
