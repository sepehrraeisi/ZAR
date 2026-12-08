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

  test('ZarPeriod.fromMap tolerates open period without lockedAt', () {
    final period = ZarPeriod.fromMap({
      'id': 'period-p4uat-open',
      'label': 'P4-UAT open',
      'startsAt': '2026-01-01T00:00:00.000Z',
      'endsAt': '2026-12-31T23:59:59.000Z',
      'locked': false,
    });
    expect(period.id, 'period-p4uat-open');
    expect(period.lockedAt, DateTime.utc(2026, 1, 1));
  });
}
