import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../app_core.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../widgets/zar_amount_display.dart';

class RepositorySettlementActionSheet extends StatelessWidget {
  const RepositorySettlementActionSheet({
    super.key,
    required this.record,
    required this.personName,
    required this.reminderSummary,
    required this.onComplete,
    required this.onEdit,
    required this.onReschedule,
    required this.onEditReminders,
    required this.onSnooze,
    this.onCancel,
    this.onReverse,
    this.onAllocate,
    this.allocationSummary,
    this.cashboxAttribution,
    this.cashboxName,
    this.actorEmails,
  });

  final AppRecord record;
  final String personName;
  final String reminderSummary;
  final VoidCallback onComplete;
  final VoidCallback onEdit;
  final VoidCallback onReschedule;
  final VoidCallback onEditReminders;
  final VoidCallback onSnooze;
  final VoidCallback? onCancel;
  final VoidCallback? onReverse;
  final VoidCallback? onAllocate;
  final String? allocationSummary;
  final String? cashboxAttribution;
  final String? cashboxName;
  final Map<String, String>? actorEmails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOpen = record.status == SettlementStatus.open;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              textDirection: TextDirection.rtl,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        record.operationDisplayLabel,
                        textAlign: TextAlign.right,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        personName,
                        textAlign: TextAlign.right,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                    ],
                  ),
                ),
                RecordShareButton(
                  record: record,
                  personName: personName,
                  cashboxName: cashboxName,
                ),
                const SizedBox(width: 4),
                _StatusPill(record: record),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'دارایی',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  _assetLine(context),
                  if (record.coinLines.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...record.coinLines.map(
                      (line) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${toPersianDigits(line.quantity.toString())} × ${line.name}${line.weightGrams == null ? '' : ' • ${toPersianDigits(line.weightGrams!)} گرم'}${line.fineness == null ? '' : ' • عیار ${toPersianDigits(line.fineness!)}'}',
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  ],
                  const Divider(height: 22),
                  Wrap(
                    alignment: WrapAlignment.start,
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _Meta(
                        icon: CupertinoIcons.calendar,
                        text: formatJalaliDate(record.date),
                      ),
                      _Meta(
                        icon: CupertinoIcons.clock,
                        text: record.timeLabel(),
                        ltr: true,
                      ),
                      _Meta(icon: CupertinoIcons.bell, text: reminderSummary),
                      if (cashboxAttribution != null)
                        _Meta(
                          icon: CupertinoIcons.money_dollar_circle,
                          text: cashboxAttribution!,
                        ),
                      if (record.createdBy != null)
                        _Meta(
                          icon: CupertinoIcons.person,
                          text: zarActorDisplayLabel(
                            record.createdBy,
                            actorEmails,
                          ),
                          ltr: true,
                        ),
                      if ((record.deviceLabel ?? '').trim().isNotEmpty)
                        _Meta(
                          icon: CupertinoIcons.device_phone_portrait,
                          text: record.deviceLabel!.trim(),
                        ),
                      if (record.updatedBy != null)
                        _Meta(
                          icon: CupertinoIcons.pencil,
                          text: zarActorDisplayLabel(
                            record.updatedBy,
                            actorEmails,
                          ),
                          ltr: true,
                        ),
                    ],
                  ),
                  if (record.activityLog.isNotEmpty) ...[
                    const Divider(height: 22),
                    Text('فعالیت', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    for (final event in record.activityLog.reversed) ...[
                      Text(event.summary, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 2),
                      Text(
                        [
                          zarActorDisplayLabel(event.actorUserId, actorEmails),
                          if ((event.deviceLabel ?? '').trim().isNotEmpty)
                            event.deviceLabel!.trim(),
                          formatJalaliDate(Jalali.fromDateTime(event.at.toLocal())),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                  if ((record.note ?? '').trim().isNotEmpty) ...[
                    const Divider(height: 22),
                    Text('یادداشت', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(record.note!, style: theme.textTheme.bodyLarge),
                  ],
                ],
              ),
            ),
            if (allocationSummary != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(allocationSummary!),
              ),
            if (onAllocate != null)
              OutlinedButton(
                onPressed: onAllocate,
                child: const Text('انتخاب / ویرایش مقصد تسویه'),
              ),
            if (isOpen) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onComplete,
                icon: const Icon(CupertinoIcons.check_mark_circled, size: 19),
                label: const Text('انجام شد'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (record.coinLines.isEmpty) ...[
                    Expanded(
                      child: _secondary(
                        context,
                        'ویرایش',
                        CupertinoIcons.pencil,
                        onEdit,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: _secondary(
                      context,
                      'زمان‌بندی',
                      CupertinoIcons.calendar,
                      onReschedule,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _secondary(
                      context,
                      'یادآوری‌ها',
                      CupertinoIcons.bell,
                      onEditReminders,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _secondary(
                      context,
                      'بعداً',
                      CupertinoIcons.moon_zzz,
                      onSnooze,
                    ),
                  ),
                ],
              ),
              if (onCancel != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onCancel,
                  icon: Icon(
                    CupertinoIcons.xmark_circle,
                    size: 18,
                    color: theme.colorScheme.error,
                  ),
                  label: Text(
                    'پاک کردن تعهد',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ],
            ] else ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.dividerColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'این تسویه بسته شده و فقط برای مشاهده در سوابق نمایش داده می‌شود.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (onReverse != null) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: onReverse,
                  icon: Icon(
                    CupertinoIcons.arrow_uturn_left_circle,
                    size: 18,
                    color: theme.colorScheme.error,
                  ),
                  label: Text(
                    'پاک کردن / برگشت',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _assetLine(BuildContext context) {
    final theme = Theme.of(context);
    if (record.coinLines.isNotEmpty) {
      final total = record.coinLines.fold<int>(
        0,
        (sum, line) => sum + line.quantity,
      );
      return ZarAmountDisplay(
        amount: toPersianDigits(total.toString()),
        unit: 'عدد سکه',
        amountStyle: theme.textTheme.titleMedium,
        unitStyle: theme.textTheme.bodyMedium,
      );
    }
    final numeric =
        RegExp(
          r'[-+]?[0-9۰-۹٬,٫.]+',
        ).firstMatch(record.amountDisplay)?.group(0) ??
        toPersianNumberText(record.amountDisplay);
    final amount = toPersianNumberText(numeric);
    final negative = amount.startsWith('-');
    final unit = record.currencyCode != null
        ? zarCurrencyCodeLabel(record.currencyCode)
        : (record.assetLabel == 'وجه نقد'
              ? 'تومان'
              : record.assetLabel == 'سکه'
              ? 'عدد'
              : record.assetLabel);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZarAmountDisplay(
          amount: negative ? amount.substring(1) : amount,
          unit: unit,
          negative: negative,
          contentAlignment: Alignment.centerRight,
          amountStyle: theme.textTheme.titleMedium?.copyWith(
            fontFamily: 'Vazirmatn',
            fontWeight: FontWeight.w700,
          ),
          unitStyle: theme.textTheme.bodyLarge?.copyWith(
            fontFamily: 'Vazirmatn',
            fontWeight: FontWeight.w600,
          ),
        ),
        if (record.goldFineness != null) ...[
          const SizedBox(height: 4),
          Text(
            'عیار ${toPersianDigits(record.goldFineness!)}',
            textAlign: TextAlign.right,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ],
    );
  }

  Widget _secondary(
    BuildContext context,
    String text,
    IconData icon,
    VoidCallback onTap,
  ) => OutlinedButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 17),
    label: Text(text, overflow: TextOverflow.ellipsis),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.record});
  final AppRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overdue = record.isOpenOverdue();
    final color = switch (record.status) {
      SettlementStatus.open =>
        overdue ? theme.colorScheme.error : theme.colorScheme.primary,
      SettlementStatus.completed => const Color(0xFF2F7D4C),
      SettlementStatus.cancelled => theme.colorScheme.error,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        record.statusLabel(),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.ltr = false});
  final IconData icon;
  final String text;
  final bool ltr;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 15,
        color: Theme.of(context).textTheme.bodyMedium?.color,
      ),
      const SizedBox(width: 5),
      Directionality(
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}
