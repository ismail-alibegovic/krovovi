class_name Backdrop
extends Control
## Living dusk backdrop: gradient sky, low amber sun, layered hills and four
## parallaxed layers of an old town skyline with domes, minarets, spires and
## gabled roofs. Everything is procedural and deterministic; the layers only
## shift slightly with the camera pan so gameplay stays the focus.

const HORIZON := 0.58
## In-run city decor: line (fraction of the screen height) where the distant
## city meets the street haze. Raised well above the play field (the current
## and next roof never come above ~0.47) so the far skyline reads as distance
## instead of standing between the nearby houses. The street floor dissolves
## into haze across [DECOR_HORIZON - 0.035, DECOR_HORIZON + 0.035].
const DECOR_HORIZON := 0.335
const DECOR_BAND := 0.035
const SKY_FADE_SHADER := preload("res://scripts/gameplay/sky_fade.gdshader")

class Building:
	var x := 0.0
	var w := 0.0
	var h := 0.0
	var kind := 0
	var windows: Array[Vector2] = []
	var lit: Array[bool] = []

class Layer:
	var parallax := 0.05
	var base_dy := 0.0
	var col := Color()
	var col_dark := Color()
	var col_hi := Color()
	var win_col := Color()
	var win_alpha := 0.5
	var buildings: Array[Building] = []

class Cloud:
	var x := 0.0
	var y := 0.0
	var len := 0.0
	var thick := 0.0
	var speed := 0.0
	var col := Color()
	var alpha := 0.15

var _layers: Array[Layer] = []
var _clouds: Array[Cloud] = []
var _stars: Array[Vector3] = []
var _birds: Array[Dictionary] = []
var _t: float = 0.0
var _pan := Vector2.ZERO
var _pan_target := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


var _city_id := "sarajevo"
var _sky_fade := false
var _sky_fade_material: ShaderMaterial
## Journey level light (null = the shared dusk). Only the sky, the sun or
## moon, stars, clouds and birds change; the layout stays the same.
var _atm: JourneyAtmosphere


func set_city(id: String) -> void:
	if _city_id == id or not CollectionCatalog.CITIES.has(id):
		return
	_city_id = id
	queue_redraw()


func set_atmosphere(atm: JourneyAtmosphere) -> void:
	if _atm == atm:
		return
	_atm = atm
	queue_redraw()


func atmosphere() -> JourneyAtmosphere:
	return _atm


## Sarajevo Classic/Endless decor only: dissolve the backdrop's lower matte painting
## into the full-bleed ground plane drawn behind it. Other cities, the menu
## and collection previews keep the original backdrop untouched.
func set_sky_fade(enabled: bool) -> void:
	if _sky_fade == enabled:
		return
	_sky_fade = enabled
	if enabled:
		if _sky_fade_material == null:
			_sky_fade_material = ShaderMaterial.new()
			_sky_fade_material.shader = SKY_FADE_SHADER
			# Only below the solid street floor, which covers it anyway.
			_sky_fade_material.set_shader_parameter("fade_start", DECOR_HORIZON + DECOR_BAND * 2.5)
			_sky_fade_material.set_shader_parameter("fade_end", DECOR_HORIZON + DECOR_BAND * 5.0)
		material = _sky_fade_material
	else:
		material = null
	queue_redraw()


func is_sky_fade_enabled() -> bool:
	return _sky_fade

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 20260417
	_build_sky_decor()
	_build_layers()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var reduced := UiTokens.reduced_motion()
	if not reduced:
		_t += delta
	var prev_pan := _pan
	_pan = _pan_target if reduced else _pan.lerp(_pan_target, clampf(delta * 2.6, 0.0, 1.0))
	if not reduced or prev_pan.distance_to(_pan) > 0.0005:
		queue_redraw()


## Camera pan in [-1, 1]; shifts parallax layers by a few percent of the screen.
func set_pan(p: Vector2) -> void:
	_pan_target = Vector2(clampf(p.x, -1.0, 1.0), clampf(p.y, -1.0, 1.0))


func _build_sky_decor() -> void:
	# Stars are [x, y, size] in normalised sky space; the last entry stores the
	# shared twinkle speed in .y.
	for i in 64:
		var size := _rng.randf_range(1.0, 2.3)
		if i % 9 == 0:
			size *= 1.6
		_stars.append(Vector3(_rng.randf(), pow(_rng.randf(), 1.3) * 0.8, size))
	_stars.append(Vector3(-1, _rng.randf_range(0.7, 1.6), 0))
	# Clouds: [x, y, length, thickness, speed, color, alpha]
	var cols := [
		Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.3),
		Pal.mix(Pal.DUSK_ROSE, Pal.LAVENDER, 0.35),
		Pal.mix(Pal.DUSK_ROSE, Pal.AMBER, 0.4),
		Pal.mix(Pal.LAVENDER, Pal.MIDNIGHT, 0.2),
		Pal.mix(Pal.DUSK_ROSE, Pal.AMBER, 0.25),
		Pal.mix(Pal.LAVENDER, Pal.MIDNIGHT, 0.35),
	]
	var ys := [0.34, 0.43, 0.505, 0.27, 0.535, 0.39]
	var lens := [0.42, 0.3, 0.5, 0.26, 0.36, 0.22]
	for i in 6:
		var c := Cloud.new()
		c.x = _rng.randf_range(-0.2, 1.1)
		c.y = ys[i] + _rng.randf_range(-0.02, 0.02)
		c.len = lens[i] * _rng.randf_range(0.85, 1.2)
		c.thick = _rng.randf_range(0.009, 0.02)
		c.speed = _rng.randf_range(0.0035, 0.008) * (1.0 if i % 2 == 0 else 0.7)
		c.col = cols[i]
		c.alpha = _rng.randf_range(0.10, 0.2) if i != 2 else 0.28
		_clouds.append(c)
	for i in 4:
		_birds.append({
			"x": _rng.randf_range(0.1, 0.9),
			"y": _rng.randf_range(0.26, 0.42),
			"speed": _rng.randf_range(0.012, 0.022) * (1.0 if i % 2 == 0 else -0.8),
			"scale": _rng.randf_range(0.8, 1.3),
			"flap": _rng.randf_range(2.6, 3.8),
			"phase": _rng.randf() * TAU,
		})


func _new_layer(parallax: float, base_dy: float, col: Color, col_dark: Color, col_hi: Color, win_col: Color, win_alpha: float) -> Layer:
	var layer := Layer.new()
	layer.parallax = parallax
	layer.base_dy = base_dy
	layer.col = col
	layer.col_dark = col_dark
	layer.col_hi = col_hi
	layer.win_col = win_col
	layer.win_alpha = win_alpha
	_layers.append(layer)
	return layer


func _build_layers() -> void:
	# Layer 0: far, hazy skyline with a first minaret.
	var far := _new_layer(0.03, 0.012,
		Pal.mix(Pal.LAVENDER, Pal.DUSK_ROSE, 0.52),
		Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35),
		Pal.mix(Pal.LAVENDER, Pal.CREAM, 0.22),
		Pal.mix(Pal.AMBER, Pal.CREAM, 0.3), 0.35)
	_fill_layer(far, 17, 0.035, 0.07, 0.075, 0.13, [0, 0, 1, 0, 0, 2, 1, 0, 0, 4, 1, 0], 3)
	# Layer 1: the old town core.
	var midfar := _new_layer(0.06, 0.05,
		Pal.mix(Pal.TWILIGHT, Pal.LAVENDER, 0.32),
		Pal.mix(Pal.TWILIGHT, Pal.MIDNIGHT, 0.35),
		Pal.mix(Pal.LAVENDER, Pal.DUSK_ROSE, 0.25),
		Pal.mix(Pal.AMBER, Pal.DUSK_ROSE, 0.2), 0.55)
	_fill_layer(midfar, 15, 0.055, 0.095, 0.07, 0.145, [1, 0, 2, 1, 0, 3, 0, 1, 2, 0, 1, 4], 11)
	# Layer 2: closer dark roofs.
	var mid := _new_layer(0.11, 0.105,
		Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.45),
		Pal.mix(Pal.MIDNIGHT, Pal.DEEP_NAVY, 0.45),
		Pal.mix(Pal.TWILIGHT, Pal.LAVENDER, 0.36),
		Pal.mix(Pal.AMBER, Pal.CREAM, 0.15), 0.78)
	_fill_layer(mid, 13, 0.075, 0.115, 0.065, 0.15, [1, 0, 1, 3, 0, 1, 5, 0, 1, 2, 1, 0], 23)
	# Layer 3: nearest silhouettes framing the play field.
	var near := _new_layer(0.19, 0.185,
		Pal.mix(Pal.MIDNIGHT, Pal.DEEP_NAVY, 0.42),
		Pal.mix(Pal.DEEP_NAVY, Pal.CHARCOAL, 0.25),
		Pal.mix(Pal.TWILIGHT, Pal.MIDNIGHT, 0.15),
		Pal.mix(Pal.AMBER, Pal.CREAM, 0.2), 0.85)
	_fill_layer(near, 11, 0.095, 0.12, 0.065, 0.14, [1, 0, 1, 5, 0, 1, 0, 1], 37)


func _pick_kind(kinds: Array, index: int) -> int:
	return kinds[index % kinds.size()]


func _fill_layer(layer: Layer, count: int, h_min: float, h_max: float, w_min: float, w_max: float, kinds: Array, seed_base: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + seed_base * 131
	var x := -0.52
	for i in count:
		var b := Building.new()
		b.w = rng.randf_range(w_min, w_max)
		b.h = rng.randf_range(h_min, h_max)
		b.kind = _pick_kind(kinds, i + seed_base)
		if b.kind == 1:
			b.h *= 0.82
			b.w *= 1.08
		elif b.kind == 3:
			b.w *= 0.42
			b.h *= 1.42
		elif b.kind == 2:
			b.w *= 1.25
			b.h *= 0.86
		elif b.kind == 4:
			b.w *= 0.62
			b.h *= 1.22
		elif b.kind == 5:
			b.w *= 0.85
			b.h *= 1.18
		b.x = x
		# Lit windows on a loose grid.
		var rows := int(maxf(2.0, b.h / 0.028))
		var cols := int(maxf(2.0, b.w / 0.022))
		for r in rows:
			for c in cols:
				if rng.randf() > 0.3:
					continue
				var wx := b.w * (float(c) + 0.32) / float(cols)
				var wy := -b.h * (float(r) + 0.3) / float(rows) * 0.92
				if b.kind == 1 and -wy > b.h * 0.68:
					continue
				if b.kind == 2 and c > cols - 2:
					continue
				b.windows.append(Vector2(wx, wy))
				b.lit.append(true)
		layer.buildings.append(b)
		x += b.w * rng.randf_range(0.86, 1.06)
		if x > 1.62:
			break


# ---------------------------------------------------------------------------
# Draw
# ---------------------------------------------------------------------------
func _draw() -> void:
	var s := size
	if s.x < 8.0 or s.y < 8.0:
		s = get_viewport_rect().size
	var w := s.x
	var h := s.y
	var horizon := h * (DECOR_HORIZON if _sky_fade else HORIZON)
	# Clouds and birds keep their place relative to the horizon.
	var sky_k := (DECOR_HORIZON / HORIZON) if _sky_fade else 1.0

	_draw_sky(w, h, horizon)
	_draw_stars(w, horizon)
	_draw_sun_and_glow(w, h, horizon)
	_draw_clouds(w, h, sky_k)
	_draw_birds(w, h, sky_k)
	if _sky_fade:
		# In-run city decor: the city's own horizon node (Blender skyline or
		# the Sarajevo valley) is the whole distant city; generic hills and
		# block layers would stand between it and the street haze.
		_draw_ground_haze(w, h, horizon)
		return
	_draw_hills(w, horizon)
	_draw_ground_haze(w, h, horizon)
	for i in _layers.size():
		_draw_layer(_layers[i], i, w, h, horizon)
		if i == 1:
			_draw_city_landmark(w, horizon)
	_draw_low_haze(w, h, horizon)


func _sky_gradient() -> Array:
	if _atm != null:
		return [
			[0.0, _atm.sky_top],
			[0.38, _atm.sky_top.lerp(_atm.sky_mid, 0.55)],
			[0.72, _atm.sky_mid],
			[0.9, _atm.sky_mid.lerp(_atm.sky_horizon, 0.55)],
			[1.0, _atm.sky_horizon],
		]
	var stops := [
		[0.0, Pal.mix(Pal.DEEP_NAVY, Pal.MIDNIGHT, 0.1)],
		[0.2, Pal.mix(Pal.MIDNIGHT, Pal.DEEP_NAVY, 0.25)],
		[0.44, Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.55)],
		[0.7, Pal.mix(Pal.TWILIGHT, Pal.MIDNIGHT, 0.25)],
		[0.86, Pal.mix(Pal.TWILIGHT, Pal.LAVENDER, 0.36)],
		[0.95, Pal.mix(Pal.TWILIGHT, Pal.DUSK_ROSE, 0.55)],
		[1.0, Pal.mix(Pal.DUSK_ROSE, Pal.AMBER, 0.42)],
	]

	if _city_id != "sarajevo":
		var tone: Color = CollectionCatalog.CITIES[_city_id]["sky"]
		for i in range(3, stops.size()):
			stops[i][1] = (stops[i][1] as Color).lerp(tone, 0.22)
	return stops


