import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../app_core.dart' show formatJalaliDate, toPersianDigits, toPersianNumberText;
import '../../application/zar_cash_projector.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_domain_models.dart';
import '../../widgets/zar_amount_display.dart';
import '../theme/zar_theme.dart';

/// Compact open-settlement card for the cashbox future-obligations tab.
class CashboxObligationCard extends StatelessWidget {
  const CashboxObligationCard({
    super.key,
    required this.settlement,
    required this.personName,
    required this.overdue,
    required this.onTap,
  });

  final ZarSettlement settlement;
  final String personName;
  final bool overdue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.zarSemantic;
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = overdue
        ? theme.colorScheme.error.withValues(alpha: 0.28)
        : (isDark ? const Color(0xFF30343B) : const Color(0xFFE5E7EB));
    final cardColor = isDark ? const Color(0xFF1C1F26) : theme.cardColor;
    final receive = settlement.direction == ZarSettlementDirection.receive;
    // Match operationDisplayLabel / pending screens: deliver money = پرداخت.
    final directionLabel = receive ? 'دریافت' : 'پرداخت';
    final directionColor = receive ? semantic.positive : semantic.negative;
    final assets = cashSplitAssets(settlement.amount).toList(growable: false);
    final amountStyle = theme.textTheme.bodyLarge?.copyWith(
      fontWeight: FontWeight.w600,
    );

    return Material(
      color: cardColor,
      elevation: 0,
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
              Row(
                textDirection: TextDirection.rtl,
                children: [
                  Expanded(
                    child: Text(
                      directionLabel,
                      textAlign: TextAlign.right,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: directionColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ObligationStatusPill(overdue: overdue),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                personName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              // Ambient RTL Row: amounts stay on the start (right); chevron
              // is last so it lands on the physical left and keeps pointing
              // left without forcing an LTR subtree on the labels.
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < assets.length; i++) ...[
                          if (i > 0) const SizedBox(height: 4),
                          _ObligationAssetLine(
                            asset: assets[i],
                            amountStyle: amountStyle,
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          _dueLabel(settlement),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    CupertinoIcons.chevron_left,
                    size: 20,
                    textDirection: TextDirection.ltr,
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.7),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CashboxObligationSummary extends StatelessWidget {
  const CashboxObligationSummary({
    super.key,
    required this.total,
    required this.overdue,
  });

  final int total;
  final int overdue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      '${toPersianDigits(total.toString())} مورد · '
      '${toPersianDigits(overdue.toString())} عقب‌افتاده',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class CashboxObligationEmptyState extends StatelessWidget {
  const CashboxObligationEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 48, 28, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_available_outlined,
              size: 34,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              'تعهد بازی برای آینده ثبت نشده.',
              key: const ValueKey('cashbox-obligation-empty'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'این تعهدها تا زمان انجام، ماندهٔ واقعی صندوق را تغییر نمی‌دهند.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ObligationAssetLine extends StatelessWidget {
  const _ObligationAssetLine({
    required this.asset,
    required this.amountStyle,
  });

  final ZarAssetAmount asset;
  final TextStyle? amountStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = cashQuantities(asset).entries.single;
    final unit = switch (asset) {
      ZarGoldAssetAmount() => 'گرم',
      ZarSilverAssetAmount() => 'گرم',
      ZarCurrencyAssetAmount(:final value) => zarCurrencyCodeLabel(value.code),
      ZarCoinBundleAmount() => 'عدد',
      ZarJewelryAssetAmount() => 'قطعه',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          toPersianNumberText(cashAssetLabel(asset)),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Align(
          alignment: Alignment.centerRight,
          child: ZarAmountDisplay(
            amount: toPersianNumberText(q.value),
            unit: unit,
            amountStyle: amountStyle,
            unitStyle: amountStyle,
            contentAlignment: Alignment.centerRight,
          ),
        ),
      ],
    );
  }
}

class _ObligationStatusPill extends StatelessWidget {
  const _ObligationStatusPill({required this.overdue});

  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = overdue
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    final background = overdue
        ? theme.colorScheme.error.withValues(alpha: 0.08)
        : theme.colorScheme.surfaceContainerHighest;
    // Match pending-settlement pills: icon first in the ambient RTL Row so
    // the glyph sits on the physical right of the label (not LTR-mirrored).
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            overdue ? Icons.schedule : Icons.hourglass_top_rounded,
            size: 14,
            color: foreground,
          ),
          const SizedBox(width: 5),
          Text(
            overdue ? 'عقب‌افتاده' : 'در انتظار',
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

String _dueLabel(ZarSettlement settlement) {
  final local = settlement.scheduledAt.toLocal();
  final jalali = Jalali.fromDateTime(local);
  final today = Jalali.now();
  final dateLabel = jalali.year == today.year &&
          jalali.month == today.month &&
          jalali.day == today.day
      ? 'امروز'
      : formatJalaliDate(jalali);
  if (!settlement.hasTime) return 'موعد: $dateLabel';
  final hour = toPersianDigits(local.hour.toString().padLeft(2, '0'));
  final minute = toPersianDigits(local.minute.toString().padLeft(2, '0'));
  return 'موعد: $dateLabel · $hour:$minute';
}
