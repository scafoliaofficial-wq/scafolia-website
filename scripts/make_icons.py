"""Generates placeholder PWA icons (a white fish on the Ocean blue) with only the
standard library. Replace app/web/icons/* and app/web/favicon.png with real
branding later; re-run with:  python -I scripts/make_icons.py
"""
import os
import struct
import zlib

BG = (2, 132, 199)        # #0284C7 (Ocean primary)
FG = (255, 255, 255)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "app", "web")
SS = 3  # supersampling for smooth edges


def in_fish(x, y):
    """Fish shape in unit square coords (0..1): ellipse body + triangular tail."""
    # body: ellipse centred (0.46, 0.5), radii (0.26, 0.17)
    if ((x - 0.46) / 0.26) ** 2 + ((y - 0.5) / 0.17) ** 2 <= 1:
        return True
    # tail: triangle (0.68,0.5) -> (0.84,0.34) -> (0.84,0.66)
    if 0.68 <= x <= 0.84:
        half = (x - 0.68) / 0.16 * 0.16
        if abs(y - 0.5) <= half:
            return True
    return False


def in_eye(x, y):
    return (x - 0.34) ** 2 + (y - 0.46) ** 2 <= 0.028 ** 2


def render(size, scale):
    """scale < 1 shrinks the fish toward the centre (maskable safe zone)."""
    rows = []
    for py in range(size):
        row = bytearray([0])  # PNG filter type 0
        for px in range(size):
            acc = [0, 0, 0]
            for sy in range(SS):
                for sx in range(SS):
                    ux = (px + (sx + 0.5) / SS) / size
                    uy = (py + (sy + 0.5) / SS) / size
                    fx = (ux - 0.5) / scale + 0.5
                    fy = (uy - 0.5) / scale + 0.5
                    if in_fish(fx, fy) and not in_eye(fx, fy):
                        c = FG
                    else:
                        c = BG
                    acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]
            n = SS * SS
            row += bytes((acc[0] // n, acc[1] // n, acc[2] // n))
        rows.append(bytes(row))
    return b"".join(rows)


def write_png(path, size, scale):
    raw = render(size, scale)

    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9))
           + chunk(b"IEND", b""))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", os.path.normpath(path))


if __name__ == "__main__":
    icons = os.path.join(OUT, "icons")
    write_png(os.path.join(icons, "Icon-192.png"), 192, 1.0)
    write_png(os.path.join(icons, "Icon-512.png"), 512, 1.0)
    # Maskable icons: content inside the central 80% safe zone.
    write_png(os.path.join(icons, "Icon-maskable-192.png"), 192, 0.7)
    write_png(os.path.join(icons, "Icon-maskable-512.png"), 512, 0.7)
    write_png(os.path.join(OUT, "favicon.png"), 48, 1.0)
