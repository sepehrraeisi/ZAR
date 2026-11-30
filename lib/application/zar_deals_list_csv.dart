import '../domain/zar_cash_entry.dart';
import '../domain/zar_domain_models.dart';
import 'zar_people_balance_csv.dart';

/// UTF-8 BOM CSV of deals for long-list export (report-only).
class ZarDealsListCsv {
  const ZarDealsListCsv();

  String build({
    required Iterable<ZarDeal> deals,
    required String Function(String personId) personName,
  }) {
    final rows = <List<String>>[
      const [
        'شناسه',
        'نوع',
        'شناسه طرف',
        'نام طرف',
        'نوع دارایی',
        'کلید دارایی',
        'مقدار',
        'وضعیت',
        'تاریخ معامله',
        'یادداشت',
      ],
    ];
    final sorted = deals.toList()
      ..sort((a, b) {
        final byDate = b.dealAt.compareTo(a.dealAt);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    for (final deal in sorted) {
      final quantities = cashQuantities(deal.amount);
      if (quantities.length == 1) {
        final entry = quantities.entries.single;
        rows.add(_dealRow(deal, personName, entry.key, entry.value));
        continue;
      }
      for (final entry in quantities.entries) {
        rows.add(_dealRow(deal, personName, entry.key, entry.value));
      }
    }
    if (rows.length == 1) {
      rows.add(['', '', '', '', '', '', '', '', '', 'بدون معامله']);
    }
    return '${ZarPeopleBalanceCsv.bom}${rows.map(ZarPeopleBalanceCsv.encodeRow).join('\r\n')}\r\n';
  }

  List<String> _dealRow(
    ZarDeal deal,
    String Function(String personId) personName,
    String assetKey,
    String quantity,
  ) =>
      [
        deal.id,
        deal.type == ZarDealType.buy ? 'خرید' : 'فروش',
        deal.personId,
        personName(deal.personId),
        deal.amount.assetType.name,
        assetKey,
        quantity,
        _statusLabel(deal.status),
        deal.dealAt.toUtc().toIso8601String(),
        deal.note ?? '',
      ];

  static String _statusLabel(ZarDealStatus status) => switch (status) {
        ZarDealStatus.active => 'فعال',
        ZarDealStatus.completed => 'تکمیل‌شده',
        ZarDealStatus.cancelled => 'لغو‌شده',
      };
}