class_name JourneyMap
extends Control
## Illustrated nocturnal travel atlas for Sarajevo, Istanbul, and Paris.
## Features layered twilight topography, organic hillside terraces, glowing
## waterways & stone bridges, curated non-repeating architectural landmarks with
## warm lantern pools, a luminous golden rooftop trail, sculpted level medallions,
## and the player's equipped cat perched beside the active stop.

signal level_selected(number: int)

const SPACING := 162.0
const TOP_PAD := 220.0
const BOTTOM_PAD := 156.0
const NODE_R := 36.0
const MILESTONE_R := 44.0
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
# Drawing — Atmospheric Illustrated Twilight Atlas
# ---------------------------------------------------------------------------
func _theme() -> Dictionary:
	return UiTokens.city_theme(city)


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
	_draw_compass(Vector2(68.0, size.y - 84.0), th)
	_draw_route(reveal, th)
	for i in nodes.size():
		var show := clampf((reveal * float(nodes.size() + 1) - float(i)) * 1.6, 0.0, 1.0)
		if show > 0.0:
			_draw_node(i, show, th)


func _draw_atlas_canvas(th: Dictionary) -> void:
	var w := size.x
	var h := size.y
	# Multi-band atmospheric twilight scroll gradient (rich depth, zero graph-paper clutter).
	var mid_col: Color = Pal.mix(th.paper_top, th.paper_bot, 0.48)
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.45), Vector2(0, h * 0.45)]),
		PackedColorArray([th.paper_top, th.paper_top, mid_col, mid_col]))
	draw_polygon(
		PackedVector2Array([Vector2(0, h * 0.45), Vector2(w, h * 0.45), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([mid_col, mid_col, th.paper_bot, th.paper_bot]))

	# Soft warm dusk celestial wash at the summit and gentle glowing valley haze bands.
	var sun_c := Vector2(w * (0.72 if city == "sarajevo" else (0.28 if city == "istanbul" else 0.66)), 112.0)
	UiTokens.draw_radial_fan(self, sun_c, w * 0.58, Pal.with_alpha(th.accent, 0.22), Pal.with_alpha(th.accent, 0.0), 1e9, 36)
	UiTokens.draw_radial_fan(self, sun_c, 34.0, Pal.with_alpha(UiTokens.INK_IVORY, 0.65), Pal.with_alpha(th.accent, 0.0), 1e9, 28)

	# Delicate twinkling night stars along the atlas canvas.
	var reduced := UiTokens.reduced_motion()
	var star_count := maxi(32, int(h / 72.0))
	for k in star_count:
		var sx := fposmod(float(k * 137 + 29), 199.0) / 199.0 * w
		var sy := fposmod(float(k * 89 + 41), 197.0) / 197.0 * h
		var tw := 0.65 if reduced else (0.35 + 0.65 * (0.5 + 0.5 * sin(_t * 1.4 + float(k) * 1.7)))
		var sr := 1.2 if k % 5 != 0 else 2.0
		draw_circle(Vector2(sx, sy), sr, Pal.with_alpha(UiTokens.INK_IVORY, 0.34 * tw))

	# Organic sculpted valley/hillside contour terraces running down both flanks of the atlas.
	for band in nodes.size():
		if band % 2 != 0:
			continue
		var c := node_position(band)
		var on_left := (band / 2) % 2 == 0
		var ox := -24.0 if on_left else w + 24.0
		var rx := w * (0.34 + float(band % 3) * 0.06)
		var ry := 92.0 + float((band * 17) % 38)
		var pts := PackedVector2Array()
		for k in 25:
			var a := TAU * float(k) / 24.0
			pts.append(Vector2(ox + cos(a) * rx, c.y + sin(a) * ry))
		draw_colored_polygon(pts, Pal.with_alpha(th.land, 0.32))
		draw_polyline(pts, Pal.with_alpha(th.ink, 0.10), 1.2, true)
		# Inner elevated contour ring for genuine cartographic depth.
		var inner := PackedVector2Array()
		for k in 25:
			var a := TAU * float(k) / 24.0
			inner.append(Vector2(ox + cos(a) * rx * 0.66, c.y + sin(a) * ry * 0.64))
		draw_colored_polygon(inner, Pal.with_alpha(th.hill, 0.22))
		draw_polyline(inner, Pal.with_alpha(th.accent, 0.07), 1.0, true)

	# Subtle warm lantern pools glowing behind unlocked districts.
	for i in range(0, nodes.size(), 3):
		if bool(nodes[i].get("unlocked", false)):
			var p := node_position(i)
			UiTokens.draw_radial_fan(self, p, 145.0, Pal.with_alpha(th.accent, 0.08), Pal.with_alpha(th.accent, 0.0), 1e9, 24)

	# Soft edge vignette framing the scrolling map cleanly.
	var edge_w := minf(48.0, w * 0.08)
	var vig := Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.42)
	var clr := Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(edge_w, 0), Vector2(edge_w, h), Vector2(0, h)]), PackedColorArray([vig, clr, clr, vig]))
	draw_polygon(PackedVector2Array([Vector2(w - edge_w, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - edge_w, h)]), PackedColorArray([clr, vig, vig, clr]))


