import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import 'quotation_models.dart';
import 'quotation_pdf.dart';

class QuotationException implements Exception {
  const QuotationException(this.message);
  final String message;
  @override
  String toString() => message;
}

typedef QuotationRows = List<Map<String, dynamic>>;

/// Admin access to quotations and saved clients. Functions are injected so
/// tests stay offline.
class QuotationsRepository {
  QuotationsRepository({
    this.fetchAll,
    this.fetchOne,
    this.callSave,
    this.updateStatus,
    this.deleteOne,
    this.fetchClients,
    this.deleteClientRow,
    this.fetchSettings,
    this.upsertSettings,
  });

  final Future<QuotationRows> Function()? fetchAll;
  final Future<Map<String, dynamic>?> Function(String id)? fetchOne;

  /// Calls the `save_quotation` RPC and returns the quotation id.
  final Future<String> Function(Map<String, dynamic> params)? callSave;

  /// These three return how many rows changed (0 when gone or not allowed).
  final Future<int> Function(String id, String status)? updateStatus;
  final Future<int> Function(String id)? deleteOne;
  final Future<int> Function(String id)? deleteClientRow;

  final Future<QuotationRows> Function()? fetchClients;
  final Future<Map<String, dynamic>?> Function()? fetchSettings;
  final Future<void> Function(Map<String, dynamic> row)? upsertSettings;

  /// Highest number first.
  Future<List<QuotationSummary>> all() async =>
      (await fetchAll!()).map(QuotationSummary.fromJson).toList();

  Future<Quotation?> one(String id) async {
    final row = await fetchOne!(id);
    return row == null ? null : Quotation.fromJson(row);
  }

  /// Saved clients, A to Z.
  Future<List<Client>> clients() async =>
      (await fetchClients!()).map(Client.fromJson).toList();

  Future<QuotationSettings> settings() async =>
      QuotationSettings.fromJson(await fetchSettings!() ?? const {});

  /// Saves [q] and its client together. Returns the quotation id.
  Future<String> save(Quotation q) async {
    try {
      return await callSave!({
        'p_id': q.id,
        'p_data': q.toJson(),
        'p_items': [for (final l in q.lines) l.toJson()],
      });
    } catch (e) {
      final m = e.toString().toLowerCase();
      throw QuotationException(
        m.contains('not authorized')
            ? 'You are not allowed to do that.'
            : m.contains('number already used')
            ? 'Another quotation already has this number.'
            : m.contains('quotation not found')
            ? 'This quotation no longer exists.'
            : m.contains('discount is more')
            ? 'The discount is more than the subtotal.'
            : 'Could not save the quotation. Check your connection and try '
                  'again.',
      );
    }
  }

  Future<void> setStatus(String id, QuotationStatus status) =>
      _change(() => updateStatus!(id, status.dbValue), 'quotation');

  Future<void> delete(String id) => _change(() => deleteOne!(id), 'quotation');

  /// Quotations already made for the client are kept.
  Future<void> deleteClient(String id) =>
      _change(() => deleteClientRow!(id), 'client');

  Future<void> saveSettings(QuotationSettings s) async {
    try {
      await upsertSettings!(s.toJson());
    } catch (_) {
      throw const QuotationException(_offline);
    }
  }

  static const _offline =
      'Could not save. Check your connection and try again.';

  Future<void> _change(Future<int> Function() f, String what) async {
    final int n;
    try {
      n = await f();
    } catch (_) {
      throw const QuotationException(_offline);
    }
    if (n == 0) throw QuotationException('This $what no longer exists.');
  }
}

final quotationsRepositoryProvider = Provider<QuotationsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return QuotationsRepository(
    fetchAll: () async => QuotationRows.from(
      await client
          .from('quotations')
          .select(
            'id, quote_no, quote_date, status, client_name, client_phone, subject, total',
          )
          .order('quote_no', ascending: false)
          .limit(1000),
    ),
    fetchOne: (id) => client
        .from('quotations')
        .select('*, quotation_items(*)')
        .eq('id', id)
        .maybeSingle(),
    callSave: (params) async =>
        await client.rpc('save_quotation', params: params) as String,
    updateStatus: (id, status) async =>
        (await client
                .from('quotations')
                .update({'status': status})
                .eq('id', id)
                .select('id'))
            .length,
    deleteOne: (id) async =>
        (await client.from('quotations').delete().eq('id', id).select('id'))
            .length,
    fetchClients: () async => QuotationRows.from(
      await client.from('clients').select().order('name').limit(1000),
    ),
    deleteClientRow: (id) async =>
        (await client.from('clients').delete().eq('id', id).select('id'))
            .length,
    fetchSettings: () =>
        client.from('quotation_settings').select().eq('id', 1).maybeSingle(),
    upsertSettings: (row) => client.from('quotation_settings').upsert(row),
  );
});

final quotationsProvider = FutureProvider<List<QuotationSummary>>(
  (ref) => ref.watch(quotationsRepositoryProvider).all(),
);

final clientsProvider = FutureProvider<List<Client>>(
  (ref) => ref.watch(quotationsRepositoryProvider).clients(),
);

final quotationSettingsProvider = FutureProvider<QuotationSettings>(
  (ref) => ref.watch(quotationsRepositoryProvider).settings(),
);

final quotationProvider = FutureProvider.autoDispose.family<Quotation?, String>(
  (ref, id) => ref.watch(quotationsRepositoryProvider).one(id),
);

/// The finished PDF of a saved quotation. Built as soon as its page opens:
/// browsers only allow sharing right after a tap, with the file ready.
final quotationPdfProvider = FutureProvider.autoDispose
    .family<Uint8List, String>((ref, id) async {
      final q = await ref.watch(quotationProvider(id).future);
      if (q == null) throw const QuotationException('Quotation not found');
      final business = await ref.watch(quotationSettingsProvider.future);
      final logo = await rootBundle.load('assets/quotation/logo.jpg');
      return buildQuotationPdf(q, business, logo: Uint8List.sublistView(logo));
    });
