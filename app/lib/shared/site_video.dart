import 'package:material_ui/material_ui.dart';

import 'app_network_image.dart';
import 'site_video_stub.dart'
    if (dart.library.js_interop) 'site_video_web.dart'
    as impl;

/// A silent, looping background video (autoplay, no controls), like a moving
/// photo. Shows the [posterUrl] image instead when the visitor has asked for
/// reduced motion, and outside the browser (tests).
///
/// With [controls], it is instead a player the visitor started: it plays at
/// once, with the browser's own controls, even with reduced motion.
class SiteVideo extends StatelessWidget {
  const SiteVideo({
    super.key,
    required this.url,
    required this.posterUrl,
    this.semanticLabel,
    this.controls = false,
  });

  final String url;
  final String posterUrl;
  final String? semanticLabel;
  final bool controls;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (controls) {
      return Semantics(
        label: semanticLabel,
        child: impl.buildSiteVideo(url, posterUrl, controls: true),
      );
    }
    final child = still
        ? AppNetworkImage(url: posterUrl)
        : impl.buildSiteVideo(url, posterUrl);
    return Semantics(
      image: true,
      label: semanticLabel,
      child: ExcludeSemantics(child: child),
    );
  }
}
