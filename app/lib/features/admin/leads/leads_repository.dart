import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import 'lead.dart';

const maxStatusNote = 500;

class LeadStatusException implements Exception {
  const LeadStatusException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Admin access to `client_inquiries` and `lead_events` (row-level security
/// lets only admins read or change them).
class LeadsRepository {
  LeadsRepository(
    this.fetch, {
    this.fetchOne,
    this.fetchEvents,
    this.setRead,
    this.setStatus,
    this.insertNote,
    this.updateNote,
  });

  final Future<List<Map<String, dynamic>>> Function(int limit) fetch;
  final Future<Map<String, dynamic>?> Function(String id)? fetchOne;
  final Future<List<Map<String, dynamic>>> Function(String leadId)? fetchEvents;
  final Future<void> Function(String id)? setRead;
  final Future<void> Function(String id, String to, String note)? setStatus;
  final Future<void> Function(String leadId, String note)? insertNote;
  final Future<void> Function(String eventId, String note)? updateNote;

  /// Newest first, at most [limit].
  Future<List<Lead>> leads({int limit = 500}) async =>
      (await fetch(limit)).map(Lead.fromJson).toList();

  /// One lead, or null if it does not exist.
  Future<Lead?> lead(String id) async {
    final row = await fetchOne!(id);
    return row == null ? null : Lead.fromJson(row);
  }

  /// Timeline of a lead, oldest first.
  Future<List<LeadEvent>> events(String leadId) async =>
      (await fetchEvents!(leadId)).map(LeadEvent.fromJson).toList();

  /// Marks a lead as read (opened by an admin).
  Future<void> markRead(String id) => setRead!(id);

  String _checkedNote(String note) {
    final n = note.trim();
    if (n.isEmpty) throw const LeadStatusException('Please write a note.');
    if (n.length > maxStatusNote) {
      throw const LeadStatusException('Note is too long.');
    }
    return n;
  }

  /// Adds an operator note to a lead's timeline.
  Future<void> addNote(String leadId, String note) async {
    final n = _checkedNote(note);
    try {
      await insertNote!(leadId, n);
    } catch (_) {
      throw const LeadStatusException(
        'Could not save the note. Check your connection and try again.',
      );
    }
  }

  /// Changes the text of an existing note (not a status change).
  Future<void> editNote(String eventId, String note) async {
    final n = _checkedNote(note);
    try {
      await updateNote!(eventId, n);
    } catch (_) {
      throw const LeadStatusException(
        'Could not save the note. Check your connection and try again.',
      );
    }
  }

  /// Moves a lead to [to]. A note is required; the server logs both in the
  /// timeline. Throws [LeadStatusException] with a message fit to show.
  Future<void> changeStatus(String id, LeadStatus to, String note) async {
    final n = note.trim();
    if (n.isEmpty) throw const LeadStatusException('Please add a note.');
    if (n.length > maxStatusNote) {
      throw const LeadStatusException('Note is too long.');
    }
    try {
      await setStatus!(id, to.dbValue, n);
    } catch (e) {
      final m = e.toString().toLowerCase();
      if (m.contains('not authorized')) {
        throw const LeadStatusException('You are not allowed to do that.');
      }
      if (m.contains('already')) {
        throw const LeadStatusException(
          'The lead already has that status. Refresh and try again.',
        );
      }
      if (m.contains('not found')) {
        throw const LeadStatusException('This lead no longer exists.');
      }
      throw const LeadStatusException(
        'Could not change the status. Check your connection and try again.',
      );
    }
  }
}

final leadsRepositoryProvider = Provider<LeadsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return LeadsRepository(
    (limit) async {
      final rows = await client
          .from('client_inquiries')
          .select()
          .order('created_at', ascending: false)
          .limit(limit);
      return List<Map<String, dynamic>>.from(rows);
    },
    fetchOne: (id) =>
        client.from('client_inquiries').select().eq('id', id).maybeSingle(),
    fetchEvents: (leadId) async {
      final rows = await client
          .from('lead_events')
          .select()
          .eq('inquiry_id', leadId)
          .order('created_at');
      return List<Map<String, dynamic>>.from(rows);
    },
    setRead: (id) async {
      await client
          .from('client_inquiries')
          .update({'is_read': true})
          .eq('id', id);
    },
    insertNote: (leadId, note) async {
      await client.from('lead_events').insert({
        'inquiry_id': leadId,
        'note': note,
      });
    },
    updateNote: (eventId, note) async {
      final rows = await client
          .from('lead_events')
          .update({'note': note})
          .eq('id', eventId)
          .select('id');
      if (rows.isEmpty) throw StateError('note not updated');
    },
    setStatus: (id, to, note) async {
      await client.rpc(
        'change_lead_status',
        params: {'p_lead_id': id, 'p_to': to, 'p_note': note},
      );
    },
  );
});

final adminLeadsProvider = FutureProvider<List<Lead>>(
  (ref) => ref.watch(leadsRepositoryProvider).leads(),
);

final leadDetailProvider = FutureProvider.family<Lead?, String>(
  (ref, id) => ref.watch(leadsRepositoryProvider).lead(id),
);

final leadEventsProvider = FutureProvider.family<List<LeadEvent>, String>(
  (ref, id) => ref.watch(leadsRepositoryProvider).events(id),
);

/// Unread leads pushed by Supabase Realtime (row-level security means only
/// admins receive them). Overridable in tests with a plain stream.
final unreadLeadRowsProvider = Provider<Stream<List<Map<String, dynamic>>>>((
  ref,
) {
  final client = ref.watch(supabaseClientProvider);
  return client
      .from('client_inquiries')
      .stream(primaryKey: ['id'])
      .eq('is_read', false);
});

/// How many leads are unread, kept live. A stream error keeps the last count.
final unreadLeadCountProvider = StreamProvider<int>((ref) {
  return ref
      .watch(unreadLeadRowsProvider)
      .map((rows) => rows.length)
      .handleError((Object e) => debugPrint('Unread leads realtime error: $e'));
});
