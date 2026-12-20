class_name JourneyMap
extends Control
## The illustrated travel map of one city chapter, drawn as a tall scrollable
## page: a winding route from the bottom (level 1) to the top, a medallion per
## level (cleared, current, locked, milestone stamp), the level names and
## stars, the player's cat standing at the current stop, and quiet map
## illustrations: house clusters, the river with its bridge, the level's
## landmark, hills on the horizon and a compass. Positions come from the
## level count alone, so the same map lays out 5 or 20 levels.

signal level_selected(number: int)

const SPACING := 156.0
const TOP_PAD := 190.0
const BOTTOM_PAD := 150.0
const NODE_R := 36.0
const MILESTONE_R := 44.0
const HIT_SLOP := 22.0
const SWING := 0.22

## One Dictionary per level: number, title, unlocked, cleared, stars,
## current, milestone, landmark.
var nodes: Array[Dictionary] = []
var selected := 1
## Chapter slots without a level yet (drawn as a fading trail).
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


func set_nodes(p_nodes: Array[Dictionary], p_selected: int, p_remaining: int) -> void:
	nodes = p_nodes
	selected = p_selected
	remaining = p_remaining
	custom_minimum_size.y = content_height()
	_rebuild()


func content_height() -> float:
	var future := 1.0 if remaining > 0 else 0.0
	return TOP_PAD + BOTTOM_PAD + maxf(0.0, float(nodes.size() - 1)) * SPACING + future * SPACING * 0.6


## Restart the route-drawing reveal (on open).
func play_reveal() -> void:
	_reveal = 0.0


func node_position(i: int) -> Vector2:
	var w := maxf(size.x, 320.0)
	var h := maxf(size.y, content_height())
	return Vector2(w * 0.5 + w * SWING * sin(float(i) * 1.05 + 0.55), h - BOTTOM_PAD - float(i) * SPACING)


func node_radius(i: int) -> float:
	return MILESTONE_R if i < nodes.size() and bool(nodes[i].get("milestone", false)) else NODE_R


func _rebuild() -> void:
	_points = PackedVector2Array()
	if nodes.is_empty():
		queue_redraw()
		return
	var h := maxf(size.y, content_height())
	_points.append(Vector2(size.x * 0.5, h - 18.0))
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
	# The route is traveled up to the current (or last cleared) stop.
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
	_t += delta
	if _reveal < 1.0:
		_reveal = minf(1.0, _reveal + delta / 1.1)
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
		if moved > 16.0:
			return
		var hit := node_at(pos)
		if hit > 0:
			level_selected.emit(hit)
			accept_event()


## Level number under a local point (0 = none). The hit area covers the
## medallion and its name.
func node_at(pos: Vector2) -> int:
	for i in nodes.size():
		var c := node_position(i)
		var r := node_radius(i) + HIT_SLOP
		if pos.distance_to(c) <= r or Rect2(c.x - 110.0, c.y, 220.0, r + 62.0).has_point(pos):
			return int(nodes[i].number)
	return 0


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------
func _draw() -> void:
	if nodes.is_empty() or _curve.size() < 2:
		return
	var reveal := 1.0 - pow(1.0 - _reveal, 3.0)
	_draw_hills()
	_draw_river()
	for i in nodes.size():
		_draw_scenery(i)
	_draw_compass(Vector2(70.0, size.y - 92.0))
	_draw_route(reveal)
	for i in nodes.size():
		var show := clampf((reveal * float(nodes.size() + 1) - float(i)) * 1.5, 0.0, 1.0)
		if show > 0.0:
			_draw_node(i, show)


