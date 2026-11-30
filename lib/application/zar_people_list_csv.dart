import '../domain/zar_domain_models.dart';
import 'zar_people_balance_csv.dart';

/// UTF-8 BOM CSV of active people (id, name, phone, note) for long-list export.
class ZarPeopleListCsv {
  const ZarPeopleListCsv();

  String build({required Iterable<ZarPerson> people}) {
    final rows = <List<String>>[
      const ['شناسه', 'نام', 'تلفن', 'یادداشت'],
    ];
    final active = people.where((p) => !p.archived).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    for (final person in active) {
      rows.add([
        person.id,
        person.displayName,
        person.phone ?? '',
        person.note ?? '',
      ]);
    }
    if (rows.length == 1) {
      rows.add(['', '', '', 'بدون شخص فعال']);
    }
    return '${ZarPeopleBalanceCsv.bom}${rows.map(ZarPeopleBalanceCsv.encodeRow).join('\r\n')}\r\n';
  }
}