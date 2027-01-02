enum SiteTextKind { line, paragraph, link, phone }

/// One text of the public site.
class SiteTextEntry {
  const SiteTextEntry(
    this.key,
    this.label,
    this.original, {
    this.kind = SiteTextKind.line,
    this.optional = false,
    this.help,
  });

  /// Never rename a key once it is live: saved wording is stored under it.
  final String key;

  /// What the admin sees above the field.
  final String label;
  final String original;
  final SiteTextKind kind;

  /// May be left empty, which hides it.
  final bool optional;
  final String? help;

  int get maxLength => kind == SiteTextKind.paragraph ? 2000 : 300;

  /// Why [value] cannot be saved, or null when it is fine.
  String? validate(String value) {
    final v = value.trim();
    if (v.isEmpty) return optional ? null : 'This text cannot be empty';
    if (v.length > maxLength) return 'Use at most $maxLength characters';
    switch (kind) {
      case SiteTextKind.link:
        final uri = Uri.tryParse(v);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
          return 'Enter a full link starting with https://';
        }
      case SiteTextKind.phone:
        final digits = v.replaceAll(RegExp(r'\D'), '');
        if (!RegExp(r'^[+0-9 ()\-]+$').hasMatch(v) ||
            digits.length < 8 ||
            digits.length > 15) {
          return 'Enter the number with its country code, 8 to 15 digits';
        }
      case SiteTextKind.line:
      case SiteTextKind.paragraph:
        break;
    }
    return null;
  }
}

/// A part of the site, as listed in the admin.
class SiteTextGroup {
  const SiteTextGroup(this.title, this.entries);
  final String title;
  final List<SiteTextEntry> entries;
}

typedef _E = SiteTextEntry;
const _para = SiteTextKind.paragraph;
const _leadNote =
    'Only the wording visitors see changes. Leads keep the original name.';