func _draw_city_landmark(w: float, horizon: float) -> void:
	var x := w * 0.72 - _pan.x * 48.0
	var ground := horizon + 18.0
	var unit := clampf(w / 720.0, 0.62, 1.55)
	var ink := Pal.mix(Pal.TWILIGHT, Pal.MIDNIGHT, 0.42)
	var eave := ink.lightened(0.14)
	var light := Pal.with_alpha(Pal.AMBER, 0.61)
	match _city_id:
		"sarajevo":
			# Sebilj-inspired: octagonal wooden kiosk, projecting cap and finial.
			# Nearby hills and low pitched houses remain the original skyline.
			x = w * 0.24 - _pan.x * 33.0
			_city_shape(Vector2(x, ground), unit, ink, [-24, 1, -20, -38, -31, -47, -18, -53, -10, -66, 0, -72, 10, -66, 18, -53, 31, -47, 20, -38, 24, 1])
			draw_line(Vector2(x - 27 * unit, ground - 47 * unit), Vector2(x + 27 * unit, ground - 47 * unit), eave, 1.6, true)
			draw_line(Vector2(x, ground - 72 * unit), Vector2(x, ground - 81 * unit), ink, 2.0, true)
			for k in [-10, 0, 10]:
				draw_line(Vector2(x + k * unit, ground - 34 * unit), Vector2(x + k * unit, ground - 13 * unit), light, 1.25, true)
		"istanbul":
			# Dusk on the Bosphorus: layered domes, four capped minaret shafts.
			for k in [-78, -50, 50, 78]:
				var mx: float = x + float(k) * unit
				_city_shape(Vector2(mx, ground), unit, ink, [-5, 3, -4, -62, -7, -66, -4, -70, -3, -100, 0, -113, 3, -100, 4, -70, 7, -66, 4, -62, 5, 3])
			for shelf in [[-40, -30, 25], [40, -30, 25], [0, -54, 39]]:
				var origin := Vector2(x + shelf[0] * unit, ground + shelf[1] * unit)
				var radius: float = shelf[2] * unit
				draw_circle(origin, radius, ink, true, -1.0, true)
				draw_rect(Rect2(origin - Vector2(radius, 0), Vector2(radius * 2, (ground - origin.y) + 3)), ink)
				draw_arc(origin, radius - 2, PI + 0.24, TAU - 0.24, 20, eave, 1.2, true)
			for k in range(-3, 4):
				draw_circle(Vector2(x + k * 18 * unit, ground - 18 * unit), 2.0 * unit, light)
		"paris":
			# Iron silhouette over the slate/cream roof palette.
			_city_shape(Vector2(x, ground), unit, ink, [-46, 2, -28, -24, -19, -54, -12, -84, -7, -123, -2, -144, 2, -144, 7, -123, 12, -84, 19, -54, 28, -24, 46, 2, 23, 2, 16, -18, 7, -27, -7, -27, -16, -18, -23, 2])
			for row in [[-37, 22], [-65, 15], [-96, 9]]:
				draw_line(Vector2(x - row[1] * unit, ground + row[0] * unit), Vector2(x + row[1] * unit, ground + row[0] * unit), eave, 2.2, true)
			draw_line(Vector2(x, ground - 144 * unit), Vector2(x, ground - 157 * unit), ink, 1.6, true)


