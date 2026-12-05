import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/features/settlements/repository_settlement_action_sheet.dart';

void main() {
  AppRecord settlement(SettlementStatus status) => AppRecord(
    id: 'settlement',
    type: RecordType.settlement,
    operationLabel: 'دریافت',
    personId: 'person',
    amountDisplay: '۱۲٫۵',
    assetLabel: 'گرم طلا',
    // Future due so open status stays «در انتظار» (past dates are عقب‌افتاده).
    date: Jalali.now().addDays(14),
    time: const TimeOfDay(hour: 11, minute: 30),
    status: status,
  );

  Widget settlementSheet(AppRecord record) => MaterialApp(
    home: Scaffold(
      body: RepositorySettlementActionSheet(
        record: record,
        personName: 'رضا محمدی',
        reminderSummary: '۱ ساعت قبل',
        onComplete: () {},
        onEdit: () {},
        onReschedule: () {},
        onEditReminders: () {},
        onSnooze: () {},
        onCancel: () {},
      ),
    ),
  );

  testWidgets('closed settlement detail is read-only', (tester) async {
    await tester.pumpWidget(
      settlementSheet(settlement(SettlementStatus.completed)),
    );

    expect(find.text('انجام شد'), findsOneWidget);
    expect(
      find.text(
        'این تسویه بسته شده و فقط برای مشاهده در سوابق نمایش داده می‌شود.',
      ),
      findsOneWidget,
    );
    expect(find.text('زمان‌بندی'), findsNothing);
    expect(find.text('یادآوری‌ها'), findsNothing);
    expect(find.text('بعداً'), findsNothing);
    expect(find.text('پاک کردن تعهد'), findsNothing);
  });

  testWidgets('open settlement retains lifecycle actions', (tester) async {
    await tester.pumpWidget(settlementSheet(settlement(SettlementStatus.open)));

    expect(find.text('در انتظار'), findsOneWidget);
    expect(find.text('انجام شد'), findsOneWidget);
    expect(find.text('زمان‌بندی'), findsOneWidget);
    expect(find.text('یادآوری‌ها'), findsOneWidget);
    expect(find.text('بعداً'), findsOneWidget);
    expect(find.text('پاک کردن تعهد'), findsOneWidget);
  });

  testWidgets(
    'settlement detail refreshes note without dismiss/reopen',
    (tester) async {
      var live = settlement(SettlementStatus.open).copyWith(note: 'قبل');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  Expanded(
                    child: RepositorySettlementActionSheet(
                      record: live,
                      personName: 'رضا محمدی',
                      reminderSummary: '۱ ساعت قبل',
                      onComplete: () {},
                      onEdit: () {},
                      onReschedule: () {},
                      onEditReminders: () {},
                      onSnooze: () {},
                      onCancel: () {},
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(
                      () => live = live.copyWith(note: 'تست توضیحات'),
                    ),
                    child: const Text('شبیه‌سازی ذخیره'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('قبل'), findsOneWidget);
      expect(find.text('تست توضیحات'), findsNothing);

      await tester.tap(find.text('شبیه‌سازی ذخیره'));
      await tester.pump();

      expect(find.text('قبل'), findsNothing);
      expect(find.text('تست توضیحات'), findsOneWidget);
    },
  );

  testWidgets(
    'deal detail remains status-free and shows transaction metadata',
    (tester) async {
      final deal = AppRecord(
        id: 'deal',
        type: RecordType.deal,
        operationLabel: 'خرید',
        personId: 'person',
        amountDisplay: r'$1,250.25',
        assetLabel: 'ارز',
        currencyCode: 'USD',
        date: Jalali(1405, 6, 7),
        time: const TimeOfDay(hour: 9, minute: 15),
        createdBy: 'actor-1',
        updatedBy: 'actor-2',
        deviceLabel: 'Samsung',
        updatedDeviceLabel: 'moto-e13',
        activityLog: [
          AppDocumentActivity(
            kind: 'create',
            actorUserId: 'actor-1',
            at: DateTime.utc(2026, 11, 30, 10),
            summary: 'ثبت معامله',
            deviceLabel: 'Samsung',
          ),
          AppDocumentActivity(
            kind: 'update',
            actorUserId: 'actor-2',
            at: DateTime.utc(2026, 11, 30, 11),
            summary: 'ویرایش معامله',
            deviceLabel: 'moto-e13',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HistoryDealDetailSheet(
              record: deal,
              personName: 'علی رضایی',
              linkedSettlements: const [],
              onOpenSettlement: (_) {},
              actorEmails: const {
                'actor-1': 'ali@zarplus.cloud',
                'actor-2': 'shahab@zarplus.cloud',
              },
            ),
          ),
        ),
      );

      expect(find.text('خرید'), findsWidgets);
      expect(find.text('علی رضایی'), findsWidgets);
      expect(find.text('در انتظار'), findsNothing);
      expect(find.text('انجام شد'), findsNothing);
      expect(find.text('لغو شد'), findsNothing);
      expect(find.byTooltip('اشتراک‌گذاری'), findsOneWidget);
      expect(find.text('ثبت‌کننده'), findsOneWidget);
      expect(find.text('ali@zarplus.cloud'), findsWidgets);
      expect(find.text('دستگاه ثبت'), findsOneWidget);
      expect(find.text('Samsung'), findsWidgets);
      expect(find.text('آخرین ویرایش‌کننده'), findsOneWidget);
      expect(find.text('shahab@zarplus.cloud'), findsWidgets);
      expect(find.text('دستگاه ویرایش'), findsOneWidget);
      expect(find.text('moto-e13'), findsWidgets);
      expect(find.byKey(const ValueKey('deal-detail-activity')), findsOneWidget);
      expect(find.text('فعالیت'), findsOneWidget);
      expect(find.text('ویرایش معامله'), findsOneWidget);
    },
  );

  test(
    'record share text keeps Deal lifecycle separate from Settlement status',
    () {
      final deal = AppRecord(
        id: 'deal-share',
        type: RecordType.deal,
        operationLabel: 'فروش',
        personId: 'person',
        amountDisplay: '۱۰٬۰۰۰',
        assetLabel: 'ارز',
        currencyCode: 'USD',
        date: Jalali(1405, 6, 7),
        time: const TimeOfDay(hour: 9, minute: 15),
      );

      final text = recordShareText(deal, 'علی رضایی');
      expect(text, contains('جزئیات معامله'));
      expect(text, contains('عملیات: فروش'));
      expect(text, contains('طرف حساب: علی رضایی'));
      expect(text, contains('USD ۱۰٬۰۰۰'));
      expect(text, isNot(contains('در انتظار')));
      expect(text, isNot(contains('انجام شد')));
    },
  );
}
