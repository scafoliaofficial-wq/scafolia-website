import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

final _registered = <String>{};

/// A muted, looping, inline <video> element. Muted + playsinline is what lets
/// browsers (including iOS Safari) autoplay it. With [controls], the browser's
/// play/pause/sound controls show and the visitor can use them.
Widget buildSiteVideo(String url, String posterUrl, {bool controls = false}) {
  final viewType = '${controls ? 'site-video-controls' : 'site-video'}:$url';
  if (_registered.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final video = web.HTMLVideoElement()
        ..muted = true
        ..defaultMuted = true
        ..autoplay = true
        ..loop = true
        ..playsInline = true
        ..controls = controls
        ..preload = 'auto'
        ..poster = posterUrl
        ..src = url;
      video
        ..setAttribute('muted', '')
        ..setAttribute('playsinline', '');
      if (!controls) video.setAttribute('aria-hidden', 'true');
      video.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'cover'
        ..pointerEvents = controls ? 'auto' : 'none';
      return video;
    });
  }
  return HtmlElementView(viewType: viewType);
}
