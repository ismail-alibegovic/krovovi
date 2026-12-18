"""KROVOVI — key poses for the calico (Luna), tabby (Milo) and Siamese (Sultan).

The painted pose set exists for the ginger, black and white cats. The other
three coats only had a portrait, so in play they were a single image squashed
and tilted. This tool derives their eight key poses from the ginger set:

* the silhouette (alpha) is copied unchanged, so paw contact, pivot, crown
  and neck anchors, scarf placement and the in-game scale stay identical to
  the ginger calibration in scripts/world/cat_art.gd;
* the fur is re-painted per coat from the ginger shading: luminance is
  quantile-mapped onto the coat's own palette, sampled from that cat's
  approved portrait (assets/art/cats/<name>.png), so colours match the
  collection art;
* coat patterns are placed in body-relative coordinates (torso axis from a
  morphological opening of the silhouette, head frame from the crown/neck
  anchors, limbs and tail from what the opening removes), so patches follow
  the body from pose to pose instead of sliding in image space;
* eyes, nose and inner ears are protected (hand-measured per pose below);
  the Siamese gets blue eyes.

Deterministic; requires numpy, scipy and Pillow:

    python3 tools/art/cat_poses.py            # writes assets/art/poses/{luna,milo,sultan}
    python3 tools/art/cat_poses.py --sheet DIR # also writes animation sheets
"""
from __future__ import annotations

import argparse
import math
import os

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
POSES = ["01-idle", "02-charge", "03-takeoff", "04-airborne", "05-descend", "06-land", "07-perfect", "08-fall"]

# Ginger calibration (scripts/world/cat_art.gd): crown and neck per pose.
ANCHORS = {
    "01-idle": ((347, 113), (348, 224)),
    "02-charge": ((318, 246), (323, 347)),
    "03-takeoff": ((294, 110), (308, 178)),
    "04-airborne": ((331, 89), (345, 157)),
    "05-descend": ((329, 158), (343, 226)),
    "06-land": ((341, 191), (332, 293)),
    "07-perfect": ((309, 100), (318, 193)),
    "08-fall": ((237, 118), (251, 186)),
}
# Hand-measured face features on the ginger poses (image pixels):
# near eye (x, y, r), far eye (x, y, rx, ry), nose (x, y, r), inner ears
# [(x, y, rx, ry)], optional open mouth (x, y, rx, ry), and for standing
# and crouched poses the legs ((top), (paw), radius) where the trunk opening
# keeps them as part of the body.
FACE = {
    "01-idle": {"eye": (358, 180, 13), "far_eye": (391, 168, 6, 11), "nose": (394, 194, 6), "ears": [(309, 138, 13, 24), (361, 113, 8, 17)],
                "legs": [((298, 282), (298, 390), 24), ((336, 284), (338, 380), 22)]},
    "02-charge": {"eye": (333, 313, 13), "far_eye": (373, 301, 6, 11), "nose": (378, 326, 6), "ears": [(285, 261, 13, 22), (340, 248, 8, 16)],
                   "legs": [((108, 336), (122, 378), 22), ((232, 342), (262, 384), 24), ((306, 342), (326, 374), 20)]},
    "03-takeoff": {"eye": (319, 152, 13), "far_eye": (349, 142, 6, 10), "nose": (354, 162, 6), "ears": [(264, 125, 12, 22), (309, 107, 7, 15)]},
    "04-airborne": {"eye": (341, 139, 13), "far_eye": (373, 126, 6, 10), "nose": (378, 146, 6), "ears": [(291, 104, 12, 22), (346, 84, 7, 15)]},
    "05-descend": {"eye": (341, 228, 13), "far_eye": (376, 213, 6, 10), "nose": (381, 238, 6), "ears": [(286, 178, 12, 22), (346, 158, 7, 15)]},
    "06-land": {"eye": (344, 263, 13), "far_eye": (381, 256, 6, 10), "nose": (379, 281, 6), "ears": [(296, 216, 12, 22), (356, 196, 7, 15)],
                "legs": [((138, 330), (152, 374), 22), ((98, 316), (110, 358), 18), ((248, 336), (272, 380), 24), ((298, 326), (318, 364), 20)]},
    "07-perfect": {"eye": (326, 150, 13), "far_eye": (361, 140, 6, 10), "nose": (364, 160, 6), "ears": [(269, 117, 12, 22), (324, 95, 7, 15)],
                   "legs": [((272, 285), (274, 392), 24), ((318, 288), (320, 384), 22)]},
    "08-fall": {"eye": (262, 168, 14), "far_eye": (297, 153, 6, 11), "nose": (304, 168, 6), "ears": [(199, 143, 12, 22), (257, 115, 7, 15)], "mouth": (299, 195, 7, 9)},
}
# Portrait paw line (cat_art.gd "foot".y): the studio shadow below is not fur.
PORTRAIT_FOOT = {"ginger": 308, "luna": 307, "milo": 313, "sultan": 317}


