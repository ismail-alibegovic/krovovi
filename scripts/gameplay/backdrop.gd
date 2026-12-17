class_name Backdrop
extends Control
## The living sky and distant city behind the rooftops. Each city has its own
## landscape, skyline families and landmarks:
##   Sarajevo  a valley between mountains, slopes dotted with house lights,
##             minarets, pitched roofs and Austro-Hungarian towers
##   Istanbul  the strait with shimmering water, a lit suspension bridge,
##             cascading domes and pencil minarets on the far shore
##   Paris     a sea of mansards and chimney pots, an iron lattice tower and
##             a white domed basilica on its hill
## The atmosphere (dusk, night, rain, snow) recolours the sky and light.
## Everything is procedural, deterministic and purely decorative.

const HORIZON := 0.5

class Building:
	var x := 0.0
	var w := 0.0
	var h := 0.0
	var kind := ""
	var windows: Array[Vector2] = []

class Layer:
	var parallax := 0.05
	var base_dy := 0.0
	var col := Color()
	var col_dark := Color()
	var col_hi := Color()
	var win_alpha := 0.5
	var buildings: Array[Building] = []

var _layers: Array[Layer] = []
var _stars: Array[Vector3] = []
var _clouds: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _slope_lights: Array[Vector3] = []
var _t: float = 0.0
var _pan := Vector2.ZERO
var _pan_target := Vector2.ZERO
var _city_id := "sarajevo"
var _mode := "dusk"
var _pal: Dictionary = CityStyle.PALETTES.sarajevo


func set_city(id: String) -> void:
	if _city_id == id or not CityStyle.PALETTES.has(id):
		return
	_city_id = id
	_rebuild()


## Re-read the atmosphere setting (called when Settings change it).
func refresh_atmosphere() -> void:
	var m := Atmosphere.current()
	if m != _mode:
		_mode = m
		_rebuild()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mode = Atmosphere.current()
	_rebuild()


