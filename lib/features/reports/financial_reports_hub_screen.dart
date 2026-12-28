import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_core.dart' show toPersianNumberText;
import '../../application/accounting/zar_application_accounting.dart';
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
    this.meltedReportsFa,
    this.fxReportsFa,
    this.coinReportsFa,
    this.silverReportsFa,
    this.jewelryReportsFa,
    this.bankPosCheckReportsFa,
    this.stocktakeObservationsFa,
  });

  final ZarAccountingLedgerStore store;
  final ZarAccountingUiMode uiMode;
  final ZarUserPermissionSnapshot permissions;
  final String? shopName;
  final BackupFileService files;
  final List<ZarMarketRateQuote> marketQuotes;
  final String? meltedReportsFa;
  final String? fxReportsFa;
  final String? coinReportsFa;
  final String? silverReportsFa;
  final String? jewelryReportsFa;
  final String? bankPosCheckReportsFa;
  final String? stocktakeObservationsFa;

  @override
  State<FinancialReportsHubScreen> createState() =>
      _FinancialReportsHubScreenState();
}

class _FinancialReportsHubScreenState extends State<FinancialReportsHubScreen> {
  static const _export = ZarFinancialReportExport();
  bool _busy = false;

  bool get _mayViewSensitive => widget.permissions.canViewSensitiveFinancial;

  bool get _mayOpenProfessional =>
      _mayViewSensitive &&
      widget.permissions.canViewProfessionalReports &&
      ZarAccountingFeatureFlags.professionalUiSurfacesEnabled;

  String _fmt(BigInt v) => toPersianNumberText(v.toString());

  String _money(BigInt? value, {required bool definitive}) {
    if (value == null) return 'نامشخص';
    final text = _fmt(value);
    return definitive ? text : 'ناقص $text';
  }

