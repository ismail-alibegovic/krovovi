class_name JourneyMap
extends Control
## Illustrated travel atlas of one city chapter (Sarajevo, Istanbul, or Paris).
## Each city has its own atmospheric palette, topography, waterway, bridges,
## landmarks, and district architecture, with a winding inked route, distinct
## level medallions, measured clamped titles, and the player's equipped cat.

signal level_selected(number: int)

const SPACING := 162.0
const TOP_PAD := 210.0
const BOTTOM_PAD := 156.0
const NODE_R := 35.0
const MILESTONE_R := 43.0
const HIT_SLOP := 24.0
const SWING := 0.21

## Active city identifier ("sarajevo", "istanbul", "paris").
var city := "sarajevo"
## One Dictionary per level: number, title, unlocked, cleared, stars,
## current, milestone, landmark.
var nodes: Array[Dictionary] = []
var selected := 1
var remaining := 0
var cat_texture: Texture2D

var _t := 0.0
var _reveal := 1.0
var _press_pos := Vector2.INF
var _points: PackedVector2Array = PackedVector2Array()
var _curve: PackedVector2Array = PackedVector2Array()
var _curve_len: PackedFloat32Array = PackedFloat32Array()
var _traveled := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(_rebuild)


func set_nodes(p_nodes: Array[Dictionary], p_selected: int, p_remaining: int, p_city: String = "") -> void:
	if p_city != "":
		city = p_city
	nodes = p_nodes
	selected = p_selected
	remaining = p_remaining
	custom_minimum_size.y = content_height()
	_rebuild()


func content_height() -> float:
	var future := 1.0 if remaining > 0 else 0.0
	return TOP_PAD + BOTTOM_PAD + maxf(0.0, float(nodes.size() - 1)) * SPACING + future * SPACING * 0.6


func play_reveal() -> void:
	_reveal = 1.0 if UiTokens.reduced_motion() else 0.0


func node_position(i: int) -> Vector2:
	var w := maxf(size.x, 320.0)
	var h := maxf(size.y, content_height())
	var phase := 0.55 if city == "sarajevo" else (1.35 if city == "istanbul" else 2.15)
	return Vector2(w * 0.5 + w * SWING * sin(float(i) * 1.02 + phase), h - BOTTOM_PAD - float(i) * SPACING)


func node_radius(i: int) -> float:
	return MILESTONE_R if i < nodes.size() and bool(nodes[i].get("milestone", false)) else NODE_R


func _rebuild() -> void:
	_points = PackedVector2Array()
	if nodes.is_empty():
		queue_redraw()
		return
	var h := maxf(size.y, content_height())
	_points.append(Vector2(size.x * 0.5, h - 22.0))
	for i in nodes.size():
		_points.append(node_position(i))
	for k in mini(remaining, 2):
		_points.append(node_position(nodes.size() + k) + Vector2(0.0, SPACING * 0.4 * float(k + 1)))
	_curve = _catmull(_points, 14)
	_curve_len = PackedFloat32Array()
	var acc := 0.0
	for i in _curve.size():
		if i > 0:
			acc += _curve[i].distance_to(_curve[i - 1])
		_curve_len.append(acc)
	var reach := 0
	for i in nodes.size():
		if bool(nodes[i].get("unlocked", false)):
			reach = i
	_traveled = _length_at_point(reach + 1)
	queue_redraw()


func _length_at_point(point_index: int) -> float:
	var idx := mini(point_index * 14, _curve_len.size() - 1)
	return _curve_len[idx] if idx >= 0 else 0.0


static func _catmull(pts: PackedVector2Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.size() < 2:
		return pts
	for i in pts.size() - 1:
		var p0 := pts[maxi(i - 1, 0)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(i + 2, pts.size() - 1)]
		for s in steps:
			var t := float(s) / float(steps)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[pts.size() - 1])
	return out


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var reduced := UiTokens.reduced_motion()
	if not reduced:
		_t += delta
	if _reveal < 1.0:
		_reveal = 1.0 if reduced else minf(1.0, _reveal + delta / 0.85)
	if not reduced or _reveal < 1.0:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var pressed := false
	var released := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		released = not event.pressed
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch:
		pressed = event.pressed
		released = not event.pressed
		pos = (event as InputEventScreenTouch).position
	else:
		return
	if pressed:
		_press_pos = pos
	elif released and _press_pos != Vector2.INF:
		var moved := pos.distance_to(_press_pos)
		_press_pos = Vector2.INF
		if moved > 18.0:
			return
		var hit := node_at(pos)
		if hit > 0:
			level_selected.emit(hit)
			accept_event()


func node_at(pos: Vector2) -> int:
	for i in nodes.size():
		var c := node_position(i)
		var r := node_radius(i) + HIT_SLOP
		if pos.distance_to(c) <= r or Rect2(c.x - 110.0, c.y, 220.0, r + 64.0).has_point(pos):
			return int(nodes[i].number)
	return 0