func _draw_route(reveal: float) -> void:
	var total := _curve_len[_curve_len.size() - 1]
	var traveled := _traveled * reveal
	# Untraveled road: soft dotted line that fades into the future slots.
	var last_node_len := _length_at_point(nodes.size())
	var d := 0.0
	while d < total:
		var p := _point_at(d)
		var fade := 1.0 if d <= last_node_len else clampf(1.0 - (d - last_node_len) / (total - last_node_len + 0.01), 0.0, 1.0)
		if d > traveled:
			draw_circle(p, 3.0, Pal.with_alpha(Pal.LAVENDER, 0.55 * fade))
		d += 15.0
	# Traveled road: a warm inked dash.
	d = 0.0
	while d < traveled:
		var a := _point_at(d)
		var b := _point_at(minf(d + 16.0, traveled))
		draw_line(a, b, Pal.with_alpha(Pal.AMBER, 0.85), 5.0, true)
		d += 26.0
	# Fading ghost stops for levels still to come.
	for k in mini(remaining, 2):
		var p := _points[nodes.size() + 1 + k]
		var a := 0.32 / float(k + 1)
		draw_arc(p, 12.0, 0.0, TAU, 28, Pal.with_alpha(Pal.LAVENDER, a), 2.0, true)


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


func _draw_node(i: int, show: float) -> void:
	var n := nodes[i]
	var c := node_position(i)
	var r := node_radius(i) * (0.6 + 0.4 * ease(show, 0.4))
	var unlocked := bool(n.unlocked)
	var cleared := bool(n.cleared)
	var current := bool(n.current)
	var milestone := bool(n.milestone)
	var number := int(n.number)
	var a := show
	# Halo for the current stop.
	if current:
		var pulse := 0.5 + 0.5 * sin(_t * 2.4)
		draw_circle(c, r + 18.0 + 6.0 * pulse, Pal.with_alpha(Pal.AMBER, 0.08 * a))
		draw_arc(c, r + 10.0 + 4.0 * pulse, 0.0, TAU, 48, Pal.with_alpha(Pal.AMBER, (0.35 + 0.3 * pulse) * a), 2.5, true)
	if number == selected:
		draw_arc(c, r + 7.0, 0.0, TAU, 48, Pal.with_alpha(Pal.CREAM, 0.95 * a), 3.0, true)
	var fill: Color
	var rim: Color
	var ink: Color
	if cleared:
		fill = Pal.CREAM
		rim = Pal.TERRACOTTA
		ink = Pal.mix(Pal.TERRACOTTA, Pal.CHARCOAL, 0.35)
	elif unlocked:
		fill = Pal.AMBER
		rim = Pal.mix(Pal.AMBER, Pal.CREAM, 0.5)
		ink = Pal.DEEP_NAVY
	else:
		fill = Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.35)
		rim = Pal.with_alpha(Pal.LAVENDER, 0.7)
		ink = Pal.with_alpha(Pal.CREAM, 0.7)
	draw_circle(c + Vector2(0, 5), r, Pal.with_alpha(Pal.DEEP_NAVY, 0.5 * a))
	if milestone:
		_draw_stamp(c, r, Pal.with_alpha(fill, a), Pal.with_alpha(rim, a), unlocked)
	else:
		draw_circle(c, r, Pal.with_alpha(fill, a))
		draw_arc(c, r - 1.5, 0.0, TAU, 48, Pal.with_alpha(rim, a), 3.0, true)
	if unlocked:
		if milestone:
			_draw_envelope(c + Vector2(0, -2), r * 0.62, Pal.with_alpha(ink, a))
		else:
			var font := Typo.display(720.0, 72.0, 40.0, 0.0)
			var fs := 34
			var txt := str(number)
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(c.x - tw * 0.5, c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.with_alpha(ink, a))
	else:
		_draw_lock(c, r * 0.42, Pal.with_alpha(ink, a))
	# Name and stars below the medallion.
	var name_y := c.y + r + 30.0
	var title := str(n.get("title", ""))
	var tfont := Typo.display(600.0, 40.0, 50.0, 0.0)
	var tcol := Pal.CREAM if unlocked else Pal.with_alpha(Pal.CREAM, 0.62)
	draw_string_outline(tfont, Vector2(c.x - 140.0, name_y), title, HORIZONTAL_ALIGNMENT_CENTER, 280.0, 24, 10, Pal.with_alpha(JourneyScreen.PAPER, 0.92 * a))
	draw_string(tfont, Vector2(c.x - 140.0, name_y), title, HORIZONTAL_ALIGNMENT_CENTER, 280.0, 24, Pal.with_alpha(tcol, a))
	if cleared:
		var stars := int(n.stars)
		for k in 3:
			var sp := Vector2(c.x + (float(k) - 1.0) * 24.0, name_y + 22.0)
			if k < stars:
				UiDraw.star(self, sp, 10.0, Pal.with_alpha(Pal.AMBER, a))
			else:
				_star_outline(sp, 10.0, Pal.with_alpha(Pal.CREAM, 0.42 * a))
	# The cat waits at the current stop.
	if current and cat_texture != null:
		var th := 92.0
		var tw2 := th * float(cat_texture.get_width()) / float(cat_texture.get_height())
		var side := -1.0 if c.x > size.x * 0.5 else 1.0
		var foot := c + Vector2(side * (r + 18.0 + tw2 * 0.4), r * 0.55)
		var bob := sin(_t * 1.8) * 1.5
		draw_set_transform(foot + Vector2(0, bob), 0.0, Vector2(-side, 1.0))
		draw_circle(Vector2(0, -2), tw2 * 0.34, Pal.with_alpha(Pal.DEEP_NAVY, 0.35 * a))
		draw_texture_rect(cat_texture, Rect2(-tw2 * 0.5, -th, tw2, th), false, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)