final siteTextGroups = <SiteTextGroup>[
  const SiteTextGroup('Business details', [
    _E('brand.name', 'Business name', 'ScaFolia'),
    _E('brand.slogan', 'Slogan', 'Crafting Nature'),
    _E(
      'brand.tagline',
      'Tagline',
      'Aquascapes · Paludariums · Terrariums',
      optional: true,
    ),
    _E('brand.phone_display', 'Phone number as shown', '+91 89614 08162'),
    _E(
      'brand.whatsapp_number',
      'WhatsApp number that chats open',
      '',
      kind: SiteTextKind.phone,
      optional: true,
      help:
          'With country code, e.g. 919876543210. Leave empty to use the number '
          'the website was set up with.',
    ),
    _E(
      'brand.instagram_url',
      'Instagram link',
      'https://www.instagram.com/scafolia',
      kind: SiteTextKind.link,
    ),
    _E(
      'brand.facebook_url',
      'Facebook link',
      'https://www.facebook.com/share/1AU7452nsQ/',
      kind: SiteTextKind.link,
    ),
  ]),
  const SiteTextGroup('Menu and top bar', [
    _E('nav.home', 'Home', 'Home'),
    _E('nav.catalog', 'Catalog', 'Catalog'),
    _E('nav.portfolio', 'Portfolio', 'Portfolio'),
    _E('nav.gallery', 'Gallery', 'Gallery'),
    _E('nav.amc', 'Care plans', 'Care plans'),
    _E('nav.about', 'About', 'About'),
    _E('nav.reviews', 'Reviews', 'Reviews'),
    _E('nav.contact', 'Contact', 'Contact'),
    _E('nav.callback_button', 'Callback button (desktop)', 'Request Callback'),
    _E('nav.menu', 'Menu button (phones)', 'MENU'),
    _E('nav.close', 'Close menu button', 'CLOSE'),
    _E('nav.callback_link', 'Callback link in the menu', 'Request a callback'),
    _E('nav.whatsapp', 'WhatsApp line in the menu', 'WhatsApp {phone}'),
  ]),
  const SiteTextGroup('Home: top of the page', [
    _E(
      'home.hero.eyebrow',
      'Small line above the headline',
      'ScaFolia · Crafting Nature',
      optional: true,
    ),
    _E(
      'home.hero.title',
      'Headline',
      'We craft living worlds that inspire peace.',
      kind: _para,
    ),
    _E(
      'home.hero.subtitle',
      'Text under the headline',
      'Planted aquariums, terrariums, vertical greens and water features, '
          'designed, built and cared for by ScaFolia.',
      kind: _para,
      optional: true,
    ),
    _E(
      'cta.primary',
      'Main button (also in the menu and page endings)',
      'Plan your aquascape',
    ),
    _E('home.hero.shop_link', 'Second link', 'Shop plants & supplies'),
  ]),
  const SiteTextGroup('Home: what we create', [
    _E(
      'home.offerings.eyebrow',
      'Small line above',
      'What we create',
      optional: true,
    ),
    _E('home.offerings.title', 'Heading', 'Five ways to bring nature indoors'),
    _E(
      'home.offerings.intro',
      'Introduction',
      'Every piece is planned around the space it lives in: the light it '
          'gets, the view it frames and the time you want to spend on it.',
      kind: _para,
      optional: true,
    ),
    _E('home.offering1.name', '1. Name', 'Aquariums'),
    _E(
      'home.offering1.text',
      '1. Text',
      'Planted nature, Iwagumi and Dutch layouts, from desk nanos to '
          'statement tanks.',
      kind: _para,
    ),
    _E('home.offering2.name', '2. Name', 'Terrariums'),
    _E(
      'home.offering2.text',
      '2. Text',
      'Closed and open glass gardens of moss, stone and small plants that ask '
          'for very little care.',
      kind: _para,
    ),
    _E('home.offering3.name', '3. Name', 'Vertical greens'),
    _E(
      'home.offering3.text',
      '3. Text',
      'Living plant and moss walls that bring a calm green surface to rooms, '
          'balconies and offices.',
      kind: _para,
    ),
    _E('home.offering4.name', '4. Name', 'Water features'),
    _E(
      'home.offering4.text',
      '4. Text',
      'Paludariums and small water features where land plants meet moving '
          'water.',
      kind: _para,
    ),
    _E('home.offering5.name', '5. Name', 'Hardscape'),
    _E(
      'home.offering5.text',
      '5. Text',
      'Stone and driftwood chosen and placed by hand: the structure every '
          'layout grows from.',
      kind: _para,
    ),
    _E(
      'home.offerings.message',
      'Message filled in on the contact form',
      "Hi, I'm interested in {offering}.",
    ),
  ]),
  const SiteTextGroup('Home: selected work and gallery', [
    _E(
      'home.work.eyebrow',
      'Work: small line',
      'Selected work',
      optional: true,
    ),
    _E('home.work.title', 'Work: heading', 'Layouts we have grown'),
    _E('home.work.link', 'Work: link', 'See the full portfolio'),
    _E(
      'home.gallery.eyebrow',
      'Gallery: small line',
      'Gallery',
      optional: true,
    ),
    _E('home.gallery.title', 'Gallery: heading', 'From our tanks'),
    _E('home.gallery.link', 'Gallery: link', 'See all photos and videos'),
  ]),
  const SiteTextGroup('Home: how it works', [
    _E(
      'home.steps.eyebrow',
      'Small line above',
      'How it works',
      optional: true,
    ),
    _E(
      'home.steps.title',
      'Heading',
      'From a photo of your space to a tank that thrives',
    ),
    _E('home.step1.title', 'Step 1 title', 'Share your space'),
    _E(
      'home.step1.text',
      'Step 1 text',
      'Send a photo of the corner, wall or desk you have in mind, with rough '
          'sizes and how much upkeep suits you.',
      kind: _para,
    ),
    _E('home.step2.title', 'Step 2 title', 'Design and quote'),
    _E(
      'home.step2.text',
      'Step 2 text',
      'We sketch the hardscape and planting, pick livestock that fits, and '
          'send a clear quote.',
      kind: _para,
    ),
    _E('home.step3.title', 'Step 3 title', 'Build and grow in'),
    _E(
      'home.step3.text',
      'Step 3 text',
      'We set up, plant and cycle the tank, then let it settle before it is '
          'handed over.',
      kind: _para,
    ),
    _E('home.step4.title', 'Step 4 title', 'Care that lasts'),
    _E(
      'home.step4.text',
      'Step 4 text',
      'You get simple care notes, and a maintenance plan if you would rather '
          'we keep it at its best.',
      kind: _para,
    ),
  ]),
  const SiteTextGroup('Home: our approach', [
    _E(
      'home.approach.eyebrow',
      'Small line above',
      'Our approach',
      optional: true,
    ),
    _E('home.approach.title', 'Heading', 'Nature, design, harmony.'),
    _E(
      'home.approach.text',
      'Text',
      'ScaFolia began with aquascaping: shaping stone, wood and plants into '
          'small landscapes under water. The same eye now goes into '
          'terrariums, paludariums and living walls. We choose hardy plants '
          'that suit your light, build with care for the animals that will '
          'live there, and stay on hand once it is set up.',
      kind: _para,
    ),
    _E('home.approach.link', 'Link', 'About ScaFolia'),
  ]),
  const SiteTextGroup('Home: care plans and shop', [
    _E('home.care.eyebrow', 'Care: small line', 'Care plans', optional: true),
    _E(
      'home.care.title',
      'Care: heading',
      'Kept at its best, visit after visit',
    ),
    _E(
      'home.care.intro',
      'Care: introduction',
      'Planted tanks change every week. A care plan keeps the water healthy, '
          'the plants trimmed and the glass clear.',
      kind: _para,
      optional: true,
    ),
    _E('home.care.link', 'Care: link', 'Compare all plans'),
    _E('home.care.ask', 'Care: link on each plan', 'Ask about this plan'),
    _E(
      'home.shop.eyebrow',
      'Shop: small line',
      'Plants & supplies',
      optional: true,
    ),
    _E('home.shop.title', 'Shop: heading', 'Build your own, with what we use'),
    _E(
      'home.shop.intro',
      'Shop: introduction',
      'The plants, stone, wood and equipment from our own builds.',
      kind: _para,
      optional: true,
    ),
    _E('home.shop.link', 'Shop: link', 'Open the catalog'),
  ]),
  const SiteTextGroup('Home: keeper’s notes', [
    _E(
      'home.notes.eyebrow',
      'Small line above',
      'Keeper’s notes',
      optional: true,
    ),
    _E('home.notes.title', 'Heading', 'Happy fish start with calm water'),
    _E(
      'home.notes.intro',
      'Introduction',
      'Four habits that make the biggest difference to a new tank.',
      kind: _para,
      optional: true,
    ),
    _E('home.note1.title', 'Note 1 title', 'Cycle before you stock'),
    _E(
      'home.note1.text',
      'Note 1 text',
      'Let a new tank run for four to six weeks so helpful bacteria can '
          'settle. Add fish once ammonia and nitrite both test at zero.',
      kind: _para,
    ),
    _E('home.note2.title', 'Note 2 title', 'Go easy on the light'),
    _E(
      'home.note2.text',
      'Note 2 text',
      'Six to eight hours a day suits most planted tanks. Longer days tend to '
          'feed algae rather than plants.',
      kind: _para,
    ),
    _E('home.note3.title', 'Note 3 title', 'Little and often'),
    _E(
      'home.note3.text',
      'Note 3 text',
      'Change about a quarter of the water each week. Treat new water for '
          'chlorine and match the tank temperature.',
      kind: _para,
    ),
    _E('home.note4.title', 'Note 4 title', 'Keep them company'),
    _E(
      'home.note4.text',
      'Note 4 text',
      'Tetras and other shoaling fish feel safe in numbers. In groups of six '
          'or more they are calmer and show better colour.',
      kind: _para,
    ),
  ]),
  const SiteTextGroup('Home: reviews', [
    _E('home.reviews.eyebrow', 'Small line above', 'Reviews', optional: true),
    _E('home.reviews.title', 'Heading', 'In clients’ words'),
    _E(
      'home.reviews.sample_intro',
      'Shown while all reviews are samples',
      'Sample reviews, shown to demonstrate this section until real ones are '
          'approved.',
      kind: _para,
    ),
    _E('home.reviews.link', 'Link', 'Read all reviews'),
  ]),
  const SiteTextGroup('Closing invitation and footer', [
    _E('closing.title', 'Invitation heading', 'Tell us about your space.'),
    _E(
      'closing.text',
      'Invitation text',
      'Send a photo of the corner, wall or desk you have in mind. We will '
          'suggest a layout, plants and a care plan, with no obligation.',
      kind: _para,
    ),
    _E('closing.whatsapp', 'WhatsApp link', 'Or chat on WhatsApp'),
    _E('footer.explore', 'First column heading', 'Explore'),
    _E('footer.catalog', 'Catalog link', 'Catalog'),
    _E('footer.portfolio', 'Portfolio link', 'Portfolio'),
    _E('footer.gallery', 'Gallery link', 'Gallery'),
    _E('footer.amc', 'Care plans link', 'Care plans'),
    _E('footer.about', 'About link', 'About us'),
    _E('footer.reviews', 'Reviews link', 'Reviews'),
    _E('footer.contact_heading', 'Second column heading', 'Get in touch'),
    _E('footer.whatsapp', 'WhatsApp link', 'WhatsApp {phone}'),
    _E('footer.contact_form', 'Contact link', 'Contact form'),
    _E('footer.instagram', 'Instagram link', 'Instagram'),
    _E('footer.facebook', 'Facebook link', 'Facebook'),
    _E(
      'footer.copyright',
      'Copyright line',
      '© {year} {name}. {slogan}.',
      help: '{year}, {name} and {slogan} are filled in for you.',
    ),
  ]),
  const SiteTextGroup('Catalog page', [
    _E(
      'catalog.eyebrow',
      'Small line above',
      'Plants, fish & supplies',
      optional: true,
    ),
    _E('catalog.title', 'Heading', 'The catalog'),
    _E(
      'catalog.intro',
      'Introduction',
      'Healthy plants and livestock, hardscape and the equipment we use in '
          'our own builds.',
      kind: _para,
      optional: true,
    ),
    _E('catalog.search', 'Search box', 'Search plants, fish and supplies'),
    _E('catalog.clear_search', 'Clear search button', 'Clear search'),
    _E('catalog.all', 'Filter for everything', 'All'),
    _E('catalog.no_match', 'Nothing found', 'No items match your search.'),
    _E('catalog.empty', 'No products yet', 'No items in the catalog yet.'),
    _E('catalog.clear_filters', 'Clear filters button', 'Clear filters'),
    _E(
      'catalog.error',
      'Could not load',
      'We could not load the catalog. Please try again.',
    ),
  ]),
  const SiteTextGroup('Product page, prices and stock', [
    _E('item.back', 'Back link', 'Catalog'),
    _E('item.about', 'Description heading', 'About this item'),
    _E('item.details', 'Details heading', 'Details'),
    _E('item.category', 'Category row', 'Category'),
    _E('item.type', 'Type row', 'Type'),
    _E('item.type_livestock', 'Type: livestock', 'Livestock'),
    _E('item.type_supplies', 'Type: supplies', 'Supplies & equipment'),
    _E('item.pack_size', 'Pack size row', 'Pack size'),
    _E('item.sku', 'SKU row', 'SKU'),
    _E('item.choose_size', 'Size heading', 'Choose a size'),
    _E('item.size_sold_out', 'Sold-out size', '{size} · sold out'),
    _E(
      'item.related_eyebrow',
      'More products: small line',
      'Keep exploring',
      optional: true,
    ),
    _E('item.related_title', 'More products: heading', 'You may also like'),
    _E('item.related_link', 'More products: link', 'See the full catalog'),
    _E(
      'item.error',
      'Could not load',
      'We could not load this item. Please try again.',
    ),
    _E(
      'item.missing',
      'Product removed',
      'This item is not available any more.',
    ),
    _E('item.missing_button', 'Product removed: button', 'Back to catalog'),
    _E('price.on_request', 'Hidden price', 'Price on Request'),
    _E('price.from', 'Lowest price', 'From {price}'),
    _E('stock.in', 'In stock', 'In stock'),
    _E('stock.low', 'Low stock', 'Only a few left'),
    _E('stock.out', 'Out of stock', 'Out of stock'),
  ]),
  const SiteTextGroup('Portfolio page', [
    _E('portfolio.eyebrow', 'Small line above', 'Portfolio', optional: true),
    _E('portfolio.title', 'Heading', 'Our work'),
    _E(
      'portfolio.intro',
      'Introduction',
      'Planted aquariums, paludariums and terrariums, each grown for the '
          'space it lives in.',
      kind: _para,
      optional: true,
    ),
    _E('portfolio.all', 'Filter for everything', 'All'),
    _E('style.nature', 'Style: nature', 'Nature Aquarium'),
    _E('style.iwagumi', 'Style: Iwagumi', 'Iwagumi'),
    _E('style.dutch', 'Style: Dutch', 'Dutch'),
    _E('style.goldfish_biotope', 'Style: goldfish', 'Goldfish Biotope'),
    _E('style.marine_reef', 'Style: marine reef', 'Marine Reef'),
    _E('style.paludarium', 'Style: paludarium', 'Paludarium'),
    _E('style.terrarium', 'Style: terrarium', 'Terrarium'),
    _E('portfolio.close', 'Close button', 'Close'),
    _E('portfolio.empty', 'No projects', 'No projects to show here yet.'),
    _E('portfolio.error', 'Could not load', 'Could not load projects.'),
    _E('transformations.title', 'Before & after: heading', 'Transformations'),
    _E(
      'transformations.intro',
      'Before & after: hint',
      'Drag the handle to compare before and after.',
    ),
    _E('transformations.before', 'Before', 'Before'),
    _E('transformations.after', 'After', 'After'),
  ]),
  const SiteTextGroup('Gallery page', [
    _E('gallery.eyebrow', 'Small line above', 'Gallery', optional: true),
    _E('gallery.title', 'Heading', 'From our tanks'),
    _E(
      'gallery.intro',
      'Introduction',
      'Aquascapes, plants and fish, photographed along the way.',
      kind: _para,
      optional: true,
    ),
    _E('gallery.all', 'Filter for everything', 'All'),
    _E('gallery.group.tanks', 'Filter: tanks', 'Aquascapes'),
    _E('gallery.group.plants', 'Filter: plants', 'Plants'),
    _E('gallery.group.fish', 'Filter: fish', 'Fish & shrimp'),
    _E('gallery.group.terrariums', 'Filter: terrariums', 'Terrariums'),
    _E('gallery.videos', 'Filter: videos', 'Videos'),
    _E(
      'gallery.empty',
      'Shown when nothing is there',
      'New photos are on their way.',
    ),
    _E('gallery.more', 'Show more button', 'Show more'),
    _E('gallery.instagram', 'Instagram button', 'Follow on Instagram'),
    _E('gallery.position', 'Position in the viewer', '{number} of {total}'),
    _E('gallery.close', 'Close button', 'Close'),
    _E('gallery.previous', 'Previous button', 'Previous'),
    _E('gallery.next', 'Next button', 'Next'),
  ]),
  const SiteTextGroup('Care plans page', [
    _E('amc.eyebrow', 'Small line above', 'Care plans', optional: true),
    _E('amc.title', 'Heading', 'Maintenance plans'),
    _E(
      'amc.intro',
      'Introduction',
      'Keep your aquarium healthy all year with a regular service plan.',
      kind: _para,
      optional: true,
    ),
    _E('amc.enquire', 'Button on each plan', 'Enquire'),
    _E(
      'amc.message',
      'Message filled in on the contact form',
      "Hi, I'd like to know more about the {plan} AMC plan.",
    ),
    _E(
      'amc.empty',
      'No plans yet',
      'Our maintenance plans are coming soon. Contact us to learn more.',
    ),
    _E('amc.empty_button', 'No plans yet: button', 'Contact us'),
    _E('amc.error', 'Could not load', 'Could not load our plans.'),
  ]),
  const SiteTextGroup('About page', [
    _E('about.eyebrow', 'Small line above', 'About us', optional: true),
    _E('about.title', 'Heading', 'Nature, design, harmony.'),
    _E('about.credentials', 'Credentials heading', 'Credentials'),
    _E('about.press', 'Press heading', 'In the press'),
    _E('about.empty', 'Nothing yet', 'Our story is coming soon.'),
    _E('about.error', 'Could not load', 'Could not load this page.'),
  ]),
  const SiteTextGroup('Reviews page and form', [
    _E('reviews.eyebrow', 'Small line above', 'Reviews', optional: true),
    _E('reviews.title', 'Heading', 'Customer reviews'),
    _E('reviews.write', 'Write a review button', 'Write a review'),
    _E('reviews.count_one', 'Count: one', '{count} review'),
    _E('reviews.count_many', 'Count: several', '{count} reviews'),
    _E(
      'reviews.sample_summary',
      'Shown while all reviews are samples',
      'No verified reviews yet. The reviews below are sample entries that '
          'show how this page will look.',
      kind: _para,
    ),
    _E('reviews.loading', 'Loading', 'Loading reviews'),
    _E(
      'reviews.empty',
      'No reviews yet',
      'No reviews yet. Be the first to share your experience!',
    ),
    _E('reviews.error', 'Could not load', 'Could not load reviews.'),
    _E('review_form.title', 'Form heading', 'Write a review'),
    _E('review_form.name', 'Name field', 'Your name'),
    _E('review_form.city', 'City field', 'City'),
    _E('review_form.service', 'Service field', 'Service'),
    _E('review_form.comment', 'Review field', 'Your review'),
    _E('review_form.submit', 'Send button', 'Submit review'),
    _E(
      'review_form.no_rating',
      'Error: no stars chosen',
      'Please choose a rating',
    ),
    _E('review_form.no_city', 'Error: no city', 'Please enter your city'),
    _E('review_form.long_city', 'Error: city too long', 'City is too long'),
    _E(
      'review_form.no_comment',
      'Error: no review text',
      'Please write a few words about your experience',
    ),
    _E(
      'review_form.long_comment',
      'Error: review too long',
      'Review is too long (max {max} characters)',
    ),
    _E(
      'review_form.failed',
      'Error: not sent',
      'Could not send your review. Check your connection and try again.',
    ),
    _E('review_form.thanks', 'Sent: heading', 'Thank you for your review!'),
    _E(
      'review_form.thanks_text',
      'Sent: text',
      'It is pending approval and will appear on the site once we have '
          'checked it.',
      kind: _para,
    ),
    _E('review_form.close', 'Sent: button', 'Close'),
  ]),
  const SiteTextGroup('Contact page and callback form', [
    _E('contact.eyebrow', 'Small line above', 'Contact us', optional: true),
    _E('contact.title', 'Heading', 'Let’s talk about your tank'),
    _E(
      'contact.intro',
      'Introduction',
      'Tell us what you have in mind, or ask us anything about keeping one.',
      kind: _para,
      optional: true,
    ),
    _E('contact.name', 'Name field', 'Name'),
    _E('contact.phone', 'Phone field', 'Phone / WhatsApp'),
    _E('contact.email', 'Email field', 'Email (optional)'),
    _E('contact.service', 'Service field', 'Service'),
    _E('contact.message', 'Message field', 'Message (optional)'),
    _E('contact.submit', 'Send button', 'Send request'),
    _E('contact.thanks', 'Sent: heading', 'Thank you!'),
    _E(
      'contact.thanks_text',
      'Sent: text',
      'We have received your request and will contact you shortly.',
      kind: _para,
    ),
    _E('contact.again', 'Sent: button', 'Send another request'),
    _E('contact.chat_heading', 'Chat heading', 'Prefer to chat?'),
    _E('contact.whatsapp', 'WhatsApp link', 'WhatsApp {phone}'),
    _E('contact.instagram', 'Instagram link', 'See our tanks on Instagram'),
    _E('contact.next_heading', 'What happens next', 'What happens next'),
    _E('contact.next1', 'Next: 1', 'We reply on the number you leave us.'),
    _E(
      'contact.next2',
      'Next: 2',
      'We talk through your space, sizes and upkeep.',
    ),
    _E('contact.next3', 'Next: 3', 'You get a layout idea and a clear quote.'),
    _E(
      'service.custom_build',
      'Service choice 1',
      'Custom Aquascape Build',
      help: _leadNote,
    ),
    _E(
      'service.paludarium',
      'Service choice 2',
      'Paludarium/Terrarium Build',
      help: _leadNote,
    ),
    _E(
      'service.maintenance',
      'Service choice 3',
      'Maintenance/AMC',
      help: _leadNote,
    ),
    _E(
      'service.supplies',
      'Service choice 4',
      'Plants & Supplies',
      help: _leadNote,
    ),
    _E('service.general', 'Service choice 5', 'General', help: _leadNote),
    _E('callback.title', 'Callback form: heading', 'Request a callback'),
    _E('callback.name', 'Callback form: name', 'Name'),
    _E('callback.phone', 'Callback form: phone', 'WhatsApp number'),
    _E('callback.service', 'Callback form: service', 'Service'),
    _E('callback.time', 'Callback form: time', 'Preferred time (optional)'),
    _E('callback.any_time', 'Callback time: any', 'Any time'),
    _E(
      'callback.morning',
      'Callback time: morning',
      'Morning 09:00-12:00',
      help: _leadNote,
    ),
    _E(
      'callback.afternoon',
      'Callback time: afternoon',
      'Afternoon 12:00-17:00',
      help: _leadNote,
    ),
    _E(
      'callback.evening',
      'Callback time: evening',
      'Evening 17:00-20:00',
      help: _leadNote,
    ),
    _E('callback.submit', 'Callback form: button', 'Request callback'),
    _E('callback.thanks', 'Callback sent', 'We will call you back soon'),
    _E('callback.close', 'Callback sent: button', 'Close'),
    _E(
      'visitor.title',
      'Visitor form (opens after 1 minute): heading',
      'Planning an aquarium?',
    ),
    _E(
      'visitor.intro',
      'Visitor form: text',
      'Leave your details and we will get in touch to help.',
      kind: _para,
      optional: true,
    ),
    _E('visitor.submit', 'Visitor form: button', 'Send my details'),
    _E('visitor.skip', 'Visitor form: close button', 'No thanks'),
    _E(
      'visitor.privacy',
      'Visitor form: small print',
      'We use these details only to contact you.',
      optional: true,
    ),
    _E(
      'visitor.thanks',
      'Visitor form sent',
      'Thank you! We will contact you soon.',
    ),
    _E('form.no_name', 'Error: no name', 'Please enter your name'),
    _E('form.long_name', 'Error: name too long', 'Name is too long'),
    _E('form.no_phone', 'Error: no phone', 'Please enter your phone number'),
    _E(
      'form.bad_phone',
      'Error: phone not valid',
      'Enter a valid phone number (digits, optional + at the start)',
    ),
    _E('form.bad_email', 'Error: email not valid', 'Enter a valid email'),
    _E(
      'form.long_message',
      'Error: message too long',
      'Message is too long (max {max} characters)',
    ),
    _E(
      'form.failed',
      'Error: not sent',
      'Could not send your request. Check your connection and try again.',
    ),
    _E(
      'form.too_many',
      'Error: too many requests',
      'You have sent several requests recently. Please try again in a little '
          'while, or message us on WhatsApp.',
    ),
  ]),
  const SiteTextGroup('WhatsApp chat', [
    _E('whatsapp.button', 'Chat button (desktop)', 'Chat with us'),
    _E('whatsapp.tooltip', 'Chat button hint', 'Chat on WhatsApp'),
    _E(
      'whatsapp.greeting',
      'Message started by the chat button',
      'Hello! I have a question about ScaFolia.',
    ),
    _E(
      'whatsapp.plan_greeting',
      'Message started by the other WhatsApp links',
      'Hello ScaFolia! I would like to plan a new tank.',
    ),
    _E(
      'whatsapp.failed',
      'Error: could not open',
      'We could not open WhatsApp.',
    ),
  ]),
  const SiteTextGroup('Campaigns', [
    _E('campaign.tag_hint', 'Hanging tag: small line', 'Tap to know more'),
    _E('campaign.hide', 'Opened tag: hide link', 'Hide this'),
    _E('campaign.close', 'Close button hint', 'Close'),
    _E('campaign.days_left', 'Days left', '{days} days left'),
    _E('campaign.last_day', 'On the last day', 'Ends today'),
    _E('campaign.ends', 'Last day', 'Ends {date}'),
    _E('campaign.days', 'Time left: days', 'days'),
    _E('campaign.hours', 'Time left: hours', 'hours'),
    _E('campaign.minutes', 'Time left: minutes', 'minutes'),
    _E('campaign.see_options', 'Link to the choices', 'See sizes and prices'),
    _E('campaign.included', 'Offer: list heading', 'What is included'),
    _E('campaign.checks', 'Booking: list heading', 'What we do on the visit'),
    _E('campaign.options', 'Choices: heading', 'Pick a starting size'),
    _E(
      'campaign.options_intro',
      'Choices: introduction',
      'Prices are starting points. Your quote depends on the layout and '
          'plants.',
      kind: _para,
      optional: true,
    ),
    _E('campaign.option_select', 'Choice: not chosen', 'Choose this one'),
    _E('campaign.option_selected', 'Choice: chosen', 'Chosen'),
    _E(
      'campaign.usual_price',
      'Usual price, read by screen readers',
      'Usually {price}',
    ),
    _E('campaign.form_title', 'Form: heading', 'Tell us where to reach you.'),
    _E(
      'campaign.form_text',
      'Form: text',
      'We reply on WhatsApp with an idea and a quote, with no obligation.',
      kind: _para,
      optional: true,
    ),
    _E('campaign.form_option', 'Form: choice', 'Your choice'),
    _E('campaign.not_sure', 'Form: no choice yet', 'Not sure yet'),
    _E('campaign.pick_day', 'Booking: day', 'Pick a day'),
    _E('campaign.pick_time', 'Booking: time', 'Pick a time'),
    _E(
      'campaign.day_taken',
      'Booking: full day, read by screen readers',
      '{day}, not available',
    ),
    _E('campaign.no_day', 'Error: no day chosen', 'Please pick a day'),
    _E(
      'campaign.no_days',
      'Booking: every day is taken',
      'All days are taken. Leave your number and we will find a time.',
    ),
    _E('campaign.book_day', 'Booking: button', 'Book {day}'),
    _E(
      'campaign.sent',
      'Form sent',
      'Thank you! We will message you on WhatsApp to confirm.',
    ),
    _E('campaign.over', 'Page of an ended offer', 'This offer has ended.'),
    _E('campaign.over_button', 'Ended offer: button', 'Go to the home page'),
    _E('a11y.campaign', 'Card, read by screen readers', 'Current offer'),
  ]),
  const SiteTextGroup('General messages', [
    _E(
      'general.error',
      'Something failed',
      'Something went wrong. Please try again.',
    ),
    _E('general.empty', 'Nothing to show', 'Nothing to show yet.'),
    _E('general.retry', 'Try again button', 'Retry'),
    _E('general.not_found', 'Page does not exist', 'Not found page'),
  ]),
  const SiteTextGroup('Labels on sample content', [
    _E('sample.product', 'On product cards', 'Sample product'),
    _E(
      'sample.product_detail',
      'On product pages',
      'Sample product: name, price and stock',
    ),
    _E('sample.review', 'On reviews', 'Sample review'),
    _E('sample.project', 'On projects', 'Sample project'),
    _E('sample.project_detail', 'On open projects', 'Sample project details'),
    _E('sample.images', 'On before & after', 'Sample images'),
    _E('sample.plan', 'On home page plans', 'Sample plan'),
    _E('sample.plan_price', 'On care plans', 'Sample plan and price'),
    _E('sample.announce', 'Read by screen readers', '{label}: demo content'),
  ]),
  const SiteTextGroup('Search engines and browser tab', [
    _E(
      'seo.default',
      'Home page description',
      'Aquascaping, paludariums and terrariums. Plants, fish and supplies.',
      kind: _para,
    ),
    _E('seo.catalog.title', 'Catalog title', 'Catalog'),
    _E(
      'seo.catalog.text',
      'Catalog description',
      'Browse goldfish, fish food, tanks and aquarium supplies. See prices '
          'and what is in stock.',
      kind: _para,
    ),
    _E('seo.item.title', 'Product title while loading', 'Catalog item'),
    _E('seo.offer.title', 'Campaign title while loading', 'Offer'),
    _E('seo.portfolio.title', 'Portfolio title', 'Portfolio'),
    _E(
      'seo.portfolio.text',
      'Portfolio description',
      'Custom aquarium builds: Iwagumi, Dutch, goldfish biotope and marine '
          'reef tanks we have set up for clients.',
      kind: _para,
    ),
    _E('seo.gallery.title', 'Gallery title', 'Gallery'),
    _E(
      'seo.gallery.text',
      'Gallery description',
      'Photos and videos of planted aquariums, fish, aquatic plants and '
          'terrariums by ScaFolia.',
      kind: _para,
    ),
    _E('seo.amc.title', 'Care plans title', 'Aquarium maintenance plans'),
    _E(
      'seo.amc.text',
      'Care plans description',
      'Annual maintenance plans to keep your aquarium healthy, with regular '
          'visits and water checks.',
      kind: _para,
    ),
    _E('seo.about.title', 'About title', 'About us'),
    _E(
      'seo.about.text',
      'About description',
      'Meet the founder and read about our experience, milestones and press '
          'coverage.',
      kind: _para,
    ),
    _E('seo.reviews.title', 'Reviews title', 'Customer reviews'),
    _E(
      'seo.reviews.text',
      'Reviews description',
      'What our customers say about our fish, tanks and service.',
      kind: _para,
    ),
    _E('seo.contact.title', 'Contact title', 'Contact us'),
    _E(
      'seo.contact.text',
      'Contact description',
      'Ask a question or request a quote for a custom aquarium. We reply on '
          'phone or WhatsApp.',
      kind: _para,
    ),
    _E('seo.not_found', 'Missing page title', 'Page not found'),
  ]),
  const SiteTextGroup('Descriptions for screen readers', [
    _E('a11y.home', 'Logo', '{name} home'),
    _E('a11y.logo', 'Footer logo', '{name} logo'),
    _E('a11y.open_menu', 'Menu button', 'Open menu'),
    _E('a11y.close_menu', 'Area outside the menu', 'Close menu'),
    _E(
      'a11y.hero_photo',
      'Home page photo',
      'A densely planted aquarium with red and green stem plants',
    ),
    _E(
      'a11y.banner',
      'Brand artwork',
      'ScaFolia brand artwork: Crafting Nature. Aquascaping, terrariums, '
          'landscapes and living spaces',
    ),
    _E(
      'a11y.video_original',
      'Original home page video',
      'Cardinal tetras swimming past driftwood and Java fern',
    ),
    _E(
      'a11y.video_custom',
      'Uploaded video without a caption',
      'Video of a ScaFolia tank',
    ),
    _E(
      'a11y.about_photo',
      'About page photo',
      'Red stem plants and moss in a planted aquarium',
    ),
    _E('a11y.founder', 'Founder photo without a name', 'Founder'),
    _E('a11y.enquire', 'Arrow beside an offering', 'Enquire about {offering}'),
    _E('a11y.video', 'Gallery video', 'Video: {caption}'),
    _E('a11y.compare', 'Before & after slider', 'Before and after comparison'),
    _E('a11y.compare_value', 'Slider position', '{percent} percent before'),
    _E('a11y.reviews', 'Row of reviews', 'Customer reviews'),
    _E('a11y.review_position', 'Review position', 'Review {number} of {total}'),
    _E('a11y.previous_review', 'Previous review', 'Previous review'),
    _E('a11y.next_review', 'Next review', 'Next review'),
    _E('a11y.rated', 'Star rating', 'Rated {rating} out of 5'),
    _E('a11y.rating', 'Star choice', 'Rating'),
    _E('a11y.rating_none', 'No stars chosen', 'Not chosen yet'),
    _E('a11y.rating_value', 'Stars chosen', '{rating} out of 5'),
    _E('a11y.star', 'One star', '{count} star'),
    _E('a11y.stars', 'Several stars', '{count} stars'),
    _E('a11y.zoom', 'Product photo', 'Opens a larger view'),
    _E('a11y.close_zoom', 'Close large photo', 'Close'),
    _E('a11y.previous_image', 'Previous photo', 'Previous image'),
    _E('a11y.next_image', 'Next photo', 'Next image'),
    _E('a11y.image_position', 'Photo position', 'Image {number} of {total}'),
  ]),
];

final siteTextByKey = <String, SiteTextEntry>{
  for (final g in siteTextGroups)
    for (final e in g.entries) e.key: e,
};
