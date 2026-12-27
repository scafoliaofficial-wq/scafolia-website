"""Build the web-ready brand files from the originals in assets/brand/.

Originals (kept untouched, as supplied by the client):
  assets/brand/logo-full.jpg          square logo on black
  assets/brand/banner-wide.jpg        16:9 brand banner (desktop hero)
  assets/brand/banner-vertical.jpg    9:16 brand banner (mobile hero)
  assets/brand/photo-planted-tank.jpg real tank photo
  assets/brand/photo-red-plants.jpg   real plant close-up (vertical)
  assets/brand/video.mp4              vertical tank video

Outputs go to app/web/brand/ (served with the site) and replace the favicon and
PWA icons in app/web/. The video is re-encoded smaller, without sound, only
when an ffmpeg binary is available (pip install imageio-ffmpeg).

Run: python scripts/make_brand_assets.py   (needs Pillow)
"""

import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "brand"
WEB = ROOT / "app" / "web"
OUT = WEB / "brand"

# Measured on logo-full.jpg (1600 x 1600): non-black bounding boxes.
EMBLEM_BOX = (480, 176, 1123, 845)        # the "S" mark
LOCKUP_BOX = (215, 176, 1391, 1210)       # mark + SCAFOLIA + CRAFTING NATURE
WORDMARK_BOX = (212, 914, 1394, 1053)     # SCAFOLIA lettering only
SLOGAN_BOX = (366, 1092, 1238, 1138)      # CRAFTING NATURE and its two rules
HERO_WIDE_BOX = (170, 0, 1280, 720)       # photo-planted-tank.jpg, no filter
HERO_TALL_BOX = (380, 0, 860, 720)        # 2:3 portrait around the red bush
POSTER_TIME = 7.5                         # seconds into video.mp4
BLACK = (1, 2, 6)  # the logo's own background colour


def pad_square(img, margin_frac, color=BLACK):
    w, h = img.size
    side = int(max(w, h) * (1 + 2 * margin_frac))
    canvas = Image.new("RGB", (side, side), color)
    canvas.paste(img, ((side - w) // 2, (side - h) // 2))
    return canvas


def pad(img, frac, color=BLACK):
    w, h = img.size
    m = int(max(w, h) * frac)
    canvas = Image.new("RGB", (w + 2 * m, h + 2 * m), color)
    canvas.paste(img, (m, m))
    return canvas


def save_jpg(img, path, max_side=None, quality=85):
    img = img.convert("RGB")
    if max_side and max(img.size) > max_side:
        img.thumbnail((max_side, max_side), Image.LANCZOS)
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "JPEG", quality=quality, optimize=True, progressive=True)
    print("wrote", path.relative_to(ROOT), img.size)


def cut_out(img, low=14, high=70):
    """Lift artwork off the logo's black background: keep its own colours and
    make the background transparent, with soft edges and no dark fringe."""
    out = Image.new("RGBA", img.size)
    pixels = []
    for px in img.convert("RGB").getdata():
        a = min(1.0, max(0.0, (max(px) - low) / (high - low)))
        if a == 0:
            pixels.append((0, 0, 0, 0))
            continue
        rgb = (min(255, max(0, round((c - (1 - a) * b) / a))) for c, b in zip(px, BLACK))
        pixels.append((*rgb, round(a * 255)))
    out.putdata(pixels)
    return out


def save_cut_out(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "WEBP", quality=90, method=6)
    print("wrote", path.relative_to(ROOT), img.size)


def make_lettering(logo):
    """The client's own lettering, for the top bar, menu and loading screen."""
    save_cut_out(cut_out(logo.crop(WORDMARK_BOX)), OUT / "wordmark.webp")
    save_cut_out(cut_out(logo.crop(SLOGAN_BOX)), OUT / "slogan.webp")


def make_quotation_logo(logo):
    """Mark + lettering on white, for the quotation PDFs made in the admin."""
    mark = pad_square(logo.crop(EMBLEM_BOX), 0.08).resize((300, 300), Image.LANCZOS)
    disc = Image.new("L", (1200, 1200), 0)
    ImageDraw.Draw(disc).ellipse((0, 0, 1199, 1199), fill=255)
    word = cut_out(logo.crop(WORDMARK_BOX)).resize((850, 100), Image.LANCZOS)
    slogan = cut_out(logo.crop(SLOGAN_BOX)).resize((627, 33), Image.LANCZOS)
    page = Image.new("RGB", (1190, 300), (255, 255, 255))
    page.paste(mark, (0, 0), disc.resize((300, 300), Image.LANCZOS))
    page.paste(word, (335, 72), word)
    page.paste(slogan, (447, 200), slogan)
    save_jpg(page, ROOT / "app" / "assets" / "quotation" / "logo.jpg", quality=92)


def save_png(img, path, size):
    img = img.convert("RGB").resize((size, size), Image.LANCZOS)
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "PNG", optimize=True)
    print("wrote", path.relative_to(ROOT), img.size)


def main():
    logo = Image.open(SRC / "logo-full.jpg").convert("RGB")
    emblem = logo.crop(EMBLEM_BOX)
    lockup = logo.crop(LOCKUP_BOX)

    # Logo files used by the app.
    save_jpg(pad_square(emblem, 0.08), OUT / "emblem.jpg", 512)
    save_jpg(pad(lockup, 0.04), OUT / "logo-lockup.jpg", 900)

    make_lettering(logo)
    make_quotation_logo(logo)

    # Banners and photos.
    save_jpg(Image.open(SRC / "banner-wide.jpg"), OUT / "banner-wide.jpg", 1600)
    save_jpg(Image.open(SRC / "banner-vertical.jpg"), OUT / "banner-vertical.jpg", 1600)
    save_jpg(Image.open(SRC / "photo-planted-tank.jpg"), OUT / "photo-planted-tank.jpg", 1600)
    save_jpg(Image.open(SRC / "photo-red-plants.jpg"), OUT / "photo-red-plants.jpg", 1600)

    # Favicon and PWA icons (the emblem on black). Maskable icons keep the mark
    # inside the central safe zone, so they get a wider margin.
    icon = pad_square(emblem, 0.10)
    maskable = pad_square(emblem, 0.30)
    save_png(icon, WEB / "favicon.png", 64)
    save_png(icon, WEB / "icons" / "Icon-192.png", 192)
    save_png(icon, WEB / "icons" / "Icon-512.png", 512)
    save_png(maskable, WEB / "icons" / "Icon-maskable-192.png", 192)
    save_png(maskable, WEB / "icons" / "Icon-maskable-512.png", 512)

    # Social share preview (1200 x 630, the wide banner centre-cropped).
    banner = Image.open(SRC / "banner-wide.jpg").convert("RGB")
    w, h = banner.size
    target_h = int(w * 630 / 1200)
    top = (h - target_h) // 2
    save_jpg(banner.crop((0, top, w, top + target_h)).resize((1200, 630), Image.LANCZOS), OUT / "og-image.jpg")

    # Hero crops of the real tank photo (1280 x 720): the wide one drops the
    # filter equipment on the left edge; the tall one (phones) centres on the
    # red stem bush, leaving the plain upper water for the headline.
    tank = Image.open(SRC / "photo-planted-tank.jpg").convert("RGB")
    save_jpg(tank.crop(HERO_WIDE_BOX), OUT / "hero-wide.jpg", quality=86)
    save_jpg(tank.crop(HERO_TALL_BOX), OUT / "hero-tall.jpg", quality=86)

    # Video: the original ends with a logo card (from ~17.8 s). Keep 0-17.6 s,
    # crossfade its last second into its first so the loop has no jump, drop
    # the sound, 30 fps, web-friendly MP4. Poster = a frame with the tetras.
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        try:
            import imageio_ffmpeg
            ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
        except ImportError:
            ffmpeg = None
    if ffmpeg:
        src = str(SRC / "video.mp4")
        loop = ("[0:v]trim=1:17.6,setpts=PTS-STARTPTS,fps=30[a];"
                "[0:v]trim=0:1,setpts=PTS-STARTPTS,fps=30[b];"
                "[a][b]xfade=transition=fade:duration=1:offset=15.6,format=yuv420p[v]")
        subprocess.run([ffmpeg, "-loglevel", "error", "-y", "-i", src, "-filter_complex", loop,
                        "-map", "[v]", "-an", "-c:v", "libx264", "-profile:v", "main",
                        "-preset", "slow", "-crf", "28", "-movflags", "+faststart",
                        str(OUT / "tank-video.mp4")], check=True)
        subprocess.run([ffmpeg, "-loglevel", "error", "-y", "-ss", str(POSTER_TIME), "-i", src,
                        "-frames:v", "1", "-q:v", "3", str(OUT / "tank-video-poster.jpg")], check=True)
        print("wrote app/web/brand/tank-video.mp4 and poster")
    else:
        print("ffmpeg not found: video skipped (pip install imageio-ffmpeg)")


if __name__ == "__main__":
    main()
