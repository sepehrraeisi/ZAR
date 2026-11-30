import '../domain/zar_cash_entry.dart';
import '../domain/zar_domain_models.dart';
import 'zar_people_balance_csv.dart';

/// UTF-8 BOM CSV of settlements/commitments for long-list export (report-only).
class ZarSettlementsListCsv {
  const ZarSettlementsListCsv();

  String build({
    required Iterable<ZarSettlement> settlements,
    required String Function(String personId) personName,
  }) {
    final rows = <List<String>>[
      const [
        'شناسه',
        'جهت',
        'شناسه طرف',
        'نام طرف',
        'شناسه معامله',
        'نوع دارایی',
        'کلید دارایی',
        'مقدار',
        'وضعیت',
        'موعد',
        'تکمیل در',
        'صندوق',
        'یادداشت',
      ],
    ];
    final sorted = settlements.toList()
      ..sort((a, b) {
        final byDate = b.scheduledAt.compareTo(a.scheduledAt);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    for (final settlement in sorted) {
      final quantities = cashQuantities(settlement.amount);
      if (quantities.length == 1) {
        final entry = quantities.entries.single;
        rows.add(_row(settlement, personName, entry.key, entry.value));
        continue;
      }
      for (final entry in quantities.entries) {
        rows.add(_row(settlement, personName, entry.key, entry.value));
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
        '',
        'بدون تعهد',
      ]);
    }
    return '${ZarPeopleBalanceCsv.bom}${rows.map(ZarPeopleBalanceCsv.encodeRow).join('\r\n')}\r\n';
  }

  List<String> _row(
    ZarSettlement settlement,
    String Function(String personId) personName,
    String assetKey,
    String quantity,
  ) =>
      [
        settlement.id,
        settlement.direction == ZarSettlementDirection.receive
            ? 'دریافت'
            : 'تحویل',
        settlement.personId,
        personName(settlement.personId),
        settlement.dealId ?? '',
        settlement.amount.assetType.name,
        assetKey,
        quantity,
        _statusLabel(settlement.status),
        settlement.scheduledAt.toUtc().toIso8601String(),
        settlement.completedAt?.toUtc().toIso8601String() ?? '',
        settlement.cashboxId ?? '',
        settlement.note ?? '',
      ];

  static String _statusLabel(ZarSettlementStatus status) => switch (status) {
        ZarSettlementStatus.open => 'باز',
        ZarSettlementStatus.completed => 'تکمیل‌شده',
        ZarSettlementStatus.cancelled => 'لغو‌شده',
      };
}
