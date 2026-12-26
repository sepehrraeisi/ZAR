import 'package:flutter/material.dart';

import '../../application/customer_operational_balance_projector.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_domain_models.dart';
import '../../widgets/zar_amount_display.dart';
import '../theme/zar_theme.dart';

class CustomerBalanceCard extends StatelessWidget {
  const CustomerBalanceCard({
    super.key,
    required this.balance,
    this.compact = false,
    this.onShareBucket,
    this.onTapBucket,
  });

  final ZarCustomerOperationalBalance balance;
  final bool compact;
  final ValueChanged<ZarCustomerBalanceAssetBucket>? onShareBucket;
  final ValueChanged<ZarCustomerBalanceAssetBucket>? onTapBucket;

  @override
  Widget build(BuildContext context) {
    final receivable = _withToman(
      balance.receivableAssetBuckets,
      direction: ZarSettlementDirection.receive,
      amount: balance.receivableToman,
    );
    final payable = _withToman(
      balance.payableAssetBuckets,
      direction: ZarSettlementDirection.deliver,
      amount: balance.payableToman,
    );
    final semantic = context.zarSemantic;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) ...[
          Text(
            'وضعیت مالی با این شخص',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
        ],
        if (!compact || receivable.isNotEmpty)
          _directionSection(
            context,
            title: compact ? 'طلب' : 'باید از او بگیرم',
            buckets: receivable,
            color: semantic.positive,
            compact: compact,
          ),
        if ((!compact || receivable.isNotEmpty) &&
            (!compact || payable.isNotEmpty))
          SizedBox(height: compact ? 6 : 10),
        if (!compact || payable.isNotEmpty)
          _directionSection(
            context,
            title: compact ? 'بدهی' : 'باید به او بدهم',
            buckets: payable,
            color: semantic.negative,
            compact: compact,
          ),
        if (!compact) ...[
          const SizedBox(height: 8),
          Text(
            'مانده از معاملات، دریافت/پرداخت انجام‌شده، تعهد باز ارزی/طلایی/سکه و تعهد باز تومانیِ بدون معامله حساب می‌شود.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
    if (compact) return content;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: content),
    );
  }

  List<ZarCustomerBalanceAssetBucket> _withToman(
    List<ZarCustomerBalanceAssetBucket> buckets, {
    required ZarSettlementDirection direction,
    required BigInt amount,
  }) {
    if (amount == BigInt.zero ||
        buckets.any(
          (item) => item.assetType == ZarAssetType.currency && item.isToman,
        )) {
      return buckets;
    }
    return [
      ...buckets,
      ZarCustomerBalanceAssetBucket(
        direction: direction,
        assetType: ZarAssetType.currency,
        currencyCode: 'TOMAN',
        amount: amount.toString(),
      ),
    ];
  }

  Widget _directionSection(
    BuildContext context, {
    required String title,
    required List<ZarCustomerBalanceAssetBucket> buckets,
    required Color color,
    required bool compact,
  }) {
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (buckets.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '—',
                textAlign: TextAlign.right,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            )
          else ...[
            const SizedBox(height: 3),
            ...buckets
                .take(2)
                .map((bucket) => _compactBalanceRow(bucket, color)),
            if (buckets.length > 2)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '+${_toPersianDigits((buckets.length - 2).toString())} مورد دیگر',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 7),
        if (buckets.isEmpty)
          Text(
            'موردی وجود ندارد.',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else
          ...buckets.map(
            (bucket) => _bucketRow(
              context,
              bucket,
              color,
              onShare: onShareBucket == null
                  ? null
                  : () => onShareBucket!(bucket),
            ),
          ),
      ],
    );
  }

  Widget _compactBalanceRow(ZarCustomerBalanceAssetBucket bucket, Color color) {
    final parts = _bucketDisplayParts(bucket);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ZarAmountDisplay(
                amount: parts.amount,
                unit: parts.unit,
                purity: parts.purity,
                amountStyle: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
                unitStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                _bucketIdentity(bucket),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bucketRow(
    BuildContext context,
    ZarCustomerBalanceAssetBucket bucket,
    Color color, {
    VoidCallback? onShare,
  }) {
    final identity = _bucketIdentity(bucket);
    final parts = _bucketDisplayParts(bucket);
    final card = Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      constraints: const BoxConstraints(minHeight: 64),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onShare != null)
            SizedBox(
              width: 44,
              height: 44,
              child: Semantics(
                button: true,
                label: 'اشتراک‌گذاری این مورد',
                child: IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  tooltip: 'اشتراک‌گذاری این مورد',
                  onPressed: onShare,
                  icon: const Icon(Icons.ios_share_outlined, size: 19),
                ),
              ),
            ),
          const SizedBox(width: 6),
          Flexible(
            flex: 5,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ZarAmountDisplay(
                amount: parts.amount,
                unit: parts.unit,
                purity: parts.purity,
                amountStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
                unitStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    identity,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (bucket.sourceCount > 1)
                    Text(
                      '${_toPersianDigits(bucket.sourceCount.toString())} رکورد',
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (onTapBucket == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onTapBucket!(bucket),
      child: card,
    );
  }

  String _bucketIdentity(ZarCustomerBalanceAssetBucket bucket) {
    return switch (bucket.assetType) {
      ZarAssetType.currency =>
        bucket.currencyCode == 'TOMAN'
            ? 'وجه نقد'
            : 'ارز ${bucket.currencyCode ?? ''}'.trim(),
      ZarAssetType.gold =>
        bucket.goldFineness == null
            ? 'طلای عیار نامشخص'
            : 'طلای عیار ${_toPersianDigits(bucket.goldFineness!)}',
      ZarAssetType.manufacturedGold => 'طلای ساخته‌شده',
      ZarAssetType.silver =>
        'نقره عیار ${_toPersianDigits(bucket.silverFineness ?? zarDefaultSilverFineness)}',
      ZarAssetType.coin => bucket.displayName ?? 'سکه',
      ZarAssetType.jewelry => 'جواهر ${bucket.displayName ?? ''}'.trim(),
    };
  }

  ({String amount, String unit, String? purity}) _bucketDisplayParts(
    ZarCustomerBalanceAssetBucket bucket,
  ) {
    final amount = _formatDecimal(bucket.amount);
    return switch (bucket.assetType) {
      ZarAssetType.currency => (
        amount: amount,
        unit: zarCurrencyCodeLabel(bucket.currencyCode).isEmpty
            ? 'ارز'
            : zarCurrencyCodeLabel(bucket.currencyCode),
        purity: null,
      ),
      ZarAssetType.gold => (amount: amount, unit: 'گرم طلا', purity: null),
      ZarAssetType.manufacturedGold => (
        amount: amount,
        unit: 'گرم طلای ساخته‌شده',
        purity: null,
      ),
      ZarAssetType.silver => (amount: amount, unit: 'گرم نقره', purity: null),
      ZarAssetType.coin => (amount: amount, unit: 'عدد', purity: null),
      ZarAssetType.jewelry => (amount: amount, unit: 'قطعه', purity: null),
    };
  }

  String _formatDecimal(String input) {
    final parts = input.split('.');
    final whole = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '٬',
    );
    final value = parts.length == 1 ? whole : '$whole٫${parts[1]}';
    return _toPersianDigits(value);
  }
}

String _toPersianDigits(String input) {
  const latin = '0123456789';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  var value = input;
  for (var i = 0; i < latin.length; i++) {
    value = value.replaceAll(latin[i], persian[i]);
  }
  return value;
}
