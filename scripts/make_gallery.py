"""Builds the website's gallery from the original Instagram photos and videos.

Originals live in `scafolia/` (not in git). Web copies go to
`app/web/brand/gallery/` and the list the site shows is written to
`app/lib/features/gallery/gallery_items.dart`.

    pip install pillow imageio-ffmpeg
    python scripts/make_gallery.py

To add or remove something, edit PHOTOS or VIDEOS and run it again. Entries
name the start of the original's file name. Crops are fractions of the
picture (left, top, right, bottom). Videos are cut short and have no sound:
the music on Instagram posts is not licensed for use on a website.
"""
import glob
import os
import subprocess
from concurrent.futures import ThreadPoolExecutor

import imageio_ffmpeg
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'scafolia')
OUT = os.path.join(ROOT, 'app', 'web', 'brand', 'gallery')
DART = os.path.join(ROOT, 'app', 'lib', 'features', 'gallery', 'gallery_items.dart')

# (original, web name, group, caption[, crop])
PHOTOS = [
    ('3322253194361009967_56118236907', 'dutch-colour-bed', 'tanks', 'Layered colour, front to back'),
    ('3569924028690833224_56118236907_1', 'driftwood-arch', 'tanks', 'Driftwood arch with red stems'),
    ('4046616622465462686_1761212347', 'vertical-vivarium', 'terrariums', 'Vertical garden with ferns, moss and roots'),
    ('3097395400591447872_56118236907', 'blue-rams', 'fish', 'A pair of electric blue rams'),
    ('3419994349785129111_56118236907', 'driftwood-valley', 'tanks', 'Twisted driftwood over a sand path'),
    ('3078476559631033280_56118236907', 'pink-stems', 'plants', 'Pink stems reaching for the light'),
    ('2961347243103209195_56118236907', 'red-betta', 'fish', 'Halfmoon betta'),
    ('3569924028690833224_56118236907_2', 'mossy-stumps', 'tanks', 'Moss-topped wood and orange stems'),
    ('3420374183187140829_56118236907', 'rainbowfish-dark', 'fish', 'Boesemani rainbowfish'),
    ('3286993410414205443_56118236907', 'gnarled-wood', 'tanks', 'Old wood, young plants'),
    ('3390976946367729697_56118236907', 'bucephalandra-wood', 'plants', 'Bucephalandra settled on wood'),
    ('3569924028690833224_56118236907_3', 'open-water', 'tanks', 'Open water and tall stones'),
    ('3505911380317271069_56118236907', 'tetras-red-stems', 'fish', 'Tetras above a red hedge'),
    ('3253056945811052800_56118236907', 'stone-and-stems', 'tanks', 'Stone ridge and a wall of stems', (0.035, 0.05, 0.965, 0.95)),
    ('3497653893608700390_56118236907', 'red-shrimp', 'fish', 'Red shrimp in the grass'),
    ('3346466036689655202_56118236907', 'rock-ledge', 'tanks', 'Rock ledge with Anubias'),
    ('3487467074707185822_5703502757', 'grass-tuft', 'plants', 'A perfect tuft'),
    ('2994219918754874180_56118236907', 'rainbowfish-serpae', 'fish', 'Rainbowfish and tetras in a planted tank'),
    ('4012549151975646042_1761212347', 'fern-crown', 'tanks', 'A crown of Java fern'),
    ('3718219417525392847_56118236907', 'discus-portrait', 'fish', 'Discus portrait'),
    ('3312480632108479263_56118236907', 'night-garden', 'tanks', 'Stone, stems and a low green carpet'),
    ('3495764281550409252_56118236907', 'feathery-stems', 'plants', 'Feathery stem plants'),
    ('4042967926155713907_1761212347', 'clownfish', 'fish', 'Clownfish and wrasse'),
    ('3581282019004175528_56118236907', 'dense-corner', 'tanks', 'A dense corner with room to swim'),
    ('3986166965257343262_67841344516_3', 'bucephalandra-shade', 'plants', 'Bucephalandra in the shade'),
    ('4053841221356725115_1761212347', 'discus-group', 'fish', 'Discus group over driftwood'),
    ('3253664433410996938_56118236907', 'colour-reflections', 'tanks', 'Colour, doubled by the surface'),
    ('3505188001339663658_56118236907', 'floating-leaves', 'plants', 'Floating plants in flower'),
    ('4028599283330489668_1761212347', 'framed-greenery', 'terrariums', 'Greenery under a favourite painting', (0, 0.31, 1, 0.93)),
    ('4021922349569641863_1761212347', 'discus-bokeh', 'fish', 'Discus on the move'),
    ('3342105827674300427_56118236907', 'dutch-street', 'tanks', 'Rows of colour in a long tank'),
    ('3516180713995854226_56118236907', 'java-fern', 'plants', 'Java fern'),
    ('3824931089769526906_56118236907', 'rainbowfish-leaves', 'fish', 'Rainbowfish among the leaves'),
    ('3595050352447875808_56118236907', 'above-and-below', 'tanks', 'Growth above and below the waterline'),
    ('3509534581542668889_56118236907', 'betta-stones', 'fish', 'Betta between the stones'),
    ('4016838274299276891_1761212347', 'red-hedge', 'plants', 'A hedge of red stems', (0.155, 0.06, 0.845, 0.93)),
    ('2961344445309416094_56118236907', 'planted-classic', 'tanks', 'Fern, wood and river stone'),
    ('3723264721102768513_56118236907', 'discus-shoal', 'fish', 'Young discus'),
    ('4029970773074484541_1761212347', 'leaf-frame', 'plants', 'Red leaves behind green', (0.135, 0, 0.865, 1)),
    ('3034824631963591955_56118236907', 'pink-tips', 'plants', 'Pink tips under strong light'),
    ('2991297196696909350_56118236907', 'nano-stone', 'tanks', 'A small tank, fully grown in'),
    ('4019104038511384037_1761212347', 'copperband', 'fish', 'Copperband butterflyfish'),
    ('3429067997754142825_56118236907', 'dark-leaves', 'plants', 'Dark leaves on wood'),
    ('2994941489601802545_56118236907', 'tetra-shoal', 'fish', 'A small shoal'),
    ('3486791396366320190_56118236907', 'surface-stems', 'tanks', 'Stems meeting the surface'),
    ('3986166965257343262_67841344516_7', 'coleus', 'terrariums', 'Coleus in close-up'),
    ('3500230697028454107_56118236907', 'tetras-foreground', 'fish', 'Tetras over the foreground'),
    ('3300058894537615649_56118236907', 'pink-forest', 'plants', 'Inside the red stems'),
    ('3027693865632832815_56118236907', 'silver-rainbow', 'fish', 'Rainbowfish in the light', (0, 0.17, 1, 0.89)),
    ('3482424043570721144_56118236907', 'floating-pads', 'plants', 'Floating pads'),
    ('3986166965257343262_67841344516_2', 'fern-on-wood', 'plants', 'Water fern on driftwood'),
    ('3500830910403454047_56118236907', 'spotted-leaves', 'plants', 'Spotted leaves'),
    ('3026848783180460667_56118236907', 'golden-algae-eater', 'fish', 'At rest on stone', (0, 0.12, 1, 0.85)),
    ('3532714743292703726_56118236907', 'fresh-stems', 'plants', 'Fresh green stems'),
    ('3014195443883694830_56118236907', 'red-guppy', 'fish', 'Red guppy'),
    ('3986166965257343262_67841344516_5', 'reef-start', 'tanks', 'A new reef tank, first clownfish'),
    ('3415759153569342647_56118236907', 'new-growth', 'plants', 'New growth'),
    ('3008749653168398172_56118236907', 'striped-cichlid', 'fish', 'Striped cichlid'),
    ('3442900700492322720_56118236907', 'evening-room', 'tanks', 'Evening light in the room'),
]

