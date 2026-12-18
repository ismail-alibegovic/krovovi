class_name ArtBuilding
extends RefCounted
## Draws a painted building cutout onto real roof geometry.
##
## The cutout is split into four planes, each drawn with its own affine map:
## the two halves of the roof plane (split along the top-front diagonal, so
## all four calibrated flat-roof corners land exactly on the four corners of
## the landing rectangle) and the two walls, which keep vertical lines
## vertical. Everything below the wall base (the studio shadow) is cut away
## and a plain plinth continues the walls down to the street.
##
## Purely visual: the gameplay roof is always RooftopGeometry. The art is
## fitted to it, never the other way round.

const DIR := "res://assets/art/buildings/"
## Choices further than this (log of face-width ratios) from the roof's own
## proportions are only used when nothing closer exists.
const RATIO_SLACK := 0.9

static var _textures: Dictionary = {}


static func texture(name: String) -> Texture2D:
	return tex(DIR + name + ".png")


## Cached art texture. Call [method warm] before the first draw: a texture
## first loaded inside _draw() renders as plain white in GL Compatibility.
static func tex(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


## Loads every painted building, portrait and pose once, outside drawing.
static func warm() -> void:
	for name: String in ArtCalibration.BUILDINGS:
		texture(name)
	for id: String in CatArt.CATS:
		for frame: Dictionary in CatArt.CATS[id].frames.values():
			tex(str(frame.path))


static func names_for(city: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in ArtCalibration.BUILDINGS:
		if ArtCalibration.BUILDINGS[name].city == city:
			out.append(name)
	return out


## Image-space calibration, mirrored when [param flip] is set.
static func calibration(name: String, flip: bool) -> Dictionary:
	var c: Dictionary = ArtCalibration.BUILDINGS[name]
	if not flip:
		return c
	var w: float = c.size.x
	var m := func(p: Vector2) -> Vector2: return Vector2(w - p.x, p.y)
	var span: Vector2 = c.span
	return {"city": c.city, "size": c.size, "top": m.call(c.top), "front": m.call(c.front),
		"left": m.call(c.right), "right": m.call(c.left), "base": c.base, "plinth": c.plinth,
		"span": Vector2(w - span.y, w - span.x)}


## Flat-roof corners (same keys as [param foot]) that make the whole painted
## building exactly as wide on screen as the old box with corners
## [param foot], centred on it. The painted flat roof is only part of each
## cutout; fitting it to the roof instead would overflow the footprint and
## close the gaps between roofs.
static func fit_to_footprint(name: String, flip: bool, foot: Dictionary) -> Dictionary:
	var c := calibration(name, flip)
	var span: Vector2 = c.span
	var front: Vector2 = c.front
	var left: Vector2 = c.left
	var right: Vector2 = c.right
	var f_front: Vector2 = foot.front
	var f_left: Vector2 = foot.left
	var f_right: Vector2 = foot.right
	# Walls keep verticals, so image x maps to screen x per wall.
	var sx_s := (f_left.x - f_front.x) / minf(left.x - front.x, -1.0)
	var sx_e := (f_right.x - f_front.x) / maxf(right.x - front.x, 1.0)
	var art_l := f_front.x + (span.x - front.x) * (sx_s if span.x < front.x else sx_e)
	var art_r := f_front.x + (span.y - front.x) * (sx_e if span.y > front.x else sx_s)
	var s := minf(1.0, (f_right.x - f_left.x) / maxf(art_r - art_l, 1.0))
	var pivot := (f_left + f_right + f_front + (foot.top as Vector2)) * 0.25
	var dx := (f_left.x + f_right.x) * 0.5 - (pivot.x + ((art_l + art_r) * 0.5 - pivot.x) * s)
	var out := {}
	for k: String in ["top", "right", "front", "left"]:
		out[k] = pivot + ((foot[k] as Vector2) - pivot) * s + Vector2(dx, 0.0)
	return out


## Picks a cutout whose wall proportions suit the landing rectangle.
## Deterministic in [param salt]; never touches the course RNG.
static func pick(city: String, landing: Rect2, salt: int) -> Dictionary:
	var want := log(maxf(landing.size.x, 0.1) / maxf(landing.size.y, 0.1))
	var scored: Array = []
	for name in names_for(city):
		for flip in [false, true]:
			var c := calibration(name, flip)
			var south: float = maxf(c.front.x - c.left.x, 4.0)
			var east: float = maxf(c.right.x - c.front.x, 4.0)
			scored.append([absf(log(south / east) - want), name, flip])
	if scored.is_empty():
		return {}
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var near: Array = scored.filter(func(s: Array) -> bool: return s[0] <= scored[0][0] + RATIO_SLACK)
	var choice: Array = near[posmod(salt, near.size())]
	return {"name": choice[1], "flip": choice[2]}


static func _affine(s0: Vector2, s1: Vector2, s2: Vector2, d0: Vector2, d1: Vector2, d2: Vector2) -> Transform2D:
	var src := Transform2D(s1 - s0, s2 - s0, s0)
	var dst := Transform2D(d1 - d0, d2 - d0, d0)
	return dst * src.affine_inverse()


## [param g] holds the landing corners in the canvas item's local space
## (top, right, front, left). [param street_y] is the local y of the street
## under the front corner. [param tint] multiplies the art; [param haze] is
## the colour walls fade towards near the street.
static func draw(ci: CanvasItem, name: String, flip: bool, g: Dictionary, street_y: float, tint: Color, haze: Color, haze_amount: float = 0.6, fog_px: float = 0.0) -> void:
	var c := calibration(name, flip)
	var tex := texture(name)
	if tex == null:
		return
	var size: Vector2 = c.size
	var top: Vector2 = c.top
	var right: Vector2 = c.right
	var front: Vector2 = c.front
	var left: Vector2 = c.left
	var g_top: Vector2 = g.top
	var g_right: Vector2 = g.right
	var g_front: Vector2 = g.front
	var g_left: Vector2 = g.left
	var roof_l := _affine(top, left, front, g_top, g_left, g_front)
	var roof_r := _affine(top, right, front, g_top, g_right, g_front)
	var k: float = (g_right.x - g_left.x) / maxf(right.x - left.x, 1.0)
	var wall_s := _affine(front, left, front + Vector2(0, 1), g_front, g_left, g_front + Vector2(0, k))
	var wall_e := _affine(front, right, front + Vector2(0, 1), g_front, g_right, g_front + Vector2(0, k))

	# Region outlines in image space: rim lines extended to the image edges.
	var pl := front + (left - front) * (front.x / maxf(front.x - left.x, 1.0))
	var pr := front + (right - front) * ((size.x - front.x) / maxf(right.x - front.x, 1.0))
	var d0 := front + (top - front) * (front.y / maxf(front.y - top.y, 1.0))
	var faces := [[wall_s, pl, front], [wall_e, front, pr]]
	var fy := front.y
	var base: float = c.base
	var wall_h := base - fy
	# Game pixels between the art's own base and the street under the front corner.
	var gap := street_y - (g_front.y + wall_h * k)
	var virtual_street := base + maxf(gap, 0.0) / maxf(k, 0.001)
	# Night fog: from just below the eave to [param fog_px] under the rim (the
	# pre-art facade depth), so gaps between roofs read as dark bands.
	var fog_img := (fog_px if fog_px > 0.0 else virtual_street_px(street_y, g_front.y)) / maxf(k, 0.001)
	var fog_start := FacadePainter.FOG_START * Iso.Z_SCALE / maxf(k, 0.001)
	var shade := func(y: float) -> Color:
		var t := clampf((y - fy - fog_start) / maxf(fog_img - fog_start, 1.0), 0.0, 1.0)
		return tint.lerp(haze, haze_amount * sqrt(t))

	_region(ci, tex, size, flip, roof_l, [Vector2.ZERO, d0, front, pl], [tint, tint, tint, tint])
	_region(ci, tex, size, flip, roof_r, [d0, Vector2(size.x, 0), pr, front], [tint, tint, tint, tint])
	if gap <= 0.0:
		# Taller than the drop: cut the walls at the street.
		var cut := fy + (street_y - g_front.y) / maxf(k, 0.001)
		for f: Array in faces:
			_strip(ci, tex, size, flip, f, fy, cut, 0.0, shade)
		return
	# Shorter than the drop: keep the painted roof, upper storeys and ground
	# floor, and insert repeats of the storey above the ground floor between them.
	var split := base - wall_h * 0.34
	var story := wall_h * 0.3
	var n := int(ceil(gap / maxf(story * k, 1.0)))
	for i in range(1, n + 1):
		for f: Array in faces:
			_strip(ci, tex, size, flip, f, split - story, split, float(i) * story * k, shade)
	for f: Array in faces:
		_strip(ci, tex, size, flip, f, split, base, gap, shade)
		_strip(ci, tex, size, flip, f, fy, split, 0.0, shade)


## One horizontal slice of a wall face, between image rows [param y0] and
## [param y1] (measured at the front corner), moved down by [param shift]
## game pixels. Colours follow the slice's final depth below the rim.
static func virtual_street_px(street_y: float, front_y: float) -> float:
	return maxf(street_y - front_y, 1.0)


static func _strip(ci: CanvasItem, tex: Texture2D, size: Vector2, flip: bool, face: Array, y0: float, y1: float, shift: float, shade: Callable) -> void:
	var xf: Transform2D = face[0]
	var a: Vector2 = face[1]
	var b: Vector2 = face[2]
	var ref_y: float = maxf(a.y, b.y)  # the front corner
	var o0 := y0 - ref_y
	var o1 := y1 - ref_y
	var pts := [a + Vector2(0, o0), b + Vector2(0, o0), b + Vector2(0, o1), a + Vector2(0, o1)]
	var k := (xf * Vector2(0, 1) - xf * Vector2.ZERO).y
	var shift_img := shift / maxf(k, 0.001)
	var cols := [shade.call(y0 + shift_img), shade.call(y0 + shift_img), shade.call(y1 + shift_img), shade.call(y1 + shift_img)]
	var out := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(xf * p + Vector2(0, shift))
		var u := p / size
		uv.append(Vector2(1.0 - u.x, u.y) if flip else u)
	ci.draw_polygon(out, PackedColorArray(cols), uv, tex)


static func _region(ci: CanvasItem, tex: Texture2D, size: Vector2, flip: bool, xf: Transform2D, pts: Array, cols: Array) -> void:
	var out := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(xf * p)
		var u := p / size
		uv.append(Vector2(1.0 - u.x, u.y) if flip else u)
	ci.draw_polygon(out, PackedColorArray(cols), uv, tex)
