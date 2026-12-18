class_name FacadePainter
extends RefCounted
## Paints the two visible walls (south, east) of an isometric building from
## its roof rim down to street level, using a [CityStyle] archetype.
##
## Everything is drawn strictly BELOW the roof's top plane (depth >= 0 in z
## units under the rim), so no part of a facade can read as a landing surface.
## Small projections (eaves, bays, balconies) stay within a few tenths of a
## ground unit of the wall. Coordinates are local to the roof: (0, 0) is the
## projected centre of the top surface.

const STREET_Z := 7.0
## Night fog over walls (z units below the roof rim): starts under the eave and
## is full about a storey and a half down (like the pre-M5.5 facades), so every gap between roofs reads as
## a dark band and only the roof tops stay bright.
const FOG_START := 0.0
## Fog depth where it is already half way: a fast early ramp makes even a
## short gap (seen as the top of the far wall) read as a dark band.
const FOG_KNEE := 0.4
const FOG_FULL := 1.5
const FOG_MAX := 0.92

var ci: CanvasItem
var hw := 2.0
var hd := 2.0
var drop := 6.0
var arch: Dictionary = {}
var city := "sarajevo"
var lod := 0
var lit_chance := 0.45
## Extra haze for distant infill buildings (0 = none).
var distance_haze := 0.0
## Fade the base of the wall to transparent (menu and preview stages).
var fade_out := false
var rng := RandomNumberGenerator.new()

var _pal: Dictionary
var _wall_col := Color()
var _wall2 := Color()
var _trim := Color()
var _crown_h := 0.4
var _floor_h := 1.0
var _floors := 3
var _ground_h := 1.25
var _plinth_top := 0.0
var _lamp := Color()
var _haze := Color()


func setup(p_ci: CanvasItem, p_hw: float, p_hd: float, p_drop: float, p_arch: Dictionary, p_city: String, seed_value: int) -> FacadePainter:
	ci = p_ci
	hw = p_hw
	hd = p_hd
	drop = maxf(p_drop, 1.6)
	arch = p_arch
	city = p_city
	rng.seed = seed_value
	_pal = CityStyle.palette(city)
	_lamp = _pal.lamp
	_haze = _pal.haze
	_wall_col = arch.get("wall", Color("c8b9a0"))
	_wall2 = arch.get("wall2", _wall_col.darkened(0.2))
	_trim = arch.get("trim", _wall_col.lightened(0.25))
	_layout()
	return self


func _layout() -> void:
	match str(arch.get("crown", "cornice")):
		"mansard":
			_crown_h = 1.15
		"eave_tile":
			_crown_h = 0.42
		"timber_eave":
			_crown_h = 0.38
		"parapet":
			_crown_h = 0.5
		_:
			_crown_h = 0.42
	_floor_h = 1.02 if city == "paris" else 0.95
	var wanted := int(arch.get("floors", 3))
	_ground_h = 1.22
	var room := drop - _crown_h - _ground_h
	if wanted >= 4:
		# Tall families fill the whole height: extra storeys, then a taller
		# ground floor (entresol) for the remainder.
		_floors = clampi(int(floor(room / _floor_h)), 1, wanted + 2)
		_ground_h += maxf(0.0, room - float(_floors) * _floor_h)
		_plinth_top = drop
	else:
		# Hill families: a low house standing on a stone retaining wall.
		_floors = clampi(wanted, 1, maxi(1, int(floor(room / _floor_h))))
		_plinth_top = _crown_h + float(_floors) * _floor_h + _ground_h
	if lod > 0:
		_ground_h = minf(_ground_h, 1.4)


# ---------------------------------------------------------------------------
# Geometry helpers
# ---------------------------------------------------------------------------
func _w(u: float, v: float, z: float = 0.0) -> Vector2:
	return Iso.project(Vector2(u, v), z)


func wall_len(wall: int) -> float:
	return hw * 2.0 if wall == 0 else hd * 2.0


## Point on a wall: s along the wall (0..1), d depth below the rim (z units),
## o outward offset from the wall plane (ground units).
func wp(wall: int, s: float, d: float, o: float = 0.0) -> Vector2:
	var a: Vector2
	var b: Vector2
	var out: Vector2
	if wall == 0:
		a = _w(-hw, hd)
		b = _w(hw, hd)
		out = _w(0.0, o)
	else:
		a = _w(hw, hd)
		b = _w(hw, -hd)
		out = _w(o, 0.0)
	return a.lerp(b, s) + Vector2(0.0, d * Iso.Z_SCALE) + out


func quad(wall: int, s0: float, d0: float, s1: float, d1: float, o: float = 0.0) -> PackedVector2Array:
	return PackedVector2Array([wp(wall, s0, d0, o), wp(wall, s1, d0, o), wp(wall, s1, d1, o), wp(wall, s0, d1, o)])


func _fill(wall: int, s0: float, d0: float, s1: float, d1: float, col: Color, o: float = 0.0) -> void:
	if col.a <= 0.003:
		return
	ci.draw_colored_polygon(quad(wall, s0, d0, s1, d1, o), col)


func _hline(wall: int, d: float, col: Color, width: float = 1.4, s0: float = 0.0, s1: float = 1.0, o: float = 0.0) -> void:
	ci.draw_line(wp(wall, s0, d, o), wp(wall, s1, d, o), col, width, true)


func _vline(wall: int, s: float, d0: float, d1: float, col: Color, width: float = 1.4, o: float = 0.0) -> void:
	ci.draw_line(wp(wall, s, d0, o), wp(wall, s, d1, o), col, width, true)


