# Performance (Lighthouse, mobile)

**Status: not measured yet.** The numbers below must come from a real run; none have been filled in. PRF-02 stays open until they are.

## How to run it
1. Deploy a **release build** (`docs/build-web.md`) to the real host (`docs/hosting.md`). Do not measure `flutter run` or a debug build.
2. In Chrome, open the site in an **Incognito** window (no extensions), DevTools, **Lighthouse** tab.
3. Mode: Navigation. Device: **Mobile**. Categories: Performance (and Accessibility, SEO if you want a check of QA-03 and QA-04). Throttling: the default (simulated slow 4G, 4x CPU).
4. Run each page **3 times** and write down the median, not the best.
5. Pages to test: `/` (home), `/catalog`, one `/catalog/<item>`, `/contact`. Admin pages are not public and need not be measured.

## Results (fill in)
Date: ____  Build: ____  Host: ____

| Page | Performance | FCP | LCP | TBT | CLS | Transfer (first load) |
|---|---|---|---|---|---|---|
| `/` | | | | | | |
| `/catalog` | | | | | | |
| `/catalog/<item>` | | | | | | |
| `/contact` | | | | | | |

Targets for a shop on mobile data: FCP under 2.5 s, LCP under 4 s, CLS under 0.1.

## What to expect and what to try
A Flutter web app has a heavy first load: the framework plus CanvasKit must download before anything is drawn. FCP is mostly that wait. Already in place:
- Admin code is split out and not downloaded by shoppers (`docs/build-web.md`).
- Product photos are resized and compressed to WebP on upload (`docs/media.md`).

Fixes to consider, in order of likely payoff. Record which ones you tried and the before/after numbers:
1. **Show something while the app starts.** Put a small logo and spinner in `web/index.html` that Flutter removes when it is ready. This improves how fast the page feels and lowers FCP, for no change to the app.
2. **Check compression.** Confirm the host sends `main.dart.js` with brotli or gzip (`content-encoding` in the Network tab). It should be about 1 MB, not 3.4 MB.
3. **Try `--wasm`** (`docs/build-web.md`) and compare. Keep it only if mobile numbers clearly improve.
4. **Home page images:** make sure hero images are no larger than their on-screen size, and not loaded below the fold before they are needed.
5. **Fonts:** a build without `--no-tree-shake-icons` drops about 1.6 MB of unused icon font.

## Fixes made
(none yet)
