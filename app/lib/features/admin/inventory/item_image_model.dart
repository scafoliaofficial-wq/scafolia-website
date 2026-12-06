/// A saved photo of an item, as managed by the admin.
class AdminImage {
  const AdminImage({
    required this.id,
    required this.itemId,
    required this.path,
    required this.sortOrder,
    required this.isPrimary,
    this.alt,
  });

  factory AdminImage.fromRow(Map<String, dynamic> j) => AdminImage(
    id: j['id'] as String,
    itemId: j['item_id'] as String,
    path: j['path'] as String,
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
    isPrimary: (j['is_primary'] as bool?) ?? false,
    alt: j['alt'] as String?,
  );

  final String id;
  final String itemId;

  /// Path inside the public-media bucket.
  final String path;
  final int sortOrder;
  final bool isPrimary;
  final String? alt;

  AdminImage copyWith({int? sortOrder, bool? isPrimary}) => AdminImage(
    id: id,
    itemId: itemId,
    path: path,
    sortOrder: sortOrder ?? this.sortOrder,
    isPrimary: isPrimary ?? this.isPrimary,
    alt: alt,
  );

  /// Full row for an upsert (all required columns, so it is a valid insert too).
  Map<String, dynamic> toRow() => {
    'id': id,
    'item_id': itemId,
    'path': path,
    'alt': alt,
    'sort_order': sortOrder,
    'is_primary': isPrimary,
  };
}

/// Rules that keep an item's photo list tidy. All return new lists.
///
/// - `sortOrder` always equals the position (0, 1, 2...).
/// - Exactly one photo is primary (the first one if none is marked), and none
///   when the list is empty.
abstract final class ImageOrder {
  static List<AdminImage> normalize(List<AdminImage> list) {
    if (list.isEmpty) return const [];
    final primaryIndex = list.indexWhere((i) => i.isPrimary);
    final keep = primaryIndex == -1 ? 0 : primaryIndex;
    return [
      for (var n = 0; n < list.length; n++)
        list[n].copyWith(sortOrder: n, isPrimary: n == keep),
    ];
  }

  static List<AdminImage> setPrimary(List<AdminImage> list, String id) =>
      normalize([for (final i in list) i.copyWith(isPrimary: i.id == id)]);

  static List<AdminImage> move(List<AdminImage> list, int index, int delta) {
    final to = index + delta;
    if (index < 0 || index >= list.length || to < 0 || to >= list.length) {
      return normalize(list);
    }
    final copy = [...list];
    copy.insert(to, copy.removeAt(index));
    return normalize(copy);
  }

  /// Removes [id]; if it was primary, the first remaining photo becomes primary.
  static List<AdminImage> remove(List<AdminImage> list, String id) =>
      normalize([
        for (final i in list)
          if (i.id != id) i,
      ]);
}
