// Plain Dart on purpose (no Flutter imports): the PDF is built from these.

enum QuotationStatus {
  draft('draft', 'Draft'),
  sent('sent', 'Sent'),
  accepted('accepted', 'Accepted'),
  declined('declined', 'Declined');

  const QuotationStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static QuotationStatus fromDb(Object? v) => values.firstWhere(
    (s) => s.dbValue == v,
    orElse: () => QuotationStatus.draft,
  );
}

/// Quotation numbers print with at least three digits: 7 -> 007.
String quoteNumber(int n) => '$n'.padLeft(3, '0');

int _hundredths(double v) => (v * 100).round();

/// One line. [itemId] is null for something typed in by hand.
class QuotationLine {
  const QuotationLine({
    this.itemId,
    this.variantId,
    required this.description,
    required this.qty,
    required this.unitPrice,
  });

  factory QuotationLine.fromJson(Map<String, dynamic> j) => QuotationLine(
    itemId: j['item_id'] as String?,
    variantId: j['variant_id'] as String?,
    description: j['description'] as String,
    qty: (j['qty'] as num).toDouble(),
    unitPrice: (j['unit_price'] as num).toDouble(),
  );

  final String? itemId;
  final String? variantId;
  final String description;
  final double qty;
  final double unitPrice;

  /// In paise, rounded the way the database rounds it.
  int get _paise => (_hundredths(qty) * _hundredths(unitPrice) + 50) ~/ 100;
  double get amount => _paise / 100;

  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    'variant_id': variantId,
    'description': description.trim(),
    'qty': qty,
    'unit_price': unitPrice,
  };
}

/// Quantity without needless decimals: 1, 2.5.
String formatQty(double q) => q == q.roundToDouble()
    ? q.toStringAsFixed(0)
    : q.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

class QuotationTotals {
  const QuotationTotals._(this._sub, this._discount, this._tax);

  factory QuotationTotals.of(
    List<QuotationLine> lines, {
    double discount = 0,
    double taxRate = 0,
  }) {
    final sub = lines.fold(0, (s, l) => s + l._paise);
    final off = _hundredths(discount);
    final taxed = sub - off;
    final tax = taxed <= 0 ? 0 : (taxed * _hundredths(taxRate) + 5000) ~/ 10000;
    return QuotationTotals._(sub, off, tax);
  }

  final int _sub;
  final int _discount;
  final int _tax;

  double get subtotal => _sub / 100;
  double get discount => _discount / 100;
  double get tax => _tax / 100;
  double get total => (_sub - _discount + _tax) / 100;
}

class Quotation {
  const Quotation({
    this.id,
    this.number,
    required this.date,
    this.status = QuotationStatus.draft,
    this.clientName = '',
    this.clientPhone = '',
    this.clientEmail = '',
    this.clientAddress = '',
    this.subject = '',
    this.notes = '',
    this.terms = '',
    this.discount = 0,
    this.taxRate = 0,
    this.lines = const [],
  });

  factory Quotation.fromJson(Map<String, dynamic> j) {
    final items =
        List<Map<String, dynamic>>.from(
          j['quotation_items'] as List? ?? const [],
        )..sort(
          (a, b) => (a['sort_order'] as num).compareTo(b['sort_order'] as num),
        );
    return Quotation(
      id: j['id'] as String,
      number: (j['quote_no'] as num).toInt(),
      date: DateTime.parse(j['quote_date'] as String),
      status: QuotationStatus.fromDb(j['status']),
      clientName: j['client_name'] as String,
      clientPhone: j['client_phone'] as String,
      clientEmail: j['client_email'] as String? ?? '',
      clientAddress: j['client_address'] as String? ?? '',
      subject: j['subject'] as String? ?? '',
      notes: j['notes'] as String? ?? '',
      terms: j['terms'] as String? ?? '',
      discount: (j['discount'] as num?)?.toDouble() ?? 0,
      taxRate: (j['tax_rate'] as num?)?.toDouble() ?? 0,
      lines: items.map(QuotationLine.fromJson).toList(),
    );
  }

  /// Null until saved.
  final String? id;

  /// Null means "the next free number".
  final int? number;
  final DateTime date;
  final QuotationStatus status;
  final String clientName;
  final String clientPhone;
  final String clientEmail;
  final String clientAddress;
  final String subject;
  final String notes;
  final String terms;
  final double discount;
  final double taxRate;
  final List<QuotationLine> lines;

  QuotationTotals get totals =>
      QuotationTotals.of(lines, discount: discount, taxRate: taxRate);

  /// A new, unsaved quotation with the same contents, dated [today].
  Quotation copyAsNew(DateTime today) => Quotation(
    date: today,
    clientName: clientName,
    clientPhone: clientPhone,
    clientEmail: clientEmail,
    clientAddress: clientAddress,
    subject: subject,
    notes: notes,
    terms: terms,
    discount: discount,
    taxRate: taxRate,
    lines: lines,
  );