func _star_outline(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 11:
		var ang := TAU * float(k) / 10.0 - PI * 0.5
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if k % 2 == 0 else r * 0.46))
	draw_polyline(pts, col, 1.6, true)


## Chapter milestone: a postage stamp with a perforated edge.
func _draw_stamp(c: Vector2, r: float, fill: Color, rim: Color, unlocked: bool) -> void:
	var half := r * 0.92
	draw_set_transform(c, -0.07, Vector2.ONE)
	var rect := Rect2(-half, -half, half * 2.0, half * 2.0)
	draw_rect(rect, fill)
	draw_rect(rect.grow(-6.0), rim, false, 2.0)
	var dots := 7
	for k in dots:
		var t := (float(k) + 0.5) / float(dots)
		for p: Vector2 in [Vector2(-half + half * 2.0 * t, -half), Vector2(-half + half * 2.0 * t, half), Vector2(-half, -half + half * 2.0 * t), Vector2(half, -half + half * 2.0 * t)]:
			draw_circle(p, 3.2, Pal.DEEP_NAVY)
	if unlocked:
		draw_rect(rect.grow(-6.0), Pal.with_alpha(Pal.TERRACOTTA, 0.1))
	draw_set_transform(Vector2.ZERO)


func _draw_envelope(c: Vector2, w: float, col: Color) -> void:
	var rect := Rect2(c - Vector2(w, w * 0.66), Vector2(w * 2.0, w * 1.32))
	draw_rect(rect, col, false, 2.5)
	draw_polyline(PackedVector2Array([rect.position, c + Vector2(0, w * 0.1), Vector2(rect.end.x, rect.position.y)]), col, 2.5, true)
	draw_circle(c + Vector2(0, w * 0.1), w * 0.2, Pal.with_alpha(Pal.TERRACOTTA, col.a))


func _draw_lock(c: Vector2, s: float, col: Color) -> void:
	draw_arc(c + Vector2(0, -s * 0.35), s * 0.62, PI, TAU, 16, col, 3.0, true)
	draw_rect(Rect2(c.x - s, c.y - s * 0.35, s * 2.0, s * 1.4), col)
	draw_circle(c + Vector2(0, s * 0.25), s * 0.22, Pal.mix(Pal.MIDNIGHT, Pal.TWILIGHT, 0.35))


