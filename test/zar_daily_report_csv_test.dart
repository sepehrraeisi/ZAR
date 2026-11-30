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
    );
    final report = ZarDailyOperationalReport(
      day: day,
      buyDealIds: const ['buy1'],
      sellDealIds: const [],
      completedReceiveIds: const [],
      completedDeliverIds: const [],
      openDueIds: const [],
      overdueOpenIds: const [],
    );
    final csv = const ZarDailyReportCsv().build(
      report: report,
      recordsById: {buy.id: buy},
      personName: (_) => 'علی',
      dayLabel: '۱۱ شهریور ۱۴۰۵',
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('خرید'), isTrue);
    expect(csv.contains('buy1'), isTrue);
    expect(csv.contains('علی'), isTrue);
  });
}
