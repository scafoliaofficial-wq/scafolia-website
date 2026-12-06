/// Moderation state. Matches the `status` check in the database.
enum ReviewStatus {
  pending('pending', 'Pending'),
  approved('approved', 'Approved'),
  rejected('rejected', 'Rejected');

  const ReviewStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static ReviewStatus fromDb(String? v) {
    for (final s in values) {
      if (s.dbValue == v) return s;
    }
    return pending;
  }
}

/// A review as the admin sees it: any status, plus who wrote it.
class AdminReview {
  const AdminReview({
    required this.id,
    required this.clientName,
    required this.locationCity,
    required this.serviceTag,
    required this.rating,
    required this.comment,
    required this.status,
    required this.createdAt,
  });

  factory AdminReview.fromJson(Map<String, dynamic> j) => AdminReview(
    id: j['id'] as String,
    clientName: j['client_name'] as String,
    locationCity: j['location_city'] as String,
    serviceTag: j['service_tag'] as String,
    rating: (j['rating'] as num).toInt(),
    comment: j['comment'] as String,
    status: ReviewStatus.fromDb(j['status'] as String?),
    createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
  );

  final String id;
  final String clientName;
  final String locationCity;
  final String serviceTag;
  final int rating;
  final String comment;
  final ReviewStatus status;
  final DateTime createdAt;
}
