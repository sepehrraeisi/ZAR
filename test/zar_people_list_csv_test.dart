import 'package:flutter_app/application/zar_people_balance_csv.dart';
import 'package:flutter_app/application/zar_people_list_csv.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('build emits BOM, skips archived, sorts by name', () {
    final at = DateTime.utc(2026, 1, 1);
    final active = ZarPerson(
      id: 'p2',
      displayName: 'ب',
      phone: '0911',
      note: 'یادداشت',
      createdAt: at,
      updatedAt: at,
      createdBy: 'u1',
    );
    final other = ZarPerson(
      id: 'p1',
      displayName: 'الف, تست',
      createdAt: at,
      updatedAt: at,
      createdBy: 'u1',
    );
    final archived = ZarPerson(
      id: 'pa',
      displayName: 'بایگانی',
      archived: true,
      createdAt: at,
      updatedAt: at,
      createdBy: 'u1',
    );
    final csv = const ZarPeopleListCsv().build(
      people: [active, other, archived],
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('بایگانی'), isFalse);
    expect(csv.contains('"الف, تست"'), isTrue);
    expect(csv.indexOf('الف') < csv.indexOf('ب'), isTrue);
    expect(csv.contains('یادداشت'), isTrue);
  });

  test('empty active people yields placeholder row', () {
    final at = DateTime.utc(2026, 1, 1);
    final csv = const ZarPeopleListCsv().build(
      people: [
        ZarPerson(
          id: 'pa',
          displayName: 'بایگانی',
          archived: true,
          createdAt: at,
          updatedAt: at,
          createdBy: 'u1',
        ),
      ],
    );
    expect(csv.contains('بدون شخص فعال'), isTrue);
  });
}