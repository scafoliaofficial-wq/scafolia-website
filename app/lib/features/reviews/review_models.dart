/// An approved customer review, as shown on the public site.
class Review {
  const Review({
    required this.id,
    required this.clientName,
    required this.locationCity,
    required this.serviceTag,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.isSample = false,
  });

  factory Review.fromJson(Map<String, dynamic> json) => Review(
    id: json['id'] as String,
    clientName: json['client_name'] as String,
    locationCity: json['location_city'] as String,
    serviceTag: json['service_tag'] as String,
    rating: (json['rating'] as num).toInt(),
    comment: json['comment'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    isSample: (json['is_sample'] as bool?) ?? false,
  );

  final String id;
  final String clientName;
  final String locationCity;
  final String serviceTag;

  /// 1 to 5.
  final int rating;
  final String comment;
  final DateTime createdAt;

  /// Demo content (not a real customer): shown with a "Sample" label.
  final bool isSample;
}

/// What a visitor typed into the review form.
class ReviewSubmission {
  const ReviewSubmission({
    required this.clientName,
    required this.locationCity,
    required this.serviceTag,
    required this.rating,
    required this.comment,
  });

  final String clientName;
  final String locationCity;
  final String serviceTag;
  final int rating;
  final String comment;
}

/// Average rating of [reviews], or null when there are none.
double? averageRating(List<Review> reviews) => reviews.isEmpty
    ? null
    : reviews.fold<int>(0, (sum, r) => sum + r.rating) / reviews.length;
