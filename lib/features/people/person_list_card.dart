import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../app_core.dart';
import '../../application/customer_operational_balance_projector.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_domain_models.dart';
import '../theme/zar_theme.dart';

enum PersonListStatus { settled, receivable, payable, mixed }

/// Compact person row for the people list — identity, multi-currency balances,
/// deal stats and last activity. Presentation only; amounts stay exact strings.
class PersonListCard extends StatelessWidget {
  const PersonListCard({
    super.key,
    required this.person,
    required this.dealCount,
    required this.openCount,
    required this.onTap,
    this.balance,
    this.lastActivity,
    this.subtitle,
  });

  final AppPerson person;
  final ZarCustomerOperationalBalance? balance;
  final int dealCount;
  final int openCount;
  final AppRecord? lastActivity;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final semantic = context.zarSemantic;
    final lines = _currencyLines(balance);
    final status = _statusFor(lines, balance);
    final borderColor = isDark
        ? const Color(0xFF30343B)
        : const Color(0xFFE5E7EB);
    final cardColor = isDark ? const Color(0xFF1C1F26) : theme.cardColor;
    final statsBg = isDark
        ? const Color(0xFF252932)
        : const Color(0xFFF8F9FB);
    final dividerColor = isDark
        ? const Color(0xFF30343B)
        : const Color(0xFFF0F1F3);

