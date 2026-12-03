import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../app_core.dart';
import '../features/theme/zar_brand.dart';

/// Builds a single-page RTL PDF invoice/share card for one [AppRecord].
class ZarRecordPdf {
  const ZarRecordPdf();

  Future<Uint8List> build({
    required AppRecord record,
    required String personName,
    String? cashboxName,
    String? deviceLabel,
    String? shopName,
  }) async {
    final regularData = await rootBundle.load(
      'assets/fonts/Vazirmatn-Regular.ttf',
    );
    final boldData = await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf');
    final regular = pw.Font.ttf(regularData);
    final bold = pw.Font.ttf(boldData);
    final brand = zarShopNameOrDefault(shopName);

    final title = record.type == RecordType.deal
        ? 'جزئیات معامله'
        : 'جزئیات تسویه';
    final tillName = _pdfCashboxName(record, cashboxName);
    final device = _pdfDeviceLabel(record, deviceLabel);
    final rows = <(String, String)>[
      ('عملیات', record.operationDisplayLabel),
      if (record.type == RecordType.settlement)
        ('وضعیت', record.statusLabel()),
      ('طرف حساب', personName),
      ('دارایی', recordAssetSummary(record)),
      ('تاریخ', formatJalaliDate(record.date)),
      ('ساعت', record.timeLabel()),
      if (tillName != null) ('صندوق', tillName),
      if (device != null) ('دستگاه', device),
      if (record.tomanRate != null)
        ('نرخ/قیمت واحد', '${toPersianNumberText(record.tomanRate!)} تومان'),
      if (record.totalToman != null)
        (
          'مبلغ کل',
          '${toPersianNumberText(record.totalToman!.toString())} تومان',
        ),
      if ((record.note ?? '').trim().isNotEmpty)
        ('یادداشت', record.note!.trim()),
    ];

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
                fontSize: 22,
                color: PdfColor.fromInt(0xC08A3D),
              ),
              textAlign: pw.TextAlign.right,
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              title,
              style: pw.TextStyle(font: bold, fontSize: 16),
              textAlign: pw.TextAlign.right,
            ),
            pw.SizedBox(height: 18),
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColor.fromInt(0x8B8378)),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              padding: const pw.EdgeInsets.all(14),
              child: pw.Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) pw.SizedBox(height: 10),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(
                          flex: 2,
                          child: pw.Text(
                            rows[i].$2,
                            style: pw.TextStyle(font: regular, fontSize: 12),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                        pw.SizedBox(width: 12),
                        pw.SizedBox(
                          width: 90,
                          child: pw.Text(
                            rows[i].$1,
                            style: pw.TextStyle(
                              font: bold,
                              fontSize: 11,
                              color: PdfColor.fromInt(0x605A50),
                            ),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            pw.Spacer(),
            pw.Text(
              'این فایل فقط برای اشتراک است؛ بازیابی کامل از نسخه پشتیبان JSON انجام می‌شود.',
              style: pw.TextStyle(
                font: regular,
                fontSize: 9,
                color: PdfColor.fromInt(0x605A50),
              ),
              textAlign: pw.TextAlign.right,
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }
}

String? _pdfCashboxName(AppRecord record, String? resolvedName) {
  final id = record.cashboxId?.trim();
  if (id == null || id.isEmpty) return null;
  final name = resolvedName?.trim();
  if (name == null || name.isEmpty) return null;
  return name;
}

String? _pdfDeviceLabel(AppRecord record, String? override) {
  final label = (override ?? record.deviceLabel)?.trim();
  if (label == null || label.isEmpty) return null;
  return label;
}
