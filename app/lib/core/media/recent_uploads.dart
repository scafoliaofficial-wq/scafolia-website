import 'dart:typed_data';

/// Photos uploaded since the page was opened, by stored path. The admin shows
/// them from memory, so a preview appears at once instead of after a download.
abstract final class RecentUploads {
  static const _max = 20;
  static final _bytes = <String, Uint8List>{};

  static Uint8List? of(String path) => _bytes[path];

  static void add(String path, Uint8List bytes) {
    _bytes.remove(path);
    _bytes[path] = bytes;
    if (_bytes.length > _max) _bytes.remove(_bytes.keys.first);
  }
}
