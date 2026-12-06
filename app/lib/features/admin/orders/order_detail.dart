/// Where an order is. Matches the `status` check in the database.
enum OrderStatus {
  draft('draft', 'Draft'),
  fulfilled('fulfilled', 'Fulfilled'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static OrderStatus fromDb(String? v) {
    for (final s in values) {
      if (s.dbValue == v) return s;
    }
    return draft;
  }
}

/// A saved order line, with the stock the product has right now.
class OrderDetailLine {
  const OrderDetailLine({
    required this.itemId,
    this.variantId,
    required this.name,
    this.variantLabel,
    required this.qty,
    required this.unitPrice,
    required this.stock,
  });

  factory OrderDetailLine.fromJson(Map<String, dynamic> j) {
    final item = (j['catalog_items'] as Map?) ?? const {};
    final variant = j['catalog_variants'] as Map?;
    final variantId = j['variant_id'] as String?;
    final Map stockSource = variantId != null ? (variant ?? const {}) : item;
    return OrderDetailLine(
      itemId: j['item_id'] as String,
      variantId: variantId,
      name: (item['name'] as String?) ?? 'Removed item',
      variantLabel: variant?['label'] as String?,
      qty: (j['qty'] as num).toInt(),
      unitPrice: (j['unit_price'] as num).toDouble(),
      // A line with a variant is limited by the variant's stock, not the item's.
      stock: (stockSource['stock_quantity'] as num?)?.toInt() ?? 0,
    );
  }

  final String itemId;
  final String? variantId;
  final String name;
  final String? variantLabel;
  final int qty;
  final double unitPrice;
  final int stock;

  String get title => variantLabel == null ? name : '$name ($variantLabel)';
  double get lineTotal => unitPrice * qty;
  String get productKey => '$itemId/${variantId ?? ''}';
}

/// A product the order asks for more of than is in stock.
class StockShortage {
  const StockShortage({
    required this.title,
    required this.needed,
    required this.available,
  });
  final String title;
  final int needed;
  final int available;

  @override
  String toString() => '$title: need $needed, have $available';
}

class OrderDetail {
  const OrderDetail({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.status,
    required this.total,
    this.notes,
    this.inquiryId,
    required this.createdAt,
    this.fulfilledAt,
    this.lines = const [],
  });

  factory OrderDetail.fromJson(Map<String, dynamic> j) {
    final items = j['order_items'];
    return OrderDetail(
      id: j['id'] as String,
      customerName: j['customer_name'] as String,
      phone: j['phone'] as String,
      status: OrderStatus.fromDb(j['status'] as String?),
      total: (j['total'] as num?)?.toDouble() ?? 0,
      notes: j['notes'] as String?,
      inquiryId: j['inquiry_id'] as String?,
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      fulfilledAt: j['fulfilled_at'] == null
          ? null
          : DateTime.parse(j['fulfilled_at'] as String).toLocal(),
      lines: items is List
          ? items
                .whereType<Map<String, dynamic>>()
                .map(OrderDetailLine.fromJson)
                .toList()
          : const [],
    );
  }

  final String id;
  final String customerName;
  final String phone;
  final OrderStatus status;
  final double total;
  final String? notes;
  final String? inquiryId;
  final DateTime createdAt;
  final DateTime? fulfilledAt;
  final List<OrderDetailLine> lines;

  bool get canFulfill => status == OrderStatus.draft;

  /// Products whose total quantity on this order is more than the stock.
  /// Lines for the same product are added together, as confirming does.
  List<StockShortage> get shortages {
    final needed = <String, int>{};
    final first = <String, OrderDetailLine>{};
    for (final l in lines) {
      needed[l.productKey] = (needed[l.productKey] ?? 0) + l.qty;
      first.putIfAbsent(l.productKey, () => l);
    }
    return [
      for (final e in needed.entries)
        if (e.value > first[e.key]!.stock)
          StockShortage(
            title: first[e.key]!.title,
            needed: e.value,
            available: first[e.key]!.stock,
          ),
    ];
  }
}

/// What the `generate-receipt` function returns for a fulfilled order.
class Receipt {
  const Receipt({required this.text, required this.whatsappUrl});

  factory Receipt.fromJson(Map<String, dynamic> j) {
    final text = j['receipt_text'];
    if (text is! String || text.trim().isEmpty) {
      throw const FormatException('receipt_text missing');
    }
    final url = j['whatsapp_url'];
    return Receipt(text: text, whatsappUrl: url is String ? url : null);
  }

  final String text;
  final String? whatsappUrl;

  /// Only a real `wa.me` link is offered; anything else is ignored.
  Uri? get whatsappUri {
    final u = Uri.tryParse(whatsappUrl ?? '');
    if (u == null || u.scheme != 'https' || u.host != 'wa.me') return null;
    return u;
  }
}

/// One row of the orders list.
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.status,
    required this.total,
    required this.createdAt,
  });

  factory OrderSummary.fromJson(Map<String, dynamic> j) => OrderSummary(
    id: j['id'] as String,
    customerName: j['customer_name'] as String,
    phone: j['phone'] as String,
    status: OrderStatus.fromDb(j['status'] as String?),
    total: (j['total'] as num?)?.toDouble() ?? 0,
    createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
  );

  final String id;
  final String customerName;
  final String phone;
  final OrderStatus status;
  final double total;
  final DateTime createdAt;
}