# --- Map illustrations -------------------------------------------------------
func _ink(alpha: float) -> Color:
	return Pal.with_alpha(Pal.mix(Pal.LAVENDER, Pal.CREAM, 0.15), alpha)


## Mountains around the valley, as layered contour lines above the last stop.
func _draw_hills() -> void:
	var top := node_position(nodes.size() - 1).y - SPACING * 0.4
	for layer in 3:
		var pts := PackedVector2Array()
		var base := top - 30.0 - float(layer) * 34.0
		for k in 33:
			var t := float(k) / 32.0
			var x := t * size.x
			var y := base - (sin(t * 5.3 + float(layer) * 1.7) * 0.5 + sin(t * 2.1 + float(layer)) * 0.5 + 1.0) * (28.0 + float(layer) * 10.0)
			pts.append(Vector2(x, y))
		draw_polyline(pts, _ink(0.16 + 0.05 * float(2 - layer)), 2.0, true)
	# Trebević's mast on the highest ridge.
	var m := Vector2(size.x * 0.22, top - 150.0)
	draw_line(m, m + Vector2(0, -26), _ink(0.3), 2.0, true)


## The Miljacka crossing the map between the first two stops, with a small
## arched stone bridge where the route crosses it.
func _draw_river() -> void:
	if nodes.size() < 2:
		return
	var a := node_position(0)
	var b := node_position(1)
	var y := (a.y + b.y) * 0.5 + 6.0
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for k in 41:
		var t := float(k) / 40.0
		var x := t * size.x
		var wave := sin(t * 6.2 + 0.4) * 9.0
		top.append(Vector2(x, y - 15.0 + wave))
		bottom.append(Vector2(x, y + 15.0 + wave * 0.8))
	var poly := top.duplicate()
	for k in range(bottom.size() - 1, -1, -1):
		poly.append(bottom[k])
	draw_colored_polygon(poly, Pal.with_alpha(Pal.TWILIGHT, 0.55))
	draw_polyline(top, _ink(0.28), 1.5, true)
	draw_polyline(bottom, _ink(0.18), 1.5, true)
	for k in 9:
		var x := fposmod(float(k) * 97.0 + _t * 9.0, size.x)
		var yy := y + sin(x / size.x * 6.2 + 0.4) * 9.0 + float(k % 3 - 1) * 6.0
		draw_line(Vector2(x, yy), Vector2(x + 14.0, yy), Pal.with_alpha(Pal.CREAM, 0.16), 1.5, true)
	# Bridge where the route meets the river.
	var bx := (a.x + b.x) * 0.5
	var best := INF
	for p in _curve:
		if absf(p.y - y) < best:
			best = absf(p.y - y)
			bx = p.x
	var bridge := Vector2(bx, y + sin(bx / size.x * 6.2 + 0.4) * 9.0)
	draw_rect(Rect2(bridge.x - 34.0, bridge.y - 20.0, 68.0, 8.0), Pal.mix(Pal.STONE_DARK, Pal.TWILIGHT, 0.3))
	draw_arc(bridge + Vector2(0, 4), 20.0, PI, TAU, 20, Pal.mix(Pal.STONE_DARK, Pal.TWILIGHT, 0.2), 4.0, true)


## Houses, trees or the level's landmark beside each stop, on the side away
## from its name.
func _draw_scenery(i: int) -> void:
	var c := node_position(i)
	var side := -1.0 if c.x > size.x * 0.5 else 1.0
	var at := Vector2(size.x * 0.5 + side * size.x * 0.27, c.y + 10.0)
	var landmark := int(nodes[i].get("landmark", 0))
	var col := _ink(0.34)
	match landmark:
		JourneyAtmosphere.Landmark.MINARETS:
			_glyph_minaret(at + Vector2(-34, 30), 1.0, col)
			_glyph_dome(at + Vector2(6, 30), 1.0, col)
			_glyph_minaret(at + Vector2(46, 30), 0.85, col)
		JourneyAtmosphere.Landmark.SEBILJ:
			_glyph_sebilj(at + Vector2(0, 30), 1.1, col)
		_:
			var seed_i := i * 7 + 3
			for k in 3:
				var off := Vector2(float(k - 1) * 40.0 + float((seed_i + k) % 3) * 6.0, float((seed_i * (k + 2)) % 4) * 8.0)
				_glyph_house(at + off, 0.9 + float((seed_i + k) % 2) * 0.2)
			_glyph_tree(at + Vector2(side * -70.0, 26.0))