func _rebuild() -> void:
	_pal = CityStyle.palette(_city_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260417 + _city_id.hash() % 10007
	_build_sky_decor(rng)
	_build_layers()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_pan = _pan.lerp(_pan_target, clampf(delta * 2.6, 0.0, 1.0))
	queue_redraw()


## Camera pan in [-1, 1]; shifts parallax layers by a few percent of the screen.
func set_pan(p: Vector2) -> void:
	_pan_target = Vector2(clampf(p.x, -1.0, 1.0), clampf(p.y, -1.0, 1.0))


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
func _build_sky_decor(rng: RandomNumberGenerator) -> void:
	_stars.clear()
	_clouds.clear()
	_birds.clear()
	_slope_lights.clear()
	var star_count := 90 if _mode == "night" else (60 if _mode == "dusk" else 0)
	for i in star_count:
		var size := rng.randf_range(0.9, 2.2) * (1.6 if i % 11 == 0 else 1.0)
		_stars.append(Vector3(rng.randf(), pow(rng.randf(), 1.25) * 0.82, size))
	var cloud_count := 9 if _mode == "rain" else (6 if _mode == "snow" else 5)
	for i in cloud_count:
		_clouds.append({
			"x": rng.randf_range(-0.2, 1.1), "y": rng.randf_range(0.18, 0.5),
			"len": rng.randf_range(0.22, 0.5), "thick": rng.randf_range(0.01, 0.024) * (1.8 if _mode == "rain" else 1.0),
			"speed": rng.randf_range(0.003, 0.008) * (1.6 if _mode == "rain" else 1.0), "alpha": rng.randf_range(0.1, 0.22),
		})
	if _mode in ["dusk", "night"]:
		for i in 5:
			_birds.append({"x": rng.randf(), "y": rng.randf_range(0.24, 0.42), "speed": rng.randf_range(0.012, 0.022) * (1.0 if i % 2 == 0 else -0.8),
				"scale": rng.randf_range(0.8, 1.25), "flap": rng.randf_range(2.6, 3.8), "phase": rng.randf() * TAU})
	# House lights scattered over the valley slopes (Sarajevo) or the far
	# shore (Istanbul): x, height above the ridge base (0..1), twinkle phase.
	var light_count := 0
	match _city_id:
		"sarajevo":
			light_count = 120
		"istanbul":
			light_count = 70
	for i in light_count:
		_slope_lights.append(Vector3(rng.randf(), pow(rng.randf(), 1.6), rng.randf() * TAU))


func _new_layer(parallax: float, base_dy: float, col: Color, col_dark: Color, col_hi: Color, win_alpha: float) -> Layer:
	var layer := Layer.new()
	layer.parallax = parallax
	layer.base_dy = base_dy
	layer.col = col
	layer.col_dark = col_dark
	layer.col_hi = col_hi
	layer.win_alpha = win_alpha
	_layers.append(layer)
	return layer


func _kinds(depth: int) -> Array:
	match _city_id:
		"istanbul":
			return [["house", "block", "mosque", "house", "minaret", "block", "house", "tower"], ["house", "house", "mosque", "block", "house", "minaret"], ["house", "block", "house", "house", "minaret"]][depth]
		"paris":
			return [["mansard", "mansard", "spire", "mansard", "dome", "mansard", "mansard"], ["mansard", "mansard", "mansard", "spire", "mansard"], ["mansard", "mansard", "block", "mansard"]][depth]
	return [["house", "minaret", "block", "house", "clock", "house", "spire", "house"], ["house", "block", "house", "minaret", "house", "mosque"], ["house", "house", "block", "house"]][depth]


func _build_layers() -> void:
	_layers.clear()
	var ink: Color = _pal.ink
	var haze: Color = _pal.haze
	var low: Color = _sky_low()
	var far := _new_layer(0.03, 0.0, haze.lerp(low, 0.35), haze.lerp(ink, 0.2), haze.lerp(low, 0.6), 0.35)
	_fill_layer(far, _kinds(0), 0.05, 0.09, 0.06, 0.12, 11)
	var mid := _new_layer(0.06, 0.04, haze.lerp(ink, 0.35), ink.lerp(haze, 0.2), haze.lerp(low, 0.3), 0.6)
	_fill_layer(mid, _kinds(1), 0.07, 0.12, 0.07, 0.14, 23)
	var near := _new_layer(0.11, 0.09, ink.lerp(haze, 0.15), ink.darkened(0.2), haze.lerp(ink, 0.3), 0.8)
	_fill_layer(near, _kinds(2), 0.09, 0.14, 0.08, 0.15, 37)


func _fill_layer(layer: Layer, kinds: Array, h_min: float, h_max: float, w_min: float, w_max: float, seed_base: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + seed_base * 131 + _city_id.hash() % 101
	var x := -0.5
	var i := 0
	while x < 1.6:
		var b := Building.new()
		b.kind = kinds[(i + seed_base) % kinds.size()]
		b.w = rng.randf_range(w_min, w_max)
		b.h = rng.randf_range(h_min, h_max)
		match b.kind:
			"minaret":
				b.w *= 0.28
				b.h *= 1.9
			"spire":
				b.w *= 0.42
				b.h *= 1.5
			"clock", "tower":
				b.w *= 0.5
				b.h *= 1.35
			"mosque":
				b.w *= 1.9
				b.h *= 0.8
			"dome":
				b.w *= 1.3
				b.h *= 1.0
			"house":
				b.h *= 0.8
		b.x = x
		var rows := int(maxf(2.0, b.h / 0.03))
		var cols := int(maxf(2.0, b.w / 0.024))
		for r in rows:
			for c in cols:
				if rng.randf() > Atmosphere.lit_chance(_mode) * 0.6:
					continue
				b.windows.append(Vector2((float(c) + 0.35) / float(cols), (float(r) + 0.4) / float(rows)))
		layer.buildings.append(b)
		x += b.w * rng.randf_range(0.82, 1.02)
		i += 1


# ---------------------------------------------------------------------------
# Colours per atmosphere
# ---------------------------------------------------------------------------
func _sky_top() -> Color:
	match _mode:
		"night":
			return Color("070b19")
		"rain":
			return Color("161b2b")
		"snow":
			return Color("1a2140")
	return _pal.sky_top


func _sky_mid() -> Color:
	match _mode:
		"night":
			return Color("142043")
		"rain":
			return Color("2f3649")
		"snow":
			return Color("454f76")
	return _pal.sky_mid


func _sky_low() -> Color:
	match _mode:
		"night":
			return Color("2b3156").lerp(_pal.lamp, 0.14)
		"rain":
			return Color("4c5168")
		"snow":
			return Color("8a8fb0")
	return _pal.sky_low


# ---------------------------------------------------------------------------
# Draw
# ---------------------------------------------------------------------------
func _draw() -> void:
	var s := size
	if s.x < 8.0 or s.y < 8.0:
		s = get_viewport_rect().size
	var w := s.x
	var h := s.y
	var horizon := h * HORIZON
	_draw_sky(w, h, horizon)
	_draw_stars(w, horizon)
	if _mode == "dusk":
		_draw_sun(w, h, horizon)
	elif _mode == "night" or _mode == "snow":
		_draw_moon(w, h)
	_draw_clouds(w, h)
	_draw_birds(w, h)
	match _city_id:
		"istanbul":
			_draw_istanbul_far(w, h, horizon)
		"paris":
			_draw_paris_far(w, h, horizon)
		_:
			_draw_sarajevo_far(w, h, horizon)
	for i in _layers.size():
		_draw_layer(_layers[i], i, w, h, horizon)
	_draw_low_haze(w, h, horizon)


func _draw_sky(w: float, h: float, horizon: float) -> void:
	var stops := [[0.0, _sky_top()], [0.45, _sky_mid()], [0.86, _sky_mid().lerp(_sky_low(), 0.6)], [1.0, _sky_low()]]
	var bottom := horizon + h * 0.1
	var steps := 20
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var c0 := _sample(stops, t0)
		var c1 := _sample(stops, t1)
		draw_polygon(PackedVector2Array([Vector2(0, t0 * bottom), Vector2(w, t0 * bottom), Vector2(w, t1 * bottom + 1.0), Vector2(0, t1 * bottom + 1.0)]), PackedColorArray([c0, c0, c1, c1]))
	var below: Color = (_pal.haze as Color).lerp(_pal.street, 0.4)
	draw_polygon(PackedVector2Array([Vector2(0, bottom), Vector2(w, bottom), Vector2(w, h), Vector2(0, h)]), PackedColorArray([_sky_low().lerp(below, 0.7), _sky_low().lerp(below, 0.7), _pal.street, _pal.street]))


func _sample(stops: Array, t: float) -> Color:
	for i in stops.size() - 1:
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		if t <= float(b[0]):
			var k := clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
			return (a[1] as Color).lerp(b[1] as Color, k)
	return stops[stops.size() - 1][1]


func _draw_stars(w: float, horizon: float) -> void:
	for i in _stars.size():
		var st := _stars[i]
		var pulse := 0.55 + 0.45 * sin(_t * 0.9 + float(i) * 2.31)
		var alpha := clampf(1.0 - st.y / 0.82, 0.0, 1.0) * pulse * 0.85
		if alpha <= 0.02:
			continue
		var p := Vector2(st.x * w, st.y * horizon)
		draw_circle(p, st.z, Color(Pal.CREAM, alpha))
		if i % 13 == 0:
			draw_circle(p, st.z * 2.8, Color(Pal.CREAM, alpha * 0.18))


func _draw_sun(w: float, h: float, horizon: float) -> void:
	var sun := Vector2(w * 0.68 - _pan.x * 10.0, horizon - h * 0.055)
	var col: Color = _pal.sun
	for i in 7:
		var k := float(i) / 6.0
		draw_circle(Vector2(sun.x, horizon), lerpf(w * 0.95, w * 0.2, k), Color(col, 0.022))
	for i in 8:
		var k := float(i) / 7.0
		draw_circle(sun, lerpf(h * 0.3, h * 0.09, k), Color(col.lerp(_pal.sky_low, 0.4 * (1.0 - k)), 0.035 + 0.02 * k))
	var r := h * 0.075
	for i in 6:
		var k := float(i) / 5.0
		draw_circle(sun, r * lerpf(1.0, 0.62, k), col.lerp(Pal.CREAM, k * 0.7))
	draw_rect(Rect2(sun.x - r * 1.6, sun.y + r * 0.2, r * 3.2, r * 0.09), Color(_pal.sky_low, 0.4))
	draw_rect(Rect2(sun.x - r * 1.3, sun.y + r * 0.46, r * 2.6, r * 0.06), Color(_pal.sky_low, 0.32))


func _draw_moon(w: float, h: float) -> void:
	var c := Vector2(w * 0.76 - _pan.x * 8.0, h * 0.16)
	var r := h * 0.032
	for i in 5:
		draw_circle(c, r * (5.0 - float(i) * 0.8), Color(Color("dfe6ff"), 0.025))
	draw_circle(c, r, Color("f1ecdc"))
	draw_circle(c + Vector2(r * 0.42, -r * 0.18), r * 0.86, _sky_top().lerp(_sky_mid(), 0.25))
	draw_circle(c + Vector2(-r * 0.32, r * 0.2), r * 0.12, Color("d9d2c0"))


func _draw_clouds(w: float, h: float) -> void:
	var tint := _sky_mid().lerp(_sky_low(), 0.5)
	if _mode == "rain":
		tint = Color("3a4055")
	elif _mode == "dusk":
		tint = _pal.sky_low.lerp(_pal.sky_mid, 0.4)
	for c in _clouds:
		var x: float = fposmod(float(c.x) + _t * float(c.speed), 1.5) - 0.25
		var cx := (x + _pan.x * 0.025) * w
		var cy: float = float(c.y) * h + _pan.y * h * 0.012
		var half: float = float(c.len) * w * 0.5
		for i in 3:
			var off := float(i - 1)
			var t: float = float(c.thick) * h * (1.0 - 0.26 * absf(off))
			draw_colored_polygon(_pill(Vector2(cx + off * half * 0.12, cy + off * t * 0.8), half * (1.0 - 0.22 * absf(off)), t), Color(tint, float(c.alpha) * (1.6 if _mode == "rain" else 1.0) * (1.0 - 0.18 * absf(off))))


func _pill(center: Vector2, half_len: float, half_thick: float, segments: int = 12) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments + 1:
		var a := -PI * 0.5 + PI * float(i) / float(segments)
		pts.append(center + Vector2(half_len + cos(a) * half_thick * 2.4, sin(a) * half_thick))
	for i in segments + 1:
		var a := PI * 0.5 + PI * float(i) / float(segments)
		pts.append(center + Vector2(-half_len + cos(a) * half_thick * 2.4, sin(a) * half_thick))
	return pts


func _draw_birds(w: float, h: float) -> void:
	for b in _birds:
		var x: float = fposmod(float(b.x) + _t * float(b.speed), 1.2) - 0.1
		var px := (x + _pan.x * 0.03) * w
		var py: float = (float(b.y) + sin(_t * 0.35 + float(b.phase)) * 0.012) * h
		var flap := sin(_t * float(b.flap) + float(b.phase))
		var sc: float = float(b.scale) * 8.5
		var dir := 1.0 if float(b.speed) > 0.0 else -1.0
		var lift := sc * (0.42 + 0.5 * flap)
		draw_polyline(PackedVector2Array([Vector2(px - sc * dir, py - lift), Vector2(px - sc * 0.42 * dir, py - sc * 0.12), Vector2(px, py + sc * 0.14), Vector2(px + sc * 0.42 * dir, py - sc * 0.12), Vector2(px + sc * dir, py - lift)]), Color(Pal.CHARCOAL, 0.6), 2.0, true)


# ---------------------------------------------------------------------------
# City landscapes
# ---------------------------------------------------------------------------
func _ridge(w: float, base_y: float, amp: float, seed_f: float, shift: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 40
	for i in steps + 1:
		var t := float(i) / float(steps)
		var n := sin(t * 4.3 + seed_f) * 0.45 + sin(t * 9.7 + seed_f * 1.7) * 0.2 + sin(t * 2.1 + seed_f * 0.4) * 0.35
		pts.append(Vector2(lerpf(-60.0, w + 60.0, t) + shift, base_y - amp * (0.55 + 0.45 * n)))
	return pts


func _fill_below(pts: PackedVector2Array, bottom: float, col: Color) -> void:
	var poly := pts.duplicate()
	poly.append(Vector2(pts[pts.size() - 1].x, bottom))
	poly.append(Vector2(pts[0].x, bottom))
	draw_colored_polygon(poly, col)


func _draw_sarajevo_far(w: float, h: float, horizon: float) -> void:
	var off := -_pan.x * w * 0.012
	var far := _ridge(w, horizon - h * 0.05, h * 0.24, 0.9, off * 0.5)
	var near := _ridge(w, horizon - h * 0.01, h * 0.13, 3.1, off)
	var far_col: Color = (_pal.hill_near as Color).lerp(_sky_mid(), 0.3)
	_fill_below(far, horizon + h * 0.1, far_col)
	if _mode == "snow":
		_draw_snow_caps(far, h * 0.05)
	# Warm rim of the last light on the far ridge.
	if _mode == "dusk":
		draw_polyline(far, Color(_pal.sun, 0.25), 2.0, true)
	var near_col: Color = (_pal.ink as Color).lerp(_pal.hill_near, 0.45)
	_fill_below(near, horizon + h * 0.1, near_col)
	if _mode == "snow":
		_draw_snow_caps(near, h * 0.03)
	# House lights climbing the slopes (the valley city).
	var lamp: Color = _pal.lamp
	for i in _slope_lights.size():
		var l := _slope_lights[i]
		var x := l.x * (w + 120.0) - 60.0 + off
		var ridge_y := _ridge_y(near, x)
		var y := lerpf(horizon + h * 0.08, ridge_y + 6.0, l.y)
		if y < ridge_y + 4.0:
			continue
		var tw := 0.6 + 0.4 * sin(_t * 1.3 + l.z)
		draw_circle(Vector2(x, y), 1.5 + (1.0 - l.y) * 0.6, Color(lamp, 0.7 * tw))


func _ridge_y(pts: PackedVector2Array, x: float) -> float:
	for i in pts.size() - 1:
		if x >= pts[i].x and x <= pts[i + 1].x:
			return lerpf(pts[i].y, pts[i + 1].y, (x - pts[i].x) / maxf(pts[i + 1].x - pts[i].x, 0.001))
	return pts[0].y


func _draw_snow_caps(pts: PackedVector2Array, depth: float) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		draw_colored_polygon(PackedVector2Array([a, b, b + Vector2(0, depth * 0.6), a + Vector2(0, depth)]), Color("dfe3f2", 0.55))


func _draw_istanbul_far(w: float, h: float, horizon: float) -> void:
	var off := -_pan.x * w * 0.012
	var shore := _ridge(w, horizon - h * 0.035, h * 0.045, 1.7, off * 0.5)
	_fill_below(shore, horizon - h * 0.005, _pal.hill_far.lerp(_sky_low(), 0.2))
	# Lights along the far (Asian) shore.
	for l in _slope_lights:
		var x := l.x * (w + 120.0) - 60.0 + off * 0.5
		var y := lerpf(horizon - h * 0.008, _ridge_y(shore, x) + 4.0, l.y * 0.8)
		draw_circle(Vector2(x, y), 1.2, Color(_pal.lamp, 0.5 * (0.6 + 0.4 * sin(_t * 1.1 + l.z))))
	# A great mosque on the far shore: cascading domes and four minarets.
	var mx := w * 0.3 + off * 0.6
	var base := horizon - h * 0.01
	var u := clampf(w / 720.0, 0.6, 1.5)
	var ink: Color = _pal.hill_near.lerp(_sky_low(), 0.15)
	for k in [-62.0, -40.0, 40.0, 62.0]:
		var x0: float = mx + k * u
		draw_rect(Rect2(x0 - 2.5 * u, base - 92.0 * u, 5.0 * u, 92.0 * u), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(x0 - 3.2 * u, base - 92.0 * u), Vector2(x0 + 3.2 * u, base - 92.0 * u), Vector2(x0, base - 110.0 * u)]), ink)
		draw_rect(Rect2(x0 - 4.0 * u, base - 70.0 * u, 8.0 * u, 2.5 * u), ink)
	for dome in [[-26.0, 14.0, 16.0], [26.0, 14.0, 16.0], [0.0, 30.0, 26.0]]:
		var c := Vector2(mx + dome[0] * u, base - dome[1] * u)
		draw_circle(c, dome[2] * u, ink)
		draw_rect(Rect2(c.x - dome[2] * u, c.y, dome[2] * 2.0 * u, base - c.y), ink)
	draw_line(Vector2(mx, base - 56.0 * u), Vector2(mx, base - 66.0 * u), ink, 2.0)
	# The water: dark band with shimmering reflections.
	var water_top := horizon - h * 0.005
	var water_bot := horizon + h * 0.09
	var water: Color = _pal.water.lerp(_sky_low(), 0.15)
	draw_polygon(PackedVector2Array([Vector2(0, water_top), Vector2(w, water_top), Vector2(w, water_bot), Vector2(0, water_bot)]), PackedColorArray([water.lerp(_sky_low(), 0.35), water.lerp(_sky_low(), 0.35), water.darkened(0.3), water.darkened(0.3)]))
	var glint: Color = _pal.water_hi if _mode == "dusk" else _pal.lamp
	for i in 26:
		var y := water_top + (water_bot - water_top) * (float(i) + 0.5) / 26.0
		var x := fposmod(float(i) * 173.0 + _t * (6.0 + float(i % 5)), w + 80.0) - 40.0
		var len := 14.0 + float(i % 7) * 6.0
		draw_line(Vector2(x, y), Vector2(x + len, y), Color(glint, 0.18 + 0.12 * sin(_t * 2.0 + float(i))), 1.6, true)
	if _mode == "dusk":
		var sx := w * 0.68 - _pan.x * 10.0
		for i in 8:
			var y2 := water_top + 4.0 + float(i) * 6.0
			var half := 26.0 - float(i) * 2.2 + sin(_t * 2.4 + float(i)) * 4.0
			draw_line(Vector2(sx - half, y2), Vector2(sx + half, y2), Color(_pal.sun, 0.35 - float(i) * 0.03), 2.0, true)
	# Suspension bridge with a necklace of lights.
	var bx0 := w * 0.52 + off
	var bx1 := w * 1.08 + off
	var deck := water_top + h * 0.012
	var tower_h := h * 0.06
	var steel: Color = _pal.ink.lerp(_sky_low(), 0.2)
	draw_line(Vector2(bx0 - 40, deck), Vector2(bx1 + 40, deck), steel, 3.0, true)
	for tx in [bx0, bx1]:
		draw_line(Vector2(tx, deck + 6), Vector2(tx, deck - tower_h), steel, 4.0, true)
	var cable := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		cable.append(Vector2(lerpf(bx0, bx1, t), deck - tower_h + sin(t * PI) * tower_h * 0.85))
	draw_polyline(cable, steel, 1.6, true)
	for i in range(1, 24, 2):
		var p := cable[i]
		draw_circle(p, 1.6, Color(_pal.lamp, 0.85 * (0.7 + 0.3 * sin(_t * 3.0 + float(i)))))


func _draw_paris_far(w: float, h: float, horizon: float) -> void:
	var off := -_pan.x * w * 0.012
	var hill := _ridge(w, horizon - h * 0.015, h * 0.05, 0.4, off * 0.5)
	_fill_below(hill, horizon + h * 0.1, _pal.hill_far.lerp(_sky_low(), 0.25))
	var u := clampf(w / 720.0, 0.6, 1.5)
	var ink: Color = _pal.hill_far.lerp(_sky_low(), 0.05)
	# White domed basilica on its hill.
	var bx := w * 0.18 + off * 0.5
	var by := _ridge_y(hill, bx) + 2.0
	var stone := Color("d8d2c4").lerp(_sky_low(), 0.55 if _mode == "dusk" else 0.7)
	draw_rect(Rect2(bx - 28.0 * u, by - 20.0 * u, 56.0 * u, 22.0 * u), stone)
	for d in [[-18.0, 9.0, 8.0], [18.0, 9.0, 8.0], [0.0, 26.0, 15.0]]:
		var c := Vector2(bx + d[0] * u, by - 20.0 * u - d[1] * u * 0.2)
		draw_circle(c, d[2] * u, stone)
		draw_line(c + Vector2(0, -d[2] * u), c + Vector2(0, -d[2] * u - 9.0 * u), stone, 1.6, true)
	# Iron lattice tower.
	var tx := w * 0.74 + off * 0.8
	var tb := horizon + h * 0.01
	var steel := ink.darkened(0.15)
	var legs := PackedVector2Array([Vector2(tx - 30 * u, tb), Vector2(tx - 6 * u, tb - 120 * u), Vector2(tx - 2 * u, tb - 168 * u), Vector2(tx, tb - 178 * u), Vector2(tx + 2 * u, tb - 168 * u), Vector2(tx + 6 * u, tb - 120 * u), Vector2(tx + 30 * u, tb), Vector2(tx + 17 * u, tb), Vector2(tx + 9 * u, tb - 22 * u), Vector2(tx - 9 * u, tb - 22 * u), Vector2(tx - 17 * u, tb)])
	draw_colored_polygon(legs, steel)
	for row in [[-44.0, 19.0], [-82.0, 11.0], [-124.0, 6.0]]:
		draw_line(Vector2(tx - row[1] * u, tb + row[0] * u), Vector2(tx + row[1] * u, tb + row[0] * u), steel.lightened(0.15), 2.0, true)
	if _mode != "dusk":
		var blink := 0.5 + 0.5 * sin(_t * 3.0)
		draw_circle(Vector2(tx, tb - 180 * u), 2.4, Color(_pal.lamp, 0.9))
		draw_circle(Vector2(tx, tb - 180 * u), 9.0, Color(_pal.lamp, 0.15 * blink))
		for i in 18:
			var k := float(i) / 17.0
			var y := lerpf(tb - 10 * u, tb - 165 * u, k)
			var half := lerpf(24.0, 2.0, pow(k, 0.7)) * u
			draw_circle(Vector2(tx + (half if i % 2 == 0 else -half), y), 1.1, Color(_pal.lamp, 0.55 * blink))


# ---------------------------------------------------------------------------
# Skyline layers
# ---------------------------------------------------------------------------
func _draw_layer(layer: Layer, index: int, w: float, h: float, horizon: float) -> void:
	var dx := -_pan.x * w * 0.07 * float(index + 1) * 0.55
	var dy := -_pan.y * h * 0.03 * float(index + 1)
	var base_y := horizon + layer.base_dy * h + dy + h * 0.02
	for b in layer.buildings:
		var x0 := b.x * w + dx
		var bw := b.w * w
		var bh := b.h * h
		if x0 + bw < -40.0 or x0 > w + 40.0:
			continue
		var top := base_y - bh
		match b.kind:
			"house":
				_house(layer, x0, top, bw, bh, base_y)
			"minaret":
				_minaret(layer, x0, bw, bh, base_y)
			"mosque":
				_mosque(layer, x0, bw, bh, base_y)
			"spire":
				_spire(layer, x0, bw, bh, base_y)
			"clock", "tower":
				_tower(layer, x0, bw, bh, base_y, b.kind == "tower")
			"mansard":
				_mansard(layer, x0, top, bw, bh, base_y)
			"dome":
				_dome(layer, x0, bw, bh, base_y)
			_:
				_block(layer, x0, top, bw, bh, base_y)
		_windows(layer, b, x0, bw, bh, base_y)


func _block(layer: Layer, x0: float, top: float, bw: float, bh: float, base_y: float) -> void:
	draw_rect(Rect2(x0, top, bw, base_y - top + 2.0), layer.col)
	draw_rect(Rect2(x0 + bw * 0.72, top, bw * 0.28, base_y - top + 2.0), Color(layer.col_dark, 0.5))
	draw_rect(Rect2(x0 - bw * 0.03, top - 3.0, bw * 1.06, 3.0), layer.col_hi)


func _house(layer: Layer, x0: float, top: float, bw: float, bh: float, base_y: float) -> void:
	var roof_h := bh * 0.36
	var eave := top + roof_h * 0.4
	draw_rect(Rect2(x0, eave, bw, base_y - eave + 2.0), layer.col)
	draw_rect(Rect2(x0 + bw * 0.72, eave, bw * 0.28, base_y - eave + 2.0), Color(layer.col_dark, 0.5))
	var over := bw * 0.06
	var roof_col := layer.col.lerp(Color("8e4f3c"), 0.25) if _city_id != "paris" else layer.col_hi
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - over, eave + 1), Vector2(x0 + bw + over, eave + 1), Vector2(x0 + bw * 0.74, eave - roof_h), Vector2(x0 + bw * 0.26, eave - roof_h)]), roof_col)
	draw_line(Vector2(x0 + bw * 0.26, eave - roof_h), Vector2(x0 + bw * 0.74, eave - roof_h), Color(layer.col_hi, 0.6), 1.4, true)
	draw_rect(Rect2(x0 + bw * 0.62, eave - roof_h * 1.05, bw * 0.07, roof_h * 0.7), layer.col_dark)