func _draw_city_topography(th: Dictionary) -> void:
	var top := node_position(nodes.size() - 1).y - SPACING * 0.34
	match city:
		"sarajevo":
			# Layered Bosnian valley hills & Trebevic pine ridge at the summit.
			for layer in 3:
				var pts := PackedVector2Array()
				var base := top - 12.0 - float(layer) * 34.0
				for k in 37:
					var t := float(k) / 36.0
					var px := t * size.x
					var py := base - (sin(t * 4.8 + float(layer) * 1.5) * 0.5 + sin(t * 2.3 + float(layer) * 0.9) * 0.5 + 1.0) * (28.0 + float(layer) * 12.0)
					pts.append(Vector2(px, py))
				var poly := pts.duplicate()
				poly.append(Vector2(size.x, top + 84.0))
				poly.append(Vector2(0, top + 84.0))
				var fill: Color = th.hill_far if layer == 2 else th.hill
				draw_colored_polygon(poly, Pal.with_alpha(fill, 0.48 - float(layer) * 0.08))
				draw_polyline(pts, Pal.with_alpha(th.accent if layer == 0 else th.ink, 0.24 - float(layer) * 0.05), 1.6, true)
			# Pine trees along Trebevic ridge + iconic tower beacon.
			for p_i in 9:
				var tx := size.x * (0.08 + float(p_i) * 0.105)
				var ty := top - 44.0 - sin(float(p_i) * 1.3) * 16.0
				_glyph_pine(Vector2(tx, ty), 0.72 + float(p_i % 3) * 0.14, Pal.with_alpha(Pal.SAGE, 0.42))
			var m := Vector2(size.x * 0.22, top - 120.0)
			draw_line(m, m + Vector2(0, -28), Pal.with_alpha(th.accent, 0.55), 2.2, true)
			draw_circle(m + Vector2(0, -29), 3.0, th.accent)
		"istanbul":
			for layer in 2:
				var pts := PackedVector2Array()
				var base := top - 12.0 - float(layer) * 30.0
				for k in 33:
					var t := float(k) / 32.0
					var px := t * size.x
					var py := base - (sin(t * 3.8 + float(layer) * 2.1) * 0.45 + 0.65) * (24.0 + float(layer) * 10.0)
					pts.append(Vector2(px, py))
				var poly := pts.duplicate()
				poly.append(Vector2(size.x, top + 72.0))
				poly.append(Vector2(0, top + 72.0))
				draw_colored_polygon(poly, Pal.with_alpha(th.hill if layer == 0 else th.hill_far, 0.50))
				draw_polyline(pts, Pal.with_alpha(th.water_edge, 0.26), 1.5, true)
			_glyph_istanbul_mosque(Vector2(size.x * 0.56, top - 14.0), 1.32, th)
		"paris":
			var pts := PackedVector2Array()
			for k in 33:
				var t := float(k) / 32.0
				var px := t * size.x
				var hill := exp(-pow((t - 0.26) / 0.22, 2.0)) * 54.0 + sin(t * 3.1) * 10.0
				pts.append(Vector2(px, top - 12.0 - hill))
			var poly := pts.duplicate()
			poly.append(Vector2(size.x, top + 76.0))
			poly.append(Vector2(0, top + 76.0))
			draw_colored_polygon(poly, Pal.with_alpha(th.hill, 0.52))
			draw_polyline(pts, Pal.with_alpha(th.get("rose", th.accent), 0.34), 1.6, true)
			_glyph_sacre_coeur(Vector2(size.x * 0.26, top - 64.0), 1.0, th)
			_glyph_eiffel(Vector2(size.x * 0.74, top - 12.0), 1.18, th)
	# Smoothly dissolve the base of the summit hills into the atlas canvas (no hard edge).
	var blend_top := top + 10.0
	var blend_bot := top + 92.0
	var canvas_col: Color = th.paper_top.lerp(th.paper_bot, clampf(blend_bot / maxf(size.y, 1.0), 0.0, 0.5))
	draw_polygon(
		PackedVector2Array([Vector2(0, blend_top), Vector2(size.x, blend_top), Vector2(size.x, blend_bot), Vector2(0, blend_bot)]),
		PackedColorArray([Pal.with_alpha(canvas_col, 0.0), Pal.with_alpha(canvas_col, 0.0), canvas_col, canvas_col]))


func _draw_city_waterway(th: Dictionary) -> void:
	if nodes.size() < 2:
		return
	match city:
		"sarajevo":
			_draw_river_band((node_position(0).y + node_position(1).y) * 0.5 + 4.0, 28.0, 14.0, 0.4, th, true)
			if nodes.size() >= 16:
				_draw_river_band((node_position(14).y + node_position(15).y) * 0.5, 25.0, 13.0, 2.2, th, true)
		"istanbul":
			_draw_river_band((node_position(3).y + node_position(4).y) * 0.5, 48.0, 18.0, 1.1, th, false)
			if nodes.size() >= 13:
				_draw_river_band((node_position(11).y + node_position(12).y) * 0.5, 52.0, 20.0, 2.8, th, false)
		"paris":
			_draw_river_band((node_position(2).y + node_position(3).y) * 0.5, 36.0, 16.0, 0.9, th, true)
			if nodes.size() >= 14:
				_draw_river_band((node_position(12).y + node_position(13).y) * 0.5, 34.0, 14.0, 3.1, th, true)


