import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_core.dart' show toPersianNumberText;
import '../../application/zar_financial_report_export.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../backup/backup_file_service.dart';

// E1-A: AR/AP cards resolve via system roles (not hardcoded 1500/2100).

/// Functional P5 reports hub — Simple cards and Professional summary from one
/// canonical [ZarAccountingReports] source. Mode is display-only.
///
/// Full journal / GL / subsidiary / six-column TB / inventory **views** are
/// deferred to P6; report **models** already expose the required data.
class FinancialReportsHubScreen extends StatefulWidget {
  const FinancialReportsHubScreen({
    super.key,
    required this.store,
    required this.uiMode,
    required this.permissions,
    this.shopName,
    this.files = const PlatformBackupFileService(),
    this.marketQuotes = const [],
  });

  final ZarAccountingLedgerStore store;
  final ZarAccountingUiMode uiMode;
  final ZarUserPermissionSnapshot permissions;
  final String? shopName;
  final BackupFileService files;
  final List<ZarMarketRateQuote> marketQuotes;

  @override
  State<FinancialReportsHubScreen> createState() =>
      _FinancialReportsHubScreenState();
}

class _FinancialReportsHubScreenState extends State<FinancialReportsHubScreen> {
  static const _export = ZarFinancialReportExport();
  bool _busy = false;

  ZarAccountingReports get _reports => ZarAccountingReports(widget.store);

  bool get _mayViewSensitive => widget.permissions.canViewSensitiveFinancial;

  bool get _mayOpenProfessional =>
      _mayViewSensitive &&
      widget.permissions.canViewProfessionalReports &&
      ZarAccountingFeatureFlags.professionalUiSurfacesEnabled;

  String _fmt(BigInt v) => toPersianNumberText(v.toString());

  BigInt _roleBalance(String systemRole) {
    final acct = widget.store.findRole(systemRole);
    if (acct == null) return BigInt.zero;
    return widget.store.accountBalanceToman(acct.accountId);
  }

  Future<void> _shareCsv(String name, String csv) async {
    if (!_mayViewSensitive) {
      _openSensitiveDenied();
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.files.shareCsv(fileName: name, contents: csv);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('خروجی CSV آماده اشتراک است.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePlPdf(ZarProfitAndLossReport pl) async {
    if (!_mayViewSensitive) {
      _openSensitiveDenied();
      return;
    }
    setState(() => _busy = true);
    try {
      final bytes = await _export.rowsPdf(
        title: 'سود و زیان',
        shopName: widget.shopName,
        completeness: pl.completeness.name,
        rows: [
          ('درآمد', _fmt(pl.revenue)),
          ('بهای تمام‌شده', _fmt(pl.cogs)),
          ('سود ناخالص', _fmt(pl.grossProfit)),
          ('هزینه عملیاتی', _fmt(pl.operatingExpenses)),
          ('سود خالص', _fmt(pl.netProfit)),
        ],
      );
      await SharePlus.instance.share(
        ShareParams(
          text: 'گزارش سود و زیان',
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'application/pdf',
              name: 'zar-profit-loss.pdf',
            ),
          ],
          fileNameOverrides: const ['zar-profit-loss.pdf'],
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openProDenied() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'دسترسی به گزارش‌های حرفه‌ای برای این کاربر فعال نیست.',
        ),
      ),
    );
  }