# ---------------------------------------------------------------------------
# Drawing — Distinct Illustrated Travel Atlas
# ---------------------------------------------------------------------------
func _theme() -> Dictionary:
	return UiTokens.city_theme(city)


func _ink(alpha: float) -> Color:
	var th := _theme()
	return Pal.with_alpha(th.ink, alpha)


func _draw() -> void:
	if nodes.is_empty() or _curve.size() < 2:
		return
	var th := _theme()
	var reveal := 1.0 - pow(1.0 - _reveal, 3.0)
	_draw_atlas_canvas(th)
	_draw_city_topography(th)
	_draw_city_waterway(th)
	for i in nodes.size():
		_draw_city_scenery(i, th)
	_draw_compass(Vector2(66.0, size.y - 82.0), th)
	_draw_route(reveal, th)
	for i in nodes.size():
		var show := clampf((reveal * float(nodes.size() + 1) - float(i)) * 1.6, 0.0, 1.0)
		if show > 0.0:
			_draw_node(i, show, th)


func _draw_atlas_canvas(th: Dictionary) -> void:
	# Smooth vertical paper-atlas gradient tailored to each city.
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([th.paper_top, th.paper_top, th.paper_bot, th.paper_bot]))
	# Subtle cartographic graticule & warm twilight glow near the crest.
	var grid_col := Pal.with_alpha(th.ink, 0.055)
	var step := 96.0
	var x := fposmod(size.x * 0.5, step)
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid_col, 1.0)
		x += step
	var y := 48.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid_col, 1.0)
		y += step
	# Soft twilight celestial glow behind the top skyline.
	var sun_c := Vector2(size.x * (0.72 if city == "sarajevo" else (0.28 if city == "istanbul" else 0.62)), 118.0)
	UiTokens.draw_radial_fan(self, sun_c, size.x * 0.44, Pal.with_alpha(th.accent, 0.16), Pal.with_alpha(th.accent, 0.0), 1e9, 32)


func _draw_city_topography(th: Dictionary) -> void:
	var top := node_position(nodes.size() - 1).y - SPACING * 0.35
	match city:
		"sarajevo":
			# Layered Bosnian valley hills & Trebevic pine ridge.
			for layer in 3:
				var pts := PackedVector2Array()
				var base := top - 16.0 - float(layer) * 32.0
				for k in 37:
					var t := float(k) / 36.0
					var px := t * size.x
					var py := base - (sin(t * 4.8 + float(layer) * 1.5) * 0.5 + sin(t * 2.3 + float(layer) * 0.9) * 0.5 + 1.0) * (26.0 + float(layer) * 11.0)
					pts.append(Vector2(px, py))
				var poly := pts.duplicate()
				poly.append(Vector2(size.x, top + 80.0))
				poly.append(Vector2(0, top + 80.0))
				var fill: Color = th.hill_far if layer == 2 else th.hill
				draw_colored_polygon(poly, Pal.with_alpha(fill, 0.38 - float(layer) * 0.06))
				draw_polyline(pts, Pal.with_alpha(th.ink, 0.22 - float(layer) * 0.04), 1.6, true)
			# Trebevic ridge mast + hillside contour rings down the valley.
			var m := Vector2(size.x * 0.22, top - 122.0)
			draw_line(m, m + Vector2(0, -24), Pal.with_alpha(th.accent, 0.45), 2.0, true)
			draw_circle(m + Vector2(0, -25), 2.4, Pal.with_alpha(th.accent, 0.72))
		"istanbul":
			# Soft Anatolian & European hills with twin dome skyline crest.
			for layer in 2:
				var pts := PackedVector2Array()
				var base := top - 14.0 - float(layer) * 30.0
				for k in 33:
					var t := float(k) / 32.0
					var px := t * size.x
					var py := base - (sin(t * 3.8 + float(layer) * 2.1) * 0.45 + 0.65) * (22.0 + float(layer) * 10.0)
					pts.append(Vector2(px, py))
				var poly := pts.duplicate()
				poly.append(Vector2(size.x, top + 72.0))
				poly.append(Vector2(0, top + 72.0))
				draw_colored_polygon(poly, Pal.with_alpha(th.hill if layer == 0 else th.hill_far, 0.44))
				draw_polyline(pts, Pal.with_alpha(th.water_edge, 0.24), 1.5, true)
			# Grand skyline crest: domes & slender minarets.
			var cx := size.x * 0.56
			_glyph_istanbul_mosque(Vector2(cx, top - 14.0), 1.25, Pal.with_alpha(th.hill_far.lightened(0.14), 0.78), th.accent)
		"paris":
			# Montmartre hill + delicate rose/lavender horizon clouds + Eiffel crest.
			var pts := PackedVector2Array()
			for k in 33:
				var t := float(k) / 32.0
				var px := t * size.x
				var hill := exp(-pow((t - 0.26) / 0.22, 2.0)) * 52.0 + sin(t * 3.1) * 10.0
				pts.append(Vector2(px, top - 12.0 - hill))
			var poly := pts.duplicate()
			poly.append(Vector2(size.x, top + 76.0))
			poly.append(Vector2(0, top + 76.0))
			draw_colored_polygon(poly, Pal.with_alpha(th.hill, 0.46))
			draw_polyline(pts, Pal.with_alpha(th.get("rose", th.accent), 0.30), 1.6, true)
			_glyph_sacre_coeur(Vector2(size.x * 0.26, top - 62.0), 0.95, Pal.with_alpha(UiTokens.INK_IVORY, 0.28))
			_glyph_eiffel(Vector2(size.x * 0.74, top - 12.0), 1.12, Pal.with_alpha(th.ink, 0.45), th.accent)
	# Subtle organic topographic contour arcs scattered along the atlas.
	for band in range(2, nodes.size(), 4):
		var c := node_position(band)
		var lx := size.x * (0.20 if band % 8 == 2 else 0.78)
		var rx := size.x * 0.13
		var ry := 26.0
		var epts := PackedVector2Array()
		for k in 25:
			var a := TAU * float(k) / 24.0
			epts.append(Vector2(lx + cos(a) * rx, c.y + sin(a) * ry))
		draw_colored_polygon(epts, Pal.with_alpha(th.land, 0.28))
		draw_polyline(epts, Pal.with_alpha(th.ink, 0.08), 1.0, true)


