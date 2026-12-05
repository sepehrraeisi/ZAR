import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/customer_operational_balance_projector.dart';
import 'package:flutter_app/features/people/operational_people_screen.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/domain/zar_payment_allocation.dart';

Widget _host(Widget child) => MaterialApp(
  locale: const Locale('fa', 'IR'),
  home: Directionality(textDirection: TextDirection.rtl, child: child),
);

void main() {
  testWidgets(
    'people cards surface compact identity, hero balance and last activity',
    (tester) async {
      final person = AppPerson(id: 'p1', name: 'مهیار', phone: '09121234567');
      final record = AppRecord(
        id: 'd1',
        type: RecordType.deal,
        operationLabel: 'خرید',
        personId: person.id,
        amountDisplay: '۱۰٬۰۰۰',
        assetLabel: 'ارز',
        date: Jalali(1405, 6, 18),
        time: const TimeOfDay(hour: 16, minute: 13),
      );

      await tester.pumpWidget(
        _host(
          OperationalPeopleScreen(
            people: [person],
            records: [record],
            archivedCount: 0,
            onAddPerson: () {},
            onOpenPerson: (_) {},
            onOpenArchive: () {},
            balanceFor: (_) => ZarCustomerOperationalBalance(
              [
                ZarCustomerTomanObligation(
                  targetType: ZarPaymentAllocationTarget.deal,
                  targetId: record.id,
                  direction: ZarSettlementDirection.deliver,
                  originalToman: BigInt.from(500000000),
                  allocatedToman: BigInt.zero,
                ),
              ],
              payableAssetBuckets: const [
                ZarCustomerBalanceAssetBucket(
                  direction: ZarSettlementDirection.deliver,
                  assetType: ZarAssetType.currency,
                  currencyCode: 'USD',
                  amount: '10000',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مهیار'), findsOneWidget);
      expect(find.text('۰۹۱۲۱۲۳۴۵۶۷'), findsOneWidget);
      expect(find.text('طلبکار'), findsWidgets);
      expect(find.text('مانده بدهی'), findsOneWidget);
      expect(find.textContaining('۵۰۰٬۰۰۰٬۰۰۰'), findsOneWidget);
      expect(find.textContaining('۱۰٬۰۰۰'), findsOneWidget);
      expect(find.text('کل معاملات'), findsOneWidget);
      expect(find.text('معامله باز'), findsOneWidget);
      expect(find.textContaining('آخرین فعالیت'), findsWidgets);
      expect(find.text('به او باید بدهم'), findsNothing);
      expect(find.byKey(const ValueKey('people-filter-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('people-sort-button')), findsOneWidget);
    },
  );

  testWidgets('settled people render without empty balance clutter', (
    tester,
  ) async {
    final person = AppPerson(id: 'p1', name: 'آرام');
    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: [person],
          records: const [],
          archivedCount: 0,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
          balanceFor: (_) => ZarCustomerOperationalBalance(const []),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('آرام'), findsOneWidget);
    expect(find.text('تسویه‌شده'), findsWidgets);
    expect(find.text('حساب تسویه‌شده'), findsOneWidget);
    expect(find.text('بدون فعالیت'), findsOneWidget);
  });

  testWidgets('people preview uses the canonical net position', (tester) async {
    final person = AppPerson(id: 'p1', name: 'مهیار');
    final at = DateTime.utc(2026, 9, 11, 12);
    ZarSettlement settlement(
      String id,
      ZarSettlementDirection direction,
      int amount,
    ) => ZarSettlement(
      id: id,
      businessId: 'business',
      personId: person.id,
      direction: direction,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'TOMAN', minorUnits: amount, minorUnitScale: 0),
      ),
      scheduledAt: at,
      hasTime: true,
      status: ZarSettlementStatus.completed,
      completedAt: at,
      createdBy: 'user',
      createdAt: at,
      updatedAt: at,
    );
    final domainSettlements = [
      settlement('receive', ZarSettlementDirection.receive, 700000000),
      settlement('deliver', ZarSettlementDirection.deliver, 350000000),
    ];
    final balance = const ZarCustomerOperationalBalanceProjector().project(
      personId: person.id,
      deals: const [],
      settlements: domainSettlements,
      allocations: const <ZarPaymentAllocation>[],
    );
    final records = domainSettlements
        .map(
          (item) => AppRecord(
            id: item.id,
            type: RecordType.settlement,
            operationLabel: item.direction == ZarSettlementDirection.receive
                ? 'دریافت'
                : 'تحویل',
            personId: person.id,
            amountDisplay: item.amount is ZarCurrencyAssetAmount
                ? (item.amount as ZarCurrencyAssetAmount).value.minorUnits
                      .toString()
                : '',
            assetLabel: 'وجه نقد',
            currencyCode: 'TOMAN',
            date: Jalali(1405, 6, 11),
            time: const TimeOfDay(hour: 12, minute: 0),
          ),
        )
        .toList(growable: false);

    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: [person],
          records: records,
          archivedCount: 0,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
          balanceFor: (_) => balance,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect((balance.receivableToman - balance.payableToman).abs(), BigInt.from(350000000));
    expect(find.textContaining('۳۵۰٬۰۰۰٬۰۰۰'), findsOneWidget);
    expect(find.textContaining('طلبکار'), findsWidgets);
  });

  testWidgets('asset filter lives inside the filter sheet', (tester) async {
    final people = [
      AppPerson(id: 'recv', name: 'طلبکار'),
      AppPerson(id: 'pay', name: 'بدهکار'),
      AppPerson(id: 'asset', name: 'ارزی'),
      AppPerson(id: 'settled', name: 'تسویه'),
    ];
    ZarCustomerOperationalBalance balanceFor(String id) {
      switch (id) {
        case 'recv':
          return ZarCustomerOperationalBalance(
            [
              ZarCustomerTomanObligation(
                targetType: ZarPaymentAllocationTarget.deal,
                targetId: 'd1',
                direction: ZarSettlementDirection.receive,
                originalToman: BigInt.from(1000000),
                allocatedToman: BigInt.zero,
              ),
            ],
          );
        case 'pay':
          return ZarCustomerOperationalBalance(
            [
              ZarCustomerTomanObligation(
                targetType: ZarPaymentAllocationTarget.deal,
                targetId: 'd2',
                direction: ZarSettlementDirection.deliver,
                originalToman: BigInt.from(2000000),
                allocatedToman: BigInt.zero,
              ),
            ],
          );
        case 'asset':
          return ZarCustomerOperationalBalance(
            const [],
            receivableAssetBuckets: const [
              ZarCustomerBalanceAssetBucket(
                direction: ZarSettlementDirection.receive,
                assetType: ZarAssetType.currency,
                currencyCode: 'USD',
                amount: '1000',
              ),
            ],
          );
        default:
          return ZarCustomerOperationalBalance(const []);
      }
    }

    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: people,
          records: const [],
          archivedCount: 0,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
          balanceFor: balanceFor,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('people-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('همه ۴'), findsOneWidget);
    expect(find.text('بدهکاران ۲'), findsOneWidget);
    expect(find.text('طلبکاران ۱'), findsOneWidget);
    expect(find.text('ارزی/طلایی ۱'), findsOneWidget);
    expect(find.text('تسویه‌شده ۱'), findsOneWidget);

    await tester.tap(find.text('ارزی/طلایی ۱'));
    await tester.pumpAndSettle();
    expect(find.text('ارزی'), findsOneWidget);
    expect(find.text('بدهکار'), findsWidgets);
  });

  testWidgets('receivable sort keeps settled and empty people at the bottom', (
    tester,
  ) async {
    final people = [
      AppPerson(id: 'settled', name: 'آرام'),
      AppPerson(id: 'empty', name: 'بی‌سند'),
      AppPerson(id: 'recv-small', name: 'کم‌طلب'),
      AppPerson(id: 'recv-big', name: 'پرطلب'),
      AppPerson(id: 'pay', name: 'بدهکار'),
    ];
    ZarCustomerOperationalBalance balanceFor(String id) {
      switch (id) {
        case 'recv-big':
          return ZarCustomerOperationalBalance([
            ZarCustomerTomanObligation(
              targetType: ZarPaymentAllocationTarget.deal,
              targetId: 'd1',
              direction: ZarSettlementDirection.receive,
              originalToman: BigInt.from(900000000),
              allocatedToman: BigInt.zero,
            ),
          ]);
        case 'recv-small':
          return ZarCustomerOperationalBalance([
            ZarCustomerTomanObligation(
              targetType: ZarPaymentAllocationTarget.deal,
              targetId: 'd2',
              direction: ZarSettlementDirection.receive,
              originalToman: BigInt.from(100000000),
              allocatedToman: BigInt.zero,
            ),
          ]);
        case 'pay':
          return ZarCustomerOperationalBalance([
            ZarCustomerTomanObligation(
              targetType: ZarPaymentAllocationTarget.deal,
              targetId: 'd3',
              direction: ZarSettlementDirection.deliver,
              originalToman: BigInt.from(500000000),
              allocatedToman: BigInt.zero,
            ),
          ]);
        case 'settled':
          return ZarCustomerOperationalBalance(const []);
        default:
          return ZarCustomerOperationalBalance(const []);
      }
    }

    final view = tester.view;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);
    view.physicalSize = const Size(480, 3200);
    view.devicePixelRatio = 1;

    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: people,
          records: const [],
          archivedCount: 0,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
          balanceFor: balanceFor,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('people-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بیشترین طلب'));
    await tester.pumpAndSettle();

    double topOf(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('person-card-$id'))).dy;

    expect(topOf('recv-big'), lessThan(topOf('recv-small')));
    expect(topOf('recv-small'), lessThan(topOf('pay')));
    expect(topOf('pay'), lessThan(topOf('settled')));
    expect(topOf('settled'), lessThan(topOf('empty')));
  });

  testWidgets('spaced contact phones keep a stable LTR digit run', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: [
            AppPerson(
              id: 'p1',
              name: 'روزبه',
              phone: '+98 936 630 5843',
            ),
          ],
          records: const [],
          archivedCount: 0,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+۹۸ ۹۳۶ ۶۳۰ ۵۸۴۳'), findsOneWidget);
    expect(find.text('بیشتر'), findsNothing);
  });

  testWidgets('duplicate names show a disambiguator', (tester) async {
    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: [
            AppPerson(id: 'a1', name: 'SoakPeer', phone: '09120000001'),
            AppPerson(id: 'a2', name: 'SoakPeer', phone: '09120000002'),
          ],
          records: const [],
          archivedCount: 0,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('۰۹۱۲۰۰۰۰۰۰۱'), findsOneWidget);
    expect(find.text('۰۹۱۲۰۰۰۰۰۰۲'), findsOneWidget);
  });

  testWidgets('empty search shows a dedicated empty state', (tester) async {
    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: [AppPerson(id: 'p1', name: 'مینا')],
          records: const [],
          archivedCount: 0,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'چیزی‌که‌نیست');
    await tester.pumpAndSettle();
    expect(find.text('نتیجه‌ای پیدا نشد'), findsOneWidget);
    expect(find.text('پاک کردن جستجو و فیلتر'), findsOneWidget);
  });

  testWidgets('loading state shows skeleton placeholders', (tester) async {
    await tester.pumpWidget(
      _host(
        OperationalPeopleScreen(
          people: const [],
          records: const [],
          archivedCount: 0,
          isLoading: true,
          onAddPerson: () {},
          onOpenPerson: (_) {},
          onOpenArchive: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('شخصی پیدا نشد.'), findsNothing);
    expect(find.byType(Container), findsWidgets);
  });
}