func _draw_river_band(y_mid: float, half_w: float, amp: float, phase: float, th: Dictionary, with_bridge: bool) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var inner_top := PackedVector2Array()
	var inner_bot := PackedVector2Array()
	for k in 41:
		var t := float(k) / 40.0
		var x := t * size.x
		var wave := sin(t * 5.2 + phase) * amp + cos(t * 2.4 + phase) * (amp * 0.35)
		top.append(Vector2(x, y_mid - half_w + wave))
		bottom.append(Vector2(x, y_mid + half_w + wave * 0.90))
		inner_top.append(Vector2(x, y_mid - half_w * 0.55 + wave))
		inner_bot.append(Vector2(x, y_mid + half_w * 0.55 + wave * 0.90))

	# Stone quay embankments flanking the water
	var poly := top.duplicate()
	for k in range(bottom.size() - 1, -1, -1):
		poly.append(bottom[k])
	draw_colored_polygon(poly, Pal.with_alpha(th.water, 0.88))

	# Deeper central current channel
	var inner_poly := inner_top.duplicate()
	for k in range(inner_bot.size() - 1, -1, -1):
		inner_poly.append(inner_bot[k])
	draw_colored_polygon(inner_poly, Pal.with_alpha(th.water.darkened(0.28), 0.72))

	# Crisp embankment rims
	draw_polyline(top, Pal.with_alpha(th.water_edge, 0.45), 2.2, true)
	draw_polyline(bottom, Pal.with_alpha(th.water_edge, 0.32), 2.0, true)

	# Drifting amber & moonlight ripples on water
	var drift := 0.0 if UiTokens.reduced_motion() else _t * 9.0
	for k in 14:
		var rx := fposmod(float(k) * 68.0 + drift, size.x)
		var rt := rx / maxf(size.x, 1.0)
		var wave := sin(rt * 5.2 + phase) * amp + cos(rt * 2.4 + phase) * (amp * 0.35)
		var ry := y_mid + wave + float((k % 3) - 1) * (half_w * 0.44)
		var rcol: Color = th.accent if k % 3 == 0 else UiTokens.INK_IVORY
		var rlen := 12.0 + float(k % 3) * 7.0
		draw_line(Vector2(rx, ry), Vector2(rx + rlen, ry), Pal.with_alpha(rcol, 0.28 if k % 3 == 0 else 0.16), 1.6, true)

	if city == "istanbul":
		# Iconic Bosphorus ferry with glowing cabin windows & silvery wake
		var fx := fposmod(size.x * 0.22 + drift * 0.85, size.x * 0.84) + size.x * 0.08
		var ft := fx / maxf(size.x, 1.0)
		var fy := y_mid + sin(ft * 5.2 + phase) * amp + cos(ft * 2.4 + phase) * (amp * 0.35)
		draw_line(Vector2(fx - 36, fy + 2), Vector2(fx - 14, fy + 2), Pal.with_alpha(UiTokens.INK_IVORY, 0.30), 1.6, true)
		draw_line(Vector2(fx - 28, fy + 5), Vector2(fx - 13, fy + 4), Pal.with_alpha(UiTokens.INK_IVORY, 0.16), 1.2, true)
		draw_colored_polygon(PackedVector2Array([Vector2(fx - 14, fy), Vector2(fx + 16, fy), Vector2(fx + 11, fy + 6), Vector2(fx - 11, fy + 6)]), Pal.with_alpha(UiTokens.INK_IVORY, 0.78))
		draw_rect(Rect2(fx - 7, fy - 6, 15, 6), Pal.with_alpha(th.accent, 0.82))
		draw_rect(Rect2(fx - 1, fy - 10, 4, 4), Pal.with_alpha(th.roof, 0.85))

	if with_bridge:
		var bx := size.x * 0.5
		var best := INF
		for p in _curve:
			if absf(p.y - y_mid) < best:
				best = absf(p.y - y_mid)
				bx = p.x
		var bt := bx / maxf(size.x, 1.0)
		var bridge := Vector2(bx, y_mid + sin(bt * 5.2 + phase) * amp + cos(bt * 2.4 + phase) * (amp * 0.35))
		var stone := Pal.mix(Pal.STONE, th.land, 0.36)
		var stone_dark := stone.darkened(0.32)
		# Multi-arch stone bridge deck & parapet
		draw_rect(Rect2(bridge.x - 46.0, bridge.y - half_w * 0.82, 92.0, 12.0), stone)
		draw_line(Vector2(bridge.x - 46.0, bridge.y - half_w * 0.82), Vector2(bridge.x + 46.0, bridge.y - half_w * 0.82), Pal.with_alpha(UiTokens.INK_IVORY, 0.35), 1.4, true)
		for ax in [-22.0, 0.0, 22.0]:
			draw_arc(bridge + Vector2(ax, 4.0), 11.0, PI, TAU, 16, stone_dark, 3.2, true)
		# Warm bridge lamps with soft amber halos
		for lx in [-38.0, 38.0]:
			var lp := bridge + Vector2(lx, -half_w * 0.82 - 4.0)
			UiTokens.draw_radial_fan(self, lp, 18.0, Pal.with_alpha(th.accent, 0.34), Pal.with_alpha(th.accent, 0.0), 1e9, 16)
			draw_circle(lp, 2.8, th.accent)


func _draw_city_scenery(i: int, th: Dictionary) -> void:
	var c := node_position(i)
	var side := -1.0 if c.x > size.x * 0.5 else 1.0
	var at := Vector2(clampf(size.x * 0.5 + side * size.x * 0.30, 82.0, size.x - 82.0), c.y + 10.0)
	match city:
		"sarajevo":
			# Curated non-repeating landmarks along Sarajevo's 20 rooftops!
			if i == 4:
				_glyph_sebilj(at + Vector2(0, 24), 1.15, th)
			elif i == 8 or i == 17:
				_glyph_sarajevo_mosque(at + Vector2(0, 26), 1.0, th)
			elif i == 13:
				_glyph_clock_tower(at + Vector2(0, 26), 1.02, th)
			elif i == 19:
				_glyph_sebilj(at + Vector2(0, 24), 1.0, th)
			elif i % 3 == 1:
				_glyph_bosnian_terrace(at, i, th)
			else:
				_glyph_bosnian_cluster(at, i, th)
		"istanbul":
			if i == 1 or i == 11 or i == 16:
				_glyph_galata_tower(at + Vector2(0, 28), 1.06, th)
			elif i == 4 or i == 14 or i == 19:
				_glyph_istanbul_mosque(at + Vector2(0, 26), 0.82, th)
			else:
				_glyph_istanbul_cluster(at, i, th)
				if i % 3 == 0:
					_glyph_gull(at + Vector2(-side * 24.0, -34.0), Pal.with_alpha(UiTokens.INK_IVORY, 0.55))
		"paris":
			if i == 4 or i == 18 or i == 19:
				_glyph_eiffel(at + Vector2(0, 30), 0.92, th)
			elif i == 2 or i == 12:
				_glyph_sacre_coeur(at + Vector2(0, 26), 0.88, th)
			elif i == 8 or i == 16:
				_glyph_notre_dame(at + Vector2(0, 26), 0.90, th)
			else:
				_glyph_paris_cluster(at, i, th)