func _draw_city_waterway(th: Dictionary) -> void:
	if nodes.size() < 2:
		return
	match city:
		"sarajevo":
			# Miljacka crossing cleanly between stops 1-2 and again gently near stops 14-16.
			_draw_river_band((node_position(0).y + node_position(1).y) * 0.5 + 4.0, 26.0, 9.0, 0.4, th, true)
			if nodes.size() >= 16:
				_draw_river_band((node_position(14).y + node_position(15).y) * 0.5, 22.0, 8.0, 2.2, th, true)
		"istanbul":
			# Broad Bosphorus strait sweeping across two scenic stretches with gulls & ferry wakes.
			_draw_river_band((node_position(3).y + node_position(4).y) * 0.5, 44.0, 14.0, 1.1, th, false)
			if nodes.size() >= 13:
				_draw_river_band((node_position(11).y + node_position(12).y) * 0.5, 48.0, 16.0, 2.8, th, false)
		"paris":
			# Graceful Seine bend with Parisian stone bridges.
			_draw_river_band((node_position(2).y + node_position(3).y) * 0.5, 34.0, 13.0, 0.9, th, true)
			if nodes.size() >= 14:
				_draw_river_band((node_position(12).y + node_position(13).y) * 0.5, 32.0, 11.0, 3.1, th, true)


func _draw_river_band(y_mid: float, half_w: float, amp: float, phase: float, th: Dictionary, with_bridge: bool) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for k in 41:
		var t := float(k) / 40.0
		var x := t * size.x
		var wave := sin(t * 5.6 + phase) * amp
		top.append(Vector2(x, y_mid - half_w + wave))
		bottom.append(Vector2(x, y_mid + half_w + wave * 0.85))
	var poly := top.duplicate()
	for k in range(bottom.size() - 1, -1, -1):
		poly.append(bottom[k])
	draw_colored_polygon(poly, Pal.with_alpha(th.water, 0.78))
	draw_polyline(top, Pal.with_alpha(th.water_edge, 0.34), 1.6, true)
	draw_polyline(bottom, Pal.with_alpha(th.water_edge, 0.24), 1.4, true)
	# Gentle water shimmer & reflections.
	var drift := 0.0 if UiTokens.reduced_motion() else _t * 8.0
	for k in 10:
		var rx := fposmod(float(k) * 89.0 + drift, size.x)
		var ry := y_mid + sin(rx / size.x * 5.6 + phase) * amp + float((k % 3) - 1) * (half_w * 0.42)
		var rcol: Color = th.accent if k % 3 == 0 else UiTokens.INK_IVORY
		draw_line(Vector2(rx, ry), Vector2(rx + 16.0, ry), Pal.with_alpha(rcol, 0.20), 1.5, true)
	if city == "istanbul":
		# Tiny Bosphorus ferry & gull silhouette.
		var fx := fposmod(size.x * 0.25 + drift * 0.7, size.x * 0.85) + size.x * 0.06
		var fy := y_mid + sin(fx / size.x * 5.6 + phase) * amp
		draw_colored_polygon(PackedVector2Array([Vector2(fx - 12, fy), Vector2(fx + 14, fy), Vector2(fx + 9, fy + 5), Vector2(fx - 9, fy + 5)]), Pal.with_alpha(UiTokens.INK_IVORY, 0.55))
		draw_rect(Rect2(fx - 5, fy - 5, 10, 5), Pal.with_alpha(th.accent, 0.65))
		draw_line(Vector2(fx - 26, fy + 2), Vector2(fx - 13, fy + 2), Pal.with_alpha(UiTokens.INK_IVORY, 0.24), 1.2, true)
	if with_bridge:
		var bx := size.x * 0.5
		var best := INF
		for p in _curve:
			if absf(p.y - y_mid) < best:
				best = absf(p.y - y_mid)
				bx = p.x
		var bridge := Vector2(bx, y_mid + sin(bx / size.x * 5.6 + phase) * amp)
		var stone := Pal.mix(Pal.STONE, th.land, 0.45)
		draw_rect(Rect2(bridge.x - 40.0, bridge.y - half_w * 0.75, 80.0, 9.0), Pal.with_alpha(stone, 0.85))
		draw_arc(bridge + Vector2(-14, 4), 14.0, PI, TAU, 16, Pal.with_alpha(stone, 0.72), 3.0, true)
		draw_arc(bridge + Vector2(14, 4), 14.0, PI, TAU, 16, Pal.with_alpha(stone, 0.72), 3.0, true)
		draw_circle(bridge + Vector2(-34, -half_w * 0.75 - 3), 2.5, Pal.with_alpha(th.accent, 0.85))
		draw_circle(bridge + Vector2(34, -half_w * 0.75 - 3), 2.5, Pal.with_alpha(th.accent, 0.85))


