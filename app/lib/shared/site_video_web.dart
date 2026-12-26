import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

final _registered = <String>{};

/// A muted, looping, inline <video> element. Muted + playsinline is what lets
/// browsers (including iOS Safari) autoplay it.
Widget buildSiteVideo(String url, String posterUrl) {
  final viewType = 'site-video:$url|$posterUrl';
  if (_registered.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final video = web.HTMLVideoElement()
        ..muted = true
        ..defaultMuted = true
        ..autoplay = true
        ..loop = true
        ..playsInline = true
        ..controls = false
        ..preload = 'auto'
        ..poster = posterUrl
        ..src = url;
      video
        ..setAttribute('muted', '')
        ..setAttribute('playsinline', '')
        ..setAttribute('aria-hidden', 'true');
      video.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'cover'
        ..pointerEvents = 'none';
      return video;
    });
  }
  return HtmlElementView(key: ValueKey(viewType), viewType: viewType);
}
