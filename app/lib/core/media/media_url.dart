import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../env.dart';

/// Stored paths that start with this are demo images shipped with the site
/// itself (`app/web/demo/`), not files in Supabase Storage. The demo content
/// script uses them; replacing an image in the admin swaps in a real upload.
const demoMediaPrefix = 'demo/';

/// Brand files shipped with the site (`app/web/brand/`): logo, banners,
/// photos and video supplied by the client.
const brandMediaPrefix = 'brand/';

/// URL for a stored image path:
/// - a full `http(s)://` URL is used as is;
/// - `demo/...` and `brand/...` are served by the website itself, from its
///   root (resolved against [siteBase]);
/// - anything else is a file in the `public-media` bucket.
String publicMediaUrl(String supabaseUrl, String path, {Uri? siteBase}) {
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  if (path.startsWith(demoMediaPrefix) || path.startsWith(brandMediaPrefix)) {
    return (siteBase ?? Uri.base).resolve('/$path').toString();
  }
  final base = supabaseUrl.endsWith('/')
      ? supabaseUrl.substring(0, supabaseUrl.length - 1)
      : supabaseUrl;
  final clean = path.startsWith('/') ? path.substring(1) : path;
  return '$base/storage/v1/object/public/public-media/$clean';
}

/// URL of a file shipped with the website (`app/web/<path>`), such as the
/// brand logo. Needs no Supabase settings.
String siteAssetUrl(String path, {Uri? siteBase}) =>
    (siteBase ?? Uri.base).resolve('/$path').toString();

/// Turns a stored image path into a URL. Override in tests so they do not
/// need the SUPABASE_URL build define.
final mediaUrlProvider = Provider<String Function(String path)>(
  (ref) =>
      (path) => publicMediaUrl(Env.supabaseUrl, path),
);
