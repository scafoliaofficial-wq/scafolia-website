import '../../cms/cms_models.dart' show PortfolioStyle;

// Admin-side CMS rows. Unlike the public models these carry the row id and
// sort position so they can be edited, reordered and deleted.

class FounderDraft {
  const FounderDraft({
    this.name = '',
    this.headline = '',
    this.bio = '',
    this.credentials = '',
    this.photoPath,
  });

  factory FounderDraft.fromJson(Map<String, dynamic> j) => FounderDraft(
    name: (j['name'] as String?) ?? '',
    headline: (j['headline'] as String?) ?? '',
    bio: (j['bio'] as String?) ?? '',
    credentials: (j['credentials'] as String?) ?? '',
    photoPath: j['photo_path'] as String?,
  );

  final String name;
  final String headline;
  final String bio;
  final String credentials;
  final String? photoPath;

  FounderDraft copyWith({
    String? name,
    String? headline,
    String? bio,
    String? credentials,
    String? photoPath,
    bool clearPhoto = false,
  }) => FounderDraft(
    name: name ?? this.name,
    headline: headline ?? this.headline,
    bio: bio ?? this.bio,
    credentials: credentials ?? this.credentials,
    photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
  );

  String? _opt(String v) => v.trim().isEmpty ? null : v.trim();

  /// The single row, id 1.
  Map<String, dynamic> toRow() => {
    'id': 1,
    'name': name.trim(),
    'headline': _opt(headline),
    'bio': _opt(bio),
    'credentials': _opt(credentials),
    'photo_path': photoPath,
  };
}

String? validateFounderName(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter the founder name';
  if (t.length > 100) return 'At most 100 characters';
  return null;
}

String? validateMaxLength(String? v, int max) =>
    (v ?? '').trim().length > max ? 'At most $max characters' : null;

class AdminMilestone {
  const AdminMilestone({
    required this.id,
    required this.label,
    required this.value,
    this.suffix = '',
    required this.sortOrder,
  });

  factory AdminMilestone.fromJson(Map<String, dynamic> j) => AdminMilestone(
    id: j['id'] as String,
    label: j['label'] as String,
    value: (j['value'] as num).toInt(),
    suffix: (j['suffix'] as String?) ?? '',
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String label;
  final int value;
  final String suffix;
  final int sortOrder;
}

String? validateMilestoneLabel(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a label';
  if (t.length > 60) return 'At most 60 characters';
  return null;
}

String? validateMilestoneValue(String? v) {
  final n = int.tryParse((v ?? '').trim());
  if (n == null) return 'Enter a whole number';
  if (n < 0) return 'Cannot be negative';
  if (n > 1000000000) return 'Too large';
  return null;
}

String? validateMilestoneSuffix(String? v) =>
    (v ?? '').trim().length > 8 ? 'At most 8 characters' : null;

class AdminPress {
  const AdminPress({
    required this.id,
    required this.title,
    this.source,
    this.url,
    this.publishedOn,
    required this.sortOrder,
  });

  factory AdminPress.fromJson(Map<String, dynamic> j) => AdminPress(
    id: j['id'] as String,
    title: j['title'] as String,
    source: j['source'] as String?,
    url: j['url'] as String?,
    publishedOn: j['published_on'] == null
        ? null
        : DateTime.parse(j['published_on'] as String),
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String title;
  final String? source;
  final String? url;
  final DateTime? publishedOn;
  final int sortOrder;
}

String? validatePressTitle(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a title';
  if (t.length > 200) return 'At most 200 characters';
  return null;
}

/// Optional link; when given it must be an http(s) address (it is opened by
/// visitors, so other schemes such as javascript: are refused).
String? validatePressUrl(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  if (t.length > 500) return 'At most 500 characters';
  final u = Uri.tryParse(t);
  if (u == null ||
      !(u.scheme == 'http' || u.scheme == 'https') ||
      u.host.isEmpty) {
    return 'Enter a full web address starting with https://';
  }
  return null;
}

String? validatePressDate(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  final d = DateTime.tryParse(t);
  if (d == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(t)) {
    return 'Use the format YYYY-MM-DD';
  }
  // DateTime.tryParse rolls 2026-02-31 into March; reject that.
  if (d.year != int.parse(t.substring(0, 4)) ||
      d.month != int.parse(t.substring(5, 7)) ||
      d.day != int.parse(t.substring(8, 10))) {
    return 'That date does not exist';
  }
  return null;
}

/// What the admin types for a portfolio project.
class ProjectDraft {
  const ProjectDraft({
    this.title = '',
    this.style = PortfolioStyle.goldfishBiotope,
    this.description = '',
    this.tankSize = '',
    this.imagePath,
    this.isPublished = true,
  });

  final String title;
  final PortfolioStyle style;
  final String description;
  final String tankSize;
  final String? imagePath;
  final bool isPublished;

  String? validate() =>
      validateProjectTitle(title) ??
      validateMaxLength(description, 2000) ??
      validateMaxLength(tankSize, 40);

  String? _opt(String v) => v.trim().isEmpty ? null : v.trim();