# (original, web name, group, caption, start second, length)
VIDEOS = [
    ('4021240805871988338_1761212347', 'v-discus-tank', 'fish', 'Discus and angelfish', 14.5, 12),
    ('4034317712100422502_1761212347', 'v-dutch-tank', 'tanks', 'A Dutch-style tank in the studio', 0, 12),
    ('4024145005471714640_1761212347', 'v-paludarium', 'terrariums', 'Leaves above, water below', 13, 13),
    ('3267189724620190701_56118236907', 'v-red-stems', 'plants', 'Rainbowfish around red stems', 0, 12),
    ('4040116758488369764_1761212347', 'v-angelfish', 'fish', 'Angelfish in a planted tank', 0, 8),
    ('4043680512375482804_1761212347', 'v-jungle', 'tanks', 'Around a jungle layout', 0, 14),
    ('4023378352047808556_1761212347', 'v-cichlids', 'fish', 'Cichlids and dragon stone', 0, 12),
    ('4047310514998981381_1761212347', 'v-hardscape', 'tanks', 'Building a rock hardscape', 6, 16),
    ('2992048245611679192_56118236907', 'v-nano', 'tanks', 'The small tank, alive', 0, 12),
    ('3039212622760200209_56118236907', 'v-shrimp', 'fish', 'A red shrimp grazing', 0, 12),
    ('3560265802856772240_56118236907', 'v-crypts', 'plants', 'Cryptocorynes in the current', 0, 12),
    ('3427672980380572836_56118236907', 'v-goldfish', 'fish', 'Goldfish under blue light', 0, 12),
    ('3491894422206620529_56118236907', 'v-cube', 'tanks', 'A planted cube', 0, 12),
    ('3507447486871439635_56118236907', 'v-leaves', 'plants', 'Slow green', 0, 12),
]


