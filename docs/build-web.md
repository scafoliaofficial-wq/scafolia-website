# Building the web app

## The command
```
flutter build web --release \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon key> \
  --dart-define=WHATSAPP_NUMBER=<digits with country code>
```
Output is `build/web`. Upload that folder to the host (see `docs/hosting.md`). Do not pass the `service_role` key.

## Renderer choice: CanvasKit (the default), not `--wasm`
We ship the **default CanvasKit build**, compiled to JavaScript.

- **Why not `--wasm` yet:** the WebAssembly build needs a browser with WasmGC (Chrome 119+, Firefox 120+). Safari, including every iPhone, is not there yet and would fall back to the JavaScript build anyway, so most of our phone visitors would download both. Using skwasm at full speed also needs the host to send `Cross-Origin-Opener-Policy` and `Cross-Origin-Embedder-Policy` headers, which would block third-party embeds and complicate hosting.
- **Ready when we want it:** `flutter build web --release` reports "Wasm dry run succeeded", so the code has no wasm blockers. Try `--wasm` later and compare in Lighthouse (`docs/perf.md`); keep it only if mobile numbers clearly improve.
- **CanvasKit tuning that is already on by default:** CanvasKit itself is fetched from Google's CDN (cached across sites); release builds are minified with dart2js `-O4`; unused icons are removed (tree-shaking); the service worker caches the app shell.
- **HTML renderer:** removed from Flutter, not an option.

## Deferred loading of the admin area
All admin screens live in one library, `lib/features/admin/admin_screens.dart`, which the router imports with `deferred as admin`. Visitors to the public shop never download it; the first admin page shows a spinner while it loads and a Retry button if the download fails (`lib/core/deferred_screen.dart`).

The release build writes it as a separate file next to `main.dart.js`:

| File | Size (unzipped, measured on this build) |
|---|---|
| `main.dart.js` (shop, framework, Supabase) | about 3.4 MB |
| `main.dart.js_1.part.js` (every admin screen) | about 0.34 MB |

**Rule:** nothing outside the admin area may import admin page files directly. One normal `import` would put them back in the main file. Class names are minified in release builds, so check with a text only an admin page contains:
```
grep -c "Confirm & Fulfill" build/web/main.dart.js               # expect 0
grep -c "Confirm & Fulfill" build/web/main.dart.js_1.part.js     # expect 1 or more
```
and make sure a public text such as "Request Callback" is in `main.dart.js`, not the part file.

## Known limits of this machine's build
Here Windows Application Control blocks Flutter's `font-subset.exe`, so the build was only checked with `--no-tree-shake-icons`. The production build elsewhere (CI or your PC) should omit that flag; it makes the icon font about 1.6 MB smaller.
