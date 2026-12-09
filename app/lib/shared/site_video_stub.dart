import 'package:material_ui/material_ui.dart';

import 'app_network_image.dart';

/// Outside the browser there is no <video> element: show the poster.
Widget buildSiteVideo(String url, String posterUrl, {bool controls = false}) =>
    AppNetworkImage(url: posterUrl);
