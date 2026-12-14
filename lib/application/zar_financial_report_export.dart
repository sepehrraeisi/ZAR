import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/accounting/zar_accounting.dart';
import '../features/theme/zar_brand.dart';
import 'zar_people_balance_csv.dart';

/// Export layer — serializes already-built report objects (no recalculation).
class ZarFinancialReportExport {
  const ZarFinancialReportExport();

  String profitAndLossCsv(
    ZarProfitAndLossReport report, {
    ZarAccountingEffectScope? scope,
    ZarReportPeriod? period,
    DateTime? asOf,
    ZarReportCompleteness? reconciliationCompleteness,
    bool? definitive,
    String unit = 'TOMAN',
  }) {
    final range = _rangeLabel(period: period, asOf: asOf);
    final rows = <List<String>>[
      if (scope != null) ['دامنه', scope.name],
      ['بازه', range],
      ['واحد', unit],
      const ['ردیف', 'مبلغ_تومان'],
      ['درآمد', report.revenue.toString()],
      ['برگشت از فروش', report.returns.toString()],
      ['فروش خالص', report.netSales.toString()],
      ['بهای تمام‌شده', report.cogs.toString()],
      ['سود ناخالص', report.grossProfit.toString()],
      ['هزینه عملیاتی', report.operatingExpenses.toString()],
      ['سایر', report.otherIncomeExpense.toString()],
      ['سود خالص', report.netProfit.toString()],
      ['کامل بودن', report.completeness.name],
      if (reconciliationCompleteness != null)
        ['تطبیق', reconciliationCompleteness.name],
      if (definitive != null) ['قطعی', definitive ? 'بله' : 'خیر'],
    ];
    return _csv(rows);
  }

  String balanceSheetCsv(
    ZarBalanceSheetReport report, {
    ZarAccountingEffectScope? scope,
    ZarReportPeriod? period,
    DateTime? asOf,
    ZarReportCompleteness? reconciliationCompleteness,
    bool? definitive,
    String unit = 'TOMAN',
  }) {
    final range = _rangeLabel(period: period, asOf: asOf);
    final rows = <List<String>>[
      if (scope != null) ['دامنه', '', '', scope.name],
      ['بازه', '', '', range],
      ['واحد', '', '', unit],
      const ['بخش', 'کد', 'نام', 'مانده_تومان'],
      for (final r in report.assets)
        ['دارایی', r.code, r.name, r.balanceToman.toString()],
      for (final r in report.liabilities)
        ['بدهی', r.code, r.name, r.balanceToman.toString()],
      for (final r in report.equity)
        ['حقوق مالکانه', r.code, r.name, r.balanceToman.toString()],
      ['جمع', '', 'دارایی‌ها', report.totalAssets.toString()],
      ['جمع', '', 'بدهی‌ها', report.totalLiabilities.toString()],
      ['جمع', '', 'حقوق مالکانه', report.totalEquity.toString()],
      ['اختلاف', '', '', report.difference.toString()],
      ['کامل بودن', '', '', report.completeness.name],
      if (reconciliationCompleteness != null)
        ['تطبیق', '', '', reconciliationCompleteness.name],
      if (definitive != null) ['قطعی', '', '', definitive ? 'بله' : 'خیر'],
    ];
    return _csv(rows);
  }

  String cashFlowCsv(
    ZarCashFlowReport report, {
    ZarAccountingEffectScope? scope,
    ZarReportPeriod? period,
    DateTime? asOf,
    bool? definitive,
    String unit = 'TOMAN',
  }) {
    final range = _rangeLabel(period: period, asOf: asOf);
    final rows = <List<String>>[
      if (scope != null) ['دامنه', scope.name],
      ['بازه', range],
      ['واحد', unit],
      const ['بخش', 'مبلغ_تومان'],
      ['عملیاتی', report.operating.toString()],
      ['سرمایه‌گذاری', report.investing.toString()],
      ['تأمین مالی', report.financing.toString()],
      ['خالص', report.netMovement.toString()],
      ['موجودی اول دوره', report.openingCash.toString()],
      ['موجودی پایان دوره', report.closingCash.toString()],
      ['انتقال حذف‌شده', report.transferEliminated.toString()],
      ['کامل بودن', report.completeness.name],
      if (definitive != null) ['قطعی', definitive ? 'بله' : 'خیر'],
    ];
    return _csv(rows);
  }

  String _rangeLabel({ZarReportPeriod? period, DateTime? asOf}) {
    if (period != null) {
      return '${period.label} ${period.fromInclusive.toUtc().toIso8601String()}..${period.toInclusive.toUtc().toIso8601String()}';
    }
    if (asOf != null) return asOf.toUtc().toIso8601String();
    return 'جاری';
  }

  Future<Uint8List> rowsPdf({
    required String title,
    required List<(String, String)> rows,
    String? shopName,
    String? completeness,
  }) async {
    final regularData = await rootBundle.load(
      'assets/fonts/Vazirmatn-Regular.ttf',
    );
    final boldData = await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf');
    final regular = pw.Font.ttf(regularData);
    final bold = pw.Font.ttf(boldData);
    final brand = zarShopNameOrDefault(shopName);

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              brand,
              style: pw.TextStyle(
                font: bold,
                fontSize: 20,
                color: PdfColor.fromInt(0xC08A3D),
              ),
              textAlign: pw.TextAlign.right,
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              title,
              style: pw.TextStyle(font: bold, fontSize: 16),
              textAlign: pw.TextAlign.right,
            ),
            if (completeness != null) ...[
              pw.SizedBox(height: 4),
              pw.Text(
                'وضعیت کامل بودن: $completeness',
                style: pw.TextStyle(font: regular, fontSize: 11),
                textAlign: pw.TextAlign.right,
              ),
            ],
            pw.SizedBox(height: 16),
            for (final row in rows) ...[
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    row.$2,
                    style: pw.TextStyle(font: regular, fontSize: 12),
                  ),
                  pw.Text(
                    row.$1,
                    style: pw.TextStyle(font: bold, fontSize: 12),
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
    return doc.save();
  }

  String _csv(List<List<String>> rows) =>
      '${ZarPeopleBalanceCsv.bom}${rows.map(ZarPeopleBalanceCsv.encodeRow).join('\r\n')}\r\n';
}
