import '../domain/zar_cash_entry.dart';
import '../domain/zar_domain_models.dart';
import 'zar_cash_projector.dart';
import 'zar_people_balance_csv.dart';

/// UTF-8 BOM CSV of cash journal entries for long-list export (report-only).
class ZarCashJournalCsv {
  const ZarCashJournalCsv();

  String build({
    required Iterable<ZarCashEntry> entries,
    String Function(String cashboxId)? cashboxName,
  }) {
    final rows = <List<String>>[
      const [
        'شناسه',
        'صندوق',
        'نام صندوق',
        'نوع ثبت',
        'جهت',
        'نوع دارایی',
        'کلید دارایی',
        'مقدار',
        'زمان',
        'شناسه معامله',
        'برگشت از',
        'یادداشت',
      ],
    ];
    final sorted = entries.toList()
      ..sort((a, b) {
        final byDate = b.occurredAt.compareTo(a.occurredAt);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    for (final entry in sorted) {
      final quantities = cashQuantities(entry.amount);
      if (quantities.length == 1) {
        final q = quantities.entries.single;
        rows.add(_row(entry, cashboxName, q.key, q.value));
        continue;
      }
      for (final q in quantities.entries) {
        rows.add(_row(entry, cashboxName, q.key, q.value));
      }
    }
    if (rows.length == 1) {
      rows.add([
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        'بدون ثبت صندوق',
      ]);
    }
    return '${ZarPeopleBalanceCsv.bom}${rows.map(ZarPeopleBalanceCsv.encodeRow).join('\r\n')}\r\n';
  }

  List<String> _row(
    ZarCashEntry entry,
    String Function(String cashboxId)? cashboxName,
    String assetKey,
    String quantity,
  ) =>
      [
        entry.id,
        entry.cashboxId,
        cashboxName?.call(entry.cashboxId) ?? '',
        cashEntryLabel(entry.kind),
        entry.direction == ZarSettlementDirection.receive ? 'ورود' : 'خروج',
        entry.amount.assetType.name,
        assetKey,
        quantity,
        entry.occurredAt.toUtc().toIso8601String(),
        entry.dealId ?? '',
        entry.reversesId ?? '',
        entry.note,
      ];
}
