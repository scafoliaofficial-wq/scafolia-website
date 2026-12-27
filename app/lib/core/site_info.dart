import 'text/site_text.dart';

/// Business details and brand files shown on the public site. The details are
/// edited in the admin (Content > Website text). [phoneDisplay] is only how the
/// number is printed; the one that chats open is in whatsapp_link_builder.dart.
///
/// Brand files live in `app/web/brand/` and are rebuilt from the client's
/// originals in `assets/brand/` by `scripts/make_brand_assets.py`.
abstract final class SiteInfo {
  static String get name => tx('brand.name');
  static String get slogan => tx('brand.slogan');
  static String get tagline => tx('brand.tagline');
  static String get phoneDisplay => tx('brand.phone_display');
  static String get instagramUrl => tx('brand.instagram_url');
  static String get facebookUrl => tx('brand.facebook_url');

  /// The "S" mark (square, on black): top bar.
  static const emblem = 'brand/emblem.jpg';

  /// SCAFOLIA in the logo's lettering (transparent): top bar and menu.
  static const wordmark = 'brand/wordmark.webp';

  /// Mark + SCAFOLIA + CRAFTING NATURE (on black): footer.
  static const logoLockup = 'brand/logo-lockup.jpg';

  /// Home hero: crops of the real tank photo (wide for tablet/desktop, tall
  /// for phones). Preloaded in web/index.html, keep the paths in step.
  static const heroWide = 'brand/hero-wide.jpg';
  static const heroTall = 'brand/hero-tall.jpg';

  /// The client's brand banners (statement section, link previews).
  static const bannerWide = 'brand/banner-wide.jpg';
  static const bannerVertical = 'brand/banner-vertical.jpg';

  /// Background colour of the banners and logo, for letterboxing them.
  static const brandBlack = 0xFF010206;

  /// "Inside a ScaFolia tank" section.
  static const tankVideo = 'brand/tank-video.mp4';
  static const tankVideoPoster = 'brand/tank-video-poster.jpg';
  static const plantsPhoto = 'brand/photo-red-plants.jpg';
  static const tankPhoto = 'brand/photo-planted-tank.jpg';
}
