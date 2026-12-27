import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/media/media_url.dart';
import '../core/site_info.dart';
import '../core/text/site_text.dart';
import '../features/theme/build_theme.dart';

/// The business name in the logo's own lettering (gold Roman capitals, a leaf
/// across the first A), cut from the client's logo file.
///
/// The lettering is a picture, so if the admin changes the business name the
/// new name is shown as text instead. Text also stands in if the picture
/// cannot load.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, required this.height});

  final double height;

  /// Width / height of `brand/wordmark.webp`.
  static const _aspect = 1182 / 139;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      SiteInfo.name.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w600,
        color: SiteColors.primary,
        fontSize: height * 1.2,
        letterSpacing: height * 0.2,
      ),
    );
    if (!siteText.isOriginal('brand.name')) return text;
    return Semantics(
      label: SiteInfo.name,
      image: true,
      child: CachedNetworkImage(
        imageUrl: siteAssetUrl(SiteInfo.wordmark),
        width: height * _aspect,
        height: height,
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        filterQuality: FilterQuality.medium,
        fadeInDuration: const Duration(milliseconds: 150),
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: text,
        ),
      ),
    );
  }
}