func _city_shape(origin: Vector2, unit: float, ink: Color, coords: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(origin + Vector2(coords[i], coords[i + 1]) * unit)
	draw_colored_polygon(points, ink)


func _sample_stops(stops: Array, t: float) -> Color:
	for i in stops.size() - 1:
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		if t <= float(b[0]):
			var span := float(b[0]) - float(a[0])
			var k := clampf((t - float(a[0])) / span, 0.0, 1.0) if span > 0.0001 else 0.0
			return (a[1] as Color).lerp(b[1] as Color, k)
	return stops[stops.size() - 1][1]


func _draw_sky(w: float, h: float, horizon: float) -> void:
	var stops := _sky_gradient()
	var steps := 22
	var bottom := horizon + h * 0.08
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var c0 := _sample_stops(stops, t0)
		var c1 := _sample_stops(stops, t1)
		var y0 := t0 * bottom
		var y1 := t1 * bottom + 1.0
		draw_polygon(
			PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
			PackedColorArray([c0, c0, c1, c1]))
	if _sky_fade:
		# In-run decor the street floor fades in below the horizon, so the warm
		# horizon colour continues to the bottom edge behind it.
		var last := _sample_stops(stops, 1.0)
		draw_rect(Rect2(0, bottom, w, h - bottom + 1.0), last)


func _draw_stars(w: float, horizon: float) -> void:
	var twinkle := _stars[_stars.size() - 1].y if _stars.size() > 0 else 1.0
	for i in _stars.size() - 1:
		var st := _stars[i]
		var fade_y := clampf(1.0 - st.y / 0.8, 0.0, 1.0)
		var pulse := 0.55 + 0.45 * sin(_t * (0.7 + twinkle * 0.5) + float(i) * 2.31)
		var alpha := fade_y * pulse * 0.8 * (_atm.stars if _atm != null else 1.0)
		if alpha <= 0.02:
			continue
		var col := Pal.with_alpha(Pal.mix(Pal.CREAM, Pal.AMBER, 0.3 if i % 5 == 0 else 0.0), alpha)
		draw_circle(Vector2(st.x * w, st.y * horizon), st.z, col)
		if i % 11 == 0:
			draw_circle(Vector2(st.x * w, st.y * horizon), st.z * 2.6, Pal.with_alpha(col, alpha * 0.22))


func _draw_radial_glow(center: Vector2, radius: float, inner_col: Color, outer_col: Color, clip_y: float = 1e9, segs: int = 44) -> void:
	UiTokens.draw_radial_fan(self, center, radius, inner_col, outer_col, clip_y, segs)


func _draw_sun_disc(center: Vector2, r: float, rim_col: Color, core_col: Color, clip_y: float) -> void:
	if center.y - r > clip_y:
		return
	UiTokens.draw_radial_fan(self, center, r, core_col, rim_col, clip_y, 48)


func _draw_sun_and_glow(w: float, h: float, horizon: float) -> void:
	if _atm != null:
		_draw_celestial(w, h, horizon)
		return
	var sun := Vector2(w * 0.67, horizon - h * 0.042)
	var clip_y := horizon + 4.0
	# Smooth horizon atmospheric wash (zero concentric banding).
	_draw_radial_glow(Vector2(sun.x, horizon), w * 0.88, Pal.with_alpha(Pal.AMBER, 0.16), Pal.with_alpha(Pal.DUSK_ROSE, 0.0), clip_y + h * 0.08)
	_draw_radial_glow(sun, h * 0.34, Pal.with_alpha(Pal.AMBER, 0.24), Pal.with_alpha(Pal.DUSK_ROSE, 0.0), clip_y + 18.0)
	_draw_radial_glow(sun, h * 0.16, Pal.with_alpha(Pal.CREAM, 0.28), Pal.with_alpha(Pal.AMBER, 0.0), clip_y + 6.0)
	var r := h * 0.080
	_draw_sun_disc(sun, r, Pal.AMBER.lerp(Pal.DUSK_ROSE, 0.15), Pal.CREAM.lerp(Pal.AMBER, 0.18), clip_y)
	# Subtle dusk cloud wisps crossing the lower disc.
	var y1 := sun.y + r * 0.20
	if y1 < clip_y:
		draw_rect(Rect2(sun.x - r * 1.4, y1, r * 2.8, minf(r * 0.08, clip_y - y1)), Pal.with_alpha(Pal.DUSK_ROSE, 0.26))
	var y2 := sun.y + r * 0.44
	if y2 < clip_y:
		draw_rect(Rect2(sun.x - r * 1.1, y2, r * 2.2, minf(r * 0.06, clip_y - y2)), Pal.with_alpha(Pal.DUSK_ROSE, 0.20))


## Journey sun or moon: position, size and colour come from the level.
func _draw_celestial(w: float, h: float, horizon: float) -> void:
	var a := _atm
	var c := Vector2(w * a.celestial_x - _pan.x * w * 0.01, horizon - h * a.celestial_height)
	var r := h * 0.080 * a.celestial_scale
	var col := a.celestial_color
	var clip_y := horizon + 4.0
	if a.celestial == JourneyAtmosphere.Celestial.MOON:
		r *= 0.42
		_draw_radial_glow(c, r * 6.5, Pal.with_alpha(col, 0.14), Pal.with_alpha(col, 0.0), clip_y)
		_draw_radial_glow(c, r * 2.4, Pal.with_alpha(col, 0.22), Pal.with_alpha(col, 0.0), clip_y)
		draw_colored_polygon(_crescent(c, r, c + Vector2(r * 0.42, -r * 0.2), r * 0.86), col)
		return
	var low := clampf(1.0 - a.celestial_height / 0.2, 0.0, 1.0)
	_draw_radial_glow(Vector2(c.x, horizon), w * 0.85, Pal.with_alpha(col, 0.13 + 0.08 * low), Pal.with_alpha(a.sky_horizon, 0.0), clip_y + h * 0.06)
	_draw_radial_glow(c, h * 0.34 * a.celestial_scale, Pal.with_alpha(col, 0.22), Pal.with_alpha(a.sky_horizon, 0.0), clip_y + 14.0)
	_draw_radial_glow(c, h * 0.15 * a.celestial_scale, Pal.with_alpha(Pal.CREAM, 0.24), Pal.with_alpha(col, 0.0), clip_y + 4.0)
	if c.y - r > horizon:
		return
	_draw_sun_disc(c, r, col, col.lerp(Pal.CREAM, 0.72), clip_y)
	var wy := c.y + r * 0.18
	if wy < clip_y:
		draw_rect(Rect2(c.x - r * 1.4, wy, r * 2.8, minf(r * 0.08, clip_y - wy)), Pal.with_alpha(a.sky_horizon, 0.24))


## Outline of a crescent: the part of the disc (c, r) outside the disc
## (cut, cut_r). The cut always overlaps the rim, so both arcs are single runs.
func _crescent(c: Vector2, r: float, cut: Vector2, cut_r: float) -> PackedVector2Array:
	var n := 96
	var outer: Array[bool] = []
	for i in n:
		var p := c + Vector2.from_angle(TAU * float(i) / float(n)) * r
		outer.append(p.distance_to(cut) > cut_r)
	var start := 0
	for i in n:
		if outer[i] and not outer[(i - 1 + n) % n]:
			start = i
			break
	var pts := PackedVector2Array()
	for k in n:
		var i := (start + k) % n
		if not outer[i]:
			break
		pts.append(c + Vector2.from_angle(TAU * float(i) / float(n)) * r)
	# Back along the inside of the cut, between the two rim crossings.
	var a0 := (pts[pts.size() - 1] - cut).angle()
	var a1 := (pts[0] - cut).angle()
	var sweep := wrapf(a1 - a0, -TAU, 0.0)
	var toward := (c - cut).angle()
	if absf(angle_difference(a0 + sweep * 0.5, toward)) > absf(angle_difference(a0 + (sweep + TAU) * 0.5, toward)):
		sweep += TAU
	for k in range(1, 48):
		pts.append(cut + Vector2.from_angle(a0 + sweep * float(k) / 48.0) * cut_r)
	return pts


func _draw_clouds(w: float, h: float, sky_k: float = 1.0) -> void:
	var amount := _atm.clouds if _atm != null else 1.0
	if amount <= 0.01:
		return
	for c in _clouds:
		var x := fposmod(c.x + _t * c.speed, 1.5) - 0.25
		var cx := (x + _pan.x * 0.025) * w
		var cy := c.y * sky_k * h + _pan.y * h * 0.012
		var half := c.len * w * 0.5
		var tint := c.col
		if _atm != null:
			tint = tint.lerp(_atm.cloud_tint, _atm.cloud_tint.a)
		# Three stacked soft streaks make an elongated dusk cloud.
		for i in 3:
			var off := float(i - 1)
			var l := half * (1.0 - 0.22 * absf(off))
			var y := cy + off * c.thick * h * 0.55
			var t := c.thick * h * (1.0 - 0.26 * absf(off))
			var col := tint.lerp(Pal.AMBER, 0.5 if (off > 0.0 and c.alpha > 0.2) else 0.0)
			draw_colored_polygon(_pill(Vector2(cx + off * half * 0.12, y), l, t), Pal.with_alpha(col, minf(c.alpha * amount, 0.5) * (1.0 - 0.18 * absf(off))))


func _pill(center: Vector2, half_len: float, half_thick: float, segments: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments + 1:
		var a := -PI * 0.5 + PI * float(i) / float(segments)
		pts.append(center + Vector2(half_len + cos(a) * half_thick * 2.4, sin(a) * half_thick))
	for i in segments + 1:
		var a := PI * 0.5 + PI * float(i) / float(segments)
		pts.append(center + Vector2(-half_len + cos(a) * half_thick * 2.4, sin(a) * half_thick))
	return pts


func _draw_birds(w: float, h: float, sky_k: float = 1.0) -> void:
	var count := mini(_atm.birds, _birds.size()) if _atm != null else _birds.size()
	for i in count:
		var b: Dictionary = _birds[i]
		var x := fposmod(float(b["x"]) + _t * float(b["speed"]), 1.2) - 0.1
		var px := (x + _pan.x * 0.03) * w
		var py := (float(b["y"]) * sky_k + sin(_t * 0.35 + float(b["phase"])) * 0.012) * h
		var flap := sin(_t * float(b["flap"]) + float(b["phase"]))
		var sc: float = float(b["scale"]) * 9.0
		var col := Pal.with_alpha(Pal.CHARCOAL, 0.62)
		if float(b["speed"]) > 0.0:
			_bird(px, py, sc, flap, 1.0, col)
		else:
			_bird(px, py, sc, flap, -1.0, col)


func _bird(px: float, py: float, sc: float, flap: float, dir: float, col: Color) -> void:
	var lift := sc * (0.42 + 0.5 * flap)
	draw_polyline(PackedVector2Array([
		Vector2(px - sc * dir, py - lift),
		Vector2(px - sc * 0.42 * dir, py - sc * 0.12),
		Vector2(px, py + sc * 0.14),
		Vector2(px + sc * 0.42 * dir, py - sc * 0.12),
		Vector2(px + sc * dir, py - lift),
	]), col, 2.2, true)


func _draw_hills(w: float, horizon: float) -> void:
	# Two soft ridges: the valley hills around the old town.
	var back := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.42)
	var front := Pal.mix(Pal.TWILIGHT, Pal.MIDNIGHT, 0.3)
	var off := _pan.x * w * 0.015
	for layer in 2:
		var pts := PackedVector2Array()
		var bottom_y := horizon + 10.0
		var amp := (0.075 if layer == 0 else 0.05) * horizon
		var base_y := horizon - (0.02 if layer == 0 else 0.0)
		var col := back if layer == 0 else front
		var steps := 36
		for i in steps + 1:
			var t := float(i) / float(steps)
			var x := lerpf(-40.0, w + 40.0, t)
			var n := sin(t * 5.1 + 0.8 + float(layer) * 2.1) * 0.45 + sin(t * 11.3 + float(layer) * 1.7) * 0.22 + sin(t * 2.3 + 0.4) * 0.33
			var y := base_y - amp * (0.55 + 0.45 * n) - (off * (0.4 + 0.3 * float(layer)))
			pts.append(Vector2(x, y))
		pts.append(Vector2(w + 40.0, bottom_y))
		pts.append(Vector2(-40.0, bottom_y))
		draw_colored_polygon(pts, Pal.with_alpha(col, 0.9 if layer == 0 else 1.0))


func _draw_ground_haze(w: float, h: float, horizon: float) -> void:
	var c := Pal.mix(Pal.DUSK_ROSE, Pal.AMBER, 0.32) if _atm == null else _atm.sky_horizon
	draw_polygon(
		PackedVector2Array([Vector2(0, horizon - h * 0.035), Vector2(w, horizon - h * 0.035), Vector2(w, horizon + h * 0.07), Vector2(0, horizon + h * 0.07)]),
		PackedColorArray([Pal.with_alpha(c, 0.0), Pal.with_alpha(c, 0.0), Pal.with_alpha(c, 0.24), Pal.with_alpha(c, 0.24)]))


func _draw_layer(layer: Layer, index: int, w: float, h: float, horizon: float) -> void:
	var span := 0.07 * float(index + 1)
	var dx := -_pan.x * w * span * 0.55
	var dy := -_pan.y * h * 0.03 * float(index + 1)
	var base_y := horizon + layer.base_dy * h + dy
	var fill_bot := h + 24.0
	for b in layer.buildings:
		var x0 := b.x * w + dx
		var bw := b.w * w
		var bh := b.h * h
		var top := base_y - bh
		var ext_bh := maxf(bh, fill_bot - top)
		# Skip fully off-screen buildings.
		if x0 + bw < -30.0 or x0 > w + 30.0:
			continue
		match b.kind:
			0:
				_draw_block(layer, x0, top, bw, bh, ext_bh, 0.0)
			1:
				_draw_house(layer, x0, top, bw, bh, ext_bh, index)
			2:
				_draw_mosque(layer, x0, top, bw, bh, base_y, fill_bot, index)
			3:
				_draw_spire(layer, x0, top, bw, bh, base_y, fill_bot, index)
			4:
				_draw_clock_tower(layer, x0, top, bw, bh, base_y, fill_bot, index)
			5:
				_draw_block(layer, x0, top, bw, bh, ext_bh, 0.7)
				# Rooftop antenna and stepped crown.
				var ax := x0 + bw * 0.5
				draw_rect(Rect2(x0 + bw * 0.18, top - bh * 0.08, bw * 0.64, bh * 0.09), layer.col_dark)
				draw_line(Vector2(ax, top - bh * 0.08), Vector2(ax, top - bh * 0.36), layer.col, 2.0)
				if index >= 1:
					draw_circle(Vector2(ax, top - bh * 0.36), 2.4, Pal.with_alpha(Pal.TERRACOTTA, 0.9))
		_draw_windows(layer, b, x0, top, bw, bh)


func _draw_block(layer: Layer, x0: float, top: float, bw: float, bh: float, ext_bh: float, lip: float) -> void:
	# Body extends down into the twilight street depth with no abrupt cutoff.
	draw_rect(Rect2(x0, top, bw, ext_bh + 1.0), layer.col)
	if bw > 20.0:
		draw_rect(Rect2(x0 + bw * 0.72, top, bw * 0.28, ext_bh + 1.0), Pal.with_alpha(layer.col_dark, 0.55))
		draw_rect(Rect2(x0, top, bw * 0.16, ext_bh + 1.0), Pal.with_alpha(layer.col_hi, 0.35))
	# Roof lip.
	var lip_h := maxf(2.5, bh * 0.035 + lip * 4.0)
	draw_rect(Rect2(x0 - bw * 0.03, top - lip_h, bw * 1.06, lip_h), layer.col_hi if layer.win_alpha > 0.5 else layer.col)
	draw_rect(Rect2(x0 - bw * 0.03, top - lip_h * 0.3, bw * 1.06, lip_h * 0.3), layer.col_dark)
	if lip > 0.3:
		# A small rooftop water tank silhouette.
		draw_rect(Rect2(x0 + bw * 0.22, top - lip_h - bh * 0.11, bw * 0.16, bh * 0.11), layer.col_dark)


func _draw_house(layer: Layer, x0: float, top: float, bw: float, bh: float, ext_bh: float, index: int) -> void:
	var roof_h := bh * 0.38
	var eave_y := top
	# Walls extending cleanly to the bottom of the scene.
	draw_rect(Rect2(x0, eave_y, bw, ext_bh + 1.0), layer.col)
	draw_rect(Rect2(x0 + bw * 0.72, eave_y, bw * 0.28, ext_bh + 1.0), Pal.with_alpha(layer.col_dark, 0.5))
	# Chimney behind the ridge.
	var chx := x0 + bw * (0.28 if index % 2 == 0 else 0.62)
	draw_rect(Rect2(chx, eave_y - roof_h * 0.92, bw * 0.06, roof_h * 0.72), layer.col_dark)
	# Hip roof: trapezoid with a ridge, slightly overhanging the walls.
	var over := bw * 0.05
	var ridge_l := x0 + bw * 0.22
	var ridge_r := x0 + bw * 0.78
	var apex_y := eave_y - roof_h
	var roof_col := Pal.mix(layer.col, layer.col_hi, 0.58)
	var shade_col := Pal.mix(layer.col, layer.col_dark, 0.5)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0 - over, eave_y + 1.0), Vector2(x0 + bw + over, eave_y + 1.0),
		Vector2(ridge_r, apex_y), Vector2(ridge_l, apex_y)]), roof_col)
	# Shaded right slope.
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0 + bw * 0.5, eave_y + 1.0), Vector2(x0 + bw + over, eave_y + 1.0),
		Vector2(ridge_r, apex_y)]), Pal.with_alpha(shade_col, 0.55))
	# Warm rim along the left slope.
	draw_polyline(PackedVector2Array([Vector2(x0 - over, eave_y), Vector2(ridge_l, apex_y), Vector2(ridge_r, apex_y)]),
		Pal.with_alpha(layer.col_hi, 0.55 if layer.win_alpha > 0.6 else 0.3), 1.6, true)


