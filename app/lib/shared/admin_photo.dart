import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/media/media_url.dart';
import '../core/media/recent_uploads.dart';
import 'app_network_image.dart';

/// A stored photo in the admin. Tapping it opens the whole photo, large.
/// One that was just uploaded shows at once, without downloading it again.
///
/// The frame's size never depends on the photo. In a form, pass the photo that
/// is still uploading as [uploading]: the stored one then takes its place in
/// the same frame.
class AdminPhoto extends ConsumerWidget {
  const AdminPhoto({
    super.key,
    required this.path,
    required this.label,
    this.thumbnail,
    this.uploading,
    this.height,
    this.fit = BoxFit.cover,
  }) : assert(path != null || uploading != null);

  /// The stored photo. May be null while the first one is uploading.
  final String? path;

  /// A smaller copy of [path] for the frame; the viewer shows [path].
  final String? thumbnail;

  /// Shown, dimmed, instead of [path] until the upload is done.
  final Uint8List? uploading;

  /// Describes the photo, e.g. "Founder photo".
  final String label;

  /// Height of the frame, which is as wide as its parent. Square if null.
  final double? height;

  /// [BoxFit.contain] shows the whole photo; [BoxFit.cover] suits thumbnails.
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = path;
    final url = stored == null ? null : ref.watch(mediaUrlProvider)(stored);
    final bytes =
        uploading ?? (stored == null ? null : RecentUploads.of(stored));
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          _PhotoImage(
            bytes: bytes,
            url: thumbnail == null
                ? url
                : ref.watch(mediaUrlProvider)(thumbnail!),
            label: label,
            fit: fit,
            opacity: uploading == null ? 1 : 0.6,
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () {
                // Otherwise closing the photo refocuses the text field, and
                // the keyboard and scrolling move the form.
                FocusManager.instance.primaryFocus?.unfocus();
                showDialog<void>(
                  context: context,
                  builder: (_) =>
                      _PhotoDialog(bytes: bytes, url: url, label: label),
                );
              },
              child: Semantics(button: true, label: 'Enlarge $label'),
            ),
          ),
        ],
      ),
    );
    return height == null
        ? AspectRatio(aspectRatio: 1, child: photo)
        : SizedBox(height: height, width: double.infinity, child: photo);
  }
}

class _PhotoImage extends StatelessWidget {
  const _PhotoImage({
    required this.bytes,
    required this.url,
    required this.label,
    required this.fit,
    this.opacity = 1,
  });

  final Uint8List? bytes;
  final String? url;
  final String label;
  final BoxFit fit;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final network = AppNetworkImage(url: url, fit: fit, semanticLabel: label);
    final bytes = this.bytes;
    if (bytes == null) return network;
    return Image.memory(
      bytes,
      fit: fit,
      opacity: AlwaysStoppedAnimation(opacity),
      semanticLabel: label,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => network,
    );
  }
}

class _PhotoDialog extends StatelessWidget {
  const _PhotoDialog({
    required this.bytes,
    required this.url,
    required this.label,
  });

  final Uint8List? bytes;
  final String? url;
  final String label;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        // The dialog keeps both inside the screen.
        width: screen.width > 1200 ? 1200 : screen.width,
        height: screen.height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.standard,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InteractiveViewer(
                // Turning the tablet starts again from the fitted photo.
                key: ValueKey(MediaQuery.orientationOf(context)),
                minScale: 1, // the fitted photo
                maxScale: 5,
                child: SizedBox.expand(
                  child: _PhotoImage(
                    bytes: bytes,
                    url: url,
                    label: label,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
