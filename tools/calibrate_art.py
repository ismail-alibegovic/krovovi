#!/usr/bin/env python3
"""Bake landing anchors for the painted building cutouts.

For each building PNG this flood-fills the flat roof from a hand-picked seed,
fits a quadrilateral to it (top, right, front, left corners in image pixels),
finds the wall base under the front corner and samples a plinth colour.
The result is written to scripts/world/art_calibration.gd, which the game
uses to map each cutout onto the real RooftopGeometry landing rectangle.

    python3 tools/calibrate_art.py [--debug OUT_DIR]

Requires Pillow. Re-run after replacing any building art.
"""
import math, sys, pathlib
from collections import deque
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
ART = ROOT / "assets" / "art" / "buildings"
OUT = ROOT / "scripts" / "world" / "art_calibration.gd"

# name: (seed inside the flat roof, inset toward the centre for rims the
# flood fill swallows, city)
SEEDS = {
    "sarajevo-mahala": ((210, 60), 0.0, "sarajevo"),
    "sarajevo-townhouse": ((160, 45), 0.0, "sarajevo"),
    "sarajevo-bascarsija": ((230, 80), 0.0, "sarajevo"),
    "istanbul-timber": ((180, 55), 0.0, "istanbul"),
    "istanbul-rose": ((165, 55), 0.0, "istanbul"),
    "istanbul-arched": ((200, 50), 0.07, "istanbul"),
    "paris-haussmann": ((210, 50), 0.0, "paris"),
    "paris-slate": ((140, 45), 0.0, "paris"),
    "paris-corner": ((200, 45), 0.0, "paris"),
}
TOL = 30


def flood(im, seed):
    W, H = im.size
    px = im.load()
    sr, sg, sb, _ = px[seed]
    seen = {seed}
    q = deque([seed])
    pts = []
    while q:
        x, y = q.popleft()
        pts.append((x, y))
        r, g, b, _ = px[x, y]
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < W and 0 <= n[1] < H and n not in seen:
                R, G, B, A = px[n]
                if A > 200 and abs(R - r) + abs(G - g) + abs(B - b) < TOL and abs(R - sr) + abs(G - sg) + abs(B - sb) < TOL * 3.2:
                    seen.add(n)
                    q.append(n)
    return pts


def hull(points):
    p = sorted(set(points))
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for x in p:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], x) <= 0:
            lo.pop()
        lo.append(x)
    for x in reversed(p):
        while len(up) >= 2 and cross(up[-2], up[-1], x) <= 0:
            up.pop()
        up.append(x)
    return lo[:-1] + up[:-1]


def quad(h):
    h = list(h)
    while len(h) > 4:
        best = None
        for i in range(len(h)):
            a, b, c = h[i - 1], h[i], h[(i + 1) % len(h)]
            area = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))
            if best is None or area < best[0]:
                best = (area, i)
        h.pop(best[1])
    top = min(h, key=lambda p: p[1])
    front = max(h, key=lambda p: p[1])
    left, right = sorted([p for p in h if p not in (top, front)], key=lambda p: p[0])
    return {"top": top, "right": right, "front": front, "left": left}


def main():
    debug = None
    if "--debug" in sys.argv:
        debug = pathlib.Path(sys.argv[sys.argv.index("--debug") + 1])
        debug.mkdir(parents=True, exist_ok=True)
    rows = []
    for name, (seed, inset, city) in SEEDS.items():
        im = Image.open(ART / f"{name}.png").convert("RGBA")
        W, H = im.size
        px = im.load()
        q = quad(hull(flood(im, seed)))
        if inset:
            cx = sum(p[0] for p in q.values()) / 4
            cy = sum(p[1] for p in q.values()) / 4
            q = {k: (p[0] + (cx - p[0]) * inset, p[1] + (cy - p[1]) * inset) for k, p in q.items()}
        fx = int(round(q["front"][0]))
        bases = []
        for x in range(max(0, fx - 6), min(W, fx + 7)):
            ys = [y for y in range(H) if px[x, y][3] >= 250]
            if ys:
                bases.append(max(ys))
        base = sorted(bases)[len(bases) // 2]
        # Plinth colour: the stone just above the base, around the front corner.
        acc = [0, 0, 0, 0]
        for x in range(max(0, fx - 40), min(W, fx + 40)):
            for y in range(base - 22, base - 6):
                r, g, b, a = px[x, y]
                if a > 240:
                    acc[0] += r; acc[1] += g; acc[2] += b; acc[3] += 1
        plinth = "%02x%02x%02x" % tuple(int(acc[i] / max(1, acc[3])) for i in range(3))
        # Painted silhouette span (columns with real opaque paint above the base),
        # used to fit the whole building onto the old box footprint.
        cols = [sum(1 for y in range(base) if px[x, y][3] >= 200) for x in range(W)]
        xmin = next(x for x in range(W) if cols[x] >= 6)
        xmax = next(x for x in reversed(range(W)) if cols[x] >= 6)
        rows.append((name, city, W, H, q, base, plinth, xmin, xmax))
        if debug:
            bg = Image.new("RGBA", im.size, (30, 34, 50, 255))
            bg.alpha_composite(im)
            d = ImageDraw.Draw(bg)
            poly = [q["top"], q["right"], q["front"], q["left"]]
            d.line(poly + [poly[0]], fill=(0, 255, 0, 255), width=1)
            d.line([(0, base), (W, base)], fill=(255, 0, 0, 255))
            bg.save(debug / f"{name}.png")

    def v(p):
        return "Vector2(%.1f, %.1f)" % p
    lines = [
        "class_name ArtCalibration",
        "extends RefCounted",
        "## GENERATED by tools/calibrate_art.py: do not edit by hand.",
        "## Flat-roof corners (image pixels) that map onto the landing rectangle,",
        "## the wall base row under the front corner, a sampled plinth colour and the\n## painted silhouette's horizontal span (x min, x max).",
        "",
        "const BUILDINGS := {",
    ]
    for name, city, W, H, q, base, plinth, xmin, xmax in rows:
        lines.append('\t"%s": {"city": "%s", "size": Vector2(%d, %d), "top": %s, "right": %s, "front": %s, "left": %s, "base": %d.0, "plinth": Color("%s"), "span": Vector2(%d, %d)},'
                     % (name, city, W, H, v(q["top"]), v(q["right"]), v(q["front"]), v(q["left"]), base, plinth, xmin, xmax))
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n")
    print(f"wrote {OUT.relative_to(ROOT)} ({len(rows)} buildings)")


if __name__ == "__main__":
    main()
