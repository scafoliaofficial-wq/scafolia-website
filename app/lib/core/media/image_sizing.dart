/// Pixel dimensions of an image.
class ImageSize {
  const ImageSize(this.width, this.height);
  final int width;
  final int height;

  @override
  bool operator ==(Object other) =>
      other is ImageSize && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => '${width}x$height';
}

/// Scales (width, height) down so the longer side is at most [maxDimension],
/// keeping the aspect ratio. Never upscales and never returns a side below 1px.
ImageSize fitWithin(int width, int height, int maxDimension) {
  if (width <= 0 || height <= 0) {
    throw ArgumentError('Image dimensions must be positive: ${width}x$height');
  }
  if (maxDimension <= 0) {
    throw ArgumentError.value(maxDimension, 'maxDimension', 'must be positive');
  }
  final longest = width > height ? width : height;
  if (longest <= maxDimension) return ImageSize(width, height);

  final scale = maxDimension / longest;
  int scaled(int side) => (side * scale).round().clamp(1, maxDimension);
  return ImageSize(scaled(width), scaled(height));
}

/// File extension (without dot) for an uploaded file's MIME type.
String extensionForMime(String mimeType) => switch (mimeType) {
  'image/webp' => 'webp',
  'image/jpeg' => 'jpg',
  'image/png' => 'png',
  'video/mp4' => 'mp4',
  _ => throw ArgumentError.value(mimeType, 'mimeType', 'unsupported'),
};