func _draw_city_scenery(i: int, th: Dictionary) -> void:
	var c := node_position(i)
	var side := -1.0 if c.x > size.x * 0.5 else 1.0
	var at := Vector2(clampf(size.x * 0.5 + side * size.x * 0.29, 76.0, size.x - 76.0), c.y + 8.0)
	var landmark := int(nodes[i].get("landmark", 0))
	var col := Pal.with_alpha(th.ink, 0.42)
	match city:
		"sarajevo":
			if landmark == JourneyAtmosphere.Landmark.SEBILJ or i == 4:
				_glyph_sebilj(at + Vector2(0, 26), 1.05, col, th.accent)
			elif landmark == JourneyAtmosphere.Landmark.MINARETS or i % 6 == 3:
				_glyph_minaret(at + Vector2(-28, 28), 0.92, col)
				_glyph_dome(at + Vector2(6, 28), 0.92, col)
			else:
				_glyph_bosnian_cluster(at, i, th)
		"istanbul":
			if i == 1 or i == 11 or i == 16:
				_glyph_galata_tower(at + Vector2(0, 30), 1.0, col, th.accent)
			elif i % 5 == 2 or i == 19:
				_glyph_istanbul_mosque(at + Vector2(0, 28), 0.75, col, th.accent)
			else:
				_glyph_istanbul_cluster(at, i, th)
				if i % 3 == 0:
					_glyph_gull(at + Vector2(-side * 24.0, -34.0), Pal.with_alpha(UiTokens.INK_IVORY, 0.48))
		"paris":
			if i == 4 or i == 18 or i == 19:
				_glyph_eiffel(at + Vector2(0, 32), 0.85, col, th.accent)
			elif i == 2 or i == 6 or i == 12:
				_glyph_sacre_coeur(at + Vector2(0, 26), 0.85, Pal.with_alpha(UiTokens.INK_IVORY, 0.34))
			elif i == 8 or i == 16:
				_glyph_notre_dame(at + Vector2(0, 26), 0.85, col, th.accent)
			else:
				_glyph_paris_cluster(at, i, th)


func _draw_route(reveal: float, th: Dictionary) -> void:
	var total := _curve_len[_curve_len.size() - 1]
	var traveled := _traveled * reveal
	var last_node_len := _length_at_point(nodes.size())
	# Soft road shadow/underlay along full route for atlas coherence.
	var d := 0.0
	while d < total:
		var p := _point_at(d)
		var fade := 1.0 if d <= last_node_len else clampf(1.0 - (d - last_node_len) / (total - last_node_len + 0.01), 0.0, 1.0)
		if d > traveled:
			draw_circle(p, 2.6, Pal.with_alpha(th.ink, 0.36 * fade))
		d += 15.0
	# Traveled road: luminous warm gold inked trail with soft glow.
	d = 0.0
	while d < traveled:
		var a := _point_at(d)
		var b := _point_at(minf(d + 16.0, traveled))
		draw_line(a, b, Pal.with_alpha(th.accent, 0.20), 10.0, true)
		draw_line(a, b, Pal.with_alpha(th.accent, 0.90), 4.4, true)
		d += 25.0


func _point_at(dist: float) -> Vector2:
	var lo := 0
	var hi := _curve_len.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if _curve_len[mid] < dist:
			lo = mid
		else:
			hi = mid
	var span := _curve_len[hi] - _curve_len[lo]
	var t := (dist - _curve_len[lo]) / span if span > 0.0001 else 0.0
	return _curve[lo].lerp(_curve[hi], t)


