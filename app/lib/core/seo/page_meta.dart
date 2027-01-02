import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'meta_applier_stub.dart'
    if (dart.library.js_interop) 'meta_applier_web.dart'
    as impl;
import '../text/site_text.dart';

String get siteName => tx('brand.name');
String get _defaultDescription => tx('seo.default');

/// What the browser tab and search engines should show for a page.
class PageMeta {
  PageMeta({required this.title, String? description, this.noindex = false})
    : description = description ?? _defaultDescription;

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
    return PageMeta(title: 'Admin', noindex: true);
  }
  if (p == '/') return PageMeta(title: '');
  const pages = [
    'catalog',
    'portfolio',
    'gallery',
    'amc',
    'about',
    'reviews',
    'contact',
  ];
  for (final page in pages) {
    if (p == '/$page') {
      return PageMeta(
        title: tx('seo.$page.title'),
        description: _clip(tx('seo.$page.text')),
      );
    }
  }
  if (p.startsWith('/offers/')) return PageMeta(title: tx('seo.offer.title'));
  if (p.startsWith('/catalog/')) return PageMeta(title: tx('seo.item.title'));
  return PageMeta(title: tx('seo.not_found'), noindex: true);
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
    siteText.addListener(_apply);
    _apply();
  }

  @override
  void dispose() {
    siteText.removeListener(_apply);
    super.dispose();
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