func _glyph_house(p: Vector2, s: float) -> void:
	var w := 26.0 * s
	var h := 18.0 * s
	draw_rect(Rect2(p.x - w * 0.5, p.y - h, w, h), Pal.with_alpha(Pal.mix(Pal.STONE, Pal.TWILIGHT, 0.55), 0.55))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.62, -h), p + Vector2(w * 0.62, -h), p + Vector2(0, -h - 14.0 * s)]), Pal.with_alpha(Pal.TERRACOTTA, 0.62))
	draw_rect(Rect2(p.x - 3.0 * s, p.y - h * 0.62, 6.0 * s, 6.0 * s), Pal.with_alpha(Pal.AMBER, 0.55))


func _glyph_tree(p: Vector2) -> void:
	draw_circle(p + Vector2(0, -14), 11.0, Pal.with_alpha(Pal.SAGE, 0.5))
	draw_circle(p + Vector2(9, -8), 8.0, Pal.with_alpha(Pal.SAGE_DARK, 0.5))


func _glyph_minaret(p: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(p.x - 3.0 * s, p.y - 70.0 * s, 6.0 * s, 70.0 * s), col)
	draw_rect(Rect2(p.x - 6.0 * s, p.y - 54.0 * s, 12.0 * s, 4.0 * s), col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-3.5, -70) * s, p + Vector2(3.5, -70) * s, p + Vector2(0, -88) * s]), col)


func _glyph_dome(p: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(p.x - 26.0 * s, p.y - 18.0 * s, 52.0 * s, 18.0 * s), col)
	var dome := PackedVector2Array()
	for k in 13:
		var ang := PI + PI * float(k) / 12.0
		dome.append(p + Vector2(cos(ang) * 18.0, -18.0 + sin(ang) * 17.0) * s)
	draw_colored_polygon(dome, col)


func _glyph_sebilj(p: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(p.x - 16.0 * s, p.y - 24.0 * s, 32.0 * s, 24.0 * s), col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-24, -24) * s, p + Vector2(24, -24) * s, p + Vector2(18, -29) * s, p + Vector2(-18, -29) * s]), col)
	var dome := PackedVector2Array()
	for k in 13:
		var ang := PI + PI * float(k) / 12.0
		dome.append(p + Vector2(cos(ang) * 18.0, -29.0 + sin(ang) * 16.0) * s)
	draw_colored_polygon(dome, col)
	draw_line(p + Vector2(0, -45) * s, p + Vector2(0, -54) * s, col, 2.0, true)
	for k: float in [-8.0, 0.0, 8.0]:
		draw_rect(Rect2(p.x + (k - 2.5) * s, p.y - 20.0 * s, 5.0 * s, 12.0 * s), Pal.with_alpha(Pal.AMBER, 0.5))


func _draw_compass(c: Vector2) -> void:
	var col := _ink(0.4)
	draw_arc(c, 26.0, 0.0, TAU, 40, col, 1.5, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -34), c + Vector2(6, 0), c + Vector2(0, 8), c + Vector2(-6, 0)]), Pal.with_alpha(Pal.AMBER, 0.6))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, 34), c + Vector2(5, 0), c + Vector2(-5, 0)]), col)
	var f := Typo.ui_semibold()
	draw_string(f, c + Vector2(-5, -40), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Pal.with_alpha(Pal.AMBER, 0.7))
