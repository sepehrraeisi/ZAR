import '../domain/zar_domain_models.dart';
import 'customer_operational_balance_projector.dart';

/// Builds a UTF-8 CSV (with BOM) of operational people balances for Excel.
class ZarPeopleBalanceCsv {
  const ZarPeopleBalanceCsv();

  static const bom = '\uFEFF';

  String build({
    required Iterable<ZarPerson> people,
    required ZarCustomerOperationalBalance Function(ZarPerson person) balanceOf,
  }) {
    final rows = <List<String>>[
      const [
        'شناسه',
        'نام',
        'تلفن',
        'جهت',
        'نوع دارایی',
        'کلید دارایی',
        'مقدار',
        'برچسب',
      ],
    ];
    final active = people.where((p) => !p.archived).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    for (final person in active) {
      final balance = balanceOf(person);
      final buckets = [
        ...balance.receivableAssetBuckets,
        ...balance.payableAssetBuckets,
      ];
      if (buckets.isEmpty) {
        rows.add([
          person.id,
          person.displayName,
          person.phone ?? '',
          '',
          '',
          '',
          '0',
          'بدون مانده',
        ]);
        continue;
      }
      for (final bucket in buckets) {
        rows.add([
          person.id,
          person.displayName,
          person.phone ?? '',
          bucket.direction == ZarSettlementDirection.receive
              ? 'طلب از مشتری'
              : 'بدهی به مشتری',
          bucket.assetType.name,
          bucket.assetKey,
          bucket.amount,
          bucket.displayName ?? '',
        ]);
      }
    }
    return '$bom${rows.map(encodeRow).join('\r\n')}\r\n';
  }

  /// Excel-safe CSV cell encoding (RFC 4180).
  static String encodeCell(String value) {
    if (value.contains('"') ||
        value.contains(',') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static String encodeRow(List<String> cells) =>
      cells.map(encodeCell).join(',');
}
