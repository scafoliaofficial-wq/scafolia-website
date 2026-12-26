/// Business details and brand files shown on the public site. Edit here to
/// change them. The WhatsApp number used for links comes from the
/// WHATSAPP_NUMBER build setting; [phoneDisplay] is only how it is printed.
///
/// Brand files live in `app/web/brand/` and are rebuilt from the client's
/// originals in `assets/brand/` by `scripts/make_brand_assets.py`.
abstract final class SiteInfo {
  static const name = 'ScaFolia';
  static const slogan = 'Crafting Nature';
  static const tagline = 'Aquascapes · Paludariums · Terrariums';
  static const phoneDisplay = '+91 89614 08162';
  static const instagramUrl = 'https://www.instagram.com/scafolia';
  static const facebookUrl = 'https://www.facebook.com/share/1AU7452nsQ/';

  /// The "S" mark (square, on black): top bar.
  static const emblem = 'brand/emblem.jpg';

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
