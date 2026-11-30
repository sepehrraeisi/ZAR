import 'package:flutter_app/application/customer_operational_balance_projector.dart';
import 'package:flutter_app/application/zar_people_balance_csv.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('encodeCell quotes commas and doubles quotes', () {
    expect(ZarPeopleBalanceCsv.encodeCell('a,b'), '"a,b"');
    expect(ZarPeopleBalanceCsv.encodeCell('say "hi"'), '"say ""hi"""');
    expect(ZarPeopleBalanceCsv.encodeCell('plain'), 'plain');
  });

  test('build emits BOM and one row per asset bucket', () {
    final at = DateTime.utc(2026, 1, 1);
    final person = ZarPerson(
      id: 'p1',
      displayName: 'علی, تست',
      phone: '0912',
      createdAt: at,
      updatedAt: at,
      createdBy: 'u1',
    );
    final csv = const ZarPeopleBalanceCsv().build(
      people: [person],
      balanceOf: (_) => ZarCustomerOperationalBalance(
        const [],
        projectedAssetBuckets: true,
        receivableAssetBuckets: [
          ZarCustomerBalanceAssetBucket(
            direction: ZarSettlementDirection.receive,
            assetType: ZarAssetType.currency,
            amount: '1000',
            currencyCode: 'TOMAN',
          ),
        ],
      ),
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('"علی, تست"'), isTrue);
    expect(csv.contains('طلب از مشتری'), isTrue);
    expect(csv.contains('currency:TOMAN'), isTrue);
  });
}
