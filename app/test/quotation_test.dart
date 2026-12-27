import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/quotations/quotation_models.dart';
import 'package:goldfish_aquarium/features/admin/quotations/quotation_pdf.dart';
import 'package:goldfish_aquarium/features/admin/quotations/quotations_repository.dart';

QuotationLine line(double qty, double price, [String text = 'Tank']) =>
    QuotationLine(description: text, qty: qty, unitPrice: price);

Quotation quotation({List<QuotationLine>? lines, String notes = ''}) =>
    Quotation(
      id: 'q1',
      number: 7,
      date: DateTime(2026, 12, 27),
      status: QuotationStatus.sent,
      clientName: 'Mr. Test Client',
      clientPhone: '90000 00000',
      notes: notes,
      lines: lines ?? [line(1, 4750)],
    );

void main() {
  group('totals', () {
    test('add up the lines', () {
      final t = QuotationTotals.of([line(1, 4750), line(2, 7250)]);
      expect(t.subtotal, 19250);
      expect(t.total, 19250);
    });
    test('tax is taken after the discount, to the paisa', () {
      final t = QuotationTotals.of(
        [line(1, 370650)],
        discount: 1500.5,
        taxRate: 18,
      );
      expect(t.tax, 66446.91);
      expect(t.total, 435596.41);
    });
    test('fractions of a paisa round half up, like the database', () {
      expect(line(0.5, 0.01).amount, 0.01);
      expect(line(2.5, 99.99).amount, 249.98);
    });
    test('no items is zero', () {
      expect(QuotationTotals.of(const [], taxRate: 18).total, 0);
    });
  });

  test('parseAmount accepts typed prices and refuses the rest', () {
    expect(parseAmount('₹4,750.50'), 4750.5);
    expect(parseAmount(' 12 '), 12);
    for (final bad in ['', '-1', '1.234', 'NaN', 'abc', '12345678', null]) {
      expect(parseAmount(bad), isNull, reason: '$bad');
    }
  });

  test('numbers and file names', () {
    expect(quoteNumber(7), '007');
    expect(quoteNumber(1234), '1234');
    expect(formatQty(1), '1');
    expect(formatQty(2.5), '2.5');
    expect(quotation().fileName, 'Mr_Test_Client_Q007.pdf');
  });

  test('a copy is a new draft with the same contents', () {
    final copy = quotation().copyAsNew(DateTime(2027));
    expect(copy.id, isNull);
    expect(copy.number, isNull);
    expect(copy.status, QuotationStatus.draft);
    expect(copy.clientName, 'Mr. Test Client');
    expect(copy.lines, hasLength(1));
  });

  test('lines come back in their saved order', () {
    final q = Quotation.fromJson({
      'id': 'q1',
      'quote_no': 7,
      'quote_date': '2026-12-27',
      'status': 'draft',
      'client_name': 'A',
      'client_phone': '9000000000',
      'quotation_items': [
        {'description': 'B', 'qty': 1, 'unit_price': 2, 'sort_order': 2},
        {'description': 'A', 'qty': 1, 'unit_price': 1, 'sort_order': 1},
      ],
    });
    expect(q.lines.map((l) => l.description), ['A', 'B']);
  });

  test('client search finds a phone typed with other spacing', () {
    const c = Client(id: '1', name: 'Asha', phone: '+91 98765 43210');
    expect(c.matches('9876543210'), isTrue);
    expect(c.matches('ash'), isTrue);
    expect(c.matches('999'), isFalse);
  });

  group('text the PDF can print', () {
    test('typographic characters are swapped', () {
      expect(pdfSafe('Tank – 3’ • ₹50'), "Tank - 3' - Rs 50");
      expect(validatePrintable('Café ½ – “ok”'), isNull);
    });
    test('other scripts are refused, and never crash the PDF', () {
      expect(validatePrintable('ট্যাঙ্ক'), isNotNull);
      expect(pdfSafe('🐟'), '?');
    });
  });

  group('PDF', () {
    final logo = File('assets/quotation/logo.jpg').readAsBytesSync();
    const business = QuotationSettings(address: 'Kolkata', phone: '90000');
    Future<String> build(Quotation q) async =>
        String.fromCharCodes(await buildQuotationPdf(q, business, logo: logo));
    int pages(String pdf) => RegExp(r'/Type\s*/Page\b').allMatches(pdf).length;

    test('a normal quotation fits on one page', () async {
      final pdf = await build(quotation(lines: List.filled(19, line(1, 1000))));
      expect(pdf, startsWith('%PDF'));
      expect(pages(pdf), 1);
    });
    test('long lists and long notes run on to more pages', () async {
      final pdf = await build(
        quotation(
          lines: List.filled(100, line(1, 1000, 'Long name ' * 20)),
          notes: 'A line of notes\n' * 120,
        ),
      );
      expect(pages(pdf), greaterThan(3));
    });
  });

  group('repository', () {
    test('saves the quotation and explains a number clash', () async {
      Map<String, dynamic>? sent;
      final repo = QuotationsRepository(
        callSave: (p) async {
          sent = p;
          throw Exception('Quotation number already used');
        },
      );
      await expectLater(
        repo.save(quotation()),
        throwsA(
          isA<QuotationException>().having(
            (e) => e.message,
            'message',
            contains('already has this number'),
          ),
        ),
      );
      expect(sent!['p_id'], 'q1');
      expect(sent!['p_data']['quote_date'], '2026-12-27');
      expect(sent!['p_items'], hasLength(1));
    });
    test('changing a deleted quotation says so', () {
      final repo = QuotationsRepository(updateStatus: (_, _) async => 0);
      expect(
        repo.setStatus('x', QuotationStatus.sent),
        throwsA(isA<QuotationException>()),
      );
    });
  });
}
