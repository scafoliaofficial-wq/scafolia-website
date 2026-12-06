"""Generate the demo images shipped in app/web/demo/.

These are stylised placeholders (drawn shapes, not photos) so the site looks
complete before the client uploads real photos from the admin panel. Product
images carry a small "Demo image" mark.

Needs Pillow:  python -m pip install pillow
Run:           python scripts/make_demo_images.py [output_dir]
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "app" / "web" / "demo"

W, H = 1200, 900


# ---------------------------------------------------------------- helpers
def font(size):
    for name in ("arialbd.ttf", "Arial Bold.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default(size=size)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def vgradient(w, h, top, bottom):
    img = Image.new("RGB", (w, h), top)
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bottom, y / max(1, h - 1)))
    return img


def radial_glow(img, cx, cy, r, color, strength=110):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (strength,))
    layer = layer.filter(ImageFilter.GaussianBlur(r / 2))
    img.alpha_composite(layer)


def overlay(img, draw_fn, blur=0):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(layer), layer)
    if blur:
        layer = layer.filter(ImageFilter.GaussianBlur(blur))
    img.alpha_composite(layer)


def mark(img):
    d = ImageDraw.Draw(img)
    f = font(max(14, img.width // 70))
    text = "Demo image"
    tw = d.textlength(text, font=f)
    pad = 10
    x, y = img.width - tw - pad * 3, img.height - f.size - pad * 3
    d.rounded_rectangle([x - pad, y - pad // 2, x + tw + pad, y + f.size + pad], 8, fill=(0, 0, 0, 90))
    d.text((x, y), text, font=f, fill=(255, 255, 255, 220))


def save(img, name):
    img = img.convert("RGBA")
    # Product shots (p-*) are shown uncropped, so the mark stays visible.
    # Scenes are cropped to fit wide banners, where a corner mark gets cut off.
    if name.startswith("p-"):
        mark(img)
    OUT.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(OUT / name, "JPEG", quality=84, optimize=True, progressive=True)
    print("wrote", name)


# ---------------------------------------------------------------- scene parts
def rays(img, rnd, count=6, alpha=40):
    def fn(d, _):
        for _ in range(count):
            x = rnd.randint(0, img.width)
            w = rnd.randint(40, 140)
            skew = rnd.randint(-200, 200)
            d.polygon([(x, 0), (x + w, 0), (x + w + skew + 120, img.height), (x + skew, img.height)],
                      fill=(255, 255, 230, alpha))
    overlay(img, fn, blur=30)


def blade(d, x, base, height, width, color, lean):
    pts = []
    steps = 10
    for i in range(steps + 1):
        t = i / steps
        px = x + lean * t * t * height / 3
        py = base - height * t
        pts.append((px, py))
    left = [(px - width * (1 - t / 1.2) / 2, py) for (px, py), t in zip(pts, [i / steps for i in range(steps + 1)])]
    right = [(px + width * (1 - t / 1.2) / 2, py) for (px, py), t in zip(pts, [i / steps for i in range(steps + 1)])]
    d.polygon(left + right[::-1], fill=color)


def plants(img, rnd, x0, x1, base, hmin, hmax, colors, n, width=(8, 18), blur=0):
    def fn(d, _):
        for _ in range(n):
            blade(d, rnd.uniform(x0, x1), base + rnd.uniform(-10, 10), rnd.uniform(hmin, hmax),
                  rnd.uniform(*width), rnd.choice(colors) + (255,), rnd.uniform(-0.6, 0.6))
    overlay(img, fn, blur)


def stem_plants(img, rnd, x0, x1, base, hmin, hmax, colors, n):
    def fn(d, _):
        for _ in range(n):
            x = rnd.uniform(x0, x1)
            h = rnd.uniform(hmin, hmax)
            col = rnd.choice(colors) + (255,)
            d.line([(x, base), (x + rnd.uniform(-20, 20), base - h)], fill=col, width=3)
            for k in range(int(h // 14)):
                y = base - k * 14
                cx = x + (y - base) / h * rnd.uniform(-20, 20) * -1
                r = 7 + 5 * (k / max(1, h // 14))
                d.ellipse([cx - r, y - r / 2, cx + r, y + r / 2], fill=col)
    overlay(img, fn)


def rock(d, cx, base, w, h, rnd, light=(150, 150, 140), dark=(85, 88, 84)):
    pts = []
    n = 9
    for i in range(n):
        a = math.pi + math.pi * i / (n - 1)
        rr = rnd.uniform(0.75, 1.05)
        pts.append((cx + math.cos(a) * w / 2 * rr, base + math.sin(a) * h * rr))
    top = min(p[1] for p in pts)
    pts[n // 2] = (cx + rnd.uniform(-w * .15, w * .15), top - h * .15)
    d.polygon(pts, fill=dark + (255,))
    inner = [(cx + (x - cx) * .8 - w * .06, base + (y - base) * .85) for x, y in pts]
    d.polygon(inner, fill=light + (255,))
    for _ in range(4):
        x = cx + rnd.uniform(-w / 3, w / 3)
        d.line([(x, base - h * rnd.uniform(.2, .8)), (x + rnd.uniform(-20, 20), base)], fill=dark + (200,), width=3)


def rocks(img, rnd, spec, light=(150, 150, 140), dark=(85, 88, 84)):
    def fn(d, _):
        for cx, w, h in spec:
            rock(d, cx, img.height * .86, w, h, rnd, light, dark)
    overlay(img, fn)


def driftwood(img, rnd, x, base, scale=1.0, color=(92, 62, 40)):
    def branch(d, x0, y0, ang, length, width, depth):
        if depth == 0 or width < 2:
            return
        x1 = x0 + math.cos(ang) * length
        y1 = y0 - math.sin(ang) * length
        d.line([(x0, y0), (x1, y1)], fill=color + (255,), width=int(width))
        d.ellipse([x1 - width / 2, y1 - width / 2, x1 + width / 2, y1 + width / 2], fill=color + (255,))
        for _ in range(2):
            branch(d, x1, y1, ang + rnd.uniform(-.7, .7), length * rnd.uniform(.6, .8), width * .65, depth - 1)

    overlay(img, lambda d, _: branch(d, x, base, math.pi / 2 + rnd.uniform(-.5, .5), 170 * scale, 34 * scale, 5))


def substrate(img, top_frac=.84, color=(120, 98, 70), color2=(70, 56, 40)):
    def fn(d, _):
        y = img.height * top_frac
        d.rectangle([0, y, img.width, img.height], fill=color2 + (255,))
        d.ellipse([-img.width * .2, y - 40, img.width * 1.2, y + 60], fill=color + (255,))
    overlay(img, fn)


def carpet(img, rnd, y, color=(96, 170, 60), n=900):
    def fn(d, _):
        for _ in range(n):
            x = rnd.uniform(0, img.width)
            yy = y + rnd.uniform(-12, 18)
            r = rnd.uniform(4, 9)
            c = tuple(max(0, min(255, v + rnd.randint(-20, 20))) for v in color)
            d.ellipse([x - r, yy - r * .7, x + r, yy + r * .7], fill=c + (255,))
    overlay(img, fn)


def fish(img, rnd, n, colors, size=(16, 26), area=(.15, .65)):
    def fn(d, _):
        for _ in range(n):
            x = rnd.uniform(100, img.width - 100)
            y = rnd.uniform(img.height * area[0], img.height * area[1])
            s = rnd.uniform(*size)
            c = rnd.choice(colors) + (255,)
            direction = rnd.choice([-1, 1])
            d.ellipse([x - s, y - s * .4, x + s, y + s * .4], fill=c)
            tx = x - direction * s
            d.polygon([(tx, y), (tx - direction * s * .6, y - s * .4), (tx - direction * s * .6, y + s * .4)], fill=c)
    overlay(img, fn)


def bubbles(img, rnd, n=30):
    def fn(d, _):
        for _ in range(n):
            x = rnd.uniform(0, img.width)
            y = rnd.uniform(0, img.height * .8)
            r = rnd.uniform(2, 7)
            d.ellipse([x - r, y - r, x + r, y + r], outline=(255, 255, 255, 140), width=2)
    overlay(img, fn)


def vignette(img, strength=120):
    """Darken the corners only, leaving the centre untouched."""
    w, h = img.size
    mask = Image.new("L", (w, h), 255)
    ImageDraw.Draw(mask).ellipse([-w * .15, -h * .2, w * 1.15, h * 1.2], fill=0)
    mask = mask.filter(ImageFilter.GaussianBlur(min(w, h) / 6)).point(lambda v: v * strength // 255)
    dark = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    dark.putalpha(mask)
    img.alpha_composite(dark)


# ---------------------------------------------------------------- scenes
GREENS = [(46, 125, 50), (67, 160, 71), (104, 159, 56), (27, 94, 32), (130, 180, 70)]
DEEP = [(30, 80, 45), (24, 66, 40), (40, 95, 55)]


def water(w, h, top=(178, 223, 219), bottom=(20, 84, 90)):
    return vgradient(w, h, top, bottom).convert("RGBA")


def scene_iwagumi(seed, w=W, h=H):
    rnd = random.Random(seed)
    img = water(w, h, (196, 230, 222), (40, 110, 110))
    rays(img, rnd)
    plants(img, rnd, 0, w, h * .86, 80, 200, DEEP, 120, blur=6)
    substrate(img)
    rocks(img, rnd, [(w * .38, 330, 360), (w * .62, 220, 230), (w * .2, 160, 150), (w * .8, 140, 120)])
    carpet(img, rnd, h * .85)
    fish(img, rnd, 40, [(230, 90, 60), (245, 140, 80)], size=(8, 12), area=(.2, .5))
    bubbles(img, rnd)
    vignette(img)
    return img


def scene_dutch(seed, w=W, h=H):
    rnd = random.Random(seed)
    img = water(w, h, (205, 232, 210), (40, 100, 70))
    rays(img, rnd, 5, 30)
    substrate(img, .88, (90, 70, 50), (60, 45, 30))
    for i, cols in enumerate([[(200, 60, 50), (220, 90, 60)], GREENS[:3], [(150, 190, 60)], [(170, 70, 120)], GREENS[2:]]):
        x0 = w * (i / 5)
        stem_plants(img, rnd, x0, x0 + w / 5, h * .88, h * .35, h * .7, cols, 14)
    carpet(img, rnd, h * .88, (90, 160, 70), 500)
    fish(img, rnd, 25, [(60, 130, 230), (230, 60, 60)], size=(9, 13))
    vignette(img)
    return img


def scene_nature(seed, w=W, h=H):
    rnd = random.Random(seed)
    img = water(w, h, (210, 236, 226), (30, 90, 85))
    rays(img, rnd)
    plants(img, rnd, 0, w, h * .86, 150, 380, DEEP, 160, blur=5)
    substrate(img)
    driftwood(img, rnd, w * .45, h * .86, 1.3)
    driftwood(img, rnd, w * .6, h * .86, 1.0)
    plants(img, rnd, w * .3, w * .75, h * .86, 30, 90, GREENS, 120, width=(6, 12))
    carpet(img, rnd, h * .86, (110, 175, 70), 500)
    fish(img, rnd, 35, [(70, 150, 255), (255, 80, 70)], size=(8, 11))
    bubbles(img, rnd, 20)
    vignette(img)
    return img


def scene_paludarium(seed, w=W, h=H):
    rnd = random.Random(seed)
    img = vgradient(w, h, (230, 240, 225), (160, 200, 170)).convert("RGBA")
    water_top = h * .55

    def wfn(d, _):
        d.rectangle([0, water_top, w, h], fill=(40, 110, 110, 235))
        d.line([(0, water_top), (w, water_top)], fill=(255, 255, 255, 160), width=4)
    overlay(img, wfn)
    rocks(img, rnd, [(w * .3, 460, 520), (w * .7, 360, 420)], (120, 115, 100), (70, 66, 58))
    plants(img, rnd, w * .1, w * .55, h * .4, 80, 220, GREENS, 60, width=(10, 24))
    plants(img, rnd, w * .55, w * .95, h * .5, 60, 180, GREENS, 50, width=(10, 26))
    carpet(img, rnd, h * .38, (80, 150, 60), 250)
    substrate(img, .9, (100, 85, 60), (60, 50, 35))
    fish(img, rnd, 15, [(240, 200, 60), (230, 90, 60)], size=(8, 12), area=(.62, .85))
    vignette(img)
    return img


def scene_terrarium(seed, w=W, h=H):
    rnd = random.Random(seed)
    img = vgradient(w, h, (60, 70, 62), (24, 30, 26)).convert("RGBA")
    radial_glow(img, w // 2, h // 3, 300, (255, 240, 200), 70)
    cx, top, bottom, rw = w / 2, h * .12, h * .9, w * .26

    def jar(d, _):
        d.rounded_rectangle([cx - rw, top, cx + rw, bottom], 60, fill=(220, 235, 230, 40), outline=(230, 245, 240, 200), width=6)
        d.rounded_rectangle([cx - rw * .55, top - 50, cx + rw * .55, top + 10], 14, fill=(120, 90, 60, 255))
        for i, (col, frac) in enumerate([((70, 60, 50), .9), ((140, 120, 90), .82), ((60, 45, 35), .76)]):
            y0 = top + (bottom - top) * frac
            d.rectangle([cx - rw + 6, y0, cx + rw - 6, bottom - 6 if i == 0 else top + (bottom - top) * ([.9, .82][i - 1])], fill=col + (255,))
    overlay(img, jar)

    def inside(d, _):
        base = top + (bottom - top) * .76
        for _ in range(140):
            x = rnd.uniform(cx - rw + 20, cx + rw - 20)
            r = rnd.uniform(6, 14)
            d.ellipse([x - r, base - r, x + r, base + r * .6], fill=rnd.choice(GREENS) + (255,))
        rock(d, cx - rw * .35, base + 6, 140, 120, rnd)
    overlay(img, inside)
    plants(img, rnd, cx - rw * .1, cx + rw * .6, top + (bottom - top) * .76, 80, 260, GREENS, 30, width=(10, 22))
    vignette(img, 160)
    return img


def scene_nano(seed, w=W, h=H):
    rnd = random.Random(seed)
    img = vgradient(w, h, (236, 236, 230), (200, 204, 196)).convert("RGBA")
    tx0, ty0, tx1, ty1 = w * .22, h * .2, w * .78, h * .82
    tank = water(int(tx1 - tx0), int(ty1 - ty0), (200, 232, 222), (40, 110, 100))
    trnd = random.Random(seed + 1)
    substrate(tank, .78)
    rocks(tank, trnd, [(tank.width * .4, 180, 200), (tank.width * .7, 110, 120)])
    carpet(tank, trnd, tank.height * .78, n=300)
    fish(tank, trnd, 10, [(230, 60, 50)], size=(6, 9))
    img.alpha_composite(tank, (int(tx0), int(ty0)))
    d = ImageDraw.Draw(img)
    d.rectangle([tx0, ty0, tx1, ty1], outline=(250, 250, 250), width=6)
    d.rectangle([tx0 - 30, ty1, tx1 + 30, ty1 + 40], fill=(70, 60, 50))
    vignette(img, 80)
    return img


def scene_before(seed, w=W, h=H):
    rnd = random.Random(seed)
    img = water(w, h, (150, 160, 120), (60, 70, 45))
    plants(img, rnd, 0, w, h * .86, 40, 180, [(90, 100, 50), (110, 110, 60)], 40, blur=3)
    substrate(img, .84, (110, 100, 80), (70, 60, 45))
    rocks(img, rnd, [(w * .5, 260, 200)], (120, 120, 100), (80, 80, 60))

    def algae(d, _):
        for _ in range(500):
            x, y = rnd.uniform(0, w), rnd.uniform(0, h)
            r = rnd.uniform(3, 18)
            d.ellipse([x - r, y - r, x + r, y + r], fill=(110, 120, 50, rnd.randint(30, 90)))
    overlay(img, algae, blur=4)
    overlay(img, lambda d, _: d.rectangle([0, 0, w, h], fill=(120, 110, 60, 70)))
    vignette(img, 160)
    return img


# ---------------------------------------------------------------- product shots
def studio(bg=(242, 246, 240), bg2=(214, 226, 214)):
    img = vgradient(W, H, bg, bg2).convert("RGBA")
    overlay(img, lambda d, _: d.ellipse([W * .25, H * .78, W * .75, H * .9], fill=(0, 0, 0, 60)), blur=20)
    return img


def label_text(d, cx, cy, text, size, fill=(255, 255, 255)):
    f = font(size)
    tw = d.textlength(text, font=f)
    d.text((cx - tw / 2, cy - size / 2), text, font=f, fill=fill)


def p_pot_plant(seed, leaf_colors, tall=False):
    rnd = random.Random(seed)
    img = studio()
    cx, base = W / 2, H * .82

    def fn(d, _):
        d.polygon([(cx - 120, base - 180), (cx + 120, base - 180), (cx + 90, base), (cx - 90, base)], fill=(40, 40, 40, 255))
        d.rectangle([cx - 130, base - 200, cx + 130, base - 175], fill=(55, 55, 55, 255))
    overlay(img, fn)
    if tall:
        stem_plants(img, rnd, cx - 90, cx + 90, base - 190, 250, 420, leaf_colors, 9)
    else:
        def leaves(d, layer):
            for _ in range(16):
                ang = rnd.uniform(-2.5, -0.6)
                length = rnd.uniform(140, 260)
                x1 = cx + math.cos(ang) * length
                y1 = base - 190 + math.sin(ang) * length
                d.line([(cx, base - 190), (x1, y1)], fill=(60, 100, 50, 255), width=5)
                lw = rnd.uniform(40, 60)
                leaf = Image.new("RGBA", (int(lw * 3), int(lw * 1.4)), (0, 0, 0, 0))
                ImageDraw.Draw(leaf).ellipse([0, 0, leaf.width - 1, leaf.height - 1], fill=rnd.choice(leaf_colors) + (255,))
                leaf = leaf.rotate(-math.degrees(ang), expand=True)
                layer.alpha_composite(leaf, (int(x1 - leaf.width / 2), int(y1 - leaf.height / 2)))
        overlay(img, leaves)
    return img


def p_tissue_cup(seed, color):
    rnd = random.Random(seed)
    img = studio()
    cx, base = W / 2, H * .82

    def fn(d, layer):
        d.polygon([(cx - 150, base - 380), (cx + 150, base - 380), (cx + 120, base), (cx - 120, base)], fill=(230, 240, 240, 120), outline=(200, 215, 215, 255))
        d.rectangle([cx - 160, base - 410, cx + 160, base - 375], fill=(245, 245, 245, 255), outline=(200, 200, 200, 255))
        d.polygon([(cx - 135, base - 120), (cx + 135, base - 120), (cx + 120, base - 4), (cx - 120, base - 4)], fill=(220, 210, 170, 200))
    overlay(img, fn)
    plants(img, rnd, cx - 110, cx + 110, base - 120, 40, 170, [color, tuple(min(255, c + 30) for c in color)], 70, width=(5, 10))
    return img


def p_moss(seed):
    rnd = random.Random(seed)
    img = studio()
    cx, cy = W / 2, H * .62

    def fn(d, _):
        for _ in range(1600):
            a, r = rnd.uniform(0, 2 * math.pi), rnd.uniform(0, 1) ** .5 * 240
            x, y = cx + math.cos(a) * r * 1.3, cy + math.sin(a) * r * .6
            rr = rnd.uniform(3, 8)
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=rnd.choice(GREENS) + (255,))
    overlay(img, fn)
    return img


def p_fish(seed, colors, stripe=None, bg=((205, 232, 236), (60, 130, 150))):
    rnd = random.Random(seed)
    img = vgradient(W, H, *bg).convert("RGBA")
    plants(img, rnd, 0, W, H, 200, 600, DEEP, 60, blur=10)
    cx, cy, s = W / 2, H / 2, 260

    def fn(d, _):
        d.polygon([(cx - s * .8, cy), (cx - s * 1.35, cy - s * .45), (cx - s * 1.25, cy), (cx - s * 1.35, cy + s * .45)], fill=colors[1] + (255,))
        d.ellipse([cx - s, cy - s * .42, cx + s, cy + s * .42], fill=colors[0] + (255,))
        if stripe:
            d.rectangle([cx - s * .7, cy - s * .12, cx + s * .7, cy + s * .02], fill=stripe + (255,))
        d.polygon([(cx - s * .1, cy - s * .38), (cx + s * .3, cy - s * .38), (cx + s * .05, cy - s * .7)], fill=colors[1] + (255,))
        d.ellipse([cx + s * .6, cy - s * .12, cx + s * .74, cy + s * .02], fill=(20, 20, 20, 255))
    overlay(img, fn)
    return img


def p_shrimp(seed):
    rnd = random.Random(seed)
    img = vgradient(W, H, (215, 236, 230), (80, 140, 120)).convert("RGBA")
    plants(img, rnd, 0, W, H, 150, 500, DEEP, 50, blur=10)

    def fn(d, _):
        cx, cy = W / 2, H / 2
        for i in range(7):
            a = math.pi * .9 - i * .32
            r = 180
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r * .6 - 40
            s = 95 - i * 9
            d.ellipse([x - s, y - s * .7, x + s, y + s * .7], fill=(205 - i * 5, 40, 35, 255))
        d.line([(cx - 160, cy - 20), (cx - 420, cy - 220)], fill=(190, 40, 35, 255), width=4)
        d.line([(cx - 150, cy - 10), (cx - 430, cy - 120)], fill=(190, 40, 35, 255), width=4)
        d.ellipse([cx - 175, cy - 55, cx - 150, cy - 30], fill=(15, 15, 15, 255))
    overlay(img, fn)
    return img


def p_stone(seed, light, dark):
    rnd = random.Random(seed)
    img = studio()
    overlay(img, lambda d, _: rock(d, W / 2, H * .82, 520, 480, rnd, light, dark))
    return img


def p_wood(seed, color):
    rnd = random.Random(seed)
    img = studio()
    driftwood(img, rnd, W / 2, H * .82, 1.15, color)
    return img


def p_bag(seed, color, title, sub):
    img = studio()
    cx, base = W / 2, H * .84

    def fn(d, _):
        d.rounded_rectangle([cx - 230, base - 600, cx + 230, base], 40, fill=color + (255,))
        d.rectangle([cx - 230, base - 600, cx + 230, base - 560], fill=tuple(max(0, c - 40) for c in color) + (255,))
        d.rounded_rectangle([cx - 180, base - 420, cx + 180, base - 160], 18, fill=(250, 250, 245, 255))
        label_text(d, cx, base - 340, title, 52, (30, 60, 40))
        label_text(d, cx, base - 260, sub, 34, (90, 110, 95))
    overlay(img, fn)
    return img


def p_bottle(seed, color, title):
    img = studio()
    cx, base = W / 2, H * .84

    def fn(d, _):
        d.rounded_rectangle([cx - 150, base - 520, cx + 150, base], 50, fill=color + (255,))
        d.rounded_rectangle([cx - 60, base - 610, cx + 60, base - 505], 14, fill=(40, 40, 40, 255))
        d.rounded_rectangle([cx - 125, base - 380, cx + 125, base - 150], 16, fill=(250, 250, 245, 255))
        label_text(d, cx, base - 300, title, 46, (30, 60, 40))
        label_text(d, cx, base - 230, "500 ml", 32, (90, 110, 95))
    overlay(img, fn)
    return img


def p_light(seed):
    img = vgradient(W, H, (40, 48, 46), (18, 22, 20)).convert("RGBA")
    radial_glow(img, W // 2, int(H * .62), 380, (230, 255, 230), 120)

    def fn(d, _):
        d.rounded_rectangle([W * .12, H * .36, W * .88, H * .44], 20, fill=(30, 30, 30, 255), outline=(90, 90, 90, 255), width=3)
        for i in range(24):
            x = W * .15 + i * (W * .7 / 23)
            d.ellipse([x - 8, H * .42 - 8, x + 8, H * .42 + 8], fill=(255, 255, 240, 255))
        d.line([(W * .2, H * .36), (W * .2, H * .2)], fill=(120, 120, 120, 255), width=4)
        d.line([(W * .8, H * .36), (W * .8, H * .2)], fill=(120, 120, 120, 255), width=4)
    overlay(img, fn)
    return img


def p_cylinder(seed, color, label, hoses=False):
    img = studio()
    cx, base = W / 2, H * .84

    def fn(d, _):
        if hoses:
            d.line([(cx - 60, base - 560), (cx - 160, base - 760)], fill=(60, 90, 70, 255), width=22)
            d.line([(cx + 60, base - 560), (cx + 160, base - 760)], fill=(60, 90, 70, 255), width=22)
        d.rounded_rectangle([cx - 140, base - 560, cx + 140, base], 60, fill=color + (255,))
        d.rounded_rectangle([cx - 160, base - 600, cx + 160, base - 520], 30, fill=tuple(max(0, c - 50) for c in color) + (255,))
        d.rectangle([cx - 140, base - 330, cx + 140, base - 230], fill=(250, 250, 245, 255))
        label_text(d, cx, base - 280, label, 40, (30, 60, 40))
    overlay(img, fn)
    return img


# ---------------------------------------------------------------- catalogue
def main():
    wide = 1920, 900
    save(scene_nature(7, *wide), "hero.jpg")
    save(scene_iwagumi(11), "scape-iwagumi.jpg")
    save(scene_dutch(12), "scape-dutch.jpg")
    save(scene_nature(13), "scape-nature.jpg")
    save(scene_paludarium(14), "scape-paludarium.jpg")
    save(scene_terrarium(15), "scape-terrarium.jpg")
    save(scene_nano(16), "scape-nano.jpg")
    save(scene_before(21), "before-1.jpg")
    save(scene_nature(21), "after-1.jpg")
    save(scene_before(22), "before-2.jpg")
    save(scene_iwagumi(22), "after-2.jpg")

    save(p_tissue_cup(31, (90, 170, 60)), "p-monte-carlo.jpg")
    save(p_tissue_cup(32, (60, 140, 50)), "p-hairgrass.jpg")
    save(p_pot_plant(33, [(40, 100, 45), (55, 120, 55)]), "p-anubias.jpg")
    save(p_pot_plant(34, [(200, 70, 60), (220, 110, 70)], tall=True), "p-rotala.jpg")
    save(p_moss(35), "p-java-moss.jpg")
    save(p_pot_plant(36, [(70, 130, 60), (90, 150, 70)]), "p-fern.jpg")
    save(p_fish(41, [(70, 120, 220), (210, 50, 50)], stripe=(80, 220, 240)), "p-neon-tetra.jpg")
    save(p_fish(42, [(235, 110, 50), (220, 80, 40)]), "p-ember-tetra.jpg")
    save(p_shrimp(43), "p-cherry-shrimp.jpg")
    save(p_stone(51, (160, 160, 150), (90, 92, 88)), "p-seiryu-stone.jpg")
    save(p_stone(52, (150, 120, 90), (95, 70, 50)), "p-dragon-stone.jpg")
    save(p_wood(53, (110, 75, 45)), "p-spider-wood.jpg")
    save(p_bag(61, (40, 50, 45), "Aqua Soil", "Nutrient substrate"), "p-aqua-soil.jpg")
    save(p_bag(62, (200, 180, 140), "River Sand", "Cosmetic sand"), "p-sand.jpg")
    save(p_light(71), "p-light.jpg")
    save(p_cylinder(72, (60, 70, 75), "CO2 Kit"), "p-co2.jpg")
    save(p_cylinder(73, (30, 35, 40), "Canister", hoses=True), "p-filter.jpg")
    save(p_bottle(74, (40, 120, 70), "All-in-One"), "p-fertiliser.jpg")
    save(scene_terrarium(75), "p-terrarium-kit.jpg")
    save(p_wood(76, (150, 110, 80)), "p-cork-bark.jpg")


if __name__ == "__main__":
    main()
