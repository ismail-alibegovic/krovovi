"""KROVOVI — reproducible Blender skylines for the Sarajevo, Istanbul and Paris horizons.

Models original, stylised city silhouettes from primitives in Blender, renders
them with an orthographic front camera and a low dusk sun behind the city
(rim light), then grades the renders into the game palette and fades their
base so they dissolve into the in-game ground plane.

    /path/to/python-with-bpy tools/art/skylines.py            # all layers
    /path/to/python-with-bpy tools/art/skylines.py --city paris
    blender -b -P tools/art/skylines.py -- --city istanbul    # same, via Blender

Outputs (2D sprites, transparent PNG, 1600x320):
    assets/art/skylines/<city>_far.png   hazy far layer
    assets/art/skylines/<city>_near.png  nearer, darker layer
Optionally keeps the .blend scenes with --keep-blend (written to
tools/art/build/, which is not tracked).

Everything is generated from this script and a fixed random seed. No external
models, textures or reference images are used.
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # type: ignore
from mathutils import Vector  # type: ignore

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "art", "skylines")
BUILD_DIR = os.path.join(ROOT, "tools", "art", "build")

WIDTH_PX = 1600
HEIGHT_PX = 320
SCENE_W = 40.0  # scene units across the panorama
SCENE_H = SCENE_W * HEIGHT_PX / WIDTH_PX  # 8 units tall
BASE_Z = 0.0  # ground line in the scene; the image bottom sits at -0.6

# Palette anchors from scripts/utilities/palette.gd
MIDNIGHT = (0x18, 0x24, 0x3B)
TWILIGHT = (0x34, 0x45, 0x63)
LAVENDER = (0x77, 0x79, 0x94)
AMBER = (0xF4, 0xC7, 0x7D)
DUSK_ROSE = (0xD9, 0x8E, 0x6E)
CREAM = (0xF4, 0xE9, 0xD7)


def srgb(c):
    """sRGB bytes -> linear floats for Blender colours."""
    def lin(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (lin(c[0]), lin(c[1]), lin(c[2]), 1.0)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


# ---------------------------------------------------------------------------
# Scene helpers
# ---------------------------------------------------------------------------
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = False
    sc.render.resolution_x = WIDTH_PX
    sc.render.resolution_y = HEIGHT_PX
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    world = bpy.data.worlds.new("Dusk")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = srgb(mix(TWILIGHT, LAVENDER, 0.4))
    bg.inputs["Strength"].default_value = 0.35
    sc.world = world
    cam_data = bpy.data.cameras.new("Ortho")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = SCENE_W
    cam = bpy.data.objects.new("Camera", cam_data)
    sc.collection.objects.link(cam)
    # Front view along +Y; image spans x in [-20, 20], z in [-0.6, 7.4].
    cam.location = (0.0, -60.0, SCENE_H * 0.5 - 0.6)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    # Low sun behind the city, slightly right: rims on roofs and domes.
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 4.0
    sun_data.color = srgb(mix(AMBER, DUSK_ROSE, 0.35))[:3]
    sun_data.angle = math.radians(6)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(-72), math.radians(18), 0)
    sc.collection.objects.link(sun)
    # Weak cool fill from the viewer side so faces keep some form.
    fill_data = bpy.data.lights.new("Fill", "SUN")
    fill_data.energy = 0.55
    fill_data.color = srgb(LAVENDER)[:3]
    fill = bpy.data.objects.new("Fill", fill_data)
    fill.rotation_euler = (math.radians(70), 0, math.radians(-25))
    sc.collection.objects.link(fill)
    return sc


_materials = {}


def mat(name, color, rough=0.85, emit=0.0, metal=0.0):
    key = (name, color, emit)
    if key in _materials:
        return _materials[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = srgb(color)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit > 0:
        p.inputs["Emission Color"].default_value = srgb(color)
        p.inputs["Emission Strength"].default_value = emit
    _materials[key] = m
    return m


def _finish(obj, material):
    if material is not None:
        obj.data.materials.append(material)
    return obj


def box(x, y, z, sx, sy, sz, material=None):
    """Axis box: (x, y) centre, z = bottom, full sizes."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + sz * 0.5))
    o = bpy.context.active_object
    o.scale = (sx, sy, sz)
    return _finish(o, material)


