import 'package:web/web.dart' as web;

import 'page_meta.dart';

web.HTMLMetaElement _meta(String name) {
  final existing = web.document.head!.querySelector('meta[name="$name"]');
  if (existing != null) return existing as web.HTMLMetaElement;
  final m = web.document.createElement('meta') as web.HTMLMetaElement
    ..name = name;
  web.document.head!.append(m);
  return m;
}

web.HTMLMetaElement _property(String property) {
  final existing = web.document.head!.querySelector(
    'meta[property="$property"]',
  );
  if (existing != null) return existing as web.HTMLMetaElement;
  final m = web.document.createElement('meta') as web.HTMLMetaElement
    ..setAttribute('property', property);
  web.document.head!.append(m);
  return m;
}

/// Updates the tab title and the description / robots / Open Graph tags that
/// link previews and search engines read.
void applyMeta(PageMeta meta) {
  web.document.title = meta.fullTitle;
  _meta('description').content = meta.description;
  _meta('robots').content = meta.noindex
      ? 'noindex, nofollow'
      : 'index, follow';
  _property('og:title').content = meta.fullTitle;
  _property('og:description').content = meta.description;
  _property('og:site_name').content = siteName;
  _property('og:type').content = 'website';
}
