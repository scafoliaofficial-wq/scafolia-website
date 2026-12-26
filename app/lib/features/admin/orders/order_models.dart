import '../../../shared/customer_validation.dart';

/// One size / pack option that can go on an order.
class OrderableVariant {
  const OrderableVariant({
    required this.id,
    required this.label,
    this.price,
    required this.stock,
  });

  factory OrderableVariant.fromJson(Map<String, dynamic> j) => OrderableVariant(
    id: j['id'] as String,
    label: j['label'] as String,
    price: (j['price'] as num?)?.toDouble(),
    stock: (j['stock_quantity'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String label;
  final double? price;
  final int stock;
}

/// A catalog item the admin can put on an order, with its variants.
class OrderableItem {
  const OrderableItem({
    required this.id,
    required this.name,
    this.basePrice,
    required this.stock,
    this.variants = const [],
  });

  factory OrderableItem.fromJson(Map<String, dynamic> j) {
    final vs = j['catalog_variants'];
    return OrderableItem(
      id: j['id'] as String,
      name: j['name'] as String,
      basePrice: (j['base_price'] as num?)?.toDouble(),
      stock: (j['stock_quantity'] as num?)?.toInt() ?? 0,
      variants: vs is List
          ? vs
                .whereType<Map<String, dynamic>>()
                .map(OrderableVariant.fromJson)
                .toList()
          : const [],
    );
  }

  final String id;
  final String name;
  final double? basePrice;
  final int stock;
  final List<OrderableVariant> variants;

  bool get hasVariants => variants.isNotEmpty;
}

const maxOrderQty = 9999;
const maxOrderLines = 50;
const maxOrderNotes = 1000;

/// One line of an order being created: what, how many, at the agreed price.
class OrderLine {
  const OrderLine({
    required this.itemId,
    required this.name,
    this.variantId,
    this.variantLabel,
    required this.qty,
    required this.unitPrice,
    required this.stock,
  });

  final String itemId;
  final String name;
  final String? variantId;
  final String? variantLabel;
  final int qty;
  final double unitPrice;

  /// Stock when the line was added; only used to warn, the server decides.
  final int stock;

  String get title => variantLabel == null ? name : '$name ($variantLabel)';
  double get lineTotal => unitPrice * qty;
  bool get exceedsStock => qty > stock;

  /// Same product and variant: adding it again merges the quantity.
  bool sameProduct(OrderLine o) =>
      itemId == o.itemId && variantId == o.variantId;

  OrderLine withQty(int q) => OrderLine(
    itemId: itemId,
    name: name,
    variantId: variantId,
    variantLabel: variantLabel,
    qty: q,
    unitPrice: unitPrice,
    stock: stock,
  );

  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    if (variantId != null) 'variant_id': variantId,
    'qty': qty,
    'unit_price': unitPrice,
  };
}

/// An order before it is saved. Also used to prefill from a lead (FUL-02).
class OrderDraft {
  const OrderDraft({
    this.customerName = '',
    this.phone = '',
    this.notes = '',
    this.inquiryId,
    this.lines = const [],
  });

  final String customerName;
  final String phone;
  final String notes;
  final String? inquiryId;
  final List<OrderLine> lines;

  double get total => lines.fold(0.0, (s, l) => s + l.lineTotal);

  /// Error for the first thing wrong with the order, or null.
  String? validate() {
    final n = validateCustomerName(customerName);
    if (n != null) return n.replaceAll('your name', 'the customer name');
    final p = validateCustomerPhone(phone);
    if (p != null) {
      return p.replaceAll('your phone number', 'the customer phone');
    }
    if (notes.trim().length > maxOrderNotes) return 'Notes are too long.';
    if (lines.isEmpty) return 'Add at least one item.';
    if (lines.length > maxOrderLines) {
      return 'An order can have at most $maxOrderLines lines.';
    }
    return null;
  }
}

/// Error for a line's quantity text, or null.
String? validateQty(String? v) {
  final q = int.tryParse((v ?? '').trim());
  if (q == null) return 'Enter a whole number';
  if (q < 1) return 'At least 1';
  if (q > maxOrderQty) return 'At most $maxOrderQty';
  return null;
}

/// Error for a unit price text, or null. Zero is allowed (a free item).
String? validateUnitPrice(String? v) {
  final p = double.tryParse((v ?? '').trim());
  if (p == null) return 'Enter a price';
  if (p < 0) return 'Cannot be negative';
  if (p > 9999999) return 'Too large';
  return null;
}