func _mansard(layer: Layer, x0: float, top: float, bw: float, bh: float, base_y: float) -> void:
	var m := bh * 0.2
	draw_rect(Rect2(x0, top + m, bw, base_y - top - m + 2.0), layer.col)
	draw_rect(Rect2(x0 + bw * 0.72, top + m, bw * 0.28, base_y - top - m + 2.0), Color(layer.col_dark, 0.5))
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - 2, top + m), Vector2(x0 + bw + 2, top + m), Vector2(x0 + bw * 0.92, top), Vector2(x0 + bw * 0.08, top)]), layer.col_dark.lerp(layer.col_hi, 0.35))
	# Chimney pots along the ridge.
	var n := maxi(1, int(bw / 22.0))
	for i in n:
		var cx := x0 + bw * (float(i) + 0.5) / float(n)
		draw_rect(Rect2(cx - 4, top - 9, 8, 10), layer.col_dark)
		for k in 3:
			draw_rect(Rect2(cx - 4 + float(k) * 3.0, top - 13, 1.6, 5), layer.col_dark)
	# Dormers.
	if layer.win_alpha > 0.5:
		for i in int(bw / 14.0):
			var dx := x0 + 6.0 + float(i) * 14.0
			draw_rect(Rect2(dx, top + m * 0.35, 4, m * 0.5), Color(_pal.lamp, 0.35) if (i * 7) % 3 == 0 else layer.col_dark)