  BigInt? _pairGl(ZarAuthoritativeFinancialReport snap, String name) {
    for (final pair in snap.reconciliation.pairs) {
      if (pair.name == name) return pair.generalLedgerToman;
    }
    return null;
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

  Future<void> _sharePlPdf(ZarAuthoritativeFinancialReport snap) async {
    if (!_mayViewSensitive || !snap.pdfExportAllowed) {
      if (!_mayViewSensitive) _openSensitiveDenied();
      return;
    }
    final pl = snap.profitAndLoss;
    setState(() => _busy = true);
    try {
      final bytes = await _export.rowsPdf(
        title: 'سود و زیان',
        shopName: widget.shopName,
        completeness: pl.completeness.name,
        rows: [
          ('دامنه', snap.scope.name),
          ('بازه', snap.cashFlowPeriod.label),
          ('واحد', 'TOMAN'),
          ('درآمد', _fmt(pl.revenue)),
          ('بهای تمام‌شده', _fmt(pl.cogs)),
          ('سود ناخالص', _fmt(pl.grossProfit)),
          ('هزینه عملیاتی', _fmt(pl.operatingExpenses)),
          ('سود خالص', _fmt(pl.netProfit)),
          ('قطعی', snap.definitive ? 'بله' : 'خیر'),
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
        content: Text('دسترسی به گزارش‌های حرفه‌ای برای این کاربر فعال نیست.'),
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
    final read = const ZarFinancialQueries().authoritativeReport(
      store: widget.store,
      permissions: widget.permissions,
      workspaceId: widget.store.workspaceId,
      actorId: widget.permissions.userId,
      uiMode: widget.uiMode,
      marketQuotes: widget.marketQuotes,
    );
    if (read.isUnavailable || read.value == null) {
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
    final snap = read.value!;
    final pl = snap.profitAndLoss;
    final bs = snap.balanceSheet;
    final book = snap.bookEquity;
    final cashOnHand = snap.cashOnHandToman;
    final definitive = snap.definitive;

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
            Text('خلاصه ساده', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              definitive ? 'قطعی' : 'ناقص',
              key: const ValueKey('report-definitive'),
            ),
            _card(
              context,
              'الان چقدر پول دارم؟',
              _money(cashOnHand, definitive: definitive),
            ),
            _card(
              context,
              'چقدر طلب دارم؟',
              _money(_pairGl(snap, 'recognized_ar'), definitive: definitive),
            ),
            _card(
              context,
              'چقدر بدهکارم؟',
              _money(_pairGl(snap, 'recognized_ap'), definitive: definitive),
            ),
            _card(
              context,
              'سرمایه دفتری من چقدر است؟',
              _money(book.bookEquityToman, definitive: definitive),
            ),
            _card(
              context,
              'چقدر سود کردم؟',
              _money(pl.netProfit, definitive: definitive),
            ),
            _card(
              context,
              'هزینه‌هایم چقدر بوده؟',
              _money(pl.operatingExpenses, definitive: definitive),
            ),
            ..._manufacturedSummaryCards(context),
            ..._meltedSummaryCards(context),
            ..._fxSummaryCards(context),
            ..._coinSummaryCards(context),
            ..._silverSummaryCards(context),
            ..._jewelrySummaryCards(context),
            ..._bankPosCheckSummaryCards(context),
            ..._stocktakeObservationCards(context),
            if (!definitive)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  snap.noteFa ?? 'گزارش ناقص است و نتیجه قطعی اعلام نمی‌شود.',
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
                      : () => _shareCsv('zar-pl.csv', snap.profitAndLossCsv),
                  child: const Text('CSV سود و زیان'),
                ),
                OutlinedButton(
                  onPressed: _busy || !snap.pdfExportAllowed
                      ? null
                      : () => _sharePlPdf(snap),
                  child: const Text('PDF سود و زیان'),
                ),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _shareCsv('zar-bs.csv', snap.balanceSheetCsv),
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
                    footer: definitive
                        ? null
                        : 'ناقص — ${snap.noteFa ?? 'گزارش ناقص است و نتیجه قطعی اعلام نمی‌شود.'}',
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
                  subtitle: snap.cashFlowPeriod.label,
                  onTap: () {
                    final cf = snap.cashFlow;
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
                      footer: cf.completeness == ZarReportCompleteness.complete
                          ? null
                          : cf.note ?? 'جریان نقد این نما قطعی نیست.',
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
                      final m = snap.marketNetWorth;
                      final lines = <(String, BigInt)>[
                        ('حقوق دفتری', m.bookEquityToman),
                        if (m.bookValueSubtotalToman != null)
                          ('زیرجمع دفتری', m.bookValueSubtotalToman!),
                        (
                          'ارزش بازار موجودی (نقل‌قول‌شده)',
                          m.inventoryMarketToman,
                        ),
                        if (m.status == ZarMarketValuationStatus.complete) ...[
                          ('شکاف ارزیابی', m.unrealizedGapToman),
                          ('خالص ارزش روز', m.marketNetWorthToman),
                        ],
                      ];
                      _pushDetail(
                        context,
                        title: 'ارزش روز سرمایه',
                        lines: lines,
                        footer:
                            m.note ??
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

  List<Widget> _meltedSummaryCards(BuildContext context) {
    final engine = ZarReportingEngine(widget.store);
    final valuation = engine.inventoryValuation();
    final meltedRows = [
      for (final row in valuation.rows)
        if (row.asset.isMeltedGold) row,
    ];
    final overlay = (widget.meltedReportsFa ?? '').trim();
    if (meltedRows.isEmpty && overlay.isEmpty) return const [];
    final cards = <Widget>[
      const SizedBox(height: 8),
      Text(
        'طلای آب‌شده (دفتر یکتا)',
        key: const ValueKey('melted-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
    ];
    if (overlay.isNotEmpty && overlay != 'ناموجود') {
      cards.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(overlay, key: const ValueKey('melted-report-canonical')),
        ),
      );
    }
    for (final row in meltedRows) {
      final fineness = row.asset.key.startsWith('gold:')
          ? row.asset.key.substring(5)
          : row.asset.key;
      final finenessInt = int.tryParse(fineness);
      String eq = 'ناموجود';
      String pure = 'ناموجود';
      if (finenessInt != null) {
        pure = ZarMeltedQuotationMath.pureGoldGrams(
          actualAlloyGrams: row.ownedQuantity,
          fineness: finenessInt,
        );
        eq = ZarMeltedQuotationMath.equivalentGramsDisplay(
          actualAlloyGrams: row.ownedQuantity,
          fineness: finenessInt,
          referenceFineness: 750,
        );
      }
      cards.add(
        _card(
          context,
          'موجودی طلا عیار $fineness',
          '${row.ownedQuantity} گرم · معادل ۷۵۰ $eq · خالص $pure',
        ),
      );
      cards.add(
        _card(
          context,
          'بهای دفتری عیار $fineness',
          row.carryingAvailable
              ? _money(row.carryingCostToman, definitive: true)
              : 'ناموجود',
        ),
      );
    }
    if (_mayViewSensitive) {
      final pl = engine.profitAndLoss();
      cards.add(
        _card(
          context,
          'سود تحقق‌یافته',
          _money(
            pl.grossProfit,
            definitive: pl.completeness == ZarReportCompleteness.complete,
          ),
        ),
      );
    }
    return cards;
  }

  List<Widget> _manufacturedSummaryCards(BuildContext context) {
    if (!_mayViewSensitive) return const [];
    final reports = ZarAccountingReports(widget.store);
    final dash = reports.manufacturedDashboard();
    final incomplete = dash.completeness != ZarReportCompleteness.complete;
    final carry = dash.carryingAvailable
        ? _money(dash.ownedCarryingCostToman, definitive: !incomplete)
        : 'ناموجود';
    return [
      const SizedBox(height: 8),
      Text(
        'مصنوعات (دفتر یکتا)',
        key: const ValueKey('manufactured-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      _card(context, 'بهای دفتری مصنوعات ملکی', carry),
      _card(
        context,
        'درآمد شناسایی‌شده مصنوعات',
        _money(dash.recognizedRevenueToman, definitive: !incomplete),
      ),
      if (dash.recognizedGoodsRevenueToman != null)
        _card(
          context,
          'درآمد کالای مصنوعات',
          _money(dash.recognizedGoodsRevenueToman!, definitive: !incomplete),
        ),
      if (dash.recognizedWageRevenueToman != null)
        _card(
          context,
          'درآمد اجرت',
          _money(dash.recognizedWageRevenueToman!, definitive: !incomplete),
        ),
      _card(
        context,
        'سود ناخالص حسابداری مصنوعات',
        _money(dash.grossProfitToman, definitive: !incomplete),
      ),
      if (incomplete && dash.note != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            dash.note!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ];
  }

  List<Widget> _fxSummaryCards(BuildContext context) {
    final overlay = (widget.fxReportsFa ?? '').trim();
    if (overlay.isEmpty || overlay == 'ناموجود') return const [];
    return [
      const SizedBox(height: 8),
      Text(
        'ارز (دفتر یکتا)',
        key: const ValueKey('fx-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(overlay, key: const ValueKey('fx-report-canonical')),
      ),
    ];
  }

  List<Widget> _coinSummaryCards(BuildContext context) {
    final overlay = (widget.coinReportsFa ?? '').trim();
    if (overlay.isEmpty || overlay == 'ناموجود') return const [];
    return [
      const SizedBox(height: 8),
      Text(
        'سکه (دفتر یکتا)',
        key: const ValueKey('coin-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(overlay, key: const ValueKey('coin-report-canonical')),
      ),
    ];
  }

  List<Widget> _silverSummaryCards(BuildContext context) {
    final overlay = (widget.silverReportsFa ?? '').trim();
    if (overlay.isEmpty || overlay == 'ناموجود') return const [];
    return [
      const SizedBox(height: 8),
      Text(
        'نقره (دفتر یکتا)',
        key: const ValueKey('silver-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(overlay, key: const ValueKey('silver-report-canonical')),
      ),
    ];
  }

  List<Widget> _bankPosCheckSummaryCards(BuildContext context) {
    final overlay = (widget.bankPosCheckReportsFa ?? '').trim();
    if (overlay.isEmpty || overlay == 'ناموجود') return const [];
    return [
      const SizedBox(height: 8),
      Text(
        'بانک / کارتخوان / چک',
        key: const ValueKey('e2h-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(overlay, key: const ValueKey('e2h-report-canonical')),
      ),
    ];
  }

  List<Widget> _jewelrySummaryCards(BuildContext context) {
    final overlay = (widget.jewelryReportsFa ?? '').trim();
    if (overlay.isEmpty || overlay == 'ناموجود') return const [];
    return [
      const SizedBox(height: 8),
      Text(
        'جواهر (دفتر یکتا)',
        key: const ValueKey('jewelry-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(overlay, key: const ValueKey('jewelry-report-canonical')),
      ),
    ];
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

  List<Widget> _stocktakeObservationCards(BuildContext context) {
    if (!_mayViewSensitive) return const [];
    final overlay = (widget.stocktakeObservationsFa ?? '').trim();
    if (overlay.isEmpty) return const [];
    return [
      const SizedBox(height: 8),
      Text(
        'انبارگردانی مشاهده‌ای',
        key: const ValueKey('tx15-report-section'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const Text(
        'این ردیف‌ها مشاهده هستند و موجودی دفتری یا تعدیل مالی نیستند.',
      ),
      Text(overlay, key: const ValueKey('tx15-report-overlay')),
    ];
  }
}