func _draw_node(i: int, show: float, th: Dictionary) -> void:
	var n := nodes[i]
	var c := node_position(i)
	var r := node_radius(i) * (0.65 + 0.35 * ease(show, 0.4))
	var unlocked := bool(n.unlocked)
	var cleared := bool(n.cleared)
	var stars := int(n.stars)
	var mastered := cleared and stars >= 3
	var current := bool(n.current)
	var milestone := bool(n.milestone)
	var number := int(n.number)
	var a := show
	var reduced := UiTokens.reduced_motion()

	# Current stop breathing aura.
	if current:
		var pulse := 0.5 if reduced else (0.5 + 0.5 * sin(_t * 2.4))
		draw_circle(c, r + 20.0 + 5.0 * pulse, Pal.with_alpha(th.accent, 0.11 * a))
		draw_arc(c, r + 10.0 + 3.5 * pulse, 0.0, TAU, 48, Pal.with_alpha(th.accent, (0.38 + 0.32 * pulse) * a), 2.4, true)
	# Selected ring (distinct crisp ivory outline).
	if number == selected:
		draw_arc(c, r + 7.5, 0.0, TAU, 48, Pal.with_alpha(UiTokens.INK_IVORY, 0.96 * a), 2.8, true)

	var fill: Color
	var rim: Color
	var ink: Color
	if mastered:
		fill = UiTokens.INK_IVORY
		rim = th.accent
		ink = UiTokens.BG_MIDNIGHT
	elif cleared:
		fill = Pal.mix(UiTokens.INK_IVORY, th.roof, 0.14)
		rim = th.roof
		ink = UiTokens.BG_MIDNIGHT
	elif unlocked:
		fill = th.accent
		rim = UiTokens.INK_IVORY
		ink = UiTokens.BG_MIDNIGHT
	else:
		fill = UiTokens.STATE_LOCKED_BG
		rim = Pal.with_alpha(th.ink, 0.38)
		ink = UiTokens.STATE_LOCKED_INK

	# Soft drop shadow under medallion.
	draw_circle(c + Vector2(0, 4.5), r, Pal.with_alpha(UiTokens.SURFACE_DEEP, (0.52 if unlocked else 0.32) * a))

	if milestone:
		_draw_stamp(c, r, Pal.with_alpha(fill, a), Pal.with_alpha(rim, a), unlocked, th)
	else:
		draw_circle(c, r, Pal.with_alpha(fill, a))
		draw_arc(c, r - 1.5, 0.0, TAU, 48, Pal.with_alpha(rim, a), 3.0 if mastered or unlocked else 1.8, true)
		if mastered:
			draw_arc(c, r - 6.0, 0.0, TAU, 40, Pal.with_alpha(th.accent, 0.55 * a), 1.2, true)

	if unlocked:
		if milestone:
			if number == nodes.size():
				_draw_envelope(c + Vector2(0, -1), r * 0.58, Pal.with_alpha(ink, a), th)
			else:
				_draw_lantern(c + Vector2(0, 1), r * 0.54, Pal.with_alpha(ink, a), th)
		else:
			var font := Typo.display(720.0, 72.0, 40.0, 0.0)
			var fs := 32
			var txt := str(number)
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(c.x - tw * 0.5, c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.with_alpha(ink, a))
	else:
		_draw_lock(c, r * 0.38, Pal.with_alpha(ink, a))

	# Measured clamped title pill below medallion (never runs offscreen!).
	var name_y := c.y + r + 26.0
	var title := str(n.get("title", ""))
	var tfont := Typo.ui_semibold()
	var tfs := 19
	var max_label_w := minf(240.0, size.x - 40.0)
	var measured_w := minf(max_label_w, tfont.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x + 24.0)
	var lx := clampf(c.x - measured_w * 0.5, 16.0, size.x - measured_w - 16.0)
	var pill := Rect2(lx, name_y - 20.0, measured_w, 28.0)
	UiDraw.round_rect(self, pill, 14, Pal.with_alpha(th.paper_bot, (0.82 if unlocked else 0.62) * a), Pal.with_alpha(th.accent if number == selected else th.ink, (0.45 if number == selected else 0.14) * a), 1)
	var tcol := UiTokens.INK_IVORY if unlocked else Pal.with_alpha(UiTokens.INK_MUTED, 0.85)
	draw_string(tfont, Vector2(pill.position.x + 8.0, pill.position.y + Typo.baseline(tfont, tfs, pill.size.y)), title, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x - 16.0, tfs, Pal.with_alpha(tcol, a))

	# Star row tucked cleanly below title pill.
	if cleared:
		for k in 3:
			var sp := Vector2(c.x + (float(k) - 1.0) * 23.0, pill.end.y + 13.0)
			if k < stars:
				UiDraw.star(self, sp, 9.5, Pal.with_alpha(th.accent, a))
			else:
				_star_outline(sp, 9.0, Pal.with_alpha(UiTokens.INK_IVORY, 0.36 * a))

	# Equipped cat standing beside the current stop with a clean grounded shadow.
	if current and cat_texture != null:
		var th_px := 86.0
		var tw2 := th_px * float(cat_texture.get_width()) / float(cat_texture.get_height())
		var side := -1.0 if c.x > size.x * 0.5 else 1.0
		var foot := c + Vector2(side * (r + 18.0 + tw2 * 0.36), r * 0.52)
		var bob := 0.0 if reduced else sin(_t * 1.8) * 1.4
		draw_set_transform(foot + Vector2(0, bob), 0.0, Vector2(-side, 1.0))
		# Soft contact ellipse strictly beneath paws.
		var sh_pts := PackedVector2Array()
		for k in 20:
			var ang := TAU * float(k) / 20.0
			sh_pts.append(Vector2(cos(ang) * tw2 * 0.30, -3.0 + sin(ang) * 7.5))
		draw_colored_polygon(sh_pts, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.42 * a))
		draw_texture_rect(cat_texture, Rect2(-tw2 * 0.5, -th_px, tw2, th_px), false, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)