func _arch_poly(wall: int, sc: float, d_spring: float, rs: float, rd: float, o: float = 0.0, steps: int = 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps + 1:
		var a := PI - PI * float(i) / float(steps)
		pts.append(wp(wall, sc + cos(a) * rs, d_spring - sin(a) * rd, o))
	return pts


static func a(col: Color, alpha: float) -> Color:
	return Color(col.r, col.g, col.b, col.a * alpha)


## Wall shade for the sunlit south wall and the shadowed east wall.
func _shade(col: Color, wall: int) -> Color:
	var c := col.lerp(Color("f6dcb4"), 0.06) if wall == 0 else col.lerp(Color("273049"), 0.3)
	if distance_haze > 0.0:
		c = c.lerp(_haze, distance_haze)
	return c


# ---------------------------------------------------------------------------
# Public entry
# ---------------------------------------------------------------------------
func paint() -> void:
	for wall in [0, 1]:
		_paint_wall(wall)
	_paint_corner()
	if lod == 0 and str(arch.get("bay", "none")) != "none" and hw >= 1.2:
		_paint_bay(0)


func _paint_wall(wall: int) -> void:
	var base := _shade(_wall_col, wall)
	var len := wall_len(wall)
	# Body with a soft vertical light falloff.
	var top_col := base.lerp(Color("ffe2b8"), 0.05 if wall == 0 else 0.0)
	var low_col := base.lerp(_haze, 0.22)
	ci.draw_polygon(PackedVector2Array([wp(wall, 0, 0), wp(wall, 1, 0), wp(wall, 1, drop), wp(wall, 0, drop)]),
		PackedColorArray([top_col, top_col, low_col, low_col]))
	_paint_texture(wall, len, base)
	if _plinth_top < drop - 0.05:
		_paint_plinth(wall, len)
	var cols := _columns(len)
	# Storeys.
	for f in _floors:
		var d0 := _crown_h + float(f) * _floor_h
		_paint_floor(wall, f, d0, cols, len)
	_paint_ornament(wall, len, cols)
	_paint_crown(wall, len, cols)
	# Haze over the lower storeys, then the street-level life drawn over it.
	_paint_haze(wall)
	var ground_top := _crown_h + float(_floors) * _floor_h
	_paint_ground(wall, ground_top, ground_top + _ground_h, cols, len)
	_paint_street_glow(wall)
	# Shadow cast by the roof rim.
	ci.draw_polygon(quad(wall, 0, 0, 1, 0.22), PackedColorArray([a(Color("15172a"), 0.34), a(Color("15172a"), 0.34), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))


func _columns(len: float) -> int:
	var spacing := 1.05
	match str(arch.get("window", "rect")):
		"french":
			spacing = 0.86
		"lattice", "bifora":
			spacing = 1.2
		"shutter":
			spacing = 1.1
	return maxi(1, int(round(len / spacing)))


# ---------------------------------------------------------------------------
# Wall textures
# ---------------------------------------------------------------------------
func _paint_texture(wall: int, len: float, base: Color) -> void:
	var dark := a(base.darkened(0.35), 0.28)
	var bottom := _plinth_top if _plinth_top < drop else drop
	match str(arch.get("texture", "plaster")):
		"clapboard":
			var d := 0.16
			while d < bottom:
				_hline(wall, d, dark, 1.0)
				d += 0.17
			# Corner boards.
			_fill(wall, 0.0, 0.0, 0.05 / len * 2.0, bottom, a(_trim, 0.55))
			_fill(wall, 1.0 - 0.05 / len * 2.0, 0.0, 1.0, bottom, a(_trim, 0.35))
		"brick":
			var row := 0
			var d2 := 0.1
			while d2 < bottom:
				_hline(wall, d2, a(base.darkened(0.4), 0.16), 0.9)
				if lod == 0 and row % 3 == 0:
					var s := rng.randf_range(0.05, 0.9)
					_fill(wall, s, d2, s + 0.07 / len * 2.0, d2 + 0.09, a(base.lightened(0.2), 0.25))
				d2 += 0.13
				row += 1
		"stone":
			var row2 := 0
			var d3 := 0.0
			while d3 < bottom:
				var h := rng.randf_range(0.22, 0.34)
				_hline(wall, d3, a(base.darkened(0.45), 0.2), 1.0)
				var s2 := rng.randf_range(0.0, 0.25) / len * 2.0
				while s2 < 1.0:
					_vline(wall, s2, d3, minf(d3 + h, bottom), a(base.darkened(0.45), 0.16), 1.0)
					s2 += rng.randf_range(0.45, 0.8) / len
				if lod == 0 and row2 % 2 == 0:
					var s3 := rng.randf_range(0.1, 0.85)
					_fill(wall, s3, d3 + 0.03, minf(1.0, s3 + 0.3 / len), d3 + h - 0.03, a(base.lightened(0.15), 0.18))
				d3 += h
				row2 += 1
		"banded":
			var d4 := _crown_h
			var odd := false
			while d4 < bottom:
				if odd:
					_fill(wall, 0, d4, 1, minf(d4 + 0.16, bottom), a(_shade(_wall2, wall), 0.8))
				d4 += 0.16
				odd = not odd
		"ashlar":
			var d5 := _crown_h + 0.3
			while d5 < bottom:
				var strong := d5 > _crown_h + float(_floors - 1) * _floor_h
				_hline(wall, d5, a(base.darkened(0.4), 0.26 if strong else 0.1), 1.2 if strong else 0.9)
				d5 += 0.26 if strong else 0.5
		"half_timber":
			var timber := a(_shade(_wall2, wall), 0.95)
			for f in _floors + 1:
				var d6 := _crown_h + float(f) * _floor_h
				_fill(wall, 0, d6 - 0.05, 1, d6 + 0.05, timber)
			var posts := maxi(2, int(round(len / 0.9)))
			var span_bottom := _crown_h + float(_floors) * _floor_h
			for i in posts + 1:
				var s4 := float(i) / float(posts)
				_vline(wall, s4, _crown_h, span_bottom, timber, 3.0)
				if lod == 0 and i < posts and i % 2 == 0:
					for f2 in _floors:
						var top := _crown_h + float(f2) * _floor_h
						ci.draw_line(wp(wall, s4, top + _floor_h), wp(wall, s4 + 0.5 / float(posts), top + 0.1), a(timber, 0.7), 2.2, true)
		_:
			# Plaster: soft patches and a weathered band.
			if lod == 0:
				for i in 4:
					var s5 := rng.randf_range(0.0, 0.8)
					var d7 := rng.randf_range(_crown_h, bottom * 0.8)
					_fill(wall, s5, d7, s5 + rng.randf_range(0.08, 0.2), d7 + rng.randf_range(0.2, 0.6), a(base.darkened(0.2), 0.12))


func _paint_plinth(wall: int, len: float) -> void:
	var kind := str(arch.get("plinth", "stone"))
	var stone := _shade(Color("7a7064") if kind != "brick" else Color("7d4638"), wall)
	if city == "paris":
		stone = _shade(Color("a99c84"), wall)
	stone = stone.lerp(_haze, 0.18)
	var top := _plinth_top
	ci.draw_polygon(quad(wall, 0, top, 1, drop),
		PackedColorArray([stone, stone, stone.lerp(_haze, 0.5), stone.lerp(_haze, 0.5)]))
	var d := top
	var row := 0
	while d < drop:
		var h := 0.3 if kind != "brick" else 0.14
		_hline(wall, d, a(stone.darkened(0.45), 0.35), 1.1)
		var s := (0.2 if row % 2 == 0 else 0.0) / len
		while s < 1.0:
			_vline(wall, s, d, minf(d + h, drop), a(stone.darkened(0.45), 0.25), 1.0)
			s += (0.55 if kind != "brick" else 0.28) / len * 2.0
		d += h
		row += 1
	# Coping stone and greenery spilling over the terrace edge.
	_fill(wall, 0, top - 0.06, 1, top + 0.06, _shade(Color("cbbfa6"), wall))
	if lod == 0:
		var count := int(len * 1.4)
		for i in count:
			var sx := rng.randf()
			if rng.randf() < 0.45:
				var p := wp(wall, sx, top - 0.02, 0.05)
				var r := rng.randf_range(5.0, 10.0)
				ci.draw_circle(p, r, Pal.mix(Pal.SAGE_DARK, _haze, 0.35))
				ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.55, a(Pal.SAGE, 0.6))
		# An arched passage at street level.
		if len > 2.4 and wall == 0:
			var sc := 0.32
			var rs := 0.32 / len
			var dark := a(Color("101322"), 0.9)
			ci.draw_colored_polygon(_arch_with_base(wall, sc, drop - 0.85, rs, 0.3, drop), dark)
			ci.draw_circle(wp(wall, sc, drop - 0.9) + Vector2(0, -2), 4.0, a(_lamp, 0.9))
			ci.draw_circle(wp(wall, sc, drop - 0.9), 16.0, a(_lamp, 0.12))


func _arch_with_base(wall: int, sc: float, d_spring: float, rs: float, rd: float, d_base: float) -> PackedVector2Array:
	var pts := _arch_poly(wall, sc, d_spring, rs, rd)
	pts.append(wp(wall, sc + rs, d_base))
	pts.append(wp(wall, sc - rs, d_base))
	return pts


# ---------------------------------------------------------------------------
# Storeys and windows
# ---------------------------------------------------------------------------
func _paint_floor(wall: int, f: int, d0: float, cols: int, len: float) -> void:
	var kind := str(arch.get("window", "rect"))
	var ww := 0.42
	var wh := _floor_h * 0.56
	if kind == "french":
		wh = _floor_h * 0.7
		ww = 0.36
	elif kind == "lattice":
		ww = 0.5
	var top := d0 + (_floor_h - wh) * 0.42
	var s_half := ww / len * 0.5
	var balcony := str(arch.get("balcony", "none"))
	for c in cols:
		var sc := (float(c) + 0.5) / float(cols)
		# Leave the bay's span on the south wall to the bay itself.
		if wall == 0 and lod == 0 and str(arch.get("bay", "none")) != "none" and hw >= 1.2 and f < 2 and absf(sc - 0.5) < 0.17:
			continue
		var lit := rng.randf() < lit_chance
		_paint_window(wall, kind, sc, s_half, top, top + wh, lit, len)
		if lod == 0:
			if balcony == "iron" and (f == 0 or f == 2) and kind != "french":
				_paint_iron_balcony(wall, sc, s_half * 1.5, top + wh)
			elif balcony == "timber" and f == 0:
				_paint_timber_balcony(wall, sc, s_half * 1.7, top + wh)
	if lod == 0:
		if balcony == "iron_line" and (f == 1 or f == _floors - 1):
			_paint_iron_line(wall, top + wh)
		elif balcony == "glazed" and f % 2 == 1:
			_paint_glazed_balcony(wall, len, d0)


func _glass(lit: bool) -> Color:
	if lit:
		return _lamp.lerp(Color("ffb768"), rng.randf_range(0.0, 0.45))
	return Color("2a3150").lerp(Color("4a4f72"), rng.randf_range(0.0, 0.4))


func _paint_window(wall: int, kind: String, sc: float, sh: float, d0: float, d1: float, lit: bool, len: float) -> void:
	var frame := _shade(_trim, wall)
	var glass := _glass(lit)
	if lod > 0:
		_fill(wall, sc - sh, d0, sc + sh, d1, a(glass, 0.85 if lit else 0.7))
		return
	if lit:
		_fill(wall, sc - sh * 1.6, d0 - 0.08, sc + sh * 1.6, d1 + 0.08, a(_lamp, 0.08))
	match kind:
		"arched", "horseshoe":
			var rd := sh * len * 0.5 * (1.25 if kind == "horseshoe" else 1.0)
			var spring := d0 + rd * 0.6
			var frame_poly := _arch_with_base(wall, sc, spring, sh * 1.18, rd * 1.12, d1 + 0.05)
			ci.draw_colored_polygon(frame_poly, frame)
			ci.draw_colored_polygon(_arch_with_base(wall, sc, spring, sh * 0.86, rd * 0.86, d1), glass)
			_vline(wall, sc, spring - rd * 0.6, d1, a(frame, 0.8), 1.3)
		"bifora":
			_fill(wall, sc - sh * 1.15, d0 - 0.05, sc + sh * 1.15, d1 + 0.05, frame)
			for k in [-1.0, 1.0]:
				var c2: float = sc + k * sh * 0.5
				ci.draw_colored_polygon(_arch_with_base(wall, c2, d0 + 0.14, sh * 0.42, 0.12, d1), glass)
		"lattice":
			_fill(wall, sc - sh * 1.12, d0 - 0.06, sc + sh * 1.12, d1 + 0.06, _shade(_wall2, wall))
			_fill(wall, sc - sh, d0, sc + sh, d1, a(glass, 0.9))
			var wood := a(_shade(_wall2, wall), 0.92)
			for i in range(1, 4):
				_vline(wall, sc - sh + sh * 2.0 * float(i) / 4.0, d0, d1, wood, 1.4)
			for j in range(1, 4):
				_hline(wall, d0 + (d1 - d0) * float(j) / 4.0, wood, 1.4, sc - sh, sc + sh)
		"french":
			_fill(wall, sc - sh * 1.15, d0 - 0.05, sc + sh * 1.15, d1 + 0.02, frame)
			_fill(wall, sc - sh, d0, sc + sh, d1, glass)
			_vline(wall, sc, d0, d1, a(frame, 0.9), 1.4)
			# Wrought iron guard across the lower third.
			var iron := Color("1b2030")
			var g0 := d1 - (d1 - d0) * 0.3
			_hline(wall, g0, iron, 1.6, sc - sh * 1.2, sc + sh * 1.2, 0.04)
			_hline(wall, d1, iron, 1.6, sc - sh * 1.2, sc + sh * 1.2, 0.04)
			for i in 5:
				var s := sc - sh * 1.1 + sh * 2.2 * float(i) / 4.0
				_vline(wall, s, g0, d1, a(iron, 0.85), 1.0, 0.04)
		"shutter":
			_fill(wall, sc - sh * 1.08, d0 - 0.04, sc + sh * 1.08, d1 + 0.04, frame)
			_fill(wall, sc - sh, d0, sc + sh, d1, glass)
			var sh_col := _shade(Color(arch.get("wall2", Color("5e7a62"))) if city != "sarajevo" else Color("5e7a62"), wall)
			if city == "istanbul":
				sh_col = _shade(Color("3e5f55"), wall)
			for k in [-1.0, 1.0]:
				var s0: float = sc + k * sh * 1.1
				var s1: float = sc + k * sh * 2.0
				_fill(wall, minf(s0, s1), d0, maxf(s0, s1), d1, sh_col)
				for j in range(1, 5):
					_hline(wall, d0 + (d1 - d0) * float(j) / 5.0, a(sh_col.darkened(0.4), 0.6), 1.0, minf(s0, s1), maxf(s0, s1))
		_:
			_fill(wall, sc - sh * 1.12, d0 - 0.05, sc + sh * 1.12, d1 + 0.05, frame)
			_fill(wall, sc - sh, d0, sc + sh, d1, glass)
			_vline(wall, sc, d0, d1, a(frame, 0.75), 1.2)
			_hline(wall, d0 + (d1 - d0) * 0.4, a(frame, 0.75), 1.2, sc - sh, sc + sh)
	# Sill.
	_hline(wall, d1 + 0.06, a(frame.lightened(0.1), 0.95), 2.2, sc - sh * 1.3, sc + sh * 1.3, 0.03)
	if lit:
		_fill(wall, sc - sh * 0.45, d0 + (d1 - d0) * 0.2, sc + sh * 0.45, d1 - (d1 - d0) * 0.2, a(Color("fff1d0"), 0.18))
	elif kind != "lattice":
		ci.draw_line(wp(wall, sc - sh * 0.6, d1 - 0.08), wp(wall, sc - sh * 0.1, d0 + 0.1), a(Color("9a9cc0"), 0.25), 1.4, true)


func _paint_iron_balcony(wall: int, sc: float, sh: float, d: float) -> void:
	var iron := Color("1b2030")
	var o := 0.16
	ci.draw_colored_polygon(PackedVector2Array([wp(wall, sc - sh, d + 0.06), wp(wall, sc + sh, d + 0.06), wp(wall, sc + sh, d + 0.06, o), wp(wall, sc - sh, d + 0.06, o)]), a(_shade(_trim, wall), 0.9))
	_hline(wall, d - 0.26, iron, 1.6, sc - sh, sc + sh, o)
	for i in 6:
		var s := sc - sh + sh * 2.0 * float(i) / 5.0
		_vline(wall, s, d - 0.26, d + 0.06, a(iron, 0.85), 1.0, o)
	ci.draw_line(wp(wall, sc + sh, d - 0.26, o), wp(wall, sc + sh, d - 0.26), iron, 1.4, true)


func _paint_iron_line(wall: int, d: float) -> void:
	var iron := Color("1b2030")
	var o := 0.14
	ci.draw_colored_polygon(PackedVector2Array([wp(wall, 0.0, d + 0.06), wp(wall, 1.0, d + 0.06), wp(wall, 1.0, d + 0.06, o), wp(wall, 0.0, d + 0.06, o)]), _shade(_trim, wall).darkened(0.08))
	_hline(wall, d + 0.1, a(Color("15172a"), 0.3), 2.0)
	_hline(wall, d - 0.24, iron, 1.7, 0.0, 1.0, o)
	var n := int(wall_len(wall) * 9.0)
	for i in n + 1:
		var s := float(i) / float(n)
		_vline(wall, s, d - 0.24, d + 0.06, a(iron, 0.7), 1.0, o)


func _paint_timber_balcony(wall: int, sc: float, sh: float, d: float) -> void:
	var wood := _shade(Color(arch.get("wall2", Color("5b3d2e"))), wall).darkened(0.1)
	var o := 0.2
	ci.draw_colored_polygon(PackedVector2Array([wp(wall, sc - sh, d + 0.08), wp(wall, sc + sh, d + 0.08), wp(wall, sc + sh, d + 0.08, o), wp(wall, sc - sh, d + 0.08, o)]), wood.lightened(0.1))
	_fill(wall, sc - sh, d - 0.24, sc + sh, d + 0.08, a(wood, 0.92), o)
	for i in 7:
		var s := sc - sh + sh * 2.0 * float(i) / 6.0
		_vline(wall, s, d - 0.24, d + 0.08, a(wood.darkened(0.4), 0.7), 1.0, o)
	_hline(wall, d - 0.24, wood.lightened(0.2), 1.8, sc - sh, sc + sh, o)
	# Brackets.
	for s2 in [sc - sh * 0.8, sc + sh * 0.8]:
		ci.draw_line(wp(wall, s2, d + 0.4), wp(wall, s2, d + 0.08, o), a(wood, 0.9), 1.8, true)


func _paint_glazed_balcony(wall: int, len: float, d0: float) -> void:
	var sc := 0.72 if wall == 0 else 0.3
	var sh := minf(0.55 / len, 0.25)
	var o := 0.3
	var frame := _shade(Color(arch.get("trim", Color("e8ddcb"))), wall)
	var glass := _glass(rng.randf() < lit_chance + 0.15)
	_fill(wall, sc - sh, d0 + 0.08, sc + sh, d0 + _floor_h - 0.05, frame, o)
	_fill(wall, sc - sh * 0.9, d0 + 0.14, sc + sh * 0.9, d0 + _floor_h * 0.72, a(glass, 0.95), o)
	for i in range(1, 4):
		_vline(wall, sc - sh * 0.9 + sh * 1.8 * float(i) / 4.0, d0 + 0.14, d0 + _floor_h * 0.72, a(frame, 0.9), 1.2, o)
	# Side return so the box reads as a projection.
	ci.draw_colored_polygon(PackedVector2Array([wp(wall, sc + sh, d0 + 0.08), wp(wall, sc + sh, d0 + 0.08, o), wp(wall, sc + sh, d0 + _floor_h - 0.05, o), wp(wall, sc + sh, d0 + _floor_h - 0.05)]), frame.darkened(0.25))


# ---------------------------------------------------------------------------
# Ornament and crown
# ---------------------------------------------------------------------------
func _paint_ornament(wall: int, len: float, cols: int) -> void:
	if lod > 0:
		return
	var trim := _shade(_trim, wall)
	var bottom := _crown_h + float(_floors) * _floor_h
	match str(arch.get("ornament", "none")):
		"pediment":
			# Window hoods on the piano nobile.
			var top := _crown_h + _floor_h + (_floor_h - _floor_h * 0.56) * 0.42
			for c in cols:
				var sc := (float(c) + 0.5) / float(cols)
				var sh := 0.27 / len
				ci.draw_colored_polygon(PackedVector2Array([wp(wall, sc - sh, top - 0.08), wp(wall, sc + sh, top - 0.08), wp(wall, sc, top - 0.3)]), trim)
				_hline(wall, top - 0.08, a(Color("15172a"), 0.25), 1.4, sc - sh, sc + sh)
		"quoins":
			var d := _crown_h
			var k := 0
			while d < bottom:
				var w := (0.22 if k % 2 == 0 else 0.14) / len * 2.0
				_fill(wall, 0.0, d, w, d + 0.2, a(trim, 0.75))
				_fill(wall, 1.0 - w, d, 1.0, d + 0.2, a(trim, 0.55))
				d += 0.24
				k += 1
		"secession":
			var band := _crown_h + 0.08
			_fill(wall, 0, band, 1, band + 0.14, a(trim, 0.85))
			var n := int(len * 3.0)
			for i in n:
				var p := wp(wall, (float(i) + 0.5) / float(n), band + 0.07)
				ci.draw_circle(p, 3.0, a(_shade(_wall2, wall), 0.9))
		"stripes":
			for f in _floors + 1:
				var d2 := _crown_h + float(f) * _floor_h
				_fill(wall, 0, d2 - 0.06, 1, d2 + 0.06, a(_shade(_wall2, wall), 0.9))
	# String course between storeys for every family.
	for f in range(1, _floors + 1):
		_hline(wall, _crown_h + float(f) * _floor_h, a(trim, 0.45), 1.4)


func _paint_crown(wall: int, len: float, cols: int) -> void:
	var roof_cols: Array = CityStyle.roof_colors(str(arch.get("roof", "terracotta")))
	var roof_col: Color = roof_cols[0]
	var roof_dark: Color = roof_cols[1]
	match str(arch.get("crown", "cornice")):
		"eave_tile":
			# A short sloped tile skirt just under the rim, then its shadow.
			var o := 0.12
			var h := _crown_h * 0.55
			var col := _shade(roof_col, wall)
			ci.draw_colored_polygon(PackedVector2Array([wp(wall, 0, 0), wp(wall, 1, 0), wp(wall, 1, h, o), wp(wall, 0, h, o)]), col)
			if lod == 0:
				var n := int(len * 5.0)
				for i in n + 1:
					var s := float(i) / float(n)
					ci.draw_line(wp(wall, s, 0.02), wp(wall, s, h, o), a(roof_dark.darkened(0.2), 0.5), 1.1, true)
			_hline(wall, h, a(roof_dark.darkened(0.3), 0.9), 2.4, 0, 1, o)
			ci.draw_polygon(quad(wall, 0, h, 1, h + 0.3), PackedColorArray([a(Color("15172a"), 0.42), a(Color("15172a"), 0.42), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
		"mansard":
			var zinc := _shade(roof_col, wall)
			var hgt := _crown_h * 0.86
			ci.draw_polygon(quad(wall, 0, 0, 1, hgt), PackedColorArray([zinc.lightened(0.08), zinc.lightened(0.08), zinc.darkened(0.08), zinc.darkened(0.08)]))
			if lod == 0:
				var n2 := int(len * 6.0)
				for i in n2 + 1:
					_vline(wall, float(i) / float(n2), 0.02, hgt, a(roof_dark.darkened(0.25), 0.45), 1.0)
				# Dormers aligned to the window grid.
				for c in cols:
					var sc := (float(c) + 0.5) / float(cols)
					_paint_dormer(wall, sc, 0.3 / len, hgt)
			# Stone cornice under the mansard.
			_fill(wall, 0, hgt, 1, _crown_h, _shade(_trim, wall), 0.05)
			_hline(wall, _crown_h, a(Color("15172a"), 0.45), 2.6)
		"timber_eave":
			var wood := _shade(Color(arch.get("wall2", Color("5b3d2e"))).darkened(0.25), wall)
			var o2 := 0.14
			ci.draw_colored_polygon(PackedVector2Array([wp(wall, 0, 0), wp(wall, 1, 0), wp(wall, 1, 0.12, o2), wp(wall, 0, 0.12, o2)]), _shade(roof_col, wall))
			_fill(wall, 0, 0.12, 1, 0.2, wood, o2)
			ci.draw_polygon(quad(wall, 0, 0.2, 1, _crown_h + 0.35), PackedColorArray([a(Color("15172a"), 0.55), a(Color("15172a"), 0.55), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
			if lod == 0:
				var n3 := int(len * 2.5)
				for i in n3 + 1:
					var s := float(i) / float(n3)
					ci.draw_line(wp(wall, s, _crown_h + 0.1), wp(wall, s, 0.2, o2), a(wood, 0.95), 2.0, true)
		"parapet":
			var trim := _shade(_trim, wall)
			_fill(wall, 0, 0, 1, 0.1, trim)
			_fill(wall, 0, _crown_h - 0.1, 1, _crown_h, trim)
			if lod == 0:
				var n4 := int(len * 7.0)
				for i in n4:
					var s := (float(i) + 0.5) / float(n4)
					_vline(wall, s, 0.12, _crown_h - 0.1, a(trim, 0.9), 3.0)
			else:
				_fill(wall, 0, 0.1, 1, _crown_h - 0.1, a(trim, 0.35))
			_hline(wall, _crown_h, a(Color("15172a"), 0.35), 2.0)
		_:
			var trim2 := _shade(_trim, wall)
			_fill(wall, 0, 0, 1, _crown_h * 0.55, trim2, 0.04)
			if lod == 0:
				var n5 := int(len * 8.0)
				for i in n5:
					var s := (float(i) + 0.5) / float(n5)
					_fill(wall, s - 0.012, _crown_h * 0.55, s + 0.012, _crown_h * 0.75, a(trim2, 0.9))
			ci.draw_polygon(quad(wall, 0, _crown_h * 0.55, 1, _crown_h + 0.12), PackedColorArray([a(Color("15172a"), 0.36), a(Color("15172a"), 0.36), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))


func _paint_dormer(wall: int, sc: float, sh: float, hgt: float) -> void:
	var o := 0.1
	var d0 := hgt * 0.28
	var d1 := hgt * 0.92
	var stone := _shade(_trim, wall)
	var glass := _glass(rng.randf() < lit_chance)
	_fill(wall, sc - sh, d0, sc + sh, d1, stone, o)
	_fill(wall, sc - sh * 0.7, d0 + 0.12, sc + sh * 0.7, d1 - 0.05, glass, o)
	# Small arched or triangular cap.
	ci.draw_colored_polygon(PackedVector2Array([wp(wall, sc - sh * 1.2, d0 + 0.02, o), wp(wall, sc + sh * 1.2, d0 + 0.02, o), wp(wall, sc, d0 - 0.18, o)]), stone.lightened(0.1))
	ci.draw_line(wp(wall, sc + sh, d0, o), wp(wall, sc + sh, d1, o).lerp(wp(wall, sc + sh, d1), 0.5), a(Color("15172a"), 0.3), 1.6, true)


# ---------------------------------------------------------------------------
# Street level
# ---------------------------------------------------------------------------
func _paint_haze(wall: int) -> void:
	if fade_out:
		var start := drop * 0.45
		ci.draw_polygon(quad(wall, 0, start, 1, drop), PackedColorArray([Color(_haze, 0.0), Color(_haze, 0.0), Color(_haze, 0.98), Color(_haze, 0.98)]))
		return
	var deep: Color = _pal.street
	var full := minf(drop, FOG_FULL)
	var knee := minf(FOG_KNEE, full)
	var mid := FOG_MAX * 0.6
	ci.draw_polygon(quad(wall, 0, FOG_START, 1, knee), PackedColorArray([Color(deep, 0.0), Color(deep, 0.0), Color(deep, mid), Color(deep, mid)]))
	ci.draw_polygon(quad(wall, 0, knee, 1, full), PackedColorArray([Color(deep, mid), Color(deep, mid), Color(deep, FOG_MAX), Color(deep, FOG_MAX)]))
	if drop > full:
		ci.draw_polygon(quad(wall, 0, full, 1, drop), PackedColorArray([Color(deep, FOG_MAX), Color(deep, FOG_MAX), Color(deep, FOG_MAX), Color(deep, FOG_MAX)]))


func _paint_ground(wall: int, d0: float, d1: float, cols: int, len: float) -> void:
	if fade_out:
		return
	var vis := 0.6 if lod == 0 else 0.4
	var kind := str(arch.get("ground", "door"))
	# A tall ground floor becomes a shopfront plus an entresol row above it.
	if d1 - d0 > 1.55:
		var mez := d1 - 1.25
		var n_m := maxi(1, cols)
		for i in n_m:
			var scm := (float(i) + 0.5) / float(n_m)
			_fill(wall, scm - 0.13 / len, d0 + 0.2, scm + 0.13 / len, mez - 0.15, a(_glass(rng.randf() < lit_chance), 0.6 * vis))
		_hline(wall, mez - 0.05, a(_shade(_trim, wall).lerp(_haze, 0.4), vis), 2.0)
		d0 = mez
	var trim := a(_shade(_trim, wall).lerp(_haze, 0.5), vis)
	var warm := a(_lamp, vis * 0.85)
	# Plinth houses put their door on the terrace, not the street.
	match kind:
		"shop":
			var n := maxi(1, cols - 1)
			for i in n:
				var sc := (float(i) + 0.5) / float(n)
				var sh := 0.36 / len
				_fill(wall, sc - sh * 1.15, d0 + 0.18, sc + sh * 1.15, d1 - 0.02, trim)
				var open := rng.randf() < 0.6
				if open:
					_fill(wall, sc - sh, d0 + 0.26, sc + sh, d1 - 0.06, a(Color("2a2236"), vis))
					_fill(wall, sc - sh * 0.8, d0 + 0.32, sc + sh * 0.8, d1 - 0.1, a(warm, 0.6))
					_vline(wall, sc, d0 + 0.26, d1 - 0.06, trim, 1.4)
				else:
					var wood := a(_shade(Color("6e4a33"), wall).lerp(_haze, 0.3), vis)
					_fill(wall, sc - sh, d0 + 0.26, sc + sh, d1 - 0.06, wood)
					var dd := d0 + 0.32
					while dd < d1 - 0.08:
						_hline(wall, dd, a(Color("15172a"), 0.35 * vis), 1.0, sc - sh, sc + sh)
						dd += 0.1
			_fill(wall, 0, d0 + 0.02, 1, d0 + 0.14, a(_shade(_wall2, wall).lerp(_haze, 0.3), vis))
		"cafe":
			var stripe_a := a(_shade(Color(arch.get("wall2", Color("8f2f35"))), wall), vis)
			var stripe_b := a(Color("efe5d2").lerp(_haze, 0.3), vis)
			var o := 0.32
			var n2 := int(len * 6.0)
			for i in n2:
				var s0 := float(i) / float(n2)
				var s1 := float(i + 1) / float(n2)
				ci.draw_colored_polygon(PackedVector2Array([wp(wall, s0, d0 + 0.22), wp(wall, s1, d0 + 0.22), wp(wall, s1, d0 + 0.5, o), wp(wall, s0, d0 + 0.5, o)]), stripe_a if i % 2 == 0 else stripe_b)
			_fill(wall, 0.04, d0 + 0.55, 0.96, d1 - 0.05, a(Color("2a2236"), vis))
			var m := maxi(2, cols)
			for i in m:
				var s2 := (float(i) + 0.5) / float(m)
				_fill(wall, s2 - 0.3 / float(m), d0 + 0.62, s2 + 0.3 / float(m), d1 - 0.12, a(warm, 0.55))
			for i in range(1, m):
				_vline(wall, float(i) / float(m), d0 + 0.55, d1 - 0.05, trim, 1.6)
		"arcade":
			var n3 := maxi(2, cols)
			for i in n3:
				var sc2 := (float(i) + 0.5) / float(n3)
				var rs := 0.38 / len
				ci.draw_colored_polygon(_arch_with_base(wall, sc2, d0 + 0.5, rs, 0.3, d1), a(Color("17192c"), 0.9 * vis))
				ci.draw_colored_polygon(_arch_with_base(wall, sc2, d0 + 0.62, rs * 0.7, 0.22, d1), a(warm, 0.45))
		"carriage":
			var sc3 := 0.3
			var rs2 := 0.55 / len
			ci.draw_colored_polygon(_arch_with_base(wall, sc3, d0 + 0.45, rs2 * 1.12, 0.36, d1), trim)
			ci.draw_colored_polygon(_arch_with_base(wall, sc3, d0 + 0.5, rs2, 0.32, d1), a(_shade(Color("27415a"), wall), vis))
			_vline(wall, sc3, d0 + 0.2, d1, a(Color("15172a"), 0.5), 1.4)
			_fill(wall, 0.55, d0 + 0.3, 0.92, d1 - 0.1, a(warm, 0.65))
		"rustic":
			var dd2 := d0
			while dd2 < d1:
				_hline(wall, dd2, a(Color("15172a"), 0.25 * vis), 1.2)
				dd2 += 0.22
			for i in maxi(1, cols - 1):
				var sc4 := (float(i) + 0.5) / float(maxi(1, cols - 1))
				_fill(wall, sc4 - 0.08 / len, d0 + 0.35, sc4 + 0.08 / len, d0 + 0.7, a(warm, 0.5))
		_:
			var sc5 := 0.62 if wall == 0 else 0.4
			var sh2 := 0.22 / len
			_fill(wall, sc5 - sh2 * 1.25, d0 + 0.2, sc5 + sh2 * 1.25, d1, trim)
			_fill(wall, sc5 - sh2, d0 + 0.28, sc5 + sh2, d1, a(_shade(Color("5a3a2c"), wall), vis))
			ci.draw_circle(wp(wall, sc5 + sh2 * 1.9, d0 + 0.3), 3.2, warm)
			ci.draw_circle(wp(wall, sc5 + sh2 * 1.9, d0 + 0.3), 13.0, a(_lamp, 0.12 * vis))
			if cols > 1:
				_fill(wall, 0.15, d0 + 0.35, 0.15 + 0.3 / len, d0 + 0.75, a(_glass(true), 0.6 * vis))


func _paint_street_glow(wall: int) -> void:
	if fade_out:
		return
	# Warm pools of lamp light on the base of the wall.
	var g := a(_lamp, 0.12 if lod == 0 else 0.06)
	ci.draw_polygon(quad(wall, 0, drop - 0.9, 1, drop), PackedColorArray([Color(g, 0.0), Color(g, 0.0), g, g]))
	# Pavement edge.
	_fill(wall, 0, drop - 0.06, 1, drop, a(Color("0d1020"), 0.8), 0.05)


func _paint_corner() -> void:
	# A crisp sunlit edge on the near vertical corner.
	var top := wp(0, 1.0, 0.04)
	var bottom := wp(0, 1.0, drop * (0.55 if fade_out else 0.8))
	ci.draw_line(top, bottom, Color(1.0, 0.92, 0.78, 0.18 if lod == 0 else 0.08), 1.6, true)


# ---------------------------------------------------------------------------
# Projecting bay (Ottoman cumba / Bosnian doksat)
# ---------------------------------------------------------------------------
func _paint_bay(wall: int) -> void:
	var len := wall_len(wall)
	var half := minf(0.62 / len, 0.2)
	var s0 := 0.5 - half
	var s1 := 0.5 + half
	var o := 0.38
	var d0 := _crown_h + 0.12
	var d1 := minf(_crown_h + _floor_h * 1.75, _crown_h + float(_floors) * _floor_h)
	var body := _shade(_wall_col, wall)
	var side := body.lerp(Color("273049"), 0.35)
	var roof_cols: Array = CityStyle.roof_colors(str(arch.get("roof", "terracotta")))
	# Brackets beneath the bay.
	var wood := _shade(Color(arch.get("wall2", Color("5b3d2e"))), wall)
	for s in [s0 + 0.02, 0.5, s1 - 0.02]:
		ci.draw_line(wp(wall, s, d1 + 0.55), wp(wall, s, d1, o), wood, 2.6, true)
	# East return face, then the front.
	ci.draw_colored_polygon(PackedVector2Array([wp(wall, s1, d0), wp(wall, s1, d0, o), wp(wall, s1, d1, o), wp(wall, s1, d1)]), side)
	_fill(wall, s0, d0, s1, d1, body, o)
	_hline(wall, d1, a(wood, 0.9), 3.0, s0, s1, o)
	# Little roof over the bay.
	ci.draw_colored_polygon(PackedVector2Array([wp(wall, s0 - 0.02, d0), wp(wall, s1 + 0.02, d0), wp(wall, s1 + 0.02, d0 + 0.16, o + 0.06), wp(wall, s0 - 0.02, d0 + 0.16, o + 0.06)]), _shade(roof_cols[0], wall))
	# Three windows on the bay front.
	var n := 3
	for i in n:
		var sc := s0 + (s1 - s0) * (float(i) + 0.5) / float(n)
		var sh := (s1 - s0) / float(n) * 0.32
		var lit := rng.randf() < lit_chance + 0.2
		var glass := _glass(lit)
		var w0 := d0 + 0.32
		var w1 := d1 - 0.22
		_fill(wall, sc - sh * 1.2, w0 - 0.04, sc + sh * 1.2, w1 + 0.04, _shade(_trim, wall), o)
		_fill(wall, sc - sh, w0, sc + sh, w1, glass, o)
		if str(arch.get("window", "")) == "lattice":
			for j in range(1, 3):
				_hline(wall, w0 + (w1 - w0) * float(j) / 3.0, a(wood, 0.9), 1.2, sc - sh, sc + sh, o)
		if lit:
			_fill(wall, sc - sh * 2.0, w0 - 0.1, sc + sh * 2.0, w1 + 0.1, a(_lamp, 0.07), o)
