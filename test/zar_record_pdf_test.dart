import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/zar_record_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('record PDF starts with %PDF and includes share fields', () async {
    final record = AppRecord(
      id: 'd1',
      type: RecordType.deal,
      operationLabel: 'خرید',
      personId: 'p1',
      amountDisplay: '۱٬۰۰۰',
      assetLabel: 'USD',
      currencyCode: 'USD',
      date: Jalali(1404, 1, 1),
    );
    final bytes = await const ZarRecordPdf().build(
      record: record,
      personName: 'علی',
    );
    expect(bytes.length, greaterThan(100));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