  /// File name of the PDF, e.g. `Asha_Roy_Q007.pdf`.
  String get fileName {
    final name = clientName
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final no = 'Q${quoteNumber(number ?? 0)}.pdf';
    return name.isEmpty ? 'Quotation_$no' : '${name}_$no';
  }

  Map<String, dynamic> toJson() => {
    'quote_no': number,
    'quote_date': date.toIso8601String().substring(0, 10),
    'client_name': clientName.trim(),
    'client_phone': clientPhone.trim(),
    'client_email': clientEmail.trim(),
    'client_address': clientAddress.trim(),
    'subject': subject.trim(),
    'notes': notes.trim(),
    'terms': terms.trim(),
    'discount': discount,
    'tax_rate': taxRate,
  };
}

/// A row of the quotations list.
class QuotationSummary {
  const QuotationSummary({
    required this.id,
    required this.number,
    required this.date,
    required this.status,
    required this.clientName,
    required this.clientPhone,
    required this.subject,
    required this.total,
  });

  factory QuotationSummary.fromJson(Map<String, dynamic> j) => QuotationSummary(
    id: j['id'] as String,
    number: (j['quote_no'] as num).toInt(),
    date: DateTime.parse(j['quote_date'] as String),
    status: QuotationStatus.fromDb(j['status']),
    clientName: j['client_name'] as String,
    clientPhone: j['client_phone'] as String,
    subject: j['subject'] as String? ?? '',
    total: (j['total'] as num).toDouble(),
  );

  final String id;
  final int number;
  final DateTime date;
  final QuotationStatus status;
  final String clientName;
  final String clientPhone;
  final String subject;
  final double total;

  bool matches(String query) => _matches(query, [
    quoteNumber(number),
    clientName,
    clientPhone,
    subject,
  ], clientPhone);
}

class Client {
  const Client({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.address = '',
  });

  factory Client.fromJson(Map<String, dynamic> j) => Client(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String,
    email: j['email'] as String? ?? '',
    address: j['address'] as String? ?? '',
  );

  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;

  bool matches(String query) =>
      _matches(query, [name, phone, email, address], phone);
}

bool _matches(String query, List<String> fields, String phone) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty || fields.any((f) => f.toLowerCase().contains(q))) return true;
  // "98765 43210" also finds "9876543210".
  final digits = q.replaceAll(RegExp(r'[\s\-+]'), '');
  return RegExp(r'^\d{3,}$').hasMatch(digits) &&
      phone.replaceAll(RegExp(r'\D'), '').contains(digits);
}

/// What every quotation prints about the business, and the text a new one
/// starts with.
class QuotationSettings {
  const QuotationSettings({
    this.address = '',
    this.phone = '',
    this.notes = '',
    this.terms = '',
  });

  factory QuotationSettings.fromJson(Map<String, dynamic> j) =>
      QuotationSettings(
        address: j['address'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        terms: j['terms'] as String? ?? '',
      );

  final String address;
  final String phone;
  final String notes;
  final String terms;

  Map<String, dynamic> toJson() => {
    'id': 1,
    'address': address.trim(),
    'phone': phone.trim(),
    'notes': notes.trim(),
    'terms': terms.trim(),
  };
}

/// Reads an amount such as `4,750` or `₹99.50`; null if it is not one.
double? parseAmount(String? text) {
  final t = (text ?? '').replaceAll(RegExp(r'[₹,\s]'), '');
  return RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(t) ? double.parse(t) : null;
}

const _swaps = {
  '\u2018': "'",
  '\u2019': "'",
  '\u201C': '"',
  '\u201D': '"',
  '\u2013': '-',
  '\u2014': '-',
  '\u2212': '-',
  '\u2022': '-',
  '\u2026': '...',
  '\u20B9': 'Rs ',
  '\u00A0': ' ',
  '\u202F': ' ',
  '\t': ' ',
  '\r': '',
};

/// [text] with typographic characters swapped for ones the PDF font has.
String pdfText(String text) {
  var t = text;
  _swaps.forEach((from, to) => t = t.replaceAll(from, to));
  return t;
}

bool _printable(int r) =>
    r == 0x0A || (r >= 0x20 && r <= 0x7E) || (r >= 0xA1 && r <= 0xFF);

/// The PDF font covers English and Western European letters only. Error for a
/// text it cannot print (Bengali, Hindi, emoji), or null.
String? validatePrintable(String? text) =>
    pdfText(text ?? '').runes.every(_printable)
    ? null
    : 'Use English letters only: the PDF cannot print the others';

/// Last resort for old data: unprintable characters become "?".
String pdfSafe(String text) => String.fromCharCodes(
  pdfText(text).runes.map((r) => _printable(r) ? r : 0x3F),
);
