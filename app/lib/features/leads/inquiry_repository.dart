import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import '../../shared/customer_validation.dart';
import 'inquiry_models.dart';
import 'visitor_memory.dart';

const int maxInquiryEmailLength = 254;
const int maxInquiryMessage = 2000;

/// Writes one row to `client_inquiries`. Faked in tests.
typedef InquiryInsert = Future<void> Function(Map<String, dynamic> row);

/// Saves contact-form and callback requests as leads.
class InquiryRepository {
  InquiryRepository(this._insert);
  final InquiryInsert _insert;

  /// Saves [request].
  ///
  /// - Decoy field filled: returns [SubmitOutcome.ignoredAsBot] without saving.
  /// - Invalid input throws [ArgumentError]. The forms validate first, so this
  ///   only fires on a bug.
  /// - The database's hourly limit throws [TooManyRequestsException].
  /// - Any other failure (offline, server) is rethrown as is.
  Future<SubmitOutcome> submit(InquiryRequest request) async {
    if (request.honeypot.trim().isNotEmpty) return SubmitOutcome.ignoredAsBot;

    final nameError = validateCustomerName(request.name);
    if (nameError != null) {
      throw ArgumentError.value(request.name, 'name', nameError);
    }
    final phoneError = validateCustomerPhone(request.phone);
    if (phoneError != null) {
      throw ArgumentError.value(request.phone, 'phone', phoneError);
    }

    final email = _blankToNull(request.email);
    if (email != null && email.length > maxInquiryEmailLength) {
      throw ArgumentError.value(email, 'email', 'too long');
    }
    final message = _blankToNull(request.message);
    if (message != null && message.length > maxInquiryMessage) {
      throw ArgumentError.value(
        message.length,
        'message',
        'longer than $maxInquiryMessage',
      );
    }

    final row = <String, dynamic>{
      'name': request.name.trim(),
      'phone': request.phone.trim(),
      'email': ?email,
      'service_category': request.serviceCategory.dbValue,
      'message': ?message,
      if (request.preferredSlot != null)
        'preferred_slot': request.preferredSlot!.dbValue,
      'source': request.source.name,
      'campaign_id': ?request.campaignId,
    };

    try {
      await _insert(row);
    } catch (e) {
      if (e.toString().contains('Too many requests')) {
        throw const TooManyRequestsException();
      }
      rethrow;
    }
    return SubmitOutcome.sent;
  }

  static String? _blankToNull(String? s) {
    final t = s?.trim() ?? '';
    return t.isEmpty ? null : t;
  }
}

final inquiryRepositoryProvider = Provider<InquiryRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  // No .select(): visitors may insert leads but cannot read them back.
  return InquiryRepository((row) async {
    await client.from('client_inquiries').insert(row);
    // No need to ask for their details again.
    ref.read(visitorMemoryProvider).markSent();
  });
});