  Map<String, dynamic> toRow() => {
    'title': title.trim(),
    'style': style.dbValue,
    'description': _opt(description),
    'tank_size': _opt(tankSize),
    'image_path': imagePath,
    'is_published': isPublished,
  };
}

String? validateProjectTitle(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a title';
  if (t.length > 120) return 'At most 120 characters';
  return null;
}

class AdminProject {
  const AdminProject({
    required this.id,
    required this.title,
    required this.style,
    this.description,
    this.tankSize,
    this.imagePath,
    required this.isPublished,
    required this.sortOrder,
  });

  factory AdminProject.fromJson(Map<String, dynamic> j) => AdminProject(
    id: j['id'] as String,
    title: j['title'] as String,
    style:
        PortfolioStyle.fromDb(j['style'] as String?) ??
        PortfolioStyle.goldfishBiotope,
    description: j['description'] as String?,
    tankSize: j['tank_size'] as String?,
    imagePath: j['image_path'] as String?,
    isPublished: (j['is_published'] as bool?) ?? true,
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String title;
  final PortfolioStyle style;
  final String? description;
  final String? tankSize;
  final String? imagePath;
  final bool isPublished;
  final int sortOrder;

  ProjectDraft toDraft() => ProjectDraft(
    title: title,
    style: style,
    description: description ?? '',
    tankSize: tankSize ?? '',
    imagePath: imagePath,
    isPublished: isPublished,
  );
}

/// What the admin enters for a before/after pair. Both photos are required.
class TransformationDraft {
  const TransformationDraft({
    this.caption = '',
    this.beforePath,
    this.afterPath,
    this.isPublished = true,
  });

  final String caption;
  final String? beforePath;
  final String? afterPath;
  final bool isPublished;

  String? validate() {
    if (beforePath == null) return 'Upload the before photo.';
    if (afterPath == null) return 'Upload the after photo.';
    return validateMaxLength(caption, 200);
  }

  Map<String, dynamic> toRow() => {
    'caption': caption.trim().isEmpty ? null : caption.trim(),
    'before_path': beforePath,
    'after_path': afterPath,
    'is_published': isPublished,
  };
}

class AdminTransformation {
  const AdminTransformation({
    required this.id,
    this.caption,
    required this.beforePath,
    required this.afterPath,
    required this.isPublished,
    required this.sortOrder,
  });

  factory AdminTransformation.fromJson(Map<String, dynamic> j) =>
      AdminTransformation(
        id: j['id'] as String,
        caption: j['caption'] as String?,
        beforePath: j['before_path'] as String,
        afterPath: j['after_path'] as String,
        isPublished: (j['is_published'] as bool?) ?? true,
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
      );

  final String id;
  final String? caption;
  final String beforePath;
  final String afterPath;
  final bool isPublished;
  final int sortOrder;

  TransformationDraft toDraft() => TransformationDraft(
    caption: caption ?? '',
    beforePath: beforePath,
    afterPath: afterPath,
    isPublished: isPublished,
  );
}

const maxTierFeatures = 20;
const maxTierPriceText = 300;

/// What the admin enters for an AMC (maintenance plan) tier.
class TierDraft {
  const TierDraft({
    this.name = '',
    this.priceText = '',
    this.features = const [],
    this.isPublished = true,
  });

  final String name;
  final String priceText;
  final List<String> features;
  final bool isPublished;

  /// Features with blanks dropped and whitespace trimmed.
  List<String> get cleanFeatures => [
    for (final f in features)
      if (f.trim().isNotEmpty) f.trim(),
  ];

  String? validate() {
    final n = name.trim();
    if (n.isEmpty) return 'Enter a tier name';
    if (n.length > 60) return 'Name: at most 60 characters';
    if (priceText.trim().length > maxTierPriceText) {
      return 'Price: at most $maxTierPriceText characters';
    }
    final fs = cleanFeatures;
    if (fs.length > maxTierFeatures) return 'At most $maxTierFeatures features';
    if (fs.any((f) => f.length > 120)) {
      return 'Each feature: at most 120 characters';
    }
    return null;
  }

  Map<String, dynamic> toRow() => {
    'name': name.trim(),
    'price_text': priceText.trim().isEmpty ? null : priceText.trim(),
    'features': cleanFeatures,
    'is_published': isPublished,
  };
}

String? validateTierName(String? v) {
  final n = (v ?? '').trim();
  if (n.isEmpty) return 'Enter a tier name';
  if (n.length > 60) return 'At most 60 characters';
  return null;
}

class AdminTier {
  const AdminTier({
    required this.id,
    required this.name,
    this.priceText,
    this.features = const [],
    required this.isPublished,
    required this.sortOrder,
  });

  factory AdminTier.fromJson(Map<String, dynamic> j) {
    final raw = j['features'];
    return AdminTier(
      id: j['id'] as String,
      name: j['name'] as String,
      priceText: j['price_text'] as String?,
      features: raw is List ? raw.whereType<String>().toList() : const [],
      isPublished: (j['is_published'] as bool?) ?? true,
      sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final String? priceText;
  final List<String> features;
  final bool isPublished;
  final int sortOrder;

  TierDraft toDraft() => TierDraft(
    name: name,
    priceText: priceText ?? '',
    features: features,
    isPublished: isPublished,
  );
}
