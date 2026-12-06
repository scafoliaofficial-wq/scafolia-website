import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// Neutral box shown while an image loads.
class ImagePlaceholder extends StatelessWidget {
  const ImagePlaceholder({super.key, this.color});

  /// Defaults to the theme's neutral container color. Dark sections pass a
  /// dark color so loading images do not flash light grey.
  final Color? color;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: color ?? Theme.of(context).colorScheme.surfaceContainerHighest,
    child: const SizedBox.expand(),
  );
}

/// Shown when there is no image, or it failed to load.
class ImageErrorBox extends StatelessWidget {
  const ImageErrorBox({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Network image with a placeholder, a friendly error state and disk/memory
/// caching. Fills the space it is given (wrap in [AspectRatio]/[SizedBox]),
/// or pass [aspectRatio].
///
/// A null or empty [url] shows the error box without making a request.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.aspectRatio,
    this.semanticLabel,
    this.alignment = Alignment.center,
    this.placeholderColor,
  });

  final String? url;
  final BoxFit fit;
  final double? aspectRatio;

  /// Focal point kept in view when [fit] crops the image.
  final Alignment alignment;

  /// Background shown while loading (see [ImagePlaceholder.color]).
  final Color? placeholderColor;

  /// Describes the image for screen readers. Null marks it decorative.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final u = url;
    Widget child = (u == null || u.isEmpty)
        ? const ImageErrorBox()
        : CachedNetworkImage(
            imageUrl: u,
            fit: fit,
            alignment: alignment,
            fadeInDuration: const Duration(milliseconds: 300),
            placeholder: (context, url) =>
                ImagePlaceholder(color: placeholderColor),
            errorWidget: (context, url, error) => const ImageErrorBox(),
          );
    if (aspectRatio != null) {
      child = AspectRatio(aspectRatio: aspectRatio!, child: child);
    }
    return Semantics(
      image: true,
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: child,
    );
  }
}
