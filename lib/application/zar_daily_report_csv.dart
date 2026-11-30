import '../app_core.dart' show AppRecord;
import 'operational_daily_report_projector.dart';
import 'zar_people_balance_csv.dart';

/// UTF-8 BOM CSV for one operational daily report (report-only).
class ZarDailyReportCsv {
  const ZarDailyReportCsv();

  String build({
    required ZarDailyOperationalReport report,
    required Map<String, AppRecord> recordsById,
    required String Function(String personId) personName,
    required String dayLabel,
  }) {
    final rows = <List<String>>[
      const [
        'روز',
        'بخش',
        'شناسه',
        'عملیات',
        'طرف',
        'دارایی',
        'وضعیت',
      ],
    ];

    void addSection(String section, Iterable<String> ids) {
      for (final id in ids) {
        final record = recordsById[id];
        rows.add([
          dayLabel,
          section,
          id,
          record?.operationDisplayLabel ?? '',
          record == null ? '' : personName(record.personId),
          record?.assetLabel ?? '',
          record?.statusLabel() ?? '',
        ]);
      }
    }

    addSection('خرید', report.buyDealIds);
    addSection('فروش', report.sellDealIds);
    addSection('دریافت تکمیل‌شده', report.completedReceiveIds);
    addSection('پرداخت تکمیل‌شده', report.completedDeliverIds);
    addSection('سررسید باز', report.openDueIds);
    addSection('عقب‌افتاده', report.overdueOpenIds);

    if (rows.length == 1) {
      rows.add([dayLabel, 'خالی', '', '', '', '', 'بدون ردیف']);
    }

    return '${ZarPeopleBalanceCsv.bom}${rows.map(ZarPeopleBalanceCsv.encodeRow).join('\r\n')}\r\n';
  }
}
