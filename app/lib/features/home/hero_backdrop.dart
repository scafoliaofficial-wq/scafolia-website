import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/site_info.dart';
import '../../core/text/site_text.dart';
import '../../shared/app_network_image.dart';
import '../../shared/motion.dart';
import '../../shared/site_video.dart';
import '../cms/home_hero.dart';

const _ink = Color(SiteInfo.brandBlack);

/// The photo or video behind the home page headline. Also used by the admin's
/// preview, so both crop it the same way.
class HeroMediaView extends ConsumerWidget {
  const HeroMediaView({super.key, required this.media, required this.phone});

  final HeroMedia media;
  final bool phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaUrl = ref.watch(mediaUrlProvider);
    final original =
        media == HomeHero.originalWide || media == HomeHero.originalTall;
    final photo = AppNetworkImage(
      url: mediaUrl(media.image),
      // The original photos are framed around the red plants.
      alignment: !original
          ? Alignment.center
          : phone
          ? const Alignment(0, 0.2)
          : const Alignment(0.3, -0.1),
      placeholderColor: _ink,
      // The original description would be wrong for another picture.
      semanticLabel: original || !siteText.isOriginal('a11y.hero_photo')
          ? tx('a11y.hero_photo')
          : null,
    );
    if (!media.isVideo) return photo;
    // A playing video costs extra on every frame, so it is only there while
    // it can be seen.
    return OnScreen(
      offScreen: photo,
      child: SiteVideo(
        url: mediaUrl(media.video!),
        posterUrl: mediaUrl(media.image),
        semanticLabel: siteText.isOriginal('a11y.hero_photo')
            ? null
            : tx('a11y.hero_photo'),
      ),
    );
  }
}

/// Bottom-weighted shade: the text sits over the dark part.
/// On phones the copy block is taller, so the shade starts higher.
class HeroShade extends StatelessWidget {
  const HeroShade({super.key, required this.phone});
  final bool phone;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: phone ? const [0, 0.22, 0.5, 1] : const [0, 0.38, 0.72, 1],
        colors: const [
          Color(0x33010206),
          Color(0x14010206),
          Color(0xC7010206),
          Color(0xF5010206),
        ],
      ),
    ),
  );
}