func _star_outline(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 11:
		var ang := TAU * float(k) / 10.0 - PI * 0.5
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if k % 2 == 0 else r * 0.46))
	draw_polyline(pts, col, 1.5, true)


func _draw_stamp(c: Vector2, r: float, fill: Color, rim: Color, unlocked: bool, th: Dictionary) -> void:
	var half := r * 0.90
	draw_set_transform(c, -0.06, Vector2.ONE)
	var rect := Rect2(-half, -half, half * 2.0, half * 2.0)
	draw_rect(rect, fill)
	draw_rect(rect.grow(-5.5), rim, false, 2.0)
	var dots := 7
	for k in dots:
		var t := (float(k) + 0.5) / float(dots)
		for p: Vector2 in [Vector2(-half + half * 2.0 * t, -half), Vector2(-half + half * 2.0 * t, half), Vector2(-half, -half + half * 2.0 * t), Vector2(half, -half + half * 2.0 * t)]:
			draw_circle(p, 3.0, th.paper_bot)
	if unlocked:
		draw_rect(rect.grow(-5.5), Pal.with_alpha(th.roof, 0.12))
	draw_set_transform(Vector2.ZERO)


func _draw_envelope(c: Vector2, w: float, col: Color, th: Dictionary) -> void:
	var rect := Rect2(c - Vector2(w, w * 0.64), Vector2(w * 2.0, w * 1.28))
	draw_rect(rect, col, false, 2.4)
	draw_polyline(PackedVector2Array([rect.position, c + Vector2(0, w * 0.1), Vector2(rect.end.x, rect.position.y)]), col, 2.4, true)
	draw_circle(c + Vector2(0, w * 0.1), w * 0.22, Pal.with_alpha(th.roof, col.a))


func _draw_lantern(c: Vector2, s: float, col: Color, th: Dictionary) -> void:
	# Hang ring & cap
	draw_arc(c + Vector2(0, -s * 0.85), s * 0.22, 0.0, TAU, 14, col, 2.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.52, -s * 0.45), c + Vector2(s * 0.52, -s * 0.45), c + Vector2(0, -s * 0.72)]), col)
	# Warm glowing glass body
	var body := Rect2(c.x - s * 0.46, c.y - s * 0.45, s * 0.92, s * 0.95)
	UiDraw.round_rect(self, body, 5, Pal.with_alpha(th.accent, 0.75 * col.a), col, 2)
	draw_circle(c + Vector2(0, s * 0.02), s * 0.22, Pal.with_alpha(UiTokens.INK_IVORY, 0.92 * col.a))
	# Base pedestal
	draw_line(c + Vector2(-s * 0.56, s * 0.52), c + Vector2(s * 0.56, s * 0.52), col, 2.4, true)


func _draw_lock(c: Vector2, s: float, col: Color) -> void:
	draw_arc(c + Vector2(0, -s * 0.35), s * 0.62, PI, TAU, 16, col, 2.8, true)
	UiDraw.round_rect(self, Rect2(c.x - s, c.y - s * 0.35, s * 2.0, s * 1.38), 4, col)
	draw_circle(c + Vector2(0, s * 0.26), s * 0.22, UiTokens.STATE_LOCKED_BG)


