# Media pipeline

Every admin upload goes through `ImageProcessor` (`app/lib/core/media/image_processor.dart`) in the browser before it reaches Supabase Storage.

- Rejects files over 25 MB or with a non-image MIME type (friendly error).
- Resizes so the longest edge is at most 1600 px. It never upscales.
- Re-encodes through a canvas to WebP at quality ~0.80. If the browser can't encode WebP, it falls back to JPEG at 0.82.
- Uploads use a hashed unique filename and `cacheControl: 31536000`.

## EXIF / GPS removal (MED-02)

The canvas re-encode drops all metadata (EXIF, GPS, camera make, XMP). EXIF orientation is applied to the pixels first, so rotated phone photos stay upright.

Verified by `app/tool/browser_check/image_processor_check.dart`. It builds a JPEG carrying a real EXIF block (camera make `SecretCam`, orientation 6, GPS latitude) and asserts that none of those markers survive in the output and that the image is rotated 300x200 -> 200x300.

```
python -I app/tool/browser_check/run_check.py image_processor
```

## Size results on 3 samples (MED-07)

Measured with `app/tool/browser_check/size_report_check.dart` in headless Chrome:

```
python -I app/tool/browser_check/run_check.py size_report
```

| Sample | Input | Input size | Output | Output size | Saved |
|---|---|---|---|---|---|
| Phone landscape 12MP | 4032x3024 | 3938 KB | 1600x1200 image/webp | 38 KB | 99% |
| DSLR landscape 6MP | 3000x2000 | 2533 KB | 1600x1067 image/webp | 85 KB | 97% |
| Phone portrait 2MP | 1200x1600 | 561 KB | 1200x1600 image/webp | 371 KB | 34% |

**Caveat:** no real photos were available on the dev machine, so the samples are generated: gradients, soft blobs and per-pixel noise, saved as high-quality JPEG. The input sizes are realistic. The output sizes for the two large images are probably **too small**, because downscaling averages the synthetic noise away. Real photos with fine detail (fish scales, plants) typically land at roughly 100-300 KB at 1600 px.

To re-measure with real photos, replace the `makePhoto` calls in `size_report_check.dart` with bytes loaded from your own files, or upload a few through the admin picker and compare sizes in the Storage dashboard.
