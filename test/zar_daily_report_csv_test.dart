import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/operational_daily_report_projector.dart';
import 'package:flutter_app/application/zar_daily_report_csv.dart';
import 'package:flutter_app/application/zar_people_balance_csv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';

void main() {
  test('daily CSV emits BOM and section rows', () {
    final day = DateTime(2026, 9, 2);
    final buy = AppRecord(
      id: 'buy1',
      type: RecordType.deal,
      operationLabel: 'خرید',
      personId: 'p1',
      amountDisplay: '100',
      assetLabel: 'USD',
      date: Jalali.fromDateTime(day),
      cashboxId: 'cb-isfahan',
    );
    final other = AppRecord(
      id: 'buy2',
      type: RecordType.deal,
      operationLabel: 'خرید',
      personId: 'p1',
      amountDisplay: '50',
      assetLabel: 'USD',
      date: Jalali.fromDateTime(day),
      cashboxId: 'cb-main',
    );
    final report = ZarDailyOperationalReport(
      day: day,
      buyDealIds: const ['buy1', 'buy2'],
      sellDealIds: const [],
      completedReceiveIds: const [],
      completedDeliverIds: const [],
      openDueIds: const [],
      overdueOpenIds: const [],
    );
    final csv = const ZarDailyReportCsv().build(
      report: report,
      recordsById: {buy.id: buy, other.id: other},
      personName: (_) => 'علی',
      dayLabel: '۱۱ شهریور ۱۴۰۵',
      cashboxName: (record) =>
          record.cashboxId == 'cb-isfahan' ? 'اصفهان' : 'صندوق اصلی',
      includeRecord: (record) => record.cashboxId == 'cb-isfahan',
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('صندوق'), isTrue);
    expect(csv.contains('اصفهان'), isTrue);
    expect(csv.contains('خرید'), isTrue);
    expect(csv.contains('buy1'), isTrue);
    expect(csv.contains('علی'), isTrue);
    expect(csv.contains('buy2'), isFalse);
  });
}