func _draw_route(reveal: float, th: Dictionary) -> void:
	var total := _curve_len[_curve_len.size() - 1]
	var traveled := _traveled * reveal
	var last_node_len := _length_at_point(nodes.size())

	# Untraveled stepping-stone starlight trail
	var d := 0.0
	while d < total:
		var p := _point_at(d)
		var fade := 1.0 if d <= last_node_len else clampf(1.0 - (d - last_node_len) / (total - last_node_len + 0.01), 0.0, 1.0)
		if d > traveled:
			draw_circle(p, 5.2, Pal.with_alpha(th.ink, 0.10 * fade))
			draw_circle(p, 2.4, Pal.with_alpha(th.ink, 0.42 * fade))
		d += 16.0

	# Traveled golden rooftop road: continuous luminous under-glow + crisp stitched gold ribbon
	if traveled > 2.0:
		var glow_pts := PackedVector2Array()
		var gd := 0.0
		while gd <= traveled:
			glow_pts.append(_point_at(gd))
			gd += 10.0
		glow_pts.append(_point_at(traveled))
		if glow_pts.size() >= 2:
			draw_polyline(glow_pts, Pal.with_alpha(th.accent, 0.16), 14.0, true)
			draw_polyline(glow_pts, Pal.with_alpha(th.accent, 0.34), 6.5, true)
		d = 0.0
		while d < traveled:
			var a := _point_at(d)
			var b := _point_at(minf(d + 14.0, traveled))
			draw_line(a, b, Pal.with_alpha(th.accent.lerp(UiTokens.INK_IVORY, 0.25), 0.94), 3.6, true)
			d += 22.0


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

	# Radiant lantern aura behind active or mastered nodes
	if current:
		var pulse := 0.5 if reduced else (0.5 + 0.5 * sin(_t * 2.4))
		UiTokens.draw_radial_fan(self, c, r + 36.0 + 6.0 * pulse, Pal.with_alpha(th.accent, 0.28 * a), Pal.with_alpha(th.accent, 0.0), 1e9, 28)
		draw_arc(c, r + 11.0 + 3.5 * pulse, 0.0, TAU, 48, Pal.with_alpha(th.accent, (0.48 + 0.32 * pulse) * a), 2.4, true)
	elif mastered:
		UiTokens.draw_radial_fan(self, c, r + 22.0, Pal.with_alpha(th.accent, 0.16 * a), Pal.with_alpha(th.accent, 0.0), 1e9, 24)

	# Selected crisp ivory outline ring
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
		rim = Pal.with_alpha(th.ink, 0.40)
		ink = UiTokens.STATE_LOCKED_INK

	# Soft elevated drop shadow under medallion
	draw_circle(c + Vector2(0, 5.5), r, Pal.with_alpha(UiTokens.SURFACE_DEEP, (0.60 if unlocked else 0.36) * a))

	if milestone:
		_draw_stamp(c, r, Pal.with_alpha(fill, a), Pal.with_alpha(rim, a), unlocked, th)
	else:
		draw_circle(c, r, Pal.with_alpha(fill, a))
		# Subtle upper crescent highlight on unlocked medallions
		if unlocked:
			draw_arc(c, r - 4.0, -PI * 0.85, -PI * 0.15, 24, Pal.with_alpha(Color.WHITE, 0.35 * a), 2.0, true)
		draw_arc(c, r - 1.5, 0.0, TAU, 48, Pal.with_alpha(rim, a), 3.2 if mastered or unlocked else 1.8, true)
		if mastered:
			draw_arc(c, r - 6.5, 0.0, TAU, 40, Pal.with_alpha(th.accent, 0.58 * a), 1.3, true)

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
		_draw_lock(c, r * 0.36, Pal.with_alpha(ink, a))

	# Frosted title pill below medallion (measured and clamped inside viewport)
	var name_y := c.y + r + 26.0
	var title := str(n.get("title", ""))
	var tfont := Typo.ui_semibold()
	var tfs := 18
	var max_label_w := minf(240.0, size.x - 40.0)
	var measured_w := minf(max_label_w, tfont.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x + 26.0)
	var lx := clampf(c.x - measured_w * 0.5, 16.0, size.x - measured_w - 16.0)
	var pill := Rect2(lx, name_y - 20.0, measured_w, 28.0)
	UiDraw.round_rect(self, pill, 14, Pal.with_alpha(th.paper_bot, (0.86 if unlocked else 0.68) * a), Pal.with_alpha(th.accent if number == selected else th.ink, (0.58 if number == selected else 0.16) * a), 1)
	var tcol := UiTokens.INK_IVORY if unlocked else Pal.with_alpha(UiTokens.INK_MUTED, 0.85)
	draw_string(tfont, Vector2(pill.position.x + 8.0, pill.position.y + Typo.baseline(tfont, tfs, pill.size.y)), title, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x - 16.0, tfs, Pal.with_alpha(tcol, a))

	# Star row tucked cleanly below title pill
	if cleared:
		for k in 3:
			var sp := Vector2(c.x + (float(k) - 1.0) * 23.0, pill.end.y + 14.0)
			if k < stars:
				draw_circle(sp, 11.0, Pal.with_alpha(th.accent, 0.16 * a))
				UiDraw.star(self, sp, 9.5, Pal.with_alpha(th.accent, a))
			else:
				_star_outline(sp, 8.8, Pal.with_alpha(UiTokens.INK_IVORY, 0.34 * a))

	# Equipped cat standing on a cozy twilight ledge beside the current stop
	if current and cat_texture != null:
		var th_px := 86.0
		var tw2 := th_px * float(cat_texture.get_width()) / float(cat_texture.get_height())
		var side := -1.0 if c.x > size.x * 0.5 else 1.0
		var foot := c + Vector2(side * (r + 22.0 + tw2 * 0.34), r * 0.54)
		var bob := 0.0 if reduced else sin(_t * 1.8) * 1.4
		# Warm halo + tiny rooftop ledge under the cat
		UiTokens.draw_radial_fan(self, foot + Vector2(0, -34.0), 54.0, Pal.with_alpha(th.accent, 0.20 * a), Pal.with_alpha(th.accent, 0.0), 1e9, 20)
		var ledge := PackedVector2Array([
			foot + Vector2(-tw2 * 0.42, -2.0), foot + Vector2(tw2 * 0.42, -2.0),
			foot + Vector2(tw2 * 0.36, 7.0), foot + Vector2(-tw2 * 0.36, 7.0),
		])
		draw_colored_polygon(ledge, Pal.with_alpha(th.roof, 0.78 * a))
		draw_line(ledge[0], ledge[1], Pal.with_alpha(UiTokens.INK_IVORY, 0.30 * a), 1.4, true)
		draw_set_transform(foot + Vector2(0, bob), 0.0, Vector2(-side, 1.0))
		var sh_pts := PackedVector2Array()
		for k in 20:
			var ang := TAU * float(k) / 20.0
			sh_pts.append(Vector2(cos(ang) * tw2 * 0.30, -3.0 + sin(ang) * 6.5))
		draw_colored_polygon(sh_pts, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.48 * a))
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
	draw_set_transform(c, -0.05, Vector2.ONE)
	var rect := Rect2(-half, -half, half * 2.0, half * 2.0)
	draw_rect(rect, fill)
	draw_rect(rect.grow(-5.5), rim, false, 2.0)
	var dots := 7
	for k in dots:
		var t := (float(k) + 0.5) / float(dots)
		for p: Vector2 in [Vector2(-half + half * 2.0 * t, -half), Vector2(-half + half * 2.0 * t, half), Vector2(-half, -half + half * 2.0 * t), Vector2(half, -half + half * 2.0 * t)]:
			draw_circle(p, 3.0, th.paper_bot)
	if unlocked:
		draw_rect(rect.grow(-5.5), Pal.with_alpha(th.roof, 0.14))
	draw_set_transform(Vector2.ZERO)