func _draw_mosque(layer: Layer, x0: float, top: float, bw: float, bh: float, base_y: float, fill_bot: float, index: int) -> void:
	var minaret_w := bw * 0.145
	var body_w := bw - minaret_w * 1.1
	var dome_r := body_w * 0.34
	var body_top := base_y - bh
	var body_ext := maxf(bh, fill_bot - body_top)
	# Prayer hall body.
	draw_rect(Rect2(x0, body_top, body_w, body_ext + 1.0), layer.col)
	draw_rect(Rect2(x0 + body_w * 0.74, body_top, body_w * 0.26, body_ext + 1.0), Pal.with_alpha(layer.col_dark, 0.45))
	# Drum and dome.
	var cx := x0 + body_w * 0.5
	var drum_h := bh * 0.08
	draw_rect(Rect2(cx - dome_r * 0.94, body_top - drum_h, dome_r * 1.88, drum_h + 1.0), layer.col)
	var dome_col := Pal.mix(layer.col, layer.col_hi, 0.55)
	var pts := PackedVector2Array()
	var seg := 16
	for i in seg + 1:
		var a := PI + PI * float(i) / float(seg)
		pts.append(Vector2(cx + cos(a) * dome_r, body_top - drum_h + sin(a) * dome_r * 0.95))
	draw_colored_polygon(pts, dome_col)
	# Soft highlight on the sun side of the dome.
	var hl := PackedVector2Array()
	for i in 7:
		var a := PI + PI * 0.5 * float(i) / 6.0 + 0.1
		hl.append(Vector2(cx + cos(a) * dome_r * 0.92, body_top - drum_h + sin(a) * dome_r * 0.88))
	hl.append(Vector2(cx - dome_r * 0.25, body_top - drum_h - dome_r * 0.25))
	draw_colored_polygon(hl, Pal.with_alpha(layer.col_hi, 0.42))
	# Finial.
	var finial_top := body_top - drum_h - dome_r * 0.95 - bh * 0.16
	draw_line(Vector2(cx, body_top - drum_h - dome_r * 0.9), Vector2(cx, finial_top), layer.col_dark, 2.0)
	draw_circle(Vector2(cx, finial_top), 2.0, Pal.with_alpha(Pal.AMBER, 0.75))
	# Minaret.
	var mx := x0 + body_w + minaret_w * 0.35
	var m_top := base_y - bh * 1.62
	var cap_h := bh * 0.3
	var m_ext := maxf(base_y - m_top, fill_bot - m_top)
	draw_rect(Rect2(mx, m_top, minaret_w, m_ext + 1.0), Pal.mix(layer.col, layer.col_hi, 0.22))
	draw_rect(Rect2(mx + minaret_w * 0.66, m_top, minaret_w * 0.34, m_ext + 1.0), Pal.with_alpha(layer.col_dark, 0.4))
	# Balcony ring.
	var bal_y := m_top + (base_y - m_top) * 0.24
	draw_rect(Rect2(mx - minaret_w * 0.28, bal_y, minaret_w * 1.56, minaret_w * 0.26), Pal.mix(layer.col, layer.col_hi, 0.45))
	draw_rect(Rect2(mx - minaret_w * 0.1, bal_y - minaret_w * 0.24, minaret_w * 1.2, minaret_w * 0.26), Pal.mix(layer.col, layer.col_hi, 0.3))
	# Conical cap.
	draw_colored_polygon(PackedVector2Array([
		Vector2(mx - minaret_w * 0.12, m_top + 1.0), Vector2(mx + minaret_w * 1.12, m_top + 1.0),
		Vector2(mx + minaret_w * 0.5, m_top - cap_h)]), Pal.mix(layer.col, layer.col_hi, 0.6))
	# Balcony light.
	if layer.win_alpha > 0.4:
		draw_circle(Vector2(mx + minaret_w * 0.5, bal_y + minaret_w * 0.3), 2.2, Pal.with_alpha(layer.win_col, layer.win_alpha))
	var _unused := index


