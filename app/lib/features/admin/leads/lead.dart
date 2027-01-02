/// Where a lead is in the follow-up. Matches the `status` check in the database.
enum LeadStatus {
  newLead('new', 'New'),
  contacted('contacted', 'Contacted'),
  quoted('quoted', 'Quoted'),
  completed('completed', 'Completed');

  const LeadStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static LeadStatus fromDb(String? v) {
    for (final s in values) {
      if (s.dbValue == v) return s;
    }
    return newLead;
  }

  /// The next step in the follow-up, or null when completed.
  LeadStatus? get next => index + 1 < values.length ? values[index + 1] : null;
}

/// How the lead arrived. `order` leads are old ones, from
/// the cart the site used to have.
enum LeadSource {
  inquiry('inquiry', 'Inquiry'),
  callback('callback', 'Callback'),
  visitor('visitor', 'Visitor'),
  campaign('campaign', 'Campaign'),
  order('order', 'Cart order');

  const LeadSource(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static LeadSource fromDb(String? v) {
    for (final s in values) {
      if (s.dbValue == v) return s;
    }
    return inquiry;
  }
}

/// A visitor's inquiry, callback request or old cart order, as the admin sees it.
class Lead {
  const Lead({
    required this.id,
    required this.name,
    required this.phone,
    required this.service,
    required this.source,
    required this.status,
    required this.isRead,
    required this.createdAt,
    this.email,
    this.message,
    this.preferredSlot,
  });

  factory Lead.fromJson(Map<String, dynamic> j) => Lead(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String,
    email: j['email'] as String?,
    service: (j['service_category'] as String?) ?? 'General',
    message: j['message'] as String?,
    preferredSlot: j['preferred_slot'] as String?,
    source: LeadSource.fromDb(j['source'] as String?),
    status: LeadStatus.fromDb(j['status'] as String?),
    isRead: (j['is_read'] as bool?) ?? false,
    createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
  );

  final String id;
  final String name;
  final String phone;
  final String? email;
  final String service;
  final String? message;
  final String? preferredSlot;
  final LeadSource source;
  final LeadStatus status;
  final bool isRead;
  final DateTime createdAt;

  bool get isUnread => !isRead;
}

/// One entry in a lead's timeline (`lead_events`): a status change, a note, or both.
class LeadEvent {
  const LeadEvent({
    required this.id,
    required this.createdAt,
    this.fromStatus,
    this.toStatus,
    this.note,
  });

  factory LeadEvent.fromJson(Map<String, dynamic> j) => LeadEvent(
    id: j['id'] as String,
    createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
    fromStatus: j['from_status'] as String?,
    toStatus: j['to_status'] as String?,
    note: j['note'] as String?,
  );

  final String id;
  final DateTime createdAt;
  final String? fromStatus;
  final String? toStatus;
  final String? note;

  /// An operator's note: no status on either side. Only these can be edited.
  bool get isNote => fromStatus == null && toStatus == null;

  /// True when the status actually changed.
  bool get isStatusChange => toStatus != null && toStatus != fromStatus;

  /// "New -> Contacted", or "Note" for a note-only entry.
  String get title {
    if (!isStatusChange) return 'Note';
    final to = LeadStatus.fromDb(toStatus).label;
    return fromStatus == null
        ? 'Status: $to'
        : '${LeadStatus.fromDb(fromStatus).label} → $to';
  }
}
