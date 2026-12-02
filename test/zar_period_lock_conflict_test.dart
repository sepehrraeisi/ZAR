import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/zar_period.dart';

void main() {
  test('period_locked conflict needs reload and Persian message', () {
    final error = ZarCloudWriteConflictException.periodLocked(
      collection: 'zar_deals',
      recordId: 'deal-1',
    );
    expect(error.code, 'period_locked');
    expect(error.needsReload, isTrue);
    expect(error.message, contains('قفل'));
  });

  test('ZarPeriod covers inclusive range', () {
    final period = ZarPeriod(
      id: 'p1',
      label: 'آبان',
      startsAt: DateTime.utc(2026, 11, 1),
      endsAt: DateTime.utc(2026, 11, 30, 23, 59, 59),
      lockedAt: DateTime.utc(2026, 12, 1),
      lockedBy: 'owner',
    );
    expect(period.covers(DateTime.utc(2026, 11, 15)), isTrue);
    expect(period.covers(DateTime.utc(2026, 12, 1)), isFalse);
    final map = period.toMap();
    expect(ZarPeriod.fromMap(map).label, 'آبان');
  });
}
