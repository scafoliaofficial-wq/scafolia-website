import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/app_network_image.dart';
import '../../../core/text/site_text.dart';

class CarouselImage {
  const CarouselImage({required this.url, this.alt});

  final String url;
  final String? alt;
}

/// Swipeable gallery with dots, previous/next buttons and tap-to-zoom.
///
/// - Swipe works with touch, trackpad and mouse drag.
/// - Buttons appear only when there is more than one image, and are hidden at
///   either end.
/// - Tapping an image opens it full-screen where it can be pinched or scrolled
///   to zoom.
/// - With no images it shows the standard "no image" box.
class ImageCarousel extends StatefulWidget {
  const ImageCarousel({
    super.key,
    required this.images,
    this.fallbackLabel,
    this.aspectRatio = 4 / 3,
  });

  final List<CarouselImage> images;

  /// Screen-reader label used when an image has no alt text.
  final String? fallbackLabel;
  final double aspectRatio;

  @override
  State<ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<ImageCarousel> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  void _zoom(CarouselImage image) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: AppNetworkImage(
                  url: image.url,
                  fit: BoxFit.contain,
                  semanticLabel: image.alt ?? widget.fallbackLabel,
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: tx('a11y.close_zoom'),
                color: Colors.white,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    if (images.isEmpty) {
      return AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: const ImageErrorBox(),
      );
    }
    final multiple = images.length > 1;
    final scheme = Theme.of(context).colorScheme;

    // Arrow keys move between images while anything inside has focus. The
    // Focus itself is not a tab stop.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent || !multiple) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft && _page > 0) {
          _go(_page - 1);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
            _page < images.length - 1) {
          _go(_page + 1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: Stack(
          children: [
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: PageView.builder(
                controller: _controller,
                itemCount: images.length,
                onPageChanged: (p) => setState(() => _page = p),
                itemBuilder: (context, i) => Semantics(
                  button: true,
                  hint: tx('a11y.zoom'),
                  // An InkWell is focusable and answers Enter / Space, so the
                  // zoom works from the keyboard as well as by tapping.
                  child: InkWell(
                    key: ValueKey('image-$i'),
                    onTap: () => _zoom(images[i]),
                    child: AppNetworkImage(
                      url: images[i].url,
                      semanticLabel: images[i].alt ?? widget.fallbackLabel,
                    ),
                  ),
                ),
              ),
            ),
            if (multiple) ...[
              if (_page > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: _NavButton(
                    icon: Icons.chevron_left,
                    tooltip: tx('a11y.previous_image'),
                    onPressed: () => _go(_page - 1),
                  ),
                ),
              if (_page < images.length - 1)
                Align(
                  alignment: Alignment.centerRight,
                  child: _NavButton(
                    icon: Icons.chevron_right,
                    tooltip: tx('a11y.next_image'),
                    onPressed: () => _go(_page + 1),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 8,
                child: Semantics(
                  label: tx('a11y.image_position', {
                    'number': _page + 1,
                    'total': images.length,
                  }),
                  excludeSemantics: true,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < images.length; i++)
                        AnimatedContainer(
                          key: ValueKey('dot-$i'),
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 18 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: i == _page ? scheme.primary : Colors.white70,
                            border: Border.all(
                              color: Colors.black26,
                              width: 0.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: IconButton.filledTonal(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: onPressed,
    ),
  );
}
