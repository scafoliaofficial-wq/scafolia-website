import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'meta_applier_stub.dart'
    if (dart.library.js_interop) 'meta_applier_web.dart'
    as impl;

const siteName = 'ScaFolia';
const _defaultDescription =
    'Aquascaping, paludariums and terrariums. '
    'Plants, fish and supplies.';

/// What the browser tab and search engines should show for a page.
class PageMeta {
  const PageMeta({
    required this.title,
    this.description = _defaultDescription,
    this.noindex = false,
  });

  /// Just the page's own name, e.g. "Catalog". The site name is added.
  final String title;
  final String description;

  /// True for pages that must not appear in search results (admin).
  final bool noindex;

  /// "Catalog | ScaFolia", or just the site name for the home page.
  String get fullTitle => title.isEmpty ? siteName : '$title | $siteName';

  @override
  bool operator ==(Object other) =>
      other is PageMeta &&
      other.title == title &&
      other.description == description &&
      other.noindex == noindex;

  @override
  int get hashCode => Object.hash(title, description, noindex);
}

/// Descriptions are cut to this many characters (search results show about 155).
const maxDescriptionLength = 160;

String _clip(String s) {
  final one = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (one.length <= maxDescriptionLength) return one;
  return '${one.substring(0, maxDescriptionLength - 1).trimRight()}…';
}

/// A [PageMeta] for a page with its own wording (e.g. one catalog item).
/// Whitespace is collapsed and the description is shortened.
PageMeta customMeta(
  String title, {
  String? description,
  bool noindex = false,
}) => PageMeta(
  title: title.replaceAll(RegExp(r'\s+'), ' ').trim(),
  description: description == null || description.trim().isEmpty
      ? _defaultDescription
      : _clip(description),
  noindex: noindex,
);

/// The default title and description for a route [path]. Unknown public paths
/// get "Page not found" and are kept out of search results. Everything under
/// `/admin` is always `noindex`.
PageMeta metaForPath(String path) {
  final p = path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
  if (p == '/admin' || p.startsWith('/admin/')) {
    return const PageMeta(title: 'Admin', noindex: true);
  }
  switch (p) {
    case '/':
      return const PageMeta(title: '');
    case '/catalog':
      return const PageMeta(
        title: 'Catalog',
        description:
            'Browse goldfish, fish food, tanks and aquarium supplies. '
            'See prices and what is in stock.',
      );
    case '/portfolio':
      return const PageMeta(
        title: 'Portfolio',
        description:
            'Custom aquarium builds: Iwagumi, Dutch, goldfish biotope and '
            'marine reef tanks we have set up for clients.',
      );
    case '/gallery':
      return const PageMeta(
        title: 'Gallery',
        description:
            'Photos and videos of planted aquariums, fish, aquatic plants and '
            'terrariums by ScaFolia.',
      );
    case '/amc':
      return const PageMeta(
        title: 'Aquarium maintenance plans',
        description:
            'Annual maintenance plans to keep your aquarium healthy, '
            'with regular visits and water checks.',
      );
    case '/about':
      return const PageMeta(
        title: 'About us',
        description:
            'Meet the founder and read about our experience, milestones '
            'and press coverage.',
      );
    case '/reviews':
      return const PageMeta(
        title: 'Customer reviews',
        description:
            'What our customers say about our fish, tanks and service.',
      );
    case '/contact':
      return const PageMeta(
        title: 'Contact us',
        description:
            'Ask a question or request a quote for a custom aquarium. '
            'We reply on phone or WhatsApp.',
      );
  }
  if (p.startsWith('/catalog/')) return const PageMeta(title: 'Catalog item');
  return const PageMeta(title: 'Page not found', noindex: true);
}

/// Writes [meta] into the page. Replaced in tests; a no-op outside a browser.
typedef MetaApplier = void Function(PageMeta meta);

final pageMetaApplierProvider = Provider<MetaApplier>((ref) => impl.applyMeta);

/// Sets the page's title and description while it is on screen, e.g. a
/// catalog item's name. The route's default comes back on the next navigation.
class PageTitle extends ConsumerStatefulWidget {
  const PageTitle({super.key, required this.meta, required this.child});

  final PageMeta meta;
  final Widget child;

  @override
  ConsumerState<PageTitle> createState() => _PageTitleState();
}

class _PageTitleState extends ConsumerState<PageTitle> {
  @override
  void initState() {
    super.initState();
    _apply();
  }

  @override
  void didUpdateWidget(PageTitle old) {
    super.didUpdateWidget(old);
    if (old.meta != widget.meta) _apply();
  }

  void _apply() {
    // After this frame, so it lands after the router's route-level default.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(pageMetaApplierProvider)(widget.meta);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
