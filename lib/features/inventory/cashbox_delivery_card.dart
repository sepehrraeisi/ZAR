import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../app_core.dart' show formatJalaliDate, toPersianDigits, toPersianNumberText;
import '../../application/zar_cash_projector.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_domain_models.dart';
import '../../widgets/zar_amount_display.dart';
import '../theme/zar_theme.dart';

/// One under-delivered asset line on a deal delivery card.
class CashboxDeliveryAssetProgress {
  const CashboxDeliveryAssetProgress({
    required this.asset,
    required this.total,
    required this.delivered,
    required this.remaining,
  });

  final ZarAssetAmount asset;
  final String total;
  final String delivered;
  final String remaining;
}

/// Compact operational card for a deal still waiting on physical delivery.
class CashboxDeliveryCard extends StatelessWidget {
  const CashboxDeliveryCard({
    super.key,
    required this.deal,
    required this.personName,
    required this.pendingAssets,
    required this.onDeliverAsset,
    required this.onOpenDeal,
    this.onRegisterPayment,
  });

  final ZarDeal deal;
  final String personName;
  final List<CashboxDeliveryAssetProgress> pendingAssets;
  final void Function(ZarAssetAmount asset, String remaining) onDeliverAsset;
  final VoidCallback onOpenDeal;
  final VoidCallback? onRegisterPayment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.zarSemantic;
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark
        ? const Color(0xFF30343B)
        : const Color(0xFFE5E7EB);
    final cardColor = isDark ? const Color(0xFF1C1F26) : theme.cardColor;
    final dividerColor = isDark
        ? const Color(0xFF30343B)
        : const Color(0xFFF0F1F3);
    final title = deal.type == ZarDealType.buy ? 'خرید از' : 'فروش به';
    final dealDate = formatJalaliDate(Jalali.fromDateTime(deal.dealAt.toLocal()));

    return Material(
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$title $personName',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                _DeliveryStatusPill(
                  label: 'باقی‌مانده',
                  foreground: semantic.negative,
                  background: semantic.negative.withValues(alpha: 0.1),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              dealDate,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 1, color: dividerColor),
            ),
            for (var i = 0; i < pendingAssets.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _AssetProgressBlock(
                progress: pendingAssets[i],
                onDeliver: () => onDeliverAsset(
                  pendingAssets[i].asset,
                  pendingAssets[i].remaining,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              runSpacing: 0,
              children: [
                TextButton(
                  onPressed: onOpenDeal,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('جزئیات معامله'),
                ),
                if (onRegisterPayment != null)
                  TextButton(
                    onPressed: onRegisterPayment,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('ثبت وجه'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class CashboxDeliverySummary extends StatelessWidget {
  const CashboxDeliverySummary({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${toPersianDigits(count.toString())} مورد در انتظار تحویل',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'ثبت معامله به‌تنهایی ورود به صندوق نیست؛ تحویل فیزیکی را جداگانه بزنید.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }
}

class CashboxDeliveryEmptyState extends StatelessWidget {
  const CashboxDeliveryEmptyState({super.key});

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
              Icons.inventory_2_outlined,
              size: 34,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              'معامله‌ای در انتظار تحویل نیست.',
              key: const ValueKey('cashbox-delivery-empty'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetProgressBlock extends StatelessWidget {
  const _AssetProgressBlock({
    required this.progress,
    required this.onDeliver,
  });

  final CashboxDeliveryAssetProgress progress;
  final VoidCallback onDeliver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.zarSemantic;
    final unit = _unitFor(progress.asset);
    final amountStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: semantic.negative,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          toPersianNumberText(cashAssetLabel(progress.asset)),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ZarAmountDisplay(
                      amount: toPersianNumberText(progress.remaining),
                      unit: unit,
                      amountStyle: amountStyle,
                      unitStyle: amountStyle,
                      contentAlignment: Alignment.centerRight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'تحویل‌شده ${toPersianNumberText(progress.delivered)} / کل ${toPersianNumberText(progress.total)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onDeliver,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              child: const Text('ثبت تحویل'),
            ),
          ],
        ),
      ],
    );
  }
}

class _DeliveryStatusPill extends StatelessWidget {
  const _DeliveryStatusPill({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
      ),
    );
  }
}

String _unitFor(ZarAssetAmount asset) => switch (asset) {
      ZarGoldAssetAmount() => 'گرم',
      ZarSilverAssetAmount() => 'گرم',
      ZarCurrencyAssetAmount(:final value) => zarCurrencyCodeLabel(value.code),
      ZarCoinBundleAmount() => 'عدد',
      ZarJewelryAssetAmount() => 'قطعه',
    };