    return Material(
      color: cardColor,
      elevation: 0,
      shadowColor: Colors.black.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                person: person,
                subtitle: subtitle,
                status: status,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, thickness: 1, color: dividerColor),
              ),
              _BalanceSection(
                status: status,
                lines: lines,
                semantic: semantic,
              ),
              const SizedBox(height: 12),
              _TransactionStats(
                dealCount: dealCount,
                openCount: openCount,
                background: statsBg,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Divider(height: 1, thickness: 1, color: dividerColor),
              ),
              const SizedBox(height: 10),
              _LastActivityRow(lastActivity: lastActivity),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.person,
    required this.status,
    this.subtitle,
  });

  final AppPerson person;
  final PersonListStatus status;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phone = (person.phone ?? '').trim();
    final initial = person.name.trim().isEmpty
        ? 'ـ'
        : String.fromCharCode(person.name.trim().runes.first);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: theme.brightness == Brightness.dark
              ? const Color(0xFF252932)
              : const Color(0xFFF1F3F5),
          child: Text(
            initial,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                person.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                _LtrPhone(text: subtitle!, color: muted),
              ] else if (phone.isNotEmpty) ...[
                const SizedBox(height: 4),
                _LtrPhone(
                  text: formatPersonPhoneDisplay(phone),
                  color: muted,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        _StatusBadge(status: status),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final PersonListStatus status;

  @override
  Widget build(BuildContext context) {
    final semantic = context.zarSemantic;
    final theme = Theme.of(context);
    // Market gold-shop colloquial (okane / صنف): positive person balance =
    // بدهکار (طلب شما); negative = طلبکار (بدهی شما). Amount lines still say
    // طلب/بدهی for "our claim / our debt".
    final (label, fg, bg) = switch (status) {
      PersonListStatus.payable => (
        'طلبکار',
        semantic.negative,
        semantic.negativeContainer,
      ),
      PersonListStatus.receivable => (
        'بدهکار',
        semantic.positive,
        semantic.positiveContainer,
      ),
      PersonListStatus.mixed => (
        'مانده ترکیبی',
        const Color(0xFFB45309),
        const Color(0xFFFEF3C7),
      ),
      PersonListStatus.settled => (
        'تسویه‌شده',
        theme.colorScheme.onSurfaceVariant,
        theme.colorScheme.surfaceContainerHighest,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _BalanceSection extends StatelessWidget {
  const _BalanceSection({
    required this.status,
    required this.lines,
    required this.semantic,
  });

  final PersonListStatus status;
  final List<_CurrencyLine> lines;
  final ZarSemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = switch (status) {
      PersonListStatus.payable => 'مانده بدهی',
      PersonListStatus.receivable => 'مانده طلب',
      PersonListStatus.mixed => 'مانده حساب',
      PersonListStatus.settled => 'حساب تسویه‌شده',
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (status == PersonListStatus.settled) ...[
                const SizedBox(height: 4),
                Text(
                  'بدون مانده',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ] else ...[
                for (var i = 0; i < lines.length; i++) ...[
                  SizedBox(height: i == 0 ? 4 : 4),
                  _CurrencyBalance(
                    line: lines[i],
                    emphasize: i == 0,
                    semantic: semantic,
                    showSideLabel: status == PersonListStatus.mixed,
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(
          CupertinoIcons.chevron_left,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
      ],
    );
  }
}

class _CurrencyBalance extends StatelessWidget {
  const _CurrencyBalance({
    required this.line,
    required this.emphasize,
    required this.semantic,
    required this.showSideLabel,
  });

  final _CurrencyLine line;
  final bool emphasize;
  final ZarSemanticColors semantic;
  final bool showSideLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = line.isReceivable ? semantic.positive : semantic.negative;
    final amountStyle = emphasize
        ? theme.textTheme.headlineSmall?.copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            height: 1.4,
            color: color,
          )
        : theme.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            height: 1.35,
            color: color,
          );
    final unitStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: emphasize ? 13 : 12,
      fontWeight: FontWeight.w500,
      color: color,
    );
    final side = line.isReceivable ? 'طلب' : 'بدهی';

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: line.amount, style: amountStyle),
          TextSpan(text: ' ${line.unit}', style: unitStyle),
          if (showSideLabel)
            TextSpan(
              text: ' — $side',
              style: theme.textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _TransactionStats extends StatelessWidget {
  const _TransactionStats({
    required this.dealCount,
    required this.openCount,
    required this.background,
  });

  final int dealCount;
  final int openCount;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: _StatBox(
            background: background,
            value: toPersianDigits(dealCount.toString()),
            label: 'کل معاملات',
            valueColor: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatBox(
            background: background,
            value: toPersianDigits(openCount.toString()),
            label: 'معامله باز',
            valueColor: openCount > 0
                ? const Color(0xFFB7791F)
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.background,
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final Color background;
  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _LastActivityRow extends StatelessWidget {
  const _LastActivityRow({required this.lastActivity});

  final AppRecord? lastActivity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final when = lastActivity == null
        ? 'بدون فعالیت'
        : _formatLastActivity(lastActivity!);
    return Row(
      children: [
        Icon(CupertinoIcons.clock, size: 14, color: muted),
        const SizedBox(width: 6),
        Text(
          'آخرین فعالیت',
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 11,
            color: muted,
          ),
        ),
        const Spacer(),
        Text(
          when,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 11,
            color: muted,
          ),
        ),
      ],
    );
  }

  String _formatLastActivity(AppRecord record) {
    final now = DateTime.now();
    final today = Jalali.fromDateTime(now);
    final time = record.time == null ? '' : '، ${record.timeLabel()}';
    if (isSameJalali(record.date, today)) {
      return 'امروز$time';
    }
    return '${toPersianDigits(record.date.day.toString())} ${monthName(record.date.month)}$time';
  }
}

class _LtrPhone extends StatelessWidget {
  const _LtrPhone({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          text,
          textAlign: TextAlign.left,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _CurrencyLine {
  const _CurrencyLine({
    required this.amount,
    required this.unit,
    required this.isReceivable,
  });

  final String amount;
  final String unit;
  final bool isReceivable;
}

PersonListStatus _statusFor(
  List<_CurrencyLine> lines,
  ZarCustomerOperationalBalance? balance,
) {
  if (lines.isEmpty) return PersonListStatus.settled;
  final hasRecv = lines.any((line) => line.isReceivable);
  final hasPay = lines.any((line) => !line.isReceivable);
  if (hasRecv && hasPay) return PersonListStatus.mixed;
  if (hasRecv) return PersonListStatus.receivable;
  if (hasPay) return PersonListStatus.payable;
  // Fallback to toman net if buckets were empty but obligations exist.
  if (balance == null) return PersonListStatus.settled;
  final net = balance.receivableToman - balance.payableToman;
  if (net > BigInt.zero) return PersonListStatus.receivable;
  if (net < BigInt.zero) return PersonListStatus.payable;
  return PersonListStatus.settled;
}

List<_CurrencyLine> _currencyLines(ZarCustomerOperationalBalance? balance) {
  if (balance == null) return const [];
  final lines = <_CurrencyLine>[];

  void addBucket(ZarCustomerBalanceAssetBucket bucket, {required bool recv}) {
    final amount = _formatExactAmount(bucket);
    final unit = _unitFor(bucket);
    if (amount == '۰' || amount == '0') return;
    lines.add(_CurrencyLine(amount: amount, unit: unit, isReceivable: recv));
  }

  // Toman first (payable then receivable so debt/credit read naturally), then FX.
  final payToman = balance.payableToman;
  final recvToman = balance.receivableToman;
  if (payToman > BigInt.zero) {
    lines.add(
      _CurrencyLine(
        amount: _groupPersian(payToman.toString()),
        unit: 'تومان',
        isReceivable: false,
      ),
    );
  }
  if (recvToman > BigInt.zero) {
    lines.add(
      _CurrencyLine(
        amount: _groupPersian(recvToman.toString()),
        unit: 'تومان',
        isReceivable: true,
      ),
    );
  }

  for (final bucket in balance.payableAssetBuckets) {
    if (bucket.isToman) continue;
    addBucket(bucket, recv: false);
  }
  for (final bucket in balance.receivableAssetBuckets) {
    if (bucket.isToman) continue;
    addBucket(bucket, recv: true);
  }
  return lines;
}

String _formatExactAmount(ZarCustomerBalanceAssetBucket bucket) {
  final parts = bucket.amount.split('.');
  final whole = _groupPersian(parts.first);
  if (parts.length == 1) return whole;
  final frac = parts.sublist(1).join();
  if (frac.replaceAll('0', '').isEmpty) return whole;
  return '$whole٫${toPersianDigits(frac)}';
}

String _groupPersian(String digits) {
  final latin = phoneToEnglishDigits(digits).replaceAll(RegExp(r'[^0-9]'), '');
  if (latin.isEmpty) return '۰';
  final buffer = StringBuffer();
  final first = latin.length % 3;
  var index = 0;
  if (first != 0) {
    buffer.write(latin.substring(0, first));
    index = first;
  }
  while (index < latin.length) {
    if (buffer.isNotEmpty) buffer.write('٬');
    buffer.write(latin.substring(index, index + 3));
    index += 3;
  }
  return toPersianDigits(buffer.toString());
}

String _unitFor(ZarCustomerBalanceAssetBucket bucket) {
  return switch (bucket.assetType) {
    ZarAssetType.currency => zarCurrencyCodeLabel(bucket.currencyCode).isEmpty
        ? 'ارز'
        : zarCurrencyCodeLabel(bucket.currencyCode),
    ZarAssetType.gold => 'گرم طلا',
    ZarAssetType.manufacturedGold => 'گرم طلای ساخته‌شده',
    ZarAssetType.silver => 'گرم نقره',
    ZarAssetType.coin => bucket.displayName ?? 'سکه',
    ZarAssetType.jewelry => 'قطعه',
  };
}

/// Shared phone display helper used by the people list screen.
String formatPersonPhoneDisplay(String raw) {
  final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (trimmed.isEmpty) return trimmed;
  return toPersianDigits(trimmed);
}
