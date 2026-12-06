import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';

/// Longest message the database accepts (see inquiry_msg_len).
const int maxInquiryMessageLength = 2000;

/// Writes one row to `client_inquiries`. Faked in tests.
typedef InquiryInsert = Future<void> Function(Map<String, dynamic> row);

/// Saves a copy of each WhatsApp order in the admin's lead list, so an order
/// is not lost if the customer never presses send in WhatsApp.
class OrderRepository {
  OrderRepository(this._insert);
  final InquiryInsert _insert;

  /// Creates a lead with source `order`. [message] is cut to the database limit.
  Future<void> submit({
    required String name,
    required String phone,
    required String message,
  }) {
    final text = message.length <= maxInquiryMessageLength
        ? message
        : '${message.substring(0, maxInquiryMessageLength - 1)}…';
    return _insert({
      'name': name,
      'phone': phone,
      'message': text,
      'source': 'order',
    });
  }
}

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  // No .select(): visitors may insert leads but cannot read them back.
  return OrderRepository((row) async {
    await client.from('client_inquiries').insert(row);
  });
});

/// Used so a failed save never blocks the order itself.
void logOrderSaveFailure(Object error) =>
    debugPrint('Could not save order as an inquiry: $error');
