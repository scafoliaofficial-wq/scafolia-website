import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/media/media_url.dart';
import '../core/media/recent_uploads.dart';
import 'app_network_image.dart';

/// A stored photo in the admin. Tapping it opens the whole photo, large.
/// One that was just uploaded shows at once, without downloading it again.
class AdminPhoto extends ConsumerWidget {
  const AdminPhoto({
    super.key,
    required this.path,
    required this.label,
    this.aspectRatio = 1,
  });

  final String path;

  /// Describes the photo, e.g. "Founder photo".
  final String label;
  final double aspectRatio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(mediaUrlProvider)(path);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _StoredImage(path: path, url: url, label: label),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) =>
                      _PhotoDialog(path: path, url: url, label: label),
                ),
                child: Semantics(button: true, label: 'Enlarge $label'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoredImage extends StatelessWidget {
  const _StoredImage({
    required this.path,
    required this.url,
    required this.label,
    this.fit = BoxFit.cover,
  });

  final String path;
  final String url;
  final String label;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final network = AppNetworkImage(url: url, fit: fit, semanticLabel: label);
    final bytes = RecentUploads.of(path);
    if (bytes == null) return network;
    return Image.memory(
      bytes,
      fit: fit,
      semanticLabel: label,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => network,
    );
  }
}

class _PhotoDialog extends StatelessWidget {
  const _PhotoDialog({
    required this.path,
    required this.url,
    required this.label,
  });

  final String path;
  final String url;
  final String label;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: screen.width > 1000 ? 900 : screen.width,
        height: screen.height * 0.8,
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
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InteractiveViewer(
                maxScale: 5,
                child: SizedBox.expand(
                  child: _StoredImage(
                    path: path,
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