def cyl(x, y, z, r, h, material=None, verts=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=(x, y, z + h * 0.5))
    return _finish(bpy.context.active_object, material)


def cone(x, y, z, r1, r2, h, material=None, verts=24):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=(x, y, z + h * 0.5))
    return _finish(bpy.context.active_object, material)


def dome(x, y, z, r, height_scale=1.0, material=None, segments=32):
    """Hemisphere sitting on z."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=16, radius=r, location=(x, y, z))
    o = bpy.context.active_object
    o.scale = (1, 1, height_scale)
    bpy.ops.object.mode_set(mode="EDIT")
    import bmesh  # type: ignore
    bm = bmesh.from_edit_mesh(o.data)
    for v in [v for v in bm.verts if v.co.z < -1e-4]:
        bm.verts.remove(v)
    bmesh.update_edit_mesh(o.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    return _finish(o, material)


def hill(x, y, width, height, material=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1, location=(x, y, -0.2))
    o = bpy.context.active_object
    o.scale = (width * 0.5, 2.5, height)
    return _finish(o, material)


def terrain(fn, x0, x1, y, depth, material=None, steps=120):
    """Extruded hill profile z = fn(x), so buildings sit exactly on it."""
    verts, faces = [], []
    for i in range(steps + 1):
        x = x0 + (x1 - x0) * i / steps
        z = fn(x)
        verts += [(x, y - depth * 0.5, z), (x, y + depth * 0.5, z), (x, y - depth * 0.5, -0.6), (x, y + depth * 0.5, -0.6)]
    for i in range(steps):
        a, b = i * 4, (i + 1) * 4
        faces += [(a, b, b + 1, a + 1), (a + 2, a, b, b + 2)]
    return mesh_from("terrain", verts, faces, material)


def mesh_from(name, verts, faces, material=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return _finish(o, material)


def hip_roof(x, y, z, sx, sy, h, material=None):
    """Four-sided hipped roof over a box footprint."""
    hx, hy = sx * 0.5, sy * 0.5
    ridge = max(0.0, hx - hy) * 0.9
    verts = [(x - hx, y - hy, z), (x + hx, y - hy, z), (x + hx, y + hy, z), (x - hx, y + hy, z),
             (x - ridge, y, z + h), (x + ridge, y, z + h)]
    faces = [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4)]
    return mesh_from("hip", verts, faces, material)


def mansard(x, y, z, sx, sy, h, inset, material=None):
    """Steep lower slope + flat top, the Paris roof profile."""
    hx, hy = sx * 0.5, sy * 0.5
    ix, iy = hx - inset, hy - inset
    verts = [(x - hx, y - hy, z), (x + hx, y - hy, z), (x + hx, y + hy, z), (x - hx, y + hy, z),
             (x - ix, y - iy, z + h), (x + ix, y - iy, z + h), (x + ix, y + iy, z + h), (x - ix, y + iy, z + h)]
    faces = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)]
    return mesh_from("mansard", verts, faces, material)


def window(x, z, w, h, material, y=-1.0):
    """Small emissive pane just in front of a facade at depth y."""
    return box(x, y, z, w, 0.05, h, material)


def poly_curve(name, points, bevel, material=None):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = bevel
    cu.bevel_resolution = 1
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for i, p in enumerate(points):
        sp.points[i].co = (p[0], p[1], p[2], 1.0)
    o = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(o)
    return _finish(o, material)


# ---------------------------------------------------------------------------
# Istanbul (original, stylised): two hills of the old peninsula with a great
# domed mosque and a smaller one, a round stone tower across the water,
# timber houses, cypresses; far shore hills with lights and a long bridge.
# ---------------------------------------------------------------------------
def build_istanbul(layer, rng):
    stone = mat("stone", mix(LAVENDER, TWILIGHT, 0.45))
    stone_lit = mat("stone_lit", mix(LAVENDER, CREAM, 0.15))
    lead = mat("lead", mix(TWILIGHT, LAVENDER, 0.25), rough=0.55, metal=0.3)
    house = mat("house", mix(TWILIGHT, DUSK_ROSE, 0.22))
    roof = mat("roof", mix(TWILIGHT, (0x8E, 0x4F, 0x3C), 0.35))
    green = mat("cypress", mix(MIDNIGHT, (0x4E, 0x63, 0x52), 0.55))
    lights = mat("lights", AMBER, emit=6.0)
    ground = mat("hillside", mix(MIDNIGHT, TWILIGHT, 0.55))

    def houses_on(x0, x1, base, count, scale=1.0, depth=1.0):
        for i in range(count):
            x = rng.uniform(x0, x1)
            w = rng.uniform(0.55, 1.1) * scale
            h = rng.uniform(0.45, 0.9) * scale
            z = base(x) - 0.12
            if z < 0.25:
                continue
            y = depth + rng.uniform(-0.6, 0.8)
            box(x, y, z, w, 0.8, h, house)
            hip_roof(x, y, z + h, w + 0.12, 0.92, 0.28 * scale, roof)
            if rng.random() < 0.55:
                window(x + rng.uniform(-w * 0.3, w * 0.3), z + h * 0.45, 0.08 * scale, 0.11 * scale, lights, y - 0.42)

    if layer == "far":
        # Far shore: long low hills, scattered lights, a slender bridge.
        for x, w, h in [(-16, 16, 1.5), (-4, 14, 1.15), (9, 18, 1.7), (19, 10, 1.25)]:
            hill(x, 6, w, h, ground)
        for _ in range(140):
            x = rng.uniform(-20, 20)
            z = rng.uniform(0.1, 0.9)
            box(x, 3.4, z, 0.07, 0.05, 0.07, lights)
        # Suspension bridge (generic form): two towers, cables, deck.
        deck_z = 0.55
        box(10.0, 2.0, deck_z, 15.0, 0.3, 0.1, stone)
        for tx in (5.5, 14.5):
            box(tx, 2.0, 0.0, 0.18, 0.3, 2.6, stone)
            box(tx, 2.0, 2.2, 0.5, 0.3, 0.1, stone)
        pts = []
        for i in range(41):
            t = i / 40.0
            x = 2.5 + t * 15.0
            if x < 5.5:
                z = deck_z + (x - 2.5) / 3.0 * 2.0
            elif x > 14.5:
                z = deck_z + (17.5 - x) / 3.0 * 2.0
            else:
                u = (x - 10.0) / 4.5
                z = 0.85 + 1.7 * u * u
            pts.append((x, 1.8, z))
        poly_curve("cable", pts, 0.025, stone)
        for i in range(12):
            box(2.6 + i * 1.25, 1.8, deck_z + 0.08, 0.06, 0.05, 0.06, lights)
        # A far mosque on the shore ridge.
        dome(-6.0, 3.0, 1.55, 0.9, 0.8, lead)
        cyl(-6.0, 3.0, 0.9, 0.95, 0.65, stone)
        for mx in (-7.3, -4.7):
            cyl(mx, 3.0, 0.9, 0.08, 2.1, stone, verts=12)
            cone(mx, 3.0, 3.0, 0.09, 0.0, 0.45, lead, verts=12)
        return

    # --- near layer ---------------------------------------------------------
    def peninsula(x):
        shore = min(1.0, max(0.0, (4.5 - x) / 1.8))
        return (0.55 + 1.35 * math.exp(-((x + 8.5) / 6.0) ** 2) + 0.75 * math.exp(-((x + 1.0) / 3.2) ** 2)) * shore

    def galata_hill(x):
        shore = min(1.0, max(0.0, (x - 6.5) / 1.8))
        return (0.45 + 1.25 * math.exp(-((x - 13.0) / 4.5) ** 2)) * shore

    terrain(peninsula, -21, 4.5, 2.6, 4.0, ground)
    terrain(galata_hill, 6.5, 21, 2.6, 4.0, ground)
    houses_on(-20.5, 3.8, peninsula, 64, 0.9, 1.2)
    houses_on(7.2, 20.5, galata_hill, 36, 0.85, 1.2)

    # Great mosque: square base, drum, cascading half domes, four minarets.
    gx, gz = -8.5, 2.0
    box(gx, 2.0, gz - 0.4, 5.2, 3.0, 1.5, stone)
    for dx in (-1.9, 1.9):
        for dz in (0.0,):
            dome(gx + dx, 1.2, gz + 1.1 + dz, 0.45, 0.9, lead)
            cyl(gx + dx, 1.2, gz + 1.1, 0.45, 0.05, stone)
    dome(gx - 1.2, 1.6, gz + 1.25, 1.05, 0.75, lead)
    dome(gx + 1.2, 1.6, gz + 1.25, 1.05, 0.75, lead)
    cyl(gx, 1.8, gz + 1.1, 1.55, 0.75, stone, verts=32)
    for i in range(16):
        a = i / 16.0 * math.tau
        window(gx + math.cos(a) * 1.52, gz + 1.35, 0.1, 0.22, lights, 1.8 - abs(math.sin(a)) * 1.55 - 0.05)
    dome(gx, 1.8, gz + 1.85, 1.6, 0.68, lead)
    cyl(gx, 1.8, gz + 2.9, 0.08, 0.35, stone_lit, verts=10)
    for mx, h in ((-12.0, 4.4), (-10.9, 3.9), (-6.1, 3.9), (-5.0, 4.4)):
        cyl(mx, 2.2, gz - 0.4, 0.13, h, stone, verts=16)
        for b in (0.55, 0.78):
            cyl(mx, 2.2, gz - 0.4 + h * b, 0.22, 0.06, stone_lit, verts=16)
        cone(mx, 2.2, gz - 0.4 + h, 0.15, 0.0, 0.85, lead, verts=16)

    # Smaller mosque on the second hill.
    sx, sz = -0.8, 2.1
    box(sx, 2.0, sz - 0.4, 2.6, 2.0, 1.1, stone)
    cyl(sx, 2.0, sz + 0.7, 0.95, 0.4, stone, verts=28)
    dome(sx, 2.0, sz + 1.1, 1.0, 0.72, lead)
    for mx in (-2.4, 0.8):
        cyl(mx, 2.2, sz - 0.4, 0.1, 3.4, stone, verts=12)
        cyl(mx, 2.2, sz - 0.4 + 2.5, 0.18, 0.05, stone_lit, verts=12)
        cone(mx, 2.2, sz + 3.0, 0.11, 0.0, 0.65, lead, verts=12)

    # Round stone tower across the water (original take on a Genoese tower).
    tx, tz = 13.0, galata_hill(13.0) - 0.3
    cyl(tx, 1.0, tz, 0.58, 2.7, stone, verts=32)
    cyl(tx, 1.0, tz + 2.7, 0.7, 0.1, stone_lit, verts=32)
    cyl(tx, 1.0, tz + 2.8, 0.63, 0.45, stone, verts=32)
    for i in range(8):
        a = math.pi * (0.15 + 0.7 * i / 7.0)
        window(tx + math.cos(a) * 0.64, tz + 2.88, 0.075, 0.25, lights, 1.0 - math.sin(a) * 0.64 - 0.03)
    for i in range(5):
        a = math.pi * (0.2 + 0.6 * i / 4.0)
        window(tx + math.cos(a) * 0.59, tz + 1.5, 0.06, 0.16, lights, 1.0 - math.sin(a) * 0.59 - 0.03)
    cone(tx, 1.0, tz + 3.25, 0.68, 0.0, 1.25, lead, verts=32)
    cyl(tx, 1.0, tz + 4.5, 0.025, 0.25, stone_lit, verts=8)

    # Cypresses on the slopes.
    for _ in range(26):
        x = rng.uniform(-19, 19)
        base = peninsula(x) if x < 5 else galata_hill(x)
        h = rng.uniform(0.9, 1.6)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=1, location=(x, 0.4, base - 0.2 + h * 0.5))
        o = bpy.context.active_object
        o.scale = (0.16, 0.16, h * 0.5)
        o.data.materials.append(green)


# ---------------------------------------------------------------------------
# Paris (original, stylised): continuous mansard blocks with dormers and
# chimney pots, a ribbed dome with a gilded lantern, a far lattice tower and
# a hilltop basilica of pale stone.
# ---------------------------------------------------------------------------
def build_paris(layer, rng):
    stone = mat("pstone", mix(LAVENDER, TWILIGHT, 0.4))
    pale = mat("pale", mix(LAVENDER, CREAM, 0.35))
    zinc = mat("zinc", mix(TWILIGHT, LAVENDER, 0.35), rough=0.45, metal=0.45)
    iron = mat("iron", mix(MIDNIGHT, TWILIGHT, 0.6), rough=0.6, metal=0.6)
    gold = mat("gold", mix(AMBER, DUSK_ROSE, 0.25), rough=0.3, metal=0.9)
    lights = mat("plights", AMBER, emit=6.0)
    ground = mat("phill", mix(MIDNIGHT, TWILIGHT, 0.55))

    def blocks(x0, x1, y, base, h_range, count_scale=1.0, dormers=True):
        x = x0
        while x < x1:
            w = rng.uniform(1.6, 3.2) * count_scale
            h = rng.uniform(*h_range)
            box(x + w * 0.5, y, base, w, 1.4, h, stone)
            roof_h = rng.uniform(0.45, 0.7)
            mansard(x + w * 0.5, y, base + h, w, 1.4, roof_h, 0.28, zinc)
            if dormers:
                n = max(1, int(w / 0.7))
                for k in range(n):
                    dx = x + (k + 0.5) * w / n
                    box(dx, y - 0.55, base + h + 0.08, 0.2, 0.25, 0.26, zinc)
                    if rng.random() < 0.45:
                        window(dx, base + h + 0.12, 0.1, 0.14, lights, y - 0.7)
            for k in range(rng.randint(1, 3)):
                cx = x + rng.uniform(0.2, w - 0.2)
                box(cx, y, base + h + roof_h - 0.05, 0.42, 0.2, 0.32, stone)
                for p in range(3):
                    cyl(cx - 0.12 + p * 0.12, y, base + h + roof_h + 0.27, 0.035, 0.12, iron, verts=8)
            for row in range(int(h / 0.45)):
                for k in range(int(w / 0.5)):
                    if rng.random() < 0.18:
                        window(x + 0.25 + k * 0.5, base + 0.2 + row * 0.45, 0.12, 0.2, lights, y - 0.72)
            x += w + rng.uniform(0.0, 0.08)

    if layer == "far":
        # Far hill with a pale domed basilica (original composition).
        hill(15.5, 7.0, 11.0, 2.3, ground)
        bx, bz = 15.5, 2.05
        box(bx, 5.0, bz - 0.3, 2.6, 1.5, 0.9, pale)
        cyl(bx, 5.0, bz + 0.6, 0.62, 0.7, pale, verts=28)
        dome(bx, 5.0, bz + 1.3, 0.66, 1.45, pale)
        cyl(bx, 5.0, bz + 2.25, 0.12, 0.35, pale, verts=12)
        cone(bx, 5.0, bz + 2.6, 0.14, 0.0, 0.25, pale, verts=12)
        for dx in (-1.05, 1.05):
            cyl(bx + dx, 4.6, bz + 0.5, 0.26, 0.4, pale, verts=16)
            dome(bx + dx, 4.6, bz + 0.9, 0.28, 1.4, pale)
        box(bx + 1.6, 5.3, bz - 0.3, 0.45, 0.45, 2.1, pale)
        dome(bx + 1.6, 5.3, bz + 1.8, 0.24, 1.6, pale)
        # Far rooftops band.
        blocks(-20.5, 21.0, 6.0, 0.0, (0.6, 1.1), 0.9, dormers=False)
        # Lattice tower (stylised): two curved legs per side, platforms, mast.
        tx = -9.5
        legs = []
        for side in (-1, 1):
            pts = []
            for i in range(21):
                t = i / 20.0
                z = t * 6.4
                half = 2.0 * (1 - t) ** 2.6 + 0.07
                pts.append((tx + side * half, 3.0, z))
            legs.append(pts)
            poly_curve("leg", pts, 0.06, iron)
        # Arch between the legs and cross bracing.
        arch = []
        for i in range(17):
            a = math.pi * i / 16.0
            arch.append((tx + math.cos(a) * 1.25, 3.0, 0.1 + math.sin(a) * 0.8))
        poly_curve("arch", arch, 0.045, iron)
        for k in range(1, 18):
            a, b = legs[0][k], legs[1][k]
            if k % 2 == 0:
                poly_curve("brace", [legs[0][k - 1], b], 0.02, iron)
                poly_curve("brace", [legs[1][k - 1], a], 0.02, iron)
        for z, w in ((1.0, 2.2), (2.45, 1.05)):
            box(tx, 3.0, z, w, 0.4, 0.14, iron)
            for k in range(6):
                box(tx - w * 0.42 + k * w * 0.168, 2.75, z + 0.03, 0.05, 0.05, 0.05, lights)
        poly_curve("mast", [(tx, 3.0, 6.4), (tx, 3.0, 7.05)], 0.025, iron)
        box(tx, 2.9, 6.2, 0.12, 0.12, 0.1, lights)
        return

    # --- near layer ---------------------------------------------------------
    blocks(-20.5, 21.0, 3.6, 0.35, (1.0, 1.6), 0.8, dormers=False)
    blocks(-20.5, 21.0, 2.0, 0.0, (0.8, 1.9))
    # Ribbed dome on a colonnaded drum with a gilded lantern and spire.
    dx, dz = 6.5, 1.6
    box(dx, 1.4, 0.0, 5.0, 2.0, dz + 0.3, pale)
    box(dx, 1.4, dz + 0.3, 5.3, 2.1, 0.12, stone)
    cyl(dx, 1.6, dz + 0.4, 1.35, 1.0, pale, verts=40)
    for i in range(18):
        a = math.pi * (0.06 + 0.88 * i / 17.0)
        cyl(dx + math.cos(a) * 1.43, 1.6 - math.sin(a) * 1.43, dz + 0.4, 0.06, 0.95, pale, verts=8)
        if i % 2 == 0:
            window(dx + math.cos(a) * 1.3, dz + 0.55, 0.12, 0.5, lights, 1.6 - math.sin(a) * 1.3 - 0.05)
    cyl(dx, 1.6, dz + 1.4, 1.45, 0.12, stone, verts=40)
    dome(dx, 1.6, dz + 1.52, 1.3, 1.25, zinc, segments=48)
    for i in range(12):
        a = math.pi * (0.08 + 0.84 * i / 11.0)
        rib = []
        for k in range(13):
            t = k / 12.0 * math.pi * 0.5
            r = 1.31 * math.cos(t)
            rib.append((dx + math.cos(a) * r, 1.6 - math.sin(a) * r, dz + 1.52 + 1.3 * 1.25 * math.sin(t)))
        poly_curve("rib", rib, 0.03, gold)
    cyl(dx, 1.6, dz + 3.15, 0.28, 0.5, gold, verts=16)
    cone(dx, 1.6, dz + 3.65, 0.22, 0.0, 0.9, gold, verts=16)


# ---------------------------------------------------------------------------
# Sarajevo (original, stylised): a long valley closed by steep mountains,
# mahala houses with hipped terracotta roofs climbing both slopes, slender
# pencil minarets, a domed mosque, a square clock tower and a twin-towered
# church on the valley floor; the low sun sets into the gap of the valley.
# ---------------------------------------------------------------------------
def build_sarajevo(layer, rng):
    plaster = mat("plaster", mix(LAVENDER, CREAM, 0.30))
    plaster_dim = mat("plaster_dim", mix(LAVENDER, TWILIGHT, 0.25))
    stone = mat("sstone", mix(LAVENDER, TWILIGHT, 0.40))
    stone_lit = mat("sstone_lit", mix(LAVENDER, CREAM, 0.22))
    lead = mat("slead", mix(TWILIGHT, LAVENDER, 0.28), rough=0.5, metal=0.35)
    tile = mat("stile", mix(TWILIGHT, (0x9A, 0x55, 0x40), 0.48))
    green = mat("strees", mix(MIDNIGHT, (0x4E, 0x5E, 0x4C), 0.5))
    lights = mat("slights", AMBER, emit=6.0)
    ground = mat("shill", mix(MIDNIGHT, TWILIGHT, 0.55))
    ground_far = mat("shill_far", mix(TWILIGHT, LAVENDER, 0.25))

    def minaret(x, y, z, h, r=0.075):
        cyl(x, y, z, r, h, stone_lit, verts=12)
        cyl(x, y, z + h * 0.74, r * 2.1, 0.05, stone_lit, verts=12)
        cyl(x, y, z + h * 0.74 + 0.05, r * 1.6, 0.09, stone, verts=12)
        cone(x, y, z + h, r * 1.15, 0.0, h * 0.27, lead, verts=12)
        cyl(x, y, z + h * 1.27, 0.012, 0.12, stone_lit, verts=6)

    def tree(x, y, z, h, rx=0.42):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=1, location=(x, y, z + h * 0.5))
        o = bpy.context.active_object
        o.scale = (h * rx, h * rx, h * 0.5)
        o.data.materials.append(green)

    def houses_on(fn, x0, x1, count, y0, y1, scale=1.0):
        placed = 0
        tries = 0
        while placed < count and tries < count * 6:
            tries += 1
            x = rng.uniform(x0, x1)
            z = fn(x) - 0.1
            if z < 0.18:
                continue
            w = rng.uniform(0.42, 0.78) * scale
            h = rng.uniform(0.32, 0.58) * scale
            y = rng.uniform(y0, y1)
            box(x, y, z, w, 0.7, h, plaster if rng.random() < 0.7 else plaster_dim)
            hip_roof(x, y, z + h, w + 0.14, 0.84, 0.26 * scale, tile)
            if rng.random() < 0.6:
                window(x + rng.uniform(-w * 0.28, w * 0.28), z + h * 0.42, 0.07 * scale, 0.1 * scale, lights, y - 0.37)
            if rng.random() < 0.18:
                tx = x + rng.uniform(-0.6, 0.6)
                tree(tx, y - 0.5, fn(tx) - 0.05, rng.uniform(0.35, 0.6))
            placed += 1

    if layer == "far":
        # Steep mountains close the valley on both sides, a paler second ridge
        # behind them; the valley opens in the middle where the sun goes down.
        def ridge(x):
            return (0.35 + 3.7 * math.exp(-((x + 15.5) / 5.0) ** 2) + 2.2 * math.exp(-((x + 6.5) / 3.4) ** 2)
                    + 0.7 * math.exp(-((x - 4.0) / 2.4) ** 2) + 4.2 * math.exp(-((x - 15.5) / 5.6) ** 2)
                    + 0.16 * math.sin(x * 1.9) + 0.1 * math.sin(x * 3.7 + 1.3))

        def back(x):
            return (0.9 + 2.6 * math.exp(-((x + 2.0) / 6.0) ** 2) + 3.0 * math.exp(-((x - 7.5) / 3.6) ** 2)
                    + 2.2 * math.exp(-((x + 19.0) / 4.0) ** 2) + 0.12 * math.sin(x * 2.3))

        terrain(back, -21, 21, 9.0, 1.0, mat("shill_back", mix(TWILIGHT, LAVENDER, 0.48)))
        terrain(ridge, -21, 21, 7.0, 1.0, ground_far)
        # A slim mast on the left summit.
        top = ridge(-15.5)
        poly_curve("mast", [(-15.5, 6.0, top - 0.1), (-15.5, 6.0, top + 0.75)], 0.03, stone)
        box(-15.5, 5.9, top + 0.55, 0.12, 0.1, 0.08, lights)
        # Settlements climb the lower slopes; the summits stay dark.
        for _ in range(240):
            x = rng.uniform(-20.5, 20.5)
            z = rng.uniform(0.1, max(0.25, ridge(x) * 0.55))
            box(x, 6.0, z, 0.06, 0.05, 0.06, lights)
        for x in (-11.0, -3.5, 12.0):
            minaret(x, 5.5, 0.3, 1.25, 0.05)
        return

    # --- near layer: the valley and its two inhabited slopes ---------------
    def slopes(x):
        left = 2.5 * math.exp(-((x + 16.0) / 6.0) ** 2) + 1.0 * math.exp(-((x + 6.0) / 3.5) ** 2)
        right = 2.2 * math.exp(-((x - 16.5) / 5.0) ** 2) + 0.6 * math.exp(-((x - 10.5) / 2.6) ** 2)
        return 0.28 + left + right

    terrain(slopes, -21, 21, 2.6, 4.0, ground)
    houses_on(slopes, -20.5, 20.5, 190, 0.9, 2.2, 0.95)
    houses_on(slopes, -20.5, 20.5, 80, 2.4, 3.6, 0.8)

    # Domed mosque with its minaret on the lower left slope.
    mx, mz = -4.2, slopes(-4.2) - 0.25
    box(mx, 1.4, mz, 1.5, 1.4, 0.85, stone_lit)
    cyl(mx, 1.4, mz + 0.85, 0.6, 0.18, stone_lit, verts=24)
    dome(mx, 1.4, mz + 1.03, 0.62, 0.82, lead)
    cyl(mx, 1.4, mz + 1.53, 0.02, 0.22, stone_lit, verts=6)
    for i in range(4):
        window(mx - 0.5 + i * 0.33, mz + 0.35, 0.08, 0.2, lights, 0.68)
    minaret(mx + 1.05, 1.2, mz, 2.55)
    # More pencil minarets across the slopes and the valley floor.
    for x, h in ((-14.5, 2.0), (-9.2, 2.3), (-0.8, 2.1), (9.6, 2.2), (15.2, 1.9)):
        minaret(x, 1.3, slopes(x) - 0.2, h)

    # Square clock tower with a pyramidal cap and a lit face.
    cx, cz = 1.2, slopes(1.2) - 0.15
    box(cx, 1.2, cz, 0.42, 0.42, 2.35, stone)
    cap = cone(cx, 1.2, cz + 2.35, 0.36, 0.0, 0.55, lead, verts=4)
    cap.rotation_euler[2] = math.radians(45)
    box(cx, 0.95, cz + 1.95, 0.2, 0.05, 0.2, lights)

    # Twin-towered church on the valley floor, left of the setting sun.
    kx, kz = 3.6, slopes(3.6) - 0.15
    box(kx, 1.6, kz, 1.35, 2.2, 1.25, stone_lit)
    for dx in (-0.48, 0.48):
        box(kx + dx, 0.7, kz, 0.42, 0.42, 2.45, stone_lit)
        spire = cone(kx + dx, 0.7, kz + 2.45, 0.32, 0.0, 0.95, lead, verts=4)
        spire.rotation_euler[2] = math.radians(45)
        window(kx + dx, kz + 1.7, 0.09, 0.28, lights, 0.47)
    window(kx, kz + 0.95, 0.24, 0.24, lights, 0.47)

    # Poplars along the river in the valley gap.
    for _ in range(14):
        x = rng.uniform(4.6, 9.0)
        tree(x, 0.6, slopes(x) - 0.15, rng.uniform(0.7, 1.25), 0.12)



BUILDERS = {"sarajevo": build_sarajevo, "istanbul": build_istanbul, "paris": build_paris}


def render(city, layer, keep_blend):
    reset_scene()
    _materials.clear()
    rng = random.Random(f"krovovi-{city}-{layer}-1")
    BUILDERS[city](layer, rng)
    os.makedirs(BUILD_DIR, exist_ok=True)
    raw = os.path.join(BUILD_DIR, f"{city}_{layer}_raw.png")
    bpy.context.scene.render.filepath = raw
    bpy.ops.render.render(write_still=True)
    if keep_blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BUILD_DIR, f"{city}_{layer}.blend"))
    return raw


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--city", choices=sorted(BUILDERS), action="append")
    ap.add_argument("--layer", choices=["far", "near"], action="append")
    ap.add_argument("--keep-blend", action="store_true")
    ap.add_argument("--raw-only", action="store_true", help="skip palette grading")
    args = ap.parse_args(argv)
    cities = args.city or sorted(BUILDERS)
    layers = args.layer or ["far", "near"]
    os.makedirs(OUT_DIR, exist_ok=True)
    sys.path.insert(0, os.path.dirname(__file__))
    import skyline_grade  # noqa: E402
    for city in cities:
        for layer in layers:
            raw = render(city, layer, args.keep_blend)
            out = os.path.join(OUT_DIR, f"{city}_{layer}.png")
            if args.raw_only:
                print("raw", raw)
            else:
                skyline_grade.grade(raw, out, city, layer)
                print("wrote", out)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(argv)