# ---------------------------------------------------------------------------
# Colour helpers (sRGB <-> CIE Lab, D65)
# ---------------------------------------------------------------------------
_M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
_MI = np.linalg.inv(_M)
_WHITE = np.array([0.95047, 1.0, 1.08883])


def to_lab(rgb: np.ndarray) -> np.ndarray:
    c = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    xyz = c @ _M.T / _WHITE
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def to_rgb(lab: np.ndarray) -> np.ndarray:
    fy = (lab[..., 0] + 16) / 116
    fx = fy + lab[..., 1] / 500
    fz = fy - lab[..., 2] / 200
    f = np.stack([fx, fy, fz], -1)
    xyz = np.where(f > 0.2069, f ** 3, (f - 16 / 116) / 7.787) * _WHITE
    c = xyz @ _MI.T
    c = np.clip(c, 0, 1)
    return np.clip(np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055), 0, 1)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def disk(r: int) -> np.ndarray:
    y, x = np.ogrid[-r:r + 1, -r:r + 1]
    return x * x + y * y <= r * r


def ellipse(shape, cx, cy, rx, ry, angle=0.0):
    """Normalised elliptic distance (1.0 on the rim)."""
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    ca, sa = math.cos(angle), math.sin(angle)
    dx, dy = xx - cx, yy - cy
    u = (dx * ca + dy * sa) / rx
    v = (-dx * sa + dy * ca) / ry
    return np.sqrt(u * u + v * v)


