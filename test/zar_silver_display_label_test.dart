import 'package:flutter_app/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';

void main() {
  test('recordAssetSummary labels silver separately from gold', () {
    final silver = AppRecord(
      id: 's1',
      type: RecordType.deal,
      operationLabel: 'خرید',
      personId: 'p1',
      amountDisplay: '۱۰',
      assetLabel: 'گرم نقره',
      date: Jalali(1404, 9, 9),
      goldFineness: '925',
      goldInputUnit: 'gram',
    );
    final summary = recordAssetSummary(silver);
    expect(summary.contains('نقره'), isTrue);
    expect(summary.contains('طلا'), isFalse);
  });
}