  void _openSensitiveDenied() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('دسترسی به اطلاعات مالی حساس برای این کاربر مجاز نیست.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_mayViewSensitive) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('گزارش‌های مالی')),
          body: const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'دسترسی به گزارش‌های مالی برای این کاربر مجاز نیست.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    final pl = _reports.profitAndLoss();
    final bs = _reports.balanceSheet();
    final book = _reports.bookEquity();
    final cashApprox = bs.assets
        .where((r) => r.code.startsWith('11') || r.accountId.contains('cashbox'))
        .fold(BigInt.zero, (a, b) => a + b.balanceToman);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('گزارش‌های مالی'),
          actions: [
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              widget.uiMode == ZarAccountingUiMode.professional
                  ? 'حالت نمایش: حرفه‌ای'
                  : 'حالت نمایش: ساده',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'خلاصه ساده',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _card(context, 'الان چقدر پول دارم؟', _fmt(cashApprox)),
            _card(
              context,
              'چقدر طلب دارم؟',
              _fmt(_roleBalance(ZarAccountSystemRole.arControl)),
            ),
            _card(
              context,
              'چقدر بدهکارم؟',
              _fmt(_roleBalance(ZarAccountSystemRole.apControl)),
            ),
            _card(
              context,
              'سرمایه دفتری من چقدر است؟',
              _fmt(book.bookEquityToman),
            ),
            _card(context, 'چقدر سود کردم؟', _fmt(pl.netProfit)),
            _card(
              context,
              'هزینه‌هایم چقدر بوده؟',
              _fmt(pl.operatingExpenses),
            ),
            if (pl.completeness != ZarReportCompleteness.complete)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  pl.note ?? 'گزارش ناقص است.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _shareCsv(
                            'zar-pl.csv',
                            _export.profitAndLossCsv(pl),
                          ),
                  child: const Text('CSV سود و زیان'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _sharePlPdf(pl),
                  child: const Text('PDF سود و زیان'),
                ),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _shareCsv(
                            'zar-bs.csv',
                            _export.balanceSheetCsv(bs),
                          ),
                  child: const Text('CSV ترازنامه'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'نمای کامل دفتر روزنامه، دفتر کل، معین، تراز آزمایشی شش‌ستونه و '
              'گزارش موجودی در فاز P6 پیاده‌سازی بصری می‌شود؛ مدل‌های گزارش همین '
              'الان دادهٔ کامل را در اختیار دارند.',
              key: const ValueKey('p6-ui-deferred-note'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (widget.uiMode == ZarAccountingUiMode.professional) ...[
              const SizedBox(height: 24),
              Text(
                'گزارش‌های حرفه‌ای',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (!_mayOpenProfessional)
                ListTile(
                  title: const Text(
                    'دفتر روزنامه / کل / تراز آزمایشی / جریان نقد',
                  ),
                  subtitle: const Text(
                    'نیاز به مجوز واقعی مشاهده گزارش حرفه‌ای — نمای کامل در P6',
                  ),
                  onTap: _openProDenied,
                )
              else ...[
                _proTile(
                  context,
                  title: 'سود و زیان',
                  subtitle:
                      'سود خالص ${_fmt(pl.netProfit)} — ${pl.completeness.name}',
                  onTap: () => _pushDetail(
                    context,
                    title: 'سود و زیان',
                    lines: [
                      ('درآمد', pl.revenue),
                      ('بهای تمام‌شده', pl.cogs),
                      ('سود ناخالص', pl.grossProfit),
                      ('هزینه', pl.operatingExpenses),
                      ('سود خالص', pl.netProfit),
                    ],
                  ),
                ),
                _proTile(
                  context,
                  title: 'ترازنامه',
                  subtitle:
                      'دارایی ${_fmt(bs.totalAssets)} = بدهی+حقوق ${_fmt(bs.totalLiabilities + bs.totalEquity)}',
                  onTap: () => _pushDetail(
                    context,
                    title: 'ترازنامه',
                    lines: [
                      ('جمع دارایی', bs.totalAssets),
                      ('جمع بدهی', bs.totalLiabilities),
                      ('جمع حقوق مالکانه', bs.totalEquity),
                      ('اختلاف', bs.difference),
                    ],
                  ),
                ),
                _proTile(
                  context,
                  title: 'جریان نقدی',
                  subtitle: 'بازه جاری ماه شمسی',
                  onTap: () {
                    final cf = _reports.cashFlow(
                      period: ZarReportPeriod.thisJalaliMonth(),
                    );
                    _pushDetail(
                      context,
                      title: 'جریان نقدی',
                      lines: [
                        ('موجودی اول دوره', cf.openingCash),
                        ('عملیاتی', cf.operating),
                        ('سرمایه‌گذاری', cf.investing),
                        ('تأمین مالی', cf.financing),
                        ('خالص', cf.netMovement),
                        ('موجودی پایان', cf.closingCash),
                      ],
                    );
                  },
                ),
                _proTile(
                  context,
                  title: 'دفتر روزنامه / کل / معین / تراز شش‌ستونه',
                  subtitle: 'مدل داده آماده — نمای بصری کامل در P6',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'نمای کامل این گزارش‌ها برای فاز P6 برنامه‌ریزی شده است.',
                        ),
                      ),
                    );
                  },
                ),
                if (widget.marketQuotes.isNotEmpty)
                  _proTile(
                    context,
                    title: 'ارزش روز سرمایه (مدیریتی)',
                    subtitle: 'خارج از سود رسمی',
                    onTap: () {
                      final m = _reports.marketNetWorth(
                        quotes: widget.marketQuotes,
                      );
                      final lines = <(String, BigInt)>[
                        ('حقوق دفتری', m.bookEquityToman),
                        if (m.bookValueSubtotalToman != null)
                          ('زیرجمع دفتری', m.bookValueSubtotalToman!),
                        ('ارزش بازار موجودی (نقل‌قول‌شده)', m.inventoryMarketToman),
                        if (m.status == ZarMarketValuationStatus.complete) ...[
                          ('شکاف ارزیابی', m.unrealizedGapToman),
                          ('خالص ارزش روز', m.marketNetWorthToman),
                        ],
                      ];
                      _pushDetail(
                        context,
                        title: 'ارزش روز سرمایه',
                        lines: lines,
                        footer: m.note ??
                            (m.status == ZarMarketValuationStatus.complete
                                ? null
                                : 'ارزش‌گذاری بازار ناقص/ناموجود — جمع کامل ارائه نمی‌شود.'),
                      );
                    },
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, String q, String a) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(q),
        subtitle: Text(
          a,
          key: ValueKey('simple-$q'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }

  Widget _proTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_left),
      onTap: onTap,
    );
  }

  void _pushDetail(
    BuildContext context, {
    required String title,
    required List<(String, BigInt)> lines,
    String? footer,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            appBar: AppBar(title: Text(title)),
            body: ListView(
              children: [
                for (final line in lines)
                  ListTile(
                    title: Text(line.$1),
                    trailing: Text(
                      _fmt(line.$2),
                      key: ValueKey('pro-$title-${line.$1}'),
                    ),
                  ),
                if (footer != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(footer),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
