# Hosting the Flutter web build

The app is a static folder (`build/web`, made as in `docs/build-web.md`). Any static host works if it does these two things:

1. **Single-page-app rewrite.** The app uses clean URLs (`/catalog/koi`, `/admin/leads`). Opening or refreshing such a URL asks the host for a file that does not exist, so the host must answer with `index.html` (status 200). Without this, every page except `/` shows "404" on refresh and in shared links.
2. **Cache headers that never serve a stale app.** Flutter's files (`main.dart.js`, `flutter_bootstrap.js`, `assets/…`) keep the same names on every build. They must be revalidated, not cached for days, or visitors get an old app that talks to a new database. Only files that never change under one name (icons, favicon) may be cached longer.

`app/web/_redirects` and `app/web/_headers` are copied into `build/web` by `flutter build web`, and are read by **Cloudflare Pages** and **Netlify** unchanged. Firebase needs `firebase.json` (below).

## What the files do
| File | Effect |
|---|---|
| `_redirects` | `/*  /index.html  200`: unknown paths get the app. Real files (`robots.txt`, `sitemap.xml`, `main.dart.js`) are still served as they are. |
| `_headers` | Adds `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `X-Frame-Options: DENY` (so nobody can frame the admin login), and a locked-down `Permissions-Policy`. Caches `/icons/*`, `/favicon.png` and `/canvaskit/*` for one day. |
| (default) | Both hosts already send `public, max-age=0, must-revalidate` for everything else, which is exactly the safe behavior. |

Not set on purpose: a `Content-Security-Policy`. Flutter web needs `wasm-unsafe-eval`, Google's CDN for CanvasKit and fonts, `blob:`/`data:` images, and your Supabase host, and a wrong policy would blank the whole site. Add one later as `Content-Security-Policy-Report-Only` first.

## Cloudflare Pages
Flutter is not installed on Cloudflare's build machines, so build locally or in CI and upload the folder:
```
flutter build web --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... --dart-define=WHATSAPP_NUMBER=...
npx wrangler pages deploy build/web --project-name <your-project>
```
Add the custom domain in the Pages dashboard.

## Netlify
```
npx netlify deploy --dir=build/web --prod
```
(or drag `build/web` into the Netlify dashboard). No other settings are needed.

## Firebase Hosting
Create `firebase.json` next to `pubspec.yaml`:
```json
{
  "hosting": {
    "public": "build/web",
    "ignore": ["firebase.json", "**/.*", "**/node_modules/**"],
    "rewrites": [{ "source": "**", "destination": "/index.html" }],
    "headers": [
      {
        "source": "**",
        "headers": [
          { "key": "X-Content-Type-Options", "value": "nosniff" },
          { "key": "Referrer-Policy", "value": "strict-origin-when-cross-origin" },
          { "key": "X-Frame-Options", "value": "DENY" },
          { "key": "Permissions-Policy", "value": "camera=(), microphone=(), geolocation=(), payment=()" }
        ]
      },
      {
        "source": "**/*.@(html|js|json)",
        "headers": [{ "key": "Cache-Control", "value": "no-cache" }]
      },
      {
        "source": "{icons/**,favicon.png,canvaskit/**}",
        "headers": [{ "key": "Cache-Control", "value": "public, max-age=86400" }]
      }
    ]
  }
}
```
Firebase's default is a one-hour cache, which is why the `no-cache` rule for html/js/json is needed there. Then `firebase deploy --only hosting`.

## Check after deploying (any host)
1. Open `https://<domain>/catalog` directly (not via the home page): it must show the catalog, not a 404.
2. Refresh on `/admin/login`: still the login page.
3. `https://<domain>/robots.txt` shows the robots file, not the app.
4. Browser dev tools, Network, reload: `index.html` and `main.dart.js` show a revalidation (`304` or `max-age=0`), not "from disk cache" with a long age.
5. `curl -I https://<domain>/` shows `x-frame-options: DENY`.
6. After a new deploy, an already-open tab picks up the new version on its next reload (Flutter's service worker updates in the background).
