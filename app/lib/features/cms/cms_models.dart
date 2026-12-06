// Models for the public CMS tables. Plain classes mapped from snake_case rows.

class FounderProfile {
  const FounderProfile({
    this.name = '',
    this.headline,
    this.bio,
    this.credentials,
    this.photoPath,
  });

  factory FounderProfile.fromJson(Map<String, dynamic> j) => FounderProfile(
    name: (j['name'] as String?) ?? '',
    headline: j['headline'] as String?,
    bio: j['bio'] as String?,
    credentials: j['credentials'] as String?,
    photoPath: j['photo_path'] as String?,
  );

  final String name;
  final String? headline;
  final String? bio;
  final String? credentials;
  final String? photoPath;

  /// The seeded row is empty until the owner fills it in.
  bool get isEmpty =>
      name.isEmpty && (bio ?? '').isEmpty && (headline ?? '').isEmpty;
}

class Milestone {
  const Milestone({
    required this.label,
    required this.value,
    this.suffix = '+',
    this.isSample = false,
  });

  factory Milestone.fromJson(Map<String, dynamic> j) => Milestone(
    label: j['label'] as String,
    value: (j['value'] as num).toInt(),
    suffix: (j['suffix'] as String?) ?? '',
    isSample: (j['is_sample'] as bool?) ?? false,
  );

  final String label;
  final int value;
  final String suffix;

  /// Demo figure, not a verified result.
  final bool isSample;
}

class PressHighlight {
  const PressHighlight({
    required this.title,
    this.source,
    this.url,
    this.publishedOn,
  });

  factory PressHighlight.fromJson(Map<String, dynamic> j) => PressHighlight(
    title: j['title'] as String,
    source: j['source'] as String?,
    url: j['url'] as String?,
    publishedOn: j['published_on'] == null
        ? null
        : DateTime.parse(j['published_on'] as String),
  );

  final String title;
  final String? source;
  final String? url;
  final DateTime? publishedOn;
}

enum PortfolioStyle {
  nature('nature', 'Nature Aquarium'),
  iwagumi('iwagumi', 'Iwagumi'),
  dutch('dutch', 'Dutch'),
  goldfishBiotope('goldfish_biotope', 'Goldfish Biotope'),
  marineReef('marine_reef', 'Marine Reef'),
  paludarium('paludarium', 'Paludarium'),
  terrarium('terrarium', 'Terrarium');

  const PortfolioStyle(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static PortfolioStyle? fromDb(String? v) {
    for (final s in values) {
      if (s.dbValue == v) return s;
    }
    return null;
  }
}

class PortfolioProject {
  const PortfolioProject({
    required this.id,
    required this.title,
    required this.style,
    this.description,
    this.imagePath,
    this.tankSize,
    this.isSample = false,
  });

  factory PortfolioProject.fromJson(Map<String, dynamic> j) => PortfolioProject(
    id: j['id'] as String,
    title: j['title'] as String,
    style:
        PortfolioStyle.fromDb(j['style'] as String?) ??
        PortfolioStyle.goldfishBiotope,
    description: j['description'] as String?,
    imagePath: j['image_path'] as String?,
    tankSize: j['tank_size'] as String?,
    isSample: (j['is_sample'] as bool?) ?? false,
  );

  final String id;
  final String title;
  final PortfolioStyle style;
  final String? description;
  final String? imagePath;
  final String? tankSize;

  /// Demo project text (title, size, description) to be replaced.
  final bool isSample;
}

class Transformation {
  const Transformation({
    required this.id,
    required this.beforePath,
    required this.afterPath,
    this.caption,
    this.isSample = false,
  });

  factory Transformation.fromJson(Map<String, dynamic> j) => Transformation(
    id: j['id'] as String,
    beforePath: j['before_path'] as String,
    afterPath: j['after_path'] as String,
    caption: j['caption'] as String?,
    isSample: (j['is_sample'] as bool?) ?? false,
  );

  final String id;
  final String beforePath;
  final String afterPath;
  final String? caption;
  final bool isSample;
}

class AmcTier {
  const AmcTier({
    required this.id,
    required this.name,
    this.priceText,
    this.features = const [],
    this.isSample = false,
  });

  factory AmcTier.fromJson(Map<String, dynamic> j) {
    final raw = j['features'];
    return AmcTier(
      id: j['id'] as String,
      name: j['name'] as String,
      priceText: j['price_text'] as String?,
      // features is jsonb: normally a list of strings; ignore anything else.
      features: raw is List ? raw.whereType<String>().toList() : const [],
      isSample: (j['is_sample'] as bool?) ?? false,
    );
  }

  final String id;
  final String name;
  final String? priceText;
  final List<String> features;

  /// Demo plan and price, not a real offer.
  final bool isSample;
}