func _minaret(layer: Layer, x0: float, bw: float, bh: float, base_y: float) -> void:
	var top := base_y - bh
	var shaft := layer.col.lerp(layer.col_hi, 0.3)
	draw_rect(Rect2(x0, top + bh * 0.1, bw, bh * 0.9 + 2.0), shaft)
	draw_rect(Rect2(x0 - bw * 0.35, top + bh * 0.3, bw * 1.7, bh * 0.025 + 1.5), layer.col_hi)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - bw * 0.1, top + bh * 0.1 + 1), Vector2(x0 + bw * 1.1, top + bh * 0.1 + 1), Vector2(x0 + bw * 0.5, top - bh * 0.08)]), layer.col_hi)
	if layer.win_alpha > 0.5 and _mode != "dusk":
		draw_circle(Vector2(x0 + bw * 0.5, top + bh * 0.33), 2.2, Color(_pal.lamp, 0.8))


func _mosque(layer: Layer, x0: float, bw: float, bh: float, base_y: float) -> void:
	var body_top := base_y - bh * 0.45
	draw_rect(Rect2(x0, body_top, bw * 0.82, base_y - body_top + 2.0), layer.col)
	var cx := x0 + bw * 0.41
	var r := bw * 0.24
	draw_circle(Vector2(cx, body_top - r * 0.2), r, layer.col.lerp(layer.col_hi, 0.4))
	draw_rect(Rect2(cx - r, body_top - r * 0.2, r * 2.0, r * 0.2 + 1), layer.col.lerp(layer.col_hi, 0.4))
	for k in [-1.0, 1.0]:
		var sx: float = cx + k * r * 1.35
		draw_circle(Vector2(sx, body_top + 2), r * 0.5, layer.col.lerp(layer.col_hi, 0.25))
	draw_line(Vector2(cx, body_top - r * 1.2), Vector2(cx, body_top - r * 1.55), layer.col_dark, 2.0)
	_minaret(layer, x0 + bw * 0.86, bw * 0.06, bh * 1.25, base_y)