# ---------------------------------------------------------------------------
# City-specific architectural glyphs
# ---------------------------------------------------------------------------
func _glyph_bosnian_cluster(at: Vector2, seed_i: int, th: Dictionary) -> void:
	for k in 3:
		var off := Vector2(float(k - 1) * 34.0, float(((seed_i + k) * 5) % 14) - 4.0)
		var p := at + off
		var w := 24.0 + float((seed_i + k) % 2) * 8.0
		var h := 18.0 + float((seed_i * 3 + k) % 3) * 4.0
		draw_rect(Rect2(p.x - w * 0.5, p.y - h, w, h), Pal.with_alpha(Pal.mix(Pal.STONE, th.land, 0.48), 0.66))
		# Hipped Bosnian terracotta roof with overhanging eaves.
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(-w * 0.64, -h + 1), p + Vector2(w * 0.64, -h + 1),
			p + Vector2(w * 0.32, -h - 13.0), p + Vector2(-w * 0.32, -h - 13.0)]),
			Pal.with_alpha(th.roof if k % 2 == 0 else th.roof_dark, 0.72))
		draw_rect(Rect2(p.x - 3.0, p.y - h * 0.58, 5.5, 6.0), Pal.with_alpha(th.accent, 0.62))
	# Cypress / Bosnian pine beside the mahala houses.
	var tp := at + Vector2(46.0 if seed_i % 2 == 0 else -46.0, 6.0)
	draw_colored_polygon(PackedVector2Array([tp + Vector2(-8, 0), tp + Vector2(8, 0), tp + Vector2(0, -28)]), Pal.with_alpha(Pal.SAGE, 0.52))


func _glyph_istanbul_cluster(at: Vector2, seed_i: int, th: Dictionary) -> void:
	for k in 3:
		var off := Vector2(float(k - 1) * 32.0, float(((seed_i + k) * 7) % 12) - 4.0)
		var p := at + off
		var w := 24.0
		var h := 20.0 + float((seed_i + k) % 3) * 5.0
		draw_rect(Rect2(p.x - w * 0.5, p.y - h, w, h), Pal.with_alpha(Pal.mix(UiTokens.INK_IVORY, th.land, 0.55), 0.56))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.58, -h), p + Vector2(w * 0.58, -h), p + Vector2(0, -h - 11.0)]), Pal.with_alpha(th.roof, 0.70))
		draw_rect(Rect2(p.x - 6, p.y - h + 6, 4.5, 6.5), Pal.with_alpha(th.accent, 0.62))
		draw_rect(Rect2(p.x + 2, p.y - h + 6, 4.5, 6.5), Pal.with_alpha(th.accent, 0.45))


func _glyph_paris_cluster(at: Vector2, seed_i: int, th: Dictionary) -> void:
	for k in 2:
		var off := Vector2(float(k) * 36.0 - 18.0, float(((seed_i + k) * 5) % 10) - 4.0)
		var p := at + off
		var w := 30.0
		var h := 24.0 + float((seed_i + k) % 2) * 6.0
		# Cream limestone Haussmann facade + sloped zinc mansard roof + chimney pots.
		draw_rect(Rect2(p.x - w * 0.5, p.y - h, w, h), Pal.with_alpha(Pal.mix(Pal.STONE, th.land, 0.42), 0.62))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(-w * 0.54, -h), p + Vector2(w * 0.54, -h),
			p + Vector2(w * 0.36, -h - 12.0), p + Vector2(-w * 0.36, -h - 12.0)]),
			Pal.with_alpha(th.roof, 0.78))
		# Chimney pots.
		draw_rect(Rect2(p.x - 8, p.y - h - 18, 4, 6), Pal.with_alpha(UiTokens.ACCENT_TERRACOTTA, 0.65))
		draw_rect(Rect2(p.x + 4, p.y - h - 17, 4, 5), Pal.with_alpha(UiTokens.ACCENT_TERRACOTTA, 0.65))
		for wx in [-8.0, 2.0]:
			draw_rect(Rect2(p.x + wx, p.y - h + 6, 5.0, 8.0), Pal.with_alpha(th.accent, 0.58))


func _glyph_galata_tower(p: Vector2, s: float, col: Color, accent: Color) -> void:
	draw_rect(Rect2(p.x - 11.0 * s, p.y - 60.0 * s, 22.0 * s, 60.0 * s), col)
	draw_rect(Rect2(p.x - 14.0 * s, p.y - 64.0 * s, 28.0 * s, 5.0 * s), Pal.with_alpha(accent, 0.55))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-13, -64) * s, p + Vector2(13, -64) * s, p + Vector2(0, -94) * s]), Pal.with_alpha(UiTokens.ACCENT_TERRACOTTA, 0.62))
	draw_line(p + Vector2(0, -94) * s, p + Vector2(0, -104) * s, col, 2.0, true)
	for wy in [-48.0, -32.0, -16.0]:
		draw_circle(p + Vector2(0, wy) * s, 2.4 * s, Pal.with_alpha(accent, 0.75))


func _glyph_istanbul_mosque(p: Vector2, s: float, col: Color, accent: Color) -> void:
	for mx in [-46.0, 46.0]:
		_glyph_minaret(p + Vector2(mx, 0) * s, s * 0.92, col)
	_glyph_dome(p + Vector2(-22, 0) * s, s * 0.68, col)
	_glyph_dome(p + Vector2(22, 0) * s, s * 0.68, col)
	_glyph_dome(p, s * 1.05, col)
	for k in range(-2, 3):
		draw_circle(p + Vector2(float(k) * 10.0, -10.0) * s, 2.0 * s, Pal.with_alpha(accent, 0.65))


