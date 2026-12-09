import 'package:shamsi_date/shamsi_date.dart';

/// Shared Shamsi-aware report window helper (today / week / month / custom).
class ZarReportPeriod {
  const ZarReportPeriod({
    required this.fromInclusive,
    required this.toInclusive,
    required this.label,
  });

  final DateTime fromInclusive;
  final DateTime toInclusive;
  final String label;

  bool contains(DateTime at) {
    final t = at.toUtc();
    return !t.isBefore(fromInclusive.toUtc()) && !t.isAfter(toInclusive.toUtc());
  }

  static ZarReportPeriod custom({
    required DateTime fromInclusive,
    required DateTime toInclusive,
    String label = 'بازه سفارشی',
  }) {
    if (toInclusive.isBefore(fromInclusive)) {
      throw ArgumentError('report period end before start');
    }
    return ZarReportPeriod(
      fromInclusive: fromInclusive.toUtc(),
      toInclusive: toInclusive.toUtc(),
      label: label,
    );
  }

  static ZarReportPeriod today({DateTime? now}) {
    final n = Jalali.fromDateTime((now ?? DateTime.now()).toLocal());
    return _jalaliDay(n, 'امروز');
  }

  static ZarReportPeriod yesterday({DateTime? now}) {
    final n = Jalali.fromDateTime((now ?? DateTime.now()).toLocal());
    return _jalaliDay(n.addDays(-1), 'دیروز');
  }

  static ZarReportPeriod thisWeek({DateTime? now}) {
    final n = Jalali.fromDateTime((now ?? DateTime.now()).toLocal());
    // Shamsi week: Saturday=1 … Friday=7 in Persian calendars often;
    // shamsi_date weekDay: Saturday=1.
    final start = n.addDays(-(n.weekDay - 1));
    final end = start.addDays(6);
    return ZarReportPeriod(
      fromInclusive: _startOfJalaliDay(start),
      toInclusive: _endOfJalaliDay(end),
      label: 'این هفته',
    );
  }

  static ZarReportPeriod thisJalaliMonth({DateTime? now}) {
    final n = Jalali.fromDateTime((now ?? DateTime.now()).toLocal());
    final start = Jalali(n.year, n.month, 1);
    final end = start.addMonths(1).addDays(-1);
    return ZarReportPeriod(
      fromInclusive: _startOfJalaliDay(start),
      toInclusive: _endOfJalaliDay(end),
      label: 'این ماه',
    );
  }

  static ZarReportPeriod thisJalaliQuarter({DateTime? now}) {
    final n = Jalali.fromDateTime((now ?? DateTime.now()).toLocal());
    final qStartMonth = ((n.month - 1) ~/ 3) * 3 + 1;
    final start = Jalali(n.year, qStartMonth, 1);
    final end = start.addMonths(3).addDays(-1);
    return ZarReportPeriod(
      fromInclusive: _startOfJalaliDay(start),
      toInclusive: _endOfJalaliDay(end),
      label: 'این فصل',
    );
  }

  static ZarReportPeriod thisFiscalYear({DateTime? now}) {
    final n = Jalali.fromDateTime((now ?? DateTime.now()).toLocal());
    final start = Jalali(n.year, 1, 1);
    // Esfand length varies — derive last day via next Farvardin − 1.
    final yearEnd = Jalali(n.year + 1, 1, 1).addDays(-1);
    return ZarReportPeriod(
      fromInclusive: _startOfJalaliDay(start),
      toInclusive: _endOfJalaliDay(yearEnd),
      label: 'سال مالی جاری',
    );
  }

  static ZarReportPeriod _jalaliDay(Jalali day, String label) => ZarReportPeriod(
        fromInclusive: _startOfJalaliDay(day),
        toInclusive: _endOfJalaliDay(day),
        label: label,
      );

  static DateTime _startOfJalaliDay(Jalali d) =>
      d.toDateTime().toLocal().copyWith(
            hour: 0,
            minute: 0,
            second: 0,
            millisecond: 0,
            microsecond: 0,
          ).toUtc();

  static DateTime _endOfJalaliDay(Jalali d) =>
      d.toDateTime().toLocal().copyWith(
            hour: 23,
            minute: 59,
            second: 59,
            millisecond: 999,
            microsecond: 0,
          ).toUtc();
}
