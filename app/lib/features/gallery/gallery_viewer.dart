import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../shared/app_network_image.dart';
import '../../shared/motion.dart';
import '../../shared/site_video.dart';
import '../theme/build_theme.dart';
import 'gallery_models.dart';
import '../../core/text/site_text.dart';

/// A gallery thumbnail. Tapping it opens the viewer on [index] of [items].
class GalleryTile extends ConsumerWidget {
  const GalleryTile({
    super.key,
    required this.items,
    required this.index,
    this.ratio,
  });

  final List<GalleryItem> items;
  final int index;

  /// Crops to this shape; the picture's own shape when null.
  final double? ratio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = items[index];
    return HoverFocus(
      builder: (context, active) => Semantics(
        button: true,
        label: item.isVideo
            ? tx('a11y.video', {'caption': item.caption})
            : item.caption,
        child: InkWell(
          onTap: () => showGalleryViewer(context, items, index),
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AspectRatio(
              aspectRatio: ratio ?? item.ratio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedScale(
                    scale: active ? 1.04 : 1,
                    duration: Motion.medium,
                    curve: Motion.settle,
                    child: LazyMedia(
                      placeholder: const ImagePlaceholder(),
                      child: AppNetworkImage(
                        url: ref.watch(mediaUrlProvider)(item.thumbnail),
                      ),
                    ),
                  ),
                  if (item.isVideo)
                    const Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xB3010206),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(
                            Icons.play_arrow,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  if (active)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: SiteColors.primary, width: 2),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [items] full screen, starting at [index].
Future<void> showGalleryViewer(
  BuildContext context,
  List<GalleryItem> items,
  int index,
) => showDialog<void>(
  context: context,
  barrierColor: const Color(0xF5010206),
  builder: (_) => GalleryViewer(items: items, initial: index),
);

/// One picture or video at a time, with arrows, arrow keys and swiping.
class GalleryViewer extends ConsumerStatefulWidget {
  const GalleryViewer({super.key, required this.items, required this.initial});
  final List<GalleryItem> items;
  final int initial;

  @override
  ConsumerState<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends ConsumerState<GalleryViewer> {
  late int _index = widget.initial;

  void _go(int by) {
    final next = _index + by;
    if (next < 0 || next >= widget.items.length) return;
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_index];
    final mediaUrl = ref.watch(mediaUrlProvider);
    final t = Theme.of(context).textTheme;

    Widget button(String tip, IconData icon, VoidCallback? onPressed) =>
        IconButton.filled(
          tooltip: tip,
          onPressed: onPressed,
          icon: Icon(icon),
          style: IconButton.styleFrom(
            backgroundColor: const Color(0x99141A14),
            foregroundColor: Colors.white,
            disabledBackgroundColor: Colors.transparent,
            disabledForegroundColor: Colors.white24,
          ),
        );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
      },
      child: Focus(
        autofocus: true,
        child: GestureDetector(
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() > 200) _go(v < 0 ? 1 : -1);
          },
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const SizedBox(width: 8),
                        Text(
                          tx('gallery.position', {
                            'number': _index + 1,
                            'total': widget.items.length,
                          }),
                          style: t.bodyMedium?.copyWith(color: Colors.white70),
                        ),
                        const Spacer(),
                        button(
                          tx('gallery.close'),
                          Icons.close,
                          () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        key: ValueKey(item.name),
                        aspectRatio: item.ratio,
                        child: item.isVideo
                            ? SiteVideo(
                                url: mediaUrl(item.video),
                                posterUrl: mediaUrl(item.image),
                                semanticLabel: item.caption,
                              )
                            // The small copy is already loaded, so something
                            // shows at once while the large one arrives.
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  AppNetworkImage(
                                    url: mediaUrl(item.thumbnail),
                                    placeholderColor: Colors.transparent,
                                  ),
                                  AppNetworkImage(
                                    url: mediaUrl(item.image),
                                    placeholderColor: Colors.transparent,
                                    semanticLabel: item.caption,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        button(
                          tx('gallery.previous'),
                          Icons.chevron_left,
                          _index > 0 ? () => _go(-1) : null,
                        ),
                        Expanded(
                          child: Text(
                            item.caption,
                            textAlign: TextAlign.center,
                            style: t.titleMedium?.copyWith(color: Colors.white),
                          ),
                        ),
                        button(
                          tx('gallery.next'),
                          Icons.chevron_right,
                          _index < widget.items.length - 1
                              ? () => _go(1)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