def masked_blur(values: np.ndarray, mask: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur that only averages inside the mask (no halo at edges)."""
    w = ndi.gaussian_filter(mask.astype(float), sigma)
    v = ndi.gaussian_filter(values * mask, sigma)
    return np.where(w > 1e-4, v / np.maximum(w, 1e-4), values)


def value_noise(u: np.ndarray, v: np.ndarray, seed: int, scale: float) -> np.ndarray:
    """Smooth hash noise in body coordinates (same pattern in every pose)."""
    x, y = u * scale, v * scale
    xi, yi = np.floor(x), np.floor(y)
    xf, yf = x - xi, y - yi

    def h(i, j):
        n = np.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
        return n - np.floor(n)

    sx, sy = xf * xf * (3 - 2 * xf), yf * yf * (3 - 2 * yf)
    a, b = h(xi, yi), h(xi + 1, yi)
    c, d = h(xi, yi + 1), h(xi + 1, yi + 1)
    return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy


# ---------------------------------------------------------------------------
# Palettes learned from the portraits
# ---------------------------------------------------------------------------
class Material:
    """Quantile map from ginger fur luminance to one coat material."""

    def __init__(self, target_lab: np.ndarray, source_l: np.ndarray, chroma_gain: float = 1.0):
        q = np.linspace(0, 100, 101)
        self.src_q = np.percentile(source_l, q)
        self.dst_q = np.percentile(target_lab[:, 0], q)
        # Mean a/b per luminance band, as a smooth curve over L.
        bins = np.linspace(0, 100, 41)
        centers, a_mean, b_mean = [], [], []
        for lo, hi in zip(bins[:-1], bins[1:]):
            sel = (target_lab[:, 0] >= lo) & (target_lab[:, 0] < hi)
            if sel.sum() >= 25:
                centers.append((lo + hi) / 2)
                a_mean.append(target_lab[sel, 1].mean() * chroma_gain)
                b_mean.append(target_lab[sel, 2].mean() * chroma_gain)
        self.centers = np.array(centers)
        self.a = ndi.gaussian_filter1d(np.array(a_mean), 1.0)
        self.b = ndi.gaussian_filter1d(np.array(b_mean), 1.0)

    def apply(self, l_in: np.ndarray, ab_detail: np.ndarray | None = None) -> np.ndarray:
        l_out = np.interp(l_in, self.src_q, self.dst_q)
        a = np.interp(l_out, self.centers, self.a)
        b = np.interp(l_out, self.centers, self.b)
        lab = np.stack([l_out, a, b], -1)
        if ab_detail is not None:
            lab[..., 1:] += ab_detail
        return lab


def portrait_fur(name: str):
    im = np.asarray(Image.open(os.path.join(ROOT, "assets/art/cats", f"{name}.png")).convert("RGBA")).astype(float) / 255
    m = im[..., 3] > 0.95
    m[PORTRAIT_FOOT[name] - 6:] = False
    return to_lab(im[..., :3])[m]


# ---------------------------------------------------------------------------
# Body frame of a pose
# ---------------------------------------------------------------------------
class Frame:
    def __init__(self, pose: str, rgba: np.ndarray):
        self.pose = pose
        self.rgba = rgba
        self.alpha = rgba[..., 3]
        self.solid = self.alpha > 0.5
        h, w = self.alpha.shape
        self.yy, self.xx = np.mgrid[0:h, 0:w].astype(float)
        crown, neck = (np.array(p, float) for p in ANCHORS[pose])
        self.head_c = (crown + neck) / 2 + np.array([6.0, 0.0])
        self.head_r = 0.58 * float(np.linalg.norm(crown - neck))
        body = ndi.binary_opening(self.solid, structure=disk(26))
        lab, n = ndi.label(body)
        sizes = ndi.sum(body, lab, range(1, n + 1))
        self.body = lab == (1 + int(np.argmax(sizes)))
        self.limb = self.solid & ~self.body
        self.limb_dist = ndi.distance_transform_edt(~self.body)
        # A coarser opening keeps only the trunk: thick legs fall away too.
        trunk = ndi.binary_opening(self.solid, structure=disk(42))
        lab_t, n_t = ndi.label(trunk)
        if n_t:
            sizes_t = ndi.sum(trunk, lab_t, range(1, n_t + 1))
            trunk = lab_t == (1 + int(np.argmax(sizes_t)))
        self.trunk_dist = ndi.distance_transform_edt(~trunk)
        head_d = np.hypot(self.xx - self.head_c[0], self.yy - self.head_c[1])
        self.head = head_d < self.head_r * 1.05
        torso = self.body & (head_d > self.head_r * 1.12)
        pts = np.stack([self.xx[torso], self.yy[torso]], -1)
        mean = pts.mean(0)
        evals, evecs = np.linalg.eigh(np.cov((pts - mean).T))
        e1 = evecs[:, int(np.argmax(evals))]
        if np.dot(self.head_c - mean, e1) < 0:
            e1 = -e1
        e2 = np.array([e1[1], -e1[0]])
        if e2[1] > 0:
            e2 = -e2
        rel_x, rel_y = self.xx - mean[0], self.yy - mean[1]
        u_raw = rel_x * e1[0] + rel_y * e1[1]
        w_raw = rel_x * e2[0] + rel_y * e2[1]
        u0, u1 = np.percentile(u_raw[torso], [1, 99])
        self.u = (u_raw - u0) / (u1 - u0)
        # Back (v = 0) to belly (v = 1), per slice along the torso axis.
        nb = 32
        idx = np.clip((self.u * nb).astype(int), 0, nb - 1)
        top = np.full(nb, np.nan)
        bot = np.full(nb, np.nan)
        for i in range(nb):
            sel = torso & (idx == i)
            if sel.sum() > 20:
                top[i] = w_raw[sel].max()
                bot[i] = w_raw[sel].min()
        good = ~np.isnan(top)
        xs = np.arange(nb)
        top = ndi.gaussian_filter1d(np.interp(xs, xs[good], top[good]), 1.2)
        bot = ndi.gaussian_filter1d(np.interp(xs, xs[good], bot[good]), 1.2)
        self.v = (top[idx] - w_raw) / np.maximum(top[idx] - bot[idx], 1.0)
        self.torso = torso
        # Limb parts: tail (behind and above the torso), ears (above the head).
        lab, n = ndi.label(self.limb)
        self.tail = np.zeros_like(self.solid)
        self.ears = np.zeros_like(self.solid)
        best = 0
        for k in range(1, n + 1):
            comp = lab == k
            size = int(comp.sum())
            if size < 60:
                continue
            c = np.array([self.xx[comp].mean(), self.yy[comp].mean()])
            along = np.dot(c - mean, e1)
            up = np.dot(c - mean, e2)
            near_head = np.hypot(*(c - self.head_c)) < self.head_r * 1.5 and c[1] < self.head_c[1]
            if near_head:
                self.ears |= comp
            elif along < 0 and up > 0 and size > best:
                best = size
                self.tail = comp
        self.tail_t = np.zeros_like(self.alpha)
        if self.tail.any():
            d = self.limb_dist * self.tail
            self.tail_t = d / max(1.0, d.max())
        # Face features.
        f = FACE[pose]
        shape = self.alpha.shape
        ex, ey, er = f["eye"]
        fx, fy, frx, fry = f["far_eye"]
        eye_zone = (ellipse(shape, ex, ey, er + 2, er + 2) < 1) | (ellipse(shape, fx, fy, frx + 2, fry + 2) < 1)
        rgb = rgba[..., :3]
        mx, mn = rgb.max(-1), rgb.min(-1)
        sat = (mx - mn) / np.maximum(mx, 1e-6)
        dch = np.maximum(mx - mn, 1e-6)
        hue = np.where(mx == rgb[..., 0], ((rgb[..., 1] - rgb[..., 2]) / dch) % 6,
                       np.where(mx == rgb[..., 1], (rgb[..., 2] - rgb[..., 0]) / dch + 2, (rgb[..., 0] - rgb[..., 1]) / dch + 4)) * 60
        iris = eye_zone & (hue >= 27.5) & (hue < 70) & (sat >= 0.42) & (mx >= 0.35)
        iris = ndi.binary_closing(iris, structure=disk(1)) & eye_zone
        dark = eye_zone & (mx < 0.28)
        # Only iris pixels connected to a pupil: golden fur next to the eye
        # has the same hue and must stay fur.
        lab_i, n_i = ndi.label(iris | dark)
        keep_ids = np.unique(lab_i[dark & (mx < 0.2)])
        keep_ids = keep_ids[keep_ids > 0]
        self.iris = iris & np.isin(lab_i, keep_ids)
        self.eye_keep = eye_zone & np.isin(lab_i, keep_ids) & ((mx < 0.28) | ((sat < 0.22) & (mx > 0.86)))  # pupils, lids, glints
        self.eye_zone = eye_zone
        nx, ny, nr = f["nose"]
        self.nose = smoothstep(1.25, 0.8, ellipse(shape, nx, ny, nr, nr * 0.85))
        if "mouth" in f:
            mx_, my_, mrx, mry = f["mouth"]
            self.nose = np.maximum(self.nose, smoothstep(1.2, 0.8, ellipse(shape, mx_, my_, mrx, mry)))
        self.inner_ear = np.zeros_like(self.alpha)
        for (cx, cy, rx, ry) in f["ears"]:
            self.inner_ear = np.maximum(self.inner_ear, smoothstep(1.15, 0.6, ellipse(shape, cx, cy, rx, ry)))
        self.front_legs = np.zeros_like(self.alpha)
        for (top, paw, r) in f.get("legs", []):
            a, b = np.array(top, float), np.array(paw, float)
            ab = b - a
            t = np.clip(((self.xx - a[0]) * ab[0] + (self.yy - a[1]) * ab[1]) / float(ab @ ab), 0, 1)
            d = np.hypot(self.xx - (a[0] + ab[0] * t), self.yy - (a[1] + ab[1] * t))
            self.front_legs = np.maximum(self.front_legs, smoothstep(r, r * 0.7, d) * smoothstep(0.05, 0.45, t))
        self.front_legs *= self.solid
        self.eye = np.array([ex, ey], float)
        self.nose_c = np.array([nx, ny], float)


# ---------------------------------------------------------------------------
# Coats
# ---------------------------------------------------------------------------
def soften_stripes(L: np.ndarray, solid: np.ndarray, keep: float) -> np.ndarray:
    """Remove the ginger stripes (mid frequencies), keep shading and fur."""
    large = masked_blur(L, solid, 13.0)
    fine = L - masked_blur(L, solid, 2.2)
    return large + keep * fine


class Coats:
    def __init__(self):
        frames_l = []
        self.frames = {}
        for pose in POSES:
            rgba = np.asarray(Image.open(os.path.join(ROOT, "assets/art/poses/ginger", f"{pose}.png")).convert("RGBA")).astype(float) / 255
            fr = Frame(pose, rgba)
            fr.lab = to_lab(rgba[..., :3])
            fr.soft_l = soften_stripes(fr.lab[..., 0], fr.solid, 0.55)
            self.frames[pose] = fr
            frames_l.append(fr.lab[..., 0][fr.solid & ~fr.eye_zone])
        src = np.concatenate(frames_l)
        src_soft = np.concatenate([self.frames[p].soft_l[self.frames[p].solid & ~self.frames[p].eye_zone] for p in POSES])
        milo = portrait_fur("milo")
        sultan = portrait_fur("sultan")
        luna = portrait_fur("luna")
        chroma = lambda lab: np.hypot(lab[:, 1], lab[:, 2])
        self.mat = {
            "milo": Material(milo, src),
            "sultan_cream": Material(sultan[sultan[:, 0] > 66], src_soft),
            "sultan_point": Material(sultan[(sultan[:, 0] < 50) & (sultan[:, 0] > 14)], src_soft),
            "luna_white": Material(luna[(luna[:, 0] > 72) & (chroma(luna) < 24)], src_soft),
            "luna_orange": Material(luna[(luna[:, 0] > 48) & (luna[:, 0] < 76) & (chroma(luna) > 30)], src, 1.05),
            "luna_dark": Material(luna[(luna[:, 0] < 44) & (luna[:, 0] > 14)], src),
        }

    # -- helpers -------------------------------------------------------------
    @staticmethod
    def _finish(fr: Frame, lab: np.ndarray, iris_ab=None, nose_keep=1.0, ear_keep=1.0) -> np.ndarray:
        orig = fr.lab
        out = lab.copy()
        # Inner ears and nose keep the painted pink, softly.
        k = (fr.inner_ear * ear_keep)[..., None]
        out = out * (1 - k) + orig * k
        k = (fr.nose * nose_keep)[..., None]
        out = out * (1 - k) + orig * k
        # Eyes: pupils, lids and glints stay as painted; irises optionally recoloured.
        keep = fr.eye_keep[..., None]
        out = np.where(keep, orig, out)
        iris = orig.copy()
        if iris_ab is not None:
            ch = np.hypot(orig[..., 1], orig[..., 2])
            iris[..., 1] = iris_ab[0] * ch / 55
            iris[..., 2] = iris_ab[1] * ch / 55
            iris[..., 0] = np.clip(orig[..., 0] * 0.96, 0, 100)
        out = np.where(fr.iris[..., None], iris, out)
        rgb = to_rgb(out)
        return np.dstack([rgb, fr.alpha])

    # -- Milo: brown tabby ---------------------------------------------------
    def milo(self, fr: Frame) -> np.ndarray:
        lab = self.mat["milo"].apply(fr.lab[..., 0])
        return self._finish(fr, lab, iris_ab=(-2.0, 58.0))

    # -- Sultan: Siamese -----------------------------------------------------
    def sultan(self, fr: Frame) -> np.ndarray:
        cream = self.mat["sultan_cream"].apply(fr.soft_l)
        point = self.mat["sultan_point"].apply(fr.soft_l)
        legs = fr.solid & ~fr.tail & ~fr.ears & ~ndi.binary_dilation(fr.head, structure=disk(8))
        m = np.zeros_like(fr.alpha)
        m = np.maximum(m, legs * smoothstep(1.0, 26.0, fr.trunk_dist))
        m = np.maximum(m, fr.front_legs)
        m = np.maximum(m, fr.tail * smoothstep(0.0, 0.28, fr.tail_t))
        m = np.maximum(m, ndi.binary_dilation(fr.ears, structure=disk(3)) * 1.0)
        # Mask over the muzzle and around the eyes, fading over the cheeks.
        face_c = fr.nose_c + (fr.eye - fr.nose_c) * 0.5 + np.array([0.0, 2.0])
        d = ellipse(fr.alpha.shape, face_c[0], face_c[1], fr.head_r * 0.74, fr.head_r * 0.64)
        m = np.maximum(m, smoothstep(1.25, 0.68, d))
        # Ears blend into the mask through the forehead.
        m = np.maximum(m, fr.head * 0.3)
        m = masked_blur(m, fr.solid, 2.5) * fr.solid
        lab = cream * (1 - m[..., None]) + point * m[..., None]
        return self._finish(fr, lab, iris_ab=(-4.0, -22.0), nose_keep=0.35, ear_keep=0.45)

    # -- Luna: calico --------------------------------------------------------
    def luna(self, fr: Frame) -> np.ndarray:
        white = self.mat["luna_white"].apply(fr.soft_l)
        orange = self.mat["luna_orange"].apply(soften_stripes(fr.lab[..., 0], fr.solid, 0.9) * 0.5 + fr.lab[..., 0] * 0.5)
        dark = self.mat["luna_dark"].apply(fr.lab[..., 0])
        u, v = fr.u, fr.v
        n1 = value_noise(u, v, 3, 5.0) - 0.5
        n2 = value_noise(u, v, 9, 9.0) - 0.5
        torso = masked_blur(fr.torso.astype(float), fr.solid, 6.0) * (1 - fr.head)
        # Orange saddle over the back, fading before the white chest.
        sad = smoothstep(0.62, 0.42, v + n1 * 0.22) * smoothstep(0.98, 0.8, u + n2 * 0.08)
        orange_m = torso * sad
        dark_m = np.zeros_like(fr.alpha)
        for cu, cv, ru, rv in ((0.16, 0.32, 0.13, 0.28), (0.5, 0.1, 0.13, 0.2), (0.74, 0.34, 0.07, 0.17), (0.42, 0.6, 0.07, 0.12)):
            dd = np.sqrt(((u - cu) / ru) ** 2 + ((v - cv) / rv) ** 2) + n2 * 0.45
            dark_m = np.maximum(dark_m, smoothstep(1.0, 0.72, dd))
        dark_m *= torso
        # Head: dark over the back of the head and far ear, orange around the
        # near eye and ear, white muzzle and chin.
        hx, hy = fr.head_c
        back = smoothstep(fr.head_r * 0.05, -fr.head_r * 0.25, fr.xx - hx + (fr.yy - hy) * 0.35)
        upper = smoothstep(fr.eye[1] + fr.head_r * 0.35, fr.eye[1] + fr.head_r * 0.05, fr.yy)
        muzzle = smoothstep(1.05, 0.7, ellipse(fr.alpha.shape, fr.nose_c[0] - fr.head_r * 0.12, fr.nose_c[1] + fr.head_r * 0.22, fr.head_r * 0.42, fr.head_r * 0.36))
        head = masked_blur(fr.head.astype(float), fr.solid, 4.0)
        ear_l = np.zeros_like(fr.alpha)
        ear_r = np.zeros_like(fr.alpha)
        lab_e, n = ndi.label(fr.ears)
        if n:
            comps = sorted(range(1, n + 1), key=lambda k: fr.xx[lab_e == k].mean())
            ear_l = ndi.binary_dilation(lab_e == comps[0], structure=disk(3)) * 1.0
            if len(comps) > 1:
                ear_r = ndi.binary_dilation(lab_e == comps[-1], structure=disk(3)) * 1.0
        dark_m = np.maximum(dark_m, np.maximum(head * back * (1 - muzzle), ear_l))
        orange_m = np.maximum(orange_m, np.maximum(head * upper * (1 - muzzle) * (1 - back), ear_r))
        # Tail: orange base, dark band, orange, dark tip.
        t = fr.tail_t
        tail_dark = fr.tail * (smoothstep(0.3, 0.38, t) * smoothstep(0.66, 0.58, t) + smoothstep(0.86, 0.93, t))
        tail_orange = fr.tail * 1.0
        orange_m = np.maximum(orange_m, tail_orange)
        dark_m = np.maximum(dark_m, tail_dark)
        orange_m = masked_blur(orange_m, fr.solid, 1.8)
        dark_m = masked_blur(dark_m, fr.solid, 1.8)
        lab = white * (1 - orange_m[..., None]) + orange * orange_m[..., None]
        lab = lab * (1 - dark_m[..., None]) + dark * dark_m[..., None]
        return self._finish(fr, lab, iris_ab=(-6.0, 60.0), ear_keep=0.7)


def write_sheet(path: str, names: list[str]) -> None:
    cell = 222
    sheet = Image.new("RGBA", (cell * len(POSES), cell * len(names)), (34, 44, 70, 255))
    for r, name in enumerate(names):
        for c, pose in enumerate(POSES):
            im = Image.open(os.path.join(ROOT, "assets/art/poses", name, f"{pose}.png")).convert("RGBA")
            im = im.resize((cell, cell), Image.LANCZOS)
            sheet.alpha_composite(im, (c * cell, r * cell))
    sheet.save(path)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", help="directory for animation sheets")
    ap.add_argument("--cat", action="append", choices=["luna", "milo", "sultan"])
    args = ap.parse_args()
    coats = Coats()
    for name in args.cat or ["luna", "milo", "sultan"]:
        out_dir = os.path.join(ROOT, "assets/art/poses", name)
        os.makedirs(out_dir, exist_ok=True)
        for pose in POSES:
            fr = coats.frames[pose]
            rgba = getattr(coats, name)(fr)
            img = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
            # Fully transparent pixels carry no colour (smaller, cleaner files).
            arr = np.asarray(img).copy()
            arr[arr[..., 3] == 0] = 0
            Image.fromarray(arr, "RGBA").save(os.path.join(out_dir, f"{pose}.png"), optimize=True)
        print("wrote", out_dir)
    if args.sheet:
        os.makedirs(args.sheet, exist_ok=True)
        write_sheet(os.path.join(args.sheet, "cat_poses_all.png"), ["ginger", "midnight", "snow", "luna", "milo", "sultan"])
        print("sheet", args.sheet)


if __name__ == "__main__":
    main()
