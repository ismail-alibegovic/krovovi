"""Palette grading for the Blender skyline renders (see skylines.py).

Pure Python + Pillow, so it can also be re-run on its own:

    python3 tools/art/skyline_grade.py RAW.png OUT.png --city paris --layer far

Steps: atmospheric haze toward the dusk horizon colour (stronger for the far
layer and toward the base), lit windows kept warm, and an alpha fade over the
lowest part so the sprite dissolves into the in-game ground plane.
"""
from __future__ import annotations

import argparse

from PIL import Image

HAZE = {
    # Horizon mist per city, close to the Backdrop's lower sky band.
    "sarajevo": (0x6C, 0x5C, 0x6E),
    "istanbul": (0x6B, 0x5E, 0x74),
    "paris": (0x5F, 0x63, 0x80),
}
SETTINGS = {
    # layer: (base haze, extra haze toward the base, alpha, fade start, fade end)
    "far": (0.46, 0.30, 0.86, 0.70, 0.93),
    "near": (0.16, 0.34, 1.00, 0.74, 0.97),
}
WARM = (0xF4, 0xC7, 0x7D)


def _smooth(a: float, b: float, x: float) -> float:
    if b == a:
        return 0.0
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def grade(src: str, dst: str, city: str, layer: str) -> None:
    im = Image.open(src).convert("RGBA")
    w, h = im.size
    px = im.load()
    haze = HAZE[city]
    base, extra, alpha_mul, f0, f1 = SETTINGS[layer]
    out = Image.new("RGBA", (w, h))
    po = out.load()
    for y in range(h):
        v = y / (h - 1)
        k = base + extra * _smooth(0.35, 1.0, v)
        fade = 1.0 - _smooth(f0, f1, v)
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                po[x, y] = (0, 0, 0, 0)
                continue
            lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
            warm = r > 150 and r > b * 1.35
            if warm and lum > 0.55:
                # Lit windows: keep them as small warm points, slightly hazed.
                t = 0.25 + 0.35 * (k - base)
                c = tuple(int(WARM[i] * (1 - t) + haze[i] * t) for i in range(3))
            else:
                c = tuple(int((r, g, b)[i] * (1 - k) + haze[i] * k) for i in range(3))
            po[x, y] = (c[0], c[1], c[2], int(a * alpha_mul * fade))
    out.save(dst, optimize=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--city", required=True)
    ap.add_argument("--layer", required=True)
    a = ap.parse_args()
    grade(a.src, a.dst, a.city, a.layer)
