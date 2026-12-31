import '../../core/text/site_text.dart';

/// What a gallery picture shows; also the filter chips on the page.
enum GalleryGroup {
  tanks,
  plants,
  fish,
  terrariums;

  String get label => tx('gallery.group.$name');
}

/// Longest caption, also enforced by the database.
const maxGalleryCaption = 160;

/// One photo or video in the gallery.
class GalleryItem {
  /// Shipped with the site in `web/brand/gallery/`. The gallery starts with
  /// these; [name] is the file name without folder or extension.
  const GalleryItem(
    this.name,
    this.group,
    this.caption,
    this.ratio, {
    bool isVideo = false,
  }) : image = 'brand/gallery/$name.webp',
       thumbnail = 'brand/gallery/$name-s.webp',
       video = isVideo ? 'brand/gallery/$name.mp4' : null,
       sortOrder = 0;

  const GalleryItem.stored({
    required String id,
    required this.group,
    required this.caption,
    required this.ratio,
    required this.image,
    required this.thumbnail,
    required this.video,
    required this.sortOrder,
  }) : name = id;

  /// From a `gallery_items` row.
  factory GalleryItem.fromRow(Map<String, dynamic> j) {
    final image = j['image_path'] as String;
    return GalleryItem.stored(
      id: j['id'] as String,
      group:
          GalleryGroup.values.asNameMap()[j['category']] ?? GalleryGroup.tanks,
      caption: (j['caption'] as String?) ?? '',
      ratio: (j['ratio'] as num?)?.toDouble() ?? 1,
      image: image,
      thumbnail: (j['thumb_path'] as String?) ?? image,
      video: j['video_path'] as String?,
      sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  /// Unique: the row's id, or the file name of a picture shipped with the site.
  final String name;
  final GalleryGroup group;

  /// May be empty.
  final String caption;

  /// Width divided by height.
  final double ratio;

  /// Full-size picture; for a video, its cover.
  final String image;

  /// Small picture for grids.
  final String thumbnail;
  final String? video;
  final int sortOrder;

  bool get isVideo => video != null;

  /// What screen readers announce.
  String get label => caption.isEmpty ? group.label : caption;
}

/// What the admin saves for a gallery photo or video.
class GalleryDraft {
  const GalleryDraft({
    required this.group,
    required this.caption,
    required this.image,
    required this.ratio,
    this.thumbnail,
    this.video,
  });

  final GalleryGroup group;
  final String caption;
  final String image;
  final String? thumbnail;
  final String? video;
  final double ratio;

  String? validate() => caption.trim().length > maxGalleryCaption
      ? 'Caption: at most $maxGalleryCaption characters'
      : null;

  Map<String, dynamic> toRow() => {
    'category': group.name,
    'caption': caption.trim(),
    'image_path': image,
    'thumb_path': thumbnail,
    'video_path': video,
    'ratio': ratio.clamp(0.1, 10),
  };
}

/// Deals [items] into [columns], each going to the shortest column so far, so
/// pictures of different shapes end at about the same height. Returns indexes.
List<List<int>> galleryColumns(List<GalleryItem> items, int columns) {
  final result = [for (var i = 0; i < columns; i++) <int>[]];
  final heights = List.filled(columns, 0.0);
  for (var i = 0; i < items.length; i++) {
    var shortest = 0;
    for (var c = 1; c < columns; c++) {
      if (heights[c] < heights[shortest] - 0.001) shortest = c;
    }
    result[shortest].add(i);
    heights[shortest] += 1 / items[i].ratio;
  }
  return result;
}
