import '../../core/site_info.dart';

/// A photo, or a video with the still picture shown while it loads.
class HeroMedia {
  const HeroMedia({required this.image, this.video});

  final String image;
  final String? video;

  bool get isVideo => video != null;

  @override
  bool operator ==(Object other) =>
      other is HeroMedia && other.image == image && other.video == video;
  @override
  int get hashCode => Object.hash(image, video);
}

/// What fills the top section of the home page. A null choice means the admin
/// has not set one.
class HomeHero {
  const HomeHero({this.wide, this.tall});

  /// From the single `home_hero` row; no row means nothing was set.
  factory HomeHero.fromRow(Map<String, dynamic>? row) {
    HeroMedia? media(String size) {
      final image = row?['${size}_image'] as String?;
      return image == null
          ? null
          : HeroMedia(image: image, video: row?['${size}_video'] as String?);
    }

    return HomeHero(wide: media('wide'), tall: media('tall'));
  }

  static const originalWide = HeroMedia(image: SiteInfo.heroWide);
  static const originalTall = HeroMedia(image: SiteInfo.heroTall);

  /// For computers and tablets.
  final HeroMedia? wide;

  /// For phones.
  final HeroMedia? tall;

  /// What a screen shows: phones use the wide choice if they have none.
  HeroMedia mediaFor({required bool phone}) =>
      phone ? tall ?? wide ?? originalTall : wide ?? originalWide;

  Map<String, dynamic> toRow() => {
    'id': 1,
    'wide_image': wide?.image,
    'wide_video': wide?.video,
    'tall_image': tall?.image,
    'tall_video': tall?.video,
  };

  @override
  bool operator ==(Object other) =>
      other is HomeHero && other.wide == wide && other.tall == tall;
  @override
  int get hashCode => Object.hash(wide, tall);
}