func _draw_spire(layer: Layer, x0: float, top: float, bw: float, bh: float, base_y: float, fill_bot: float, index: int) -> void:
	var spire_h := bh * 0.78
	var tower_h := bh - spire_h * 0.62
	var tower_top := base_y - tower_h
	var tower_ext := maxf(tower_h, fill_bot - tower_top)
	# Tower shaft.
	draw_rect(Rect2(x0, tower_top, bw, tower_ext + 1.0), layer.col)
	draw_rect(Rect2(x0 + bw * 0.68, tower_top, bw * 0.32, tower_ext + 1.0), Pal.with_alpha(layer.col_dark, 0.45))
	# Belfry openings.
	if layer.win_alpha > 0.4:
		var ow := bw * 0.2
		for k in [-1.0, 1.0]:
			draw_rect(Rect2(x0 + bw * 0.5 + k * bw * 0.24 - ow * 0.5, tower_top + tower_h * 0.16, ow, tower_h * 0.22),
				Pal.with_alpha(layer.col_dark, 0.75))
	# Cornice.
	draw_rect(Rect2(x0 - bw * 0.1, tower_top - 2.0, bw * 1.2, 5.0), Pal.mix(layer.col, layer.col_hi, 0.4))
	# Steep spire.
	var apex := Vector2(x0 + bw * 0.5, tower_top - spire_h)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0 - bw * 0.04, tower_top - 1.0), Vector2(x0 + bw * 0.52, tower_top - 1.0), apex]),
		Pal.mix(layer.col, layer.col_hi, 0.5))
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0 + bw * 0.52, tower_top - 1.0), Vector2(x0 + bw * 1.04, tower_top - 1.0), apex]),
		Pal.with_alpha(layer.col_dark, 0.6))
	# Cross.
	var cross_top := apex.y - spire_h * 0.2
	draw_line(Vector2(apex.x, apex.y), Vector2(apex.x, cross_top), layer.col_dark, 2.0)
	draw_line(Vector2(apex.x - bw * 0.16, cross_top + spire_h * 0.07), Vector2(apex.x + bw * 0.16, cross_top + spire_h * 0.07), layer.col_dark, 2.0)
	var _unused := index


