import '../../core/text/site_text.dart';

/// What a gallery picture shows; also the filter chips on the page.
enum GalleryGroup {
  tanks,
  plants,
  fish,
  terrariums;

  String get label => tx('gallery.group.$name');
}

/// One photo or video shipped with the site in `web/brand/gallery/`.
class GalleryItem {
  const GalleryItem(
    this.name,
    this.group,
    this.originalCaption,
    this.ratio, {
    this.isVideo = false,
  });

  /// File name without folder or extension.
  final String name;
  final GalleryGroup group;

  /// As first published; the admin can change it.
  final String originalCaption;
  String get caption => tx('gallery.item.$name');

  /// Width divided by height.
  final double ratio;
  final bool isVideo;

  /// Full-size picture; for a video, its cover.
  String get image => 'brand/gallery/$name.webp';

  /// Small picture for grids.
  String get thumbnail => 'brand/gallery/$name-s.webp';

  String get video => 'brand/gallery/$name.mp4';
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