func _spire(layer: Layer, x0: float, bw: float, bh: float, base_y: float) -> void:
	var tower_top := base_y - bh * 0.5
	draw_rect(Rect2(x0, tower_top, bw, bh * 0.5 + 2.0), layer.col)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - bw * 0.05, tower_top), Vector2(x0 + bw * 1.05, tower_top), Vector2(x0 + bw * 0.5, base_y - bh)]), layer.col.lerp(layer.col_hi, 0.45))
	draw_line(Vector2(x0 + bw * 0.5, base_y - bh), Vector2(x0 + bw * 0.5, base_y - bh * 1.1), layer.col_dark, 1.6)


func _tower(layer: Layer, x0: float, bw: float, bh: float, base_y: float, conical: bool) -> void:
	var cap := bh * (0.3 if conical else 0.22)
	var shaft_top := base_y - bh + cap
	draw_rect(Rect2(x0, shaft_top, bw, base_y - shaft_top + 2.0), layer.col)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - bw * 0.1, shaft_top), Vector2(x0 + bw * 1.1, shaft_top), Vector2(x0 + bw * 0.5, shaft_top - cap)]), layer.col.lerp(layer.col_hi, 0.5))
	var cc := Vector2(x0 + bw * 0.5, shaft_top + (base_y - shaft_top) * 0.2)
	if conical:
		draw_rect(Rect2(x0 - bw * 0.08, shaft_top + 2, bw * 1.16, 3), layer.col_hi)
	else:
		draw_circle(cc, bw * 0.24, Color(_pal.lamp, 0.75) if layer.win_alpha > 0.5 else layer.col_hi)