func _draw_clock_tower(layer: Layer, x0: float, top: float, bw: float, bh: float, base_y: float, fill_bot: float, index: int) -> void:
	var cap_h := bh * 0.24
	var shaft_top := base_y - bh + cap_h
	var shaft_ext := maxf(base_y - shaft_top, fill_bot - shaft_top)
	draw_rect(Rect2(x0, shaft_top, bw, shaft_ext + 1.0), layer.col)
	draw_rect(Rect2(x0 + bw * 0.68, shaft_top, bw * 0.32, shaft_ext + 1.0), Pal.with_alpha(layer.col_dark, 0.45))
	# Pyramidal roof with a tiny dome cap.
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0 - bw * 0.12, shaft_top + 1.0), Vector2(x0 + bw * 1.12, shaft_top + 1.0),
		Vector2(x0 + bw * 0.5, shaft_top - cap_h)]), Pal.mix(layer.col, layer.col_hi, 0.55))
	var cap_c := Vector2(x0 + bw * 0.5, shaft_top - cap_h)
	draw_circle(cap_c, bw * 0.2, Pal.with_alpha(layer.col_hi, 0.85))
	draw_line(cap_c + Vector2(0, -bw * 0.2), cap_c + Vector2(0, -bw * 0.55), layer.col_dark, 2.0)
	# Clock face.
	var cc := Vector2(x0 + bw * 0.5, shaft_top + (base_y - shaft_top) * 0.22)
	var cr := bw * 0.26
	if layer.win_alpha > 0.5:
		draw_circle(cc, cr * 1.25, Pal.with_alpha(layer.win_col, 0.12))
		draw_circle(cc, cr, Pal.with_alpha(layer.win_col, 0.9))
		draw_line(cc, cc + Vector2(0, -cr * 0.6), layer.col_dark, 1.8)
		draw_line(cc, cc + Vector2(cr * 0.45, 0), layer.col_dark, 1.8)
	else:
		draw_circle(cc, cr, Pal.with_alpha(layer.col_hi, 0.5))
	# Small windows down the shaft.
	var n := int(maxf(1.0, (base_y - shaft_top) / (bh * 0.24)))
	for i in n:
		var wy := shaft_top + (base_y - shaft_top) * (0.42 + 0.24 * float(i))
		draw_rect(Rect2(x0 + bw * 0.34, wy, bw * 0.14, (base_y - shaft_top) * 0.09), Pal.with_alpha(layer.col_dark, 0.7))
	var _unused := index