def source(prefix, ext):
    found = glob.glob(os.path.join(SRC, prefix + '*' + ext))
    assert len(found) == 1, (prefix, found)
    return found[0]


def save(im, name):
    for suffix, side, quality in (('', 1280, 76), ('-s', 560, 72)):
        copy = im.copy()
        copy.thumbnail((side, side), Image.LANCZOS)
        copy.save(os.path.join(OUT, f'{name}{suffix}.webp'), quality=quality, method=5)
    return im.width / im.height


def photo(row):
    original, name, group, caption, *crop = row
    im = Image.open(source(original, '.jpg')).convert('RGB')
    if crop:
        l, t, r, b = crop[0]
        im = im.crop((int(l * im.width), int(t * im.height), int(r * im.width), int(b * im.height)))
    return name, group, caption, save(im, name), False


def video(row):
    original, name, group, caption, start, length = row
    src, out = source(original, '.mp4'), os.path.join(OUT, name + '.mp4')
    ff = [imageio_ffmpeg.get_ffmpeg_exe(), '-v', 'error', '-y', '-threads', '2']
    subprocess.run([*ff, '-ss', str(start), '-t', str(length), '-i', src, '-an',
                    '-vf', "scale='if(gt(iw,ih),960,540)':-2,fps=30", '-c:v', 'libx264', '-preset', 'slow',
                    '-crf', '29', '-maxrate', '1200k', '-bufsize', '2400k', '-pix_fmt', 'yuv420p',
                    '-movflags', '+faststart', out], check=True)
    still = os.path.join(OUT, name + '.png')
    subprocess.run([*ff, '-ss', '0.5', '-i', out, '-frames:v', '1', still], check=True)
    with Image.open(still) as im:
        ratio = save(im.convert('RGB'), name)
    os.remove(still)
    return name, group, caption, ratio, True


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.dirname(DART), exist_ok=True)
    with ThreadPoolExecutor(4) as pool:
        items = [*pool.map(photo, PHOTOS)]
    with ThreadPoolExecutor(2) as pool:
        items += pool.map(video, VIDEOS)
    keep = {n + s for n, _, _, _, v in items for s in ('.webp', '-s.webp', *(['.mp4'] if v else []))}
    for f in os.listdir(OUT):
        if f not in keep and not f.startswith('ba-'):
            print('not in the list any more:', f)
    with open(DART, 'w', encoding='utf-8', newline='\n') as f:
        f.write("// Written by scripts/make_gallery.py. Edit the lists there, not here.\n"
                "import 'gallery_models.dart';\n\nconst galleryItems = <GalleryItem>[\n")
        for name, group, caption, ratio, is_video in items:
            text = caption.replace("'", "\\'")
            f.write(f"  GalleryItem('{name}', GalleryGroup.{group}, '{text}', {ratio:.3f}"
                    f"{', isVideo: true' if is_video else ''},),\n")
        f.write('];\n')
    print(len(items), 'items')


if __name__ == '__main__':
    main()