func _dome(layer: Layer, x0: float, bw: float, bh: float, base_y: float) -> void:
	var body := base_y - bh * 0.45
	draw_rect(Rect2(x0, body, bw, base_y - body + 2.0), layer.col)
	var c := Vector2(x0 + bw * 0.5, body - bh * 0.12)
	draw_rect(Rect2(c.x - bw * 0.22, c.y, bw * 0.44, bh * 0.12 + 1), layer.col)
	draw_circle(c, bw * 0.22, layer.col.lerp(layer.col_hi, 0.6))
	draw_line(c + Vector2(0, -bw * 0.22), c + Vector2(0, -bw * 0.36), layer.col_hi, 2.0)


func _windows(layer: Layer, b: Building, x0: float, bw: float, bh: float, base_y: float) -> void:
	if layer.win_alpha < 0.3 or b.kind in ["minaret", "spire"]:
		return
	var ww := clampf(bw * 0.03 + 1.4, 1.4, 4.5)
	var top := base_y - bh * (0.6 if b.kind in ["house", "mosque", "dome"] else 0.85)
	for i in b.windows.size():
		var wpos := b.windows[i]
		var p := Vector2(x0 + wpos.x * bw, top + wpos.y * (base_y - top) * 0.9)
		var flick := 0.8 + 0.2 * sin(_t * 0.6 + wpos.x * 53.0 + wpos.y * 17.0)
		draw_rect(Rect2(p.x - ww * 0.5, p.y, ww, ww * 1.4), Color(_pal.lamp, layer.win_alpha * flick * 0.85))


func _draw_low_haze(w: float, h: float, horizon: float) -> void:
	# The street-level haze that the rooftops' bases dissolve into.
	var deep: Color = _pal.street
	var top := horizon + h * 0.1
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(deep, 0.0), Color(deep, 0.0), Color(deep, 0.97), Color(deep, 0.97)]))
	var glow: Color = _pal.lamp
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.84), Vector2(w, h * 0.84), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(glow, 0.0), Color(glow, 0.0), Color(glow, 0.05), Color(glow, 0.05)]))