func _draw_envelope(c: Vector2, w: float, col: Color, th: Dictionary) -> void:
	var rect := Rect2(c - Vector2(w, w * 0.64), Vector2(w * 2.0, w * 1.28))
	draw_rect(rect, col, false, 2.4)
	draw_polyline(PackedVector2Array([rect.position, c + Vector2(0, w * 0.1), Vector2(rect.end.x, rect.position.y)]), col, 2.4, true)
	draw_circle(c + Vector2(0, w * 0.1), w * 0.22, Pal.with_alpha(th.roof, col.a))


func _draw_lantern(c: Vector2, s: float, col: Color, th: Dictionary) -> void:
	draw_arc(c + Vector2(0, -s * 0.85), s * 0.22, 0.0, TAU, 14, col, 2.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.52, -s * 0.45), c + Vector2(s * 0.52, -s * 0.45), c + Vector2(0, -s * 0.72)]), col)
	var body := Rect2(c.x - s * 0.46, c.y - s * 0.45, s * 0.92, s * 0.95)
	UiDraw.round_rect(self, body, 5, Pal.with_alpha(th.accent, 0.82 * col.a), col, 2)
	draw_circle(c + Vector2(0, s * 0.02), s * 0.22, Pal.with_alpha(UiTokens.INK_IVORY, 0.94 * col.a))
	draw_line(c + Vector2(-s * 0.56, s * 0.52), c + Vector2(s * 0.56, s * 0.52), col, 2.4, true)


func _draw_lock(c: Vector2, s: float, col: Color) -> void:
	draw_arc(c + Vector2(0, -s * 0.35), s * 0.62, PI, TAU, 16, col, 2.8, true)
	UiDraw.round_rect(self, Rect2(c.x - s, c.y - s * 0.35, s * 2.0, s * 1.38), 4, col)
	draw_circle(c + Vector2(0, s * 0.26), s * 0.22, UiTokens.STATE_LOCKED_BG)


# ---------------------------------------------------------------------------
# Curated Atmospheric City Neighborhood Vignettes & Landmarks
# ---------------------------------------------------------------------------
func _draw_vignette_base(at: Vector2, rx: float, th: Dictionary) -> void:
	var pts := PackedVector2Array()
	for k in 22:
		var a := TAU * float(k) / 22.0
		pts.append(at + Vector2(cos(a) * rx, 8.0 + sin(a) * 14.0))
	draw_colored_polygon(pts, Pal.with_alpha(th.paper_bot, 0.52))
	UiTokens.draw_radial_fan(self, at + Vector2(0, -6.0), rx * 1.15, Pal.with_alpha(th.accent, 0.12), Pal.with_alpha(th.accent, 0.0), 1e9, 20)


