import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'quotation_models.dart';

const _green = PdfColor.fromInt(0xFF2F5A34);
const _gold = PdfColor.fromInt(0xFFB07F45);
const _tint = PdfColor.fromInt(0xFFF4F1EA);
const _ink = PdfColor.fromInt(0xFF222222);
const _muted = PdfColor.fromInt(0xFF5F5F5F);

/// "Rs" because the PDF's built-in font has no rupee sign.
String _rs(double v) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: 'Rs ',
  decimalDigits: 2,
).format(v).replaceAll('\u00A0', ' ');

/// The quotation as an A4 PDF, in the layout of the client's own quotations.
/// [logo] is `assets/quotation/logo.jpg`.
Future<Uint8List> buildQuotationPdf(
  Quotation q,
  QuotationSettings business, {
  required Uint8List logo,
}) {
  final totals = q.totals;
  final number = quoteNumber(q.number ?? 0);
  final doc = pw.Document(title: 'Quotation $number', author: 'ScaFolia');
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  final address = pdfSafe(business.address.trim());
  final phone = pdfSafe(business.phone.trim());

  pw.Widget bar(String text) => pw.Container(
    width: double.infinity,
    color: _green,
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: pw.Text(
      text,
      style: bold.copyWith(color: PdfColors.white, fontSize: 9.5),
    ),
  );

  pw.Widget cell(String text, {bool right = false, pw.TextStyle? style}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: pw.Text(
          text,
          textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
          style: style,
        ),
      );

  pw.Widget pair(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: const pw.TextStyle(color: _muted)),
        pw.Text(value),
      ],
    ),
  );

  List<pw.Widget> section(String title, String text) => [
    if (text.trim().isNotEmpty) ...[
      pw.Text(title, style: bold.copyWith(color: _green)),
      pw.SizedBox(height: 3),
      for (final line in pdfSafe(text.trim()).split('\n'))
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: pw.Text(line, style: const pw.TextStyle(color: _muted)),
        ),
      pw.SizedBox(height: 8),
    ],
  ];

  final texts = [
    ...section('Special notes and instructions', q.notes),
    ...section('Terms and conditions', q.terms),
  ];
  // Next to the totals when short, as on the paper version. A block beside
  // the totals cannot run on to another page, so long texts go below instead.
  final beside =
      q.notes.length + q.terms.length <= 700 &&
      '\n'.allMatches('${q.notes}\n${q.terms}').length <= 12;

  final head = bold.copyWith(color: PdfColors.white);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 28, 40, 24),
      theme:
          pw.ThemeData.withFont(
            base: pw.Font.helvetica(),
            bold: pw.Font.helveticaBold(),
          ).copyWith(
            defaultTextStyle: const pw.TextStyle(fontSize: 9.5, color: _ink),
          ),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12),
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _gold, width: 0.8)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(
                [
                  if (address.isNotEmpty)
                    'Scafolia, ${address.replaceAll('\n', ', ')}',
                  if (phone.isNotEmpty) 'Mob: $phone',
                ].join('\n'),
                style: const pw.TextStyle(fontSize: 7.5, color: _muted),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Text(
              'Quote $number  |  Page ${context.pageNumber} of '
              '${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Image(pw.MemoryImage(logo), width: 215),
            pw.Text(
              'QUOTATION',
              style: bold.copyWith(
                fontSize: 20,
                color: _green,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(
                [
                  if (address.isNotEmpty) address,
                  if (phone.isNotEmpty) 'Mob: $phone',
                ].join('\n'),
                style: const pw.TextStyle(lineSpacing: 2),
              ),
            ),
            pw.SizedBox(width: 24),
            pw.Container(
              width: 190,
              color: _tint,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              child: pw.Column(
                children: [
                  pair('Date', DateFormat('dd/MM/yyyy').format(q.date)),
                  pair('Quote #', number),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  bar('Quotation to'),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    [
                      pdfSafe(q.clientName),
                      if (q.clientAddress.trim().isNotEmpty)
                        pdfSafe(q.clientAddress.trim()),
                      'Phone: ${pdfSafe(q.clientPhone)}',
                      if (q.clientEmail.trim().isNotEmpty)
                        pdfSafe(q.clientEmail.trim()),
                    ].join('\n'),
                    style: const pw.TextStyle(lineSpacing: 2),
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 24),
            pw.Expanded(
              child: q.subject.trim().isEmpty
                  ? pw.SizedBox()
                  : pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        bar('Subject'),
                        pw.SizedBox(height: 5),
                        pw.Text(pdfSafe(q.subject.trim())),
                      ],
                    ),
            ),
          ],
        ),
        pw.SizedBox(height: 18),
        pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(5),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(1.1),
            3: pw.FlexColumnWidth(2.2),
          },
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: PdfColors.white, width: 2),
          ),
          children: [
            pw.TableRow(
              repeat: true,
              decoration: const pw.BoxDecoration(color: _green),
              children: [
                cell('Description', style: head),
                cell('Unit cost', right: true, style: head),
                cell('Qty', right: true, style: head),
                cell('Amount', right: true, style: head),
              ],
            ),
            for (final l in q.lines)
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _tint),
                children: [
                  cell(pdfSafe(l.description)),
                  cell(_rs(l.unitPrice), right: true),
                  cell(formatQty(l.qty), right: true),
                  cell(_rs(l.amount), right: true),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: beside ? texts : const [],
              ),
            ),
            pw.SizedBox(width: 24),
            pw.SizedBox(
              width: 210,
              child: pw.Column(
                children: [
                  pair('Subtotal', _rs(totals.subtotal)),
                  if (totals.discount > 0)
                    pair('Discount', '- ${_rs(totals.discount)}'),
                  if (q.taxRate > 0)
                    pair('Tax (${formatQty(q.taxRate)}%)', _rs(totals.tax)),
                  pw.Container(
                    margin: const pw.EdgeInsets.only(top: 4),
                    padding: const pw.EdgeInsets.only(top: 6),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        top: pw.BorderSide(color: _gold, width: 1.2),
                      ),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('TOTAL', style: bold.copyWith(fontSize: 12)),
                        pw.Text(
                          _rs(totals.total),
                          style: bold.copyWith(fontSize: 14, color: _green),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        if (!beside) ...texts,
        pw.Center(child: pw.Text('Thank you for your business!', style: bold)),
        pw.SizedBox(height: 3),
        pw.Center(
          child: pw.Text(
            'If you have any questions about this quotation, please contact us. '
            'We look forward to your reply.',
            style: const pw.TextStyle(fontSize: 8.5, color: _muted),
          ),
        ),
      ],
    ),
  );
  return doc.save();
}
