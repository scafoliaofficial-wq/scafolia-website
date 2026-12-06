# SEO notes

## What the app does
- **Titles and descriptions.** `lib/core/seo/page_meta.dart` maps each route to a title and description (`metaForPath`). The router applies them on every navigation, so the tab title and the `description`, `robots` and Open Graph tags follow the page. A catalog item sets its own from its name and description (`PageTitle`).
- **Keep out of search:** everything under `/admin`, the cart, and unknown paths are sent as `noindex, nofollow`. `robots.txt` also disallows `/admin` and `/cart`.
- **Clean URLs.** The web build uses `/catalog/xyz`, not `/#/catalog/xyz` (`usePathUrlStrategy` in `main.dart`). Search engines ignore anything after `#`, so this is required for the sitemap to mean anything. The host **must** serve `index.html` for unknown paths (a single-page-app rewrite): see DEP-02.

## Limits to know
- This is a client-rendered app. Google runs scripts and will see the per-page titles; simpler crawlers and chat link previews only see the defaults in `web/index.html` (the shop name and general description). Per-item link previews would need server-side rendering or a prerender step, which is out of scope here.
- The `<title>` of a page changes after the first frame. That is normal for single-page apps.

## robots.txt
`app/web/robots.txt` is copied into the build. Before launch, uncomment the `Sitemap:` line and put your real address in it (robots.txt needs an absolute URL, so it cannot be filled in ahead of time).

## sitemap.xml: how to generate it
The public pages are fixed, plus one URL per published catalog item.

1. Static pages: `/`, `/catalog`, `/portfolio`, `/amc`, `/about`, `/reviews`, `/contact`.
2. Items: ask Supabase for published items with the anon key (RLS already hides drafts):
   `GET {SUPABASE_URL}/rest/v1/catalog_items?select=slug,updated_at&is_published=eq.true&order=updated_at.desc`
   with headers `apikey` and `Authorization: Bearer {anon key}`. Each row becomes `https://<your-domain>/catalog/<slug>` with `<lastmod>` = `updated_at`.
3. Write the result to `build/web/sitemap.xml` after `flutter build web`, and list it in robots.txt.
4. Re-run it after catalog changes (a daily scheduled job is enough). Do not list `/admin`, `/cart` or `/#/...` URLs.

Submit the sitemap in Google Search Console once the domain is live.