func _glyph_pine(p: Vector2, s: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 0) * s, p + Vector2(8, 0) * s, p + Vector2(0, -28) * s]), col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -12) * s, p + Vector2(6, -12) * s, p + Vector2(0, -34) * s]), col.lightened(0.08))


func _glyph_bosnian_cluster(at: Vector2, seed_i: int, th: Dictionary) -> void:
	_draw_vignette_base(at, 66.0, th)
	for k in 3:
		var off := Vector2(float(k - 1) * 34.0, float(((seed_i + k) * 5) % 12) - 4.0)
		var p := at + off
		var w := 28.0 + float((seed_i + k) % 2) * 8.0
		var h := 22.0 + float((seed_i * 3 + k) % 3) * 5.0
		var wall := Pal.mix(Pal.STONE, th.land, 0.38)
		draw_rect(Rect2(p.x - w * 0.5, p.y - h, w, h), Pal.with_alpha(wall, 0.80))
		draw_rect(Rect2(p.x + w * 0.14, p.y - h, w * 0.36, h), Pal.with_alpha(wall.darkened(0.32), 0.72))
		# Hipped Bosnian terracotta roof with overhanging eaves + chimney
		draw_rect(Rect2(p.x + w * 0.18, p.y - h - 18.0, 4.0, 10.0), Pal.with_alpha(th.roof_dark, 0.85))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(-w * 0.64, -h + 1), p + Vector2(w * 0.64, -h + 1),
			p + Vector2(w * 0.30, -h - 14.0), p + Vector2(-w * 0.30, -h - 14.0)]),
			Pal.with_alpha(th.roof if k % 2 == 0 else th.roof_dark, 0.88))
		draw_line(p + Vector2(-w * 0.64, -h + 1), p + Vector2(w * 0.64, -h + 1), Pal.with_alpha(UiTokens.INK_IVORY, 0.22), 1.2, true)
		# Warm lit windows
		for wx in [-6.0, 2.5]:
			draw_rect(Rect2(p.x + wx, p.y - h * 0.64, 5.0, 6.5), Pal.with_alpha(th.accent, 0.80))
	var tp := at + Vector2(52.0 if seed_i % 2 == 0 else -52.0, 6.0)
	_glyph_pine(tp, 1.0, Pal.with_alpha(Pal.SAGE, 0.64))


func _glyph_bosnian_terrace(at: Vector2, seed_i: int, th: Dictionary) -> void:
	_draw_vignette_base(at, 62.0, th)
	# Hillside mahala townhouse with timber doksat bay + glowing porch lantern
	var w := 48.0
	var h := 32.0
	var wall := Pal.mix(Pal.STONE, th.land, 0.34)
	draw_rect(Rect2(at.x - w * 0.5, at.y - h, w, h), Pal.with_alpha(wall, 0.82))
	# Projecting upper timber bay
	draw_rect(Rect2(at.x - w * 0.56, at.y - h, w * 1.12, h * 0.52), Pal.with_alpha(Color("6d4f3d"), 0.88))
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-w * 0.68, -h + 1), at + Vector2(w * 0.68, -h + 1),
		at + Vector2(w * 0.34, -h - 16.0), at + Vector2(-w * 0.34, -h - 16.0)]),
		Pal.with_alpha(th.roof, 0.90))
	for wx in [-16.0, -3.0, 10.0]:
		draw_rect(Rect2(at.x + wx, at.y - h + 4.0, 6.0, 8.0), Pal.with_alpha(th.accent, 0.84))
	_glyph_pine(at + Vector2(-42.0 if seed_i % 2 == 0 else 42.0, 6.0), 1.12, Pal.with_alpha(Pal.SAGE, 0.66))


func _glyph_sarajevo_mosque(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(-6.0, -10.0), 58.0 * s, th)
	var body_c := Pal.mix(Pal.STONE, th.land, 0.42)
	var dome_c := Pal.mix(th.ink, th.land, 0.35)
	# Minaret with glowing balcony
	var mp := p + Vector2(-32.0 * s, 0.0)
	draw_rect(Rect2(mp.x - 3.2 * s, mp.y - 68.0 * s, 6.4 * s, 68.0 * s), body_c)
	draw_rect(Rect2(mp.x - 6.5 * s, mp.y - 50.0 * s, 13.0 * s, 4.0 * s), body_c.lightened(0.14))
	draw_colored_polygon(PackedVector2Array([mp + Vector2(-3.8, -68) * s, mp + Vector2(3.8, -68) * s, mp + Vector2(0, -86) * s]), dome_c)
	draw_circle(mp + Vector2(0, -48.0) * s, 2.5 * s, th.accent)
	# Prayer hall + shaded lead dome + crescent finial
	draw_rect(Rect2(p.x - 20.0 * s, p.y - 20.0 * s, 48.0 * s, 20.0 * s), body_c)
	var dome := PackedVector2Array()
	for k in 15:
		var ang := PI + PI * float(k) / 14.0
		dome.append(p + Vector2(4.0 + cos(ang) * 20.0, -20.0 + sin(ang) * 18.0) * s)
	draw_colored_polygon(dome, dome_c)
	draw_line(p + Vector2(4.0, -38.0) * s, p + Vector2(4.0, -47.0) * s, th.accent, 1.8, true)
	for wx in [-10.0, 2.0, 14.0]:
		draw_rect(Rect2(p.x + wx * s, p.y - 13.0 * s, 5.0 * s, 8.0 * s), Pal.with_alpha(th.accent, 0.78))