func _draw_windows(layer: Layer, b: Building, x0: float, top: float, bw: float, bh: float) -> void:
	if layer.win_alpha < 0.3:
		return
	var ww := clampf(bw * 0.026 + 1.6, 1.6, 5.5)
	var wh := ww * 1.45
	for i in b.windows.size():
		var wpos := b.windows[i]
		var p := Vector2(x0 + wpos.x * bw, top - wpos.y * bh * 0.92 + wh * 0.5)
		# Keep windows on the body of the building, not floating above the roof.
		if p.y < top + wh:
			continue
		var flick := 0.82 + 0.18 * sin(_t * 0.6 + wpos.x * 53.0 + wpos.y * 17.0)
		var alpha := layer.win_alpha * flick * (0.75 if i % 3 == 0 else 0.95)
		draw_rect(Rect2(p.x - ww * 0.5, p.y - wh * 0.5, ww, wh), Pal.with_alpha(layer.win_col, alpha))
		if layer.win_alpha > 0.7 and ww > 3.0:
			draw_rect(Rect2(p.x - ww * 1.4, p.y - wh * 1.15, ww * 2.8, wh * 2.3), Pal.with_alpha(layer.win_col, alpha * 0.08))


func _draw_low_haze(w: float, h: float, horizon: float) -> void:
	# Soft warm dusk mist near the horizon base, then gradual twilight vignette
	# toward the bottom so silhouettes & warm windows stay subtly visible behind UI.
	var top := horizon + h * 0.14
	var warm := Pal.mix(Pal.DUSK_ROSE, Pal.MIDNIGHT, 0.58)
	var deep := UiTokens.BG_MIDNIGHT
	draw_polygon(
		PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Pal.with_alpha(warm, 0.0), Pal.with_alpha(warm, 0.0), Pal.with_alpha(deep, 0.84), Pal.with_alpha(deep, 0.84)]))
	var fade_top := h * 0.68
	var c0 := Pal.with_alpha(deep, 0.0)
	var c1 := Pal.with_alpha(deep, 0.82)
	draw_polygon(
		PackedVector2Array([Vector2(0, fade_top), Vector2(w, fade_top), Vector2(w, h * 0.94), Vector2(w, h), Vector2(0, h), Vector2(0, h * 0.94)]),
		PackedColorArray([c0, c0, c1, c1, c1, c1]))
