import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import 'order_detail.dart';
import 'order_models.dart';

class OrderException implements Exception {
  const OrderException(this.message, {this.insufficientStock = false});
  final String message;

  /// The server refused because a product has less stock than the order needs.
  final bool insufficientStock;
  @override
  String toString() => message;
}

/// Admin access to orders. Functions are injected so tests stay offline.
class OrdersRepository {
  OrdersRepository({
    this.fetchCatalog,
    this.callCreate,
    this.fetchOrder,
    this.callConfirm,
    this.fetchReceipt,
    this.fetchOrders,
  });

  final Future<List<Map<String, dynamic>>> Function()? fetchCatalog;

  /// Calls the `create_order` RPC and returns the new order id.
  final Future<String> Function(Map<String, dynamic> params)? callCreate;

  final Future<Map<String, dynamic>?> Function(String id)? fetchOrder;

  /// Calls the `confirm_order` RPC.
  final Future<void> Function(String id)? callConfirm;

  /// Calls the `generate-receipt` Edge Function and returns its JSON.
  final Future<Map<String, dynamic>> Function(String id)? fetchReceipt;

  final Future<List<Map<String, dynamic>>> Function(int limit)? fetchOrders;

  /// Newest first, at most [limit].
  Future<List<OrderSummary>> orders({int limit = 500}) async =>
      (await fetchOrders!(limit)).map(OrderSummary.fromJson).toList();

  /// The receipt of a fulfilled order.
  Future<Receipt> receipt(String id) async =>
      Receipt.fromJson(await fetchReceipt!(id));

  /// One order with its lines and current stock, or null if it does not exist.
  Future<OrderDetail?> order(String id) async {
    final row = await fetchOrder!(id);
    return row == null ? null : OrderDetail.fromJson(row);
  }

  /// Fulfils a draft order: takes the stock and marks it fulfilled, all or
  /// nothing. Throws [OrderException] with a message fit to show.
  Future<void> confirm(String id) async {
    try {
      await callConfirm!(id);
    } catch (e) {
      final m = e.toString().toLowerCase();
      if (m.contains('insufficient')) {
        throw const OrderException(
          'Not enough stock to fulfil this order.',
          insufficientStock: true,
        );
      }
      if (m.contains('not authorized')) {
        throw const OrderException('You are not allowed to do that.');
      }
      if (m.contains('already')) {
        throw const OrderException(
          'This order was already fulfilled or cancelled. Refresh to see its state.',
        );
      }
      if (m.contains('not found')) {
        throw const OrderException('This order no longer exists.');
      }
      throw const OrderException(
        'Could not fulfil the order. Check your connection and try again.',
      );
    }
  }

  /// Everything that can be sold, A to Z.
  Future<List<OrderableItem>> catalog() async =>
      (await fetchCatalog!()).map(OrderableItem.fromJson).toList();

  /// Saves [draft] as a draft order (stock is not touched). Returns its id.
  Future<String> create(OrderDraft draft) async {
    final problem = draft.validate();
    if (problem != null) throw OrderException(problem);
    try {
      return await callCreate!({
        'p_customer_name': draft.customerName.trim(),
        'p_phone': draft.phone.trim(),
        'p_notes': draft.notes.trim(),
        'p_inquiry_id': draft.inquiryId,
        'p_items': [for (final l in draft.lines) l.toJson()],
      });
    } catch (e) {
      final m = e.toString().toLowerCase();
      if (m.contains('not authorized')) {
        throw const OrderException('You are not allowed to do that.');
      }
      if (m.contains('choose a variant')) {
        throw const OrderException(
          'Choose a variant for every item that has them.',
        );
      }
      if (m.contains('item not found') || m.contains('variant does not')) {
        throw const OrderException(
          'An item on this order no longer exists. Refresh and try again.',
        );
      }
      if (m.contains('lead not found')) {
        throw const OrderException(
          'The lead this order came from no longer exists.',
        );
      }
      throw const OrderException(
        'Could not create the order. Check your connection and try again.',
      );
    }
  }
}

final ordersRepositoryProvider = Provider<OrdersRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return OrdersRepository(
    fetchCatalog: () async {
      final rows = await client
          .from('catalog_items')
          .select(
            'id, name, base_price, stock_quantity, catalog_variants(id, label, price, stock_quantity, sort_order)',
          )
          .order('name');
      return List<Map<String, dynamic>>.from(rows);
    },
    fetchOrder: (id) => client
        .from('orders')
        .select(
          '*, order_items(id, item_id, variant_id, qty, unit_price, catalog_items(name, stock_quantity), catalog_variants(label, stock_quantity))',
        )
        .eq('id', id)
        .maybeSingle(),
    fetchOrders: (limit) async {
      final rows = await client
          .from('orders')
          .select('id, customer_name, phone, status, total, created_at')
          .order('created_at', ascending: false)
          .limit(limit);
      return List<Map<String, dynamic>>.from(rows);
    },
    fetchReceipt: (id) async {
      final res = await client.functions.invoke(
        'generate-receipt',
        body: {'order_id': id},
      );
      return Map<String, dynamic>.from(res.data as Map);
    },
    callConfirm: (id) async {
      await client.rpc('confirm_order', params: {'p_order_id': id});
    },
    callCreate: (params) async {
      final id = await client.rpc('create_order', params: params);
      return id as String;
    },
  );
});

final orderableItemsProvider = FutureProvider<List<OrderableItem>>(
  (ref) => ref.watch(ordersRepositoryProvider).catalog(),
);

final orderDetailProvider = FutureProvider.family<OrderDetail?, String>(
  (ref, id) => ref.watch(ordersRepositoryProvider).order(id),
);

final receiptProvider = FutureProvider.family<Receipt, String>(
  (ref, id) => ref.watch(ordersRepositoryProvider).receipt(id),
);

final adminOrdersProvider = FutureProvider<List<OrderSummary>>(
  (ref) => ref.watch(ordersRepositoryProvider).orders(),
);