func _glyph_clock_tower(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(0, -8.0), 42.0 * s, th)
	var stone := Pal.mix(Pal.STONE, th.land, 0.36)
	draw_rect(Rect2(p.x - 13.0 * s, p.y - 64.0 * s, 26.0 * s, 64.0 * s), stone)
	draw_rect(Rect2(p.x + 3.0 * s, p.y - 64.0 * s, 10.0 * s, 64.0 * s), stone.darkened(0.28))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-15, -64) * s, p + Vector2(15, -64) * s, p + Vector2(0, -82) * s]), th.roof)
	# Glowing clock face
	var cc := p + Vector2(0, -48.0 * s)
	UiTokens.draw_radial_fan(self, cc, 16.0 * s, Pal.with_alpha(th.accent, 0.34), Pal.with_alpha(th.accent, 0.0), 1e9, 16)
	draw_circle(cc, 7.5 * s, th.accent)
	draw_line(cc, cc + Vector2(0, -4.5 * s), UiTokens.BG_MIDNIGHT, 1.6, true)
	draw_line(cc, cc + Vector2(3.5 * s, 0), UiTokens.BG_MIDNIGHT, 1.6, true)


func _glyph_sebilj(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(0, -8.0), 46.0 * s, th)
	var wood := Color("7d5943")
	var dome_c := Pal.mix(th.ink, Color("48636d"), 0.52)
	draw_rect(Rect2(p.x - 17.0 * s, p.y - 26.0 * s, 34.0 * s, 26.0 * s), wood)
	# Projecting Ottoman eave
	draw_colored_polygon(PackedVector2Array([p + Vector2(-26, -26) * s, p + Vector2(26, -26) * s, p + Vector2(20, -32) * s, p + Vector2(-20, -32) * s]), th.roof)
	var dome := PackedVector2Array()
	for k in 15:
		var ang := PI + PI * float(k) / 14.0
		dome.append(p + Vector2(cos(ang) * 18.0, -32.0 + sin(ang) * 16.0) * s)
	draw_colored_polygon(dome, dome_c)
	draw_line(p + Vector2(0, -48) * s, p + Vector2(0, -57) * s, th.accent, 2.0, true)
	draw_circle(p + Vector2(0, -57) * s, 2.2 * s, th.accent)
	for k: float in [-9.0, 0.0, 9.0]:
		draw_rect(Rect2(p.x + (k - 2.6) * s, p.y - 21.0 * s, 5.2 * s, 13.0 * s), Pal.with_alpha(th.accent, 0.85))


func _glyph_istanbul_cluster(at: Vector2, seed_i: int, th: Dictionary) -> void:
	_draw_vignette_base(at, 62.0, th)
	for k in 3:
		var off := Vector2(float(k - 1) * 32.0, float(((seed_i + k) * 7) % 12) - 4.0)
		var p := at + off
		var w := 26.0
		var h := 22.0 + float((seed_i + k) % 3) * 5.0
		draw_rect(Rect2(p.x - w * 0.5, p.y - h, w, h), Pal.with_alpha(Pal.mix(UiTokens.INK_IVORY, th.land, 0.45), 0.78))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.58, -h), p + Vector2(w * 0.58, -h), p + Vector2(0, -h - 11.0)]), Pal.with_alpha(th.roof, 0.88))
		draw_rect(Rect2(p.x - 6, p.y - h + 6, 4.5, 6.5), Pal.with_alpha(th.accent, 0.82))
		draw_rect(Rect2(p.x + 2, p.y - h + 6, 4.5, 6.5), Pal.with_alpha(th.accent, 0.55))


func _glyph_paris_cluster(at: Vector2, seed_i: int, th: Dictionary) -> void:
	_draw_vignette_base(at, 58.0, th)
	for k in 2:
		var off := Vector2(float(k) * 38.0 - 19.0, float(((seed_i + k) * 5) % 10) - 4.0)
		var p := at + off
		var w := 32.0
		var h := 26.0 + float((seed_i + k) % 2) * 6.0
		draw_rect(Rect2(p.x - w * 0.5, p.y - h, w, h), Pal.with_alpha(Pal.mix(Pal.STONE, th.land, 0.34), 0.82))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(-w * 0.54, -h), p + Vector2(w * 0.54, -h),
			p + Vector2(w * 0.36, -h - 12.0), p + Vector2(-w * 0.36, -h - 12.0)]),
			Pal.with_alpha(th.roof, 0.90))
		draw_rect(Rect2(p.x - 8, p.y - h - 18, 4, 6), Pal.with_alpha(UiTokens.ACCENT_TERRACOTTA, 0.78))
		draw_rect(Rect2(p.x + 4, p.y - h - 17, 4, 5), Pal.with_alpha(UiTokens.ACCENT_TERRACOTTA, 0.78))
		for wx in [-8.0, 2.0]:
			draw_rect(Rect2(p.x + wx, p.y - h + 6, 5.5, 8.5), Pal.with_alpha(th.accent, 0.78))


func _glyph_galata_tower(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(0, -10.0), 42.0 * s, th)
	var col := Pal.mix(Pal.STONE, th.land, 0.38)
	draw_rect(Rect2(p.x - 12.0 * s, p.y - 62.0 * s, 24.0 * s, 62.0 * s), col)
	draw_rect(Rect2(p.x + 2.0 * s, p.y - 62.0 * s, 10.0 * s, 62.0 * s), col.darkened(0.28))
	draw_rect(Rect2(p.x - 15.0 * s, p.y - 66.0 * s, 30.0 * s, 5.0 * s), Pal.with_alpha(th.accent, 0.78))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -66) * s, p + Vector2(14, -66) * s, p + Vector2(0, -96) * s]), th.roof)
	draw_line(p + Vector2(0, -96) * s, p + Vector2(0, -106) * s, th.accent, 2.0, true)
	for wy in [-50.0, -34.0, -18.0]:
		draw_circle(p + Vector2(0, wy) * s, 2.6 * s, th.accent)