func _glyph_eiffel(p: Vector2, s: float, col: Color, accent: Color) -> void:
	var pts := PackedVector2Array([
		p + Vector2(-26, 0) * s, p + Vector2(-14, -22) * s, p + Vector2(-7, -56) * s, p + Vector2(-2, -96) * s,
		p + Vector2(2, -96) * s, p + Vector2(7, -56) * s, p + Vector2(14, -22) * s, p + Vector2(26, 0) * s,
		p + Vector2(12, 0) * s, p + Vector2(7, -14) * s, p + Vector2(-7, -14) * s, p + Vector2(-12, 0) * s])
	draw_colored_polygon(pts, col)
	for deck in [[-24.0, 16.0], [-48.0, 10.0]]:
		draw_line(p + Vector2(-deck[1], deck[0]) * s, p + Vector2(deck[1], deck[0]) * s, Pal.with_alpha(accent, 0.55), 2.0, true)
	draw_circle(p + Vector2(0, -98) * s, 2.8 * s, Pal.with_alpha(accent, 0.85))


func _glyph_sacre_coeur(p: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(p.x - 28 * s, p.y - 18 * s, 56 * s, 18 * s), col)
	for d in [[-16.0, 10.0], [16.0, 10.0], [0.0, 16.0]]:
		var c := p + Vector2(d[0], -18.0) * s
		draw_circle(c, d[1] * s, col)
		draw_line(c + Vector2(0, -d[1] * s), c + Vector2(0, -(d[1] + 7.0) * s), col, 1.8, true)


func _glyph_notre_dame(p: Vector2, s: float, col: Color, accent: Color) -> void:
	draw_rect(Rect2(p.x - 24 * s, p.y - 46 * s, 16 * s, 46 * s), col)
	draw_rect(Rect2(p.x + 8 * s, p.y - 46 * s, 16 * s, 46 * s), col)
	draw_rect(Rect2(p.x - 8 * s, p.y - 32 * s, 16 * s, 32 * s), col)
	draw_circle(p + Vector2(0, -20) * s, 5.5 * s, Pal.with_alpha(accent, 0.62))


func _glyph_gull(p: Vector2, col: Color) -> void:
	draw_polyline(PackedVector2Array([p + Vector2(-10, -2), p + Vector2(-4, -6), p, p + Vector2(4, -6), p + Vector2(10, -2)]), col, 1.6, true)


func _glyph_minaret(p: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(p.x - 2.8 * s, p.y - 66.0 * s, 5.6 * s, 66.0 * s), col)
	draw_rect(Rect2(p.x - 5.8 * s, p.y - 50.0 * s, 11.6 * s, 3.8 * s), col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-3.2, -66) * s, p + Vector2(3.2, -66) * s, p + Vector2(0, -82) * s]), col)


func _glyph_dome(p: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(p.x - 24.0 * s, p.y - 16.0 * s, 48.0 * s, 16.0 * s), col)
	var dome := PackedVector2Array()
	for k in 13:
		var ang := PI + PI * float(k) / 12.0
		dome.append(p + Vector2(cos(ang) * 18.0, -16.0 + sin(ang) * 16.0) * s)
	draw_colored_polygon(dome, col)


func _glyph_sebilj(p: Vector2, s: float, col: Color, accent: Color) -> void:
	draw_rect(Rect2(p.x - 16.0 * s, p.y - 24.0 * s, 32.0 * s, 24.0 * s), col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-24, -24) * s, p + Vector2(24, -24) * s, p + Vector2(18, -29) * s, p + Vector2(-18, -29) * s]), col)
	var dome := PackedVector2Array()
	for k in 13:
		var ang := PI + PI * float(k) / 12.0
		dome.append(p + Vector2(cos(ang) * 18.0, -29.0 + sin(ang) * 15.0) * s)
	draw_colored_polygon(dome, col)
	draw_line(p + Vector2(0, -44) * s, p + Vector2(0, -53) * s, col, 2.0, true)
	for k: float in [-8.0, 0.0, 8.0]:
		draw_rect(Rect2(p.x + (k - 2.5) * s, p.y - 20.0 * s, 5.0 * s, 12.0 * s), Pal.with_alpha(accent, 0.58))


func _draw_compass(c: Vector2, th: Dictionary) -> void:
	var col := Pal.with_alpha(th.ink, 0.36)
	draw_arc(c, 24.0, 0.0, TAU, 36, col, 1.4, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -31), c + Vector2(5.5, 0), c + Vector2(0, 7), c + Vector2(-5.5, 0)]), Pal.with_alpha(th.accent, 0.65))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, 31), c + Vector2(5, 0), c + Vector2(-5, 0)]), col)
	var f := Typo.ui_semibold()
	draw_string(f, c + Vector2(-4.5, -36), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Pal.with_alpha(th.accent, 0.72))