func _glyph_istanbul_mosque(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(0, -8.0), 66.0 * s, th)
	var col := Pal.mix(th.ink, th.hill_far, 0.45)
	for mx in [-46.0, 46.0]:
		var mp := p + Vector2(mx, 0) * s
		draw_rect(Rect2(mp.x - 2.6 * s, mp.y - 62.0 * s, 5.2 * s, 62.0 * s), col)
		draw_colored_polygon(PackedVector2Array([mp + Vector2(-3.2, -62) * s, mp + Vector2(3.2, -62) * s, mp + Vector2(0, -78) * s]), col)
	for d in [[-22.0, 0.68], [22.0, 0.68], [0.0, 1.05]]:
		var dp := p + Vector2(d[0], 0.0) * s
		var ds := float(d[1]) * s
		draw_rect(Rect2(dp.x - 22.0 * ds, dp.y - 16.0 * ds, 44.0 * ds, 16.0 * ds), col)
		var dome := PackedVector2Array()
		for k in 13:
			var ang := PI + PI * float(k) / 12.0
			dome.append(dp + Vector2(cos(ang) * 18.0, -16.0 + sin(ang) * 16.0) * ds)
		draw_colored_polygon(dome, col.lightened(0.10))
	for k in range(-2, 3):
		draw_circle(p + Vector2(float(k) * 10.0, -10.0) * s, 2.2 * s, th.accent)


func _glyph_eiffel(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(0, -8.0), 46.0 * s, th)
	var col := Pal.mix(th.ink, th.land, 0.28)
	var pts := PackedVector2Array([
		p + Vector2(-26, 0) * s, p + Vector2(-14, -22) * s, p + Vector2(-7, -56) * s, p + Vector2(-2, -96) * s,
		p + Vector2(2, -96) * s, p + Vector2(7, -56) * s, p + Vector2(14, -22) * s, p + Vector2(26, 0) * s,
		p + Vector2(12, 0) * s, p + Vector2(7, -14) * s, p + Vector2(-7, -14) * s, p + Vector2(-12, 0) * s])
	draw_colored_polygon(pts, col)
	for deck in [[-24.0, 16.0], [-48.0, 10.0]]:
		draw_line(p + Vector2(-deck[1], deck[0]) * s, p + Vector2(deck[1], deck[0]) * s, Pal.with_alpha(th.accent, 0.78), 2.2, true)
	var tip := p + Vector2(0, -98) * s
	UiTokens.draw_radial_fan(self, tip, 18.0 * s, Pal.with_alpha(th.accent, 0.42), Pal.with_alpha(th.accent, 0.0), 1e9, 16)
	draw_circle(tip, 3.0 * s, th.accent)


func _glyph_sacre_coeur(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(0, -6.0), 44.0 * s, th)
	var col := Pal.with_alpha(UiTokens.INK_IVORY, 0.44)
	draw_rect(Rect2(p.x - 28 * s, p.y - 18 * s, 56 * s, 18 * s), col)
	for d in [[-16.0, 10.0], [16.0, 10.0], [0.0, 16.0]]:
		var c := p + Vector2(d[0], -18.0) * s
		draw_circle(c, d[1] * s, col)
		draw_line(c + Vector2(0, -d[1] * s), c + Vector2(0, -(d[1] + 7.0) * s), col, 1.8, true)


func _glyph_notre_dame(p: Vector2, s: float, th: Dictionary) -> void:
	_draw_vignette_base(p + Vector2(0, -8.0), 44.0 * s, th)
	var col := Pal.mix(Pal.STONE, th.land, 0.42)
	draw_rect(Rect2(p.x - 24 * s, p.y - 46 * s, 16 * s, 46 * s), col)
	draw_rect(Rect2(p.x + 8 * s, p.y - 46 * s, 16 * s, 46 * s), col)
	draw_rect(Rect2(p.x - 8 * s, p.y - 32 * s, 16 * s, 32 * s), col.darkened(0.12))
	var rose := p + Vector2(0, -20) * s
	UiTokens.draw_radial_fan(self, rose, 14.0 * s, Pal.with_alpha(th.accent, 0.36), Pal.with_alpha(th.accent, 0.0), 1e9, 16)
	draw_circle(rose, 5.5 * s, th.accent)


func _glyph_gull(p: Vector2, col: Color) -> void:
	draw_polyline(PackedVector2Array([p + Vector2(-10, -2), p + Vector2(-4, -6), p, p + Vector2(4, -6), p + Vector2(10, -2)]), col, 1.8, true)


func _draw_compass(c: Vector2, th: Dictionary) -> void:
	var col := Pal.with_alpha(th.ink, 0.42)
	draw_circle(c, 26.0, Pal.with_alpha(th.paper_bot, 0.55))
	draw_arc(c, 24.0, 0.0, TAU, 36, col, 1.5, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -30), c + Vector2(5.5, 0), c + Vector2(0, 7), c + Vector2(-5.5, 0)]), Pal.with_alpha(th.accent, 0.80))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, 30), c + Vector2(5, 0), c + Vector2(-5, 0)]), col)
	var f := Typo.ui_semibold()
	draw_string(f, c + Vector2(-4.5, -34), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Pal.with_alpha(th.accent, 0.85))
