class_name V2DioramaLayer
extends Node2D
## Living miniature Sarajevo hillside diorama for KROVOVI 2.0 levels.
##
## Sits strictly below playable rooftops (z_index = 40) and above the street
## cobble floor (z_index = 0). Surrounds the playable corridor with coherent
## hillside mahala blocks, walled stone avlija courtyards, pitched non-landable
## neighbor roofs, warm glowing windows, and miniature cypress/linden groves so
## playable buildings never float on an empty cobblestone sea.
##
## Visual readability guarantee:
##  - Non-playable neighbor houses are lower, cooler/muted, and carry steep
##    pitched terracotta roofs so they can never be mistaken for flat landable
##    rooftops.
##  - Static geometry is computed once per level in configure(); zero per-frame
##    layout work. Window warmth updates cleanly when bazaar lanterns ignite.

const GRADE := -2.58

var _neighbors: Array[Dictionary] = []
var _courtyards: Array[Dictionary] = []
var _groves: Array[Dictionary] = []
var _festoon_links: Array[Dictionary] = []
var _is_night := false
var _warmth := 0.0
var _t := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 40


func configure(playable_roofs: Array[RooftopGeometry], night_bazaar: bool = false) -> void:
	_neighbors.clear()
	_courtyards.clear()
	_groves.clear()
	_festoon_links.clear()
	_is_night = night_bazaar
	_warmth = 0.0
	if playable_roofs.is_empty():
		queue_redraw()
		return

	var footprints: Array[Rect2] = []
	var bounds := Rect2()
	for idx in playable_roofs.size():
		var g := playable_roofs[idx]
		var sz := Vector2(g.def.width, g.def.depth)
		var rect := Rect2(g.center - sz * 0.5, sz)
		footprints.append(rect)
		bounds = rect if idx == 0 else bounds.merge(rect)

	# Build a deterministic ring of hillside mahala neighborhood blocks around
	# the playable corridor so the vista above and beside the path reads as a
	# dense, organic Bosnian quarter.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260517 + playable_roofs.size() * 997 + (177 if night_bazaar else 0)

	var placed_rects: Array[Rect2] = []
	for fp in footprints:
		placed_rects.append(fp.grow(1.15))

	var span := bounds.grow(13.5)
	var step := 3.6
	var y := span.position.y
	while y <= span.end.y:
		var x := span.position.x
		while x <= span.end.x:
			var jx := rng.randf_range(-0.65, 0.65)
			var jy := rng.randf_range(-0.65, 0.65)
			var center := Vector2(x + jx, y + jy)
			var w := rng.randf_range(2.2, 3.5)
			var d := rng.randf_range(2.0, 3.2)
			var candidate := Rect2(center - Vector2(w, d) * 0.5, Vector2(w, d))

			# Keep closer density near the corridor, tapering smoothly farther out.
			var dist_to_corridor := _min_dist_to_rects(center, footprints)
			if dist_to_corridor > 12.0:
				x += step
				continue

			var blocked := false
			for pr in placed_rects:
				if pr.intersects(candidate.grow(0.35)):
					blocked = true
					break
			if not blocked:
				var roll := rng.randf()
				if roll < 0.64:
					# Non-playable hillside mahala house with pitched terracotta roof
					# (lower elevation so it stays clearly subordinate to playable roofs).
					var elev := rng.randf_range(-1.15, -0.58)
					var ridge_axis := 0 if w >= d else 1
					var wall_variant := rng.randi_range(0, 3)
					var roof_variant := rng.randi_range(0, 2)
					_neighbors.append({
						"rect": candidate,
						"elev": elev,
						"ridge_axis": ridge_axis,
						"wall_variant": wall_variant,
						"roof_variant": roof_variant,
						"lit_mask": rng.randi_range(1, 7),
						"depth_key": center.x + center.y,
					})
					placed_rects.append(candidate.grow(0.32))
				elif roll < 0.84:
					# Stone-walled avlija courtyard with warm inner garden patch.
					_courtyards.append({
						"rect": candidate.grow(-0.22),
						"seed": rng.randi_range(0, 999),
						"depth_key": center.x + center.y,
					})
					placed_rects.append(candidate.grow(0.22))
				else:
					# Cypress & linden cluster along hillside lanes.
					_groves.append({
						"center": center,
						"count": rng.randi_range(2, 4),
						"seed": rng.randi_range(0, 999),
						"depth_key": center.x + center.y,
					})
					placed_rects.append(candidate.grow(0.18))
			x += step
		y += step

	# Sort back-to-front in isometric depth so occlusion is always exact.
	_neighbors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.depth_key) < float(b.depth_key))
	_courtyards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.depth_key) < float(b.depth_key))
	_groves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.depth_key) < float(b.depth_key))

	# In Night Bazaar (Level 5), string warm festoon cables between adjacent
	# neighbor eaves bordering the playable alleyway.
	if night_bazaar and _neighbors.size() >= 2:
		for i in _neighbors.size():
			var a: Dictionary = _neighbors[i]
			var ca: Vector2 = (a.rect as Rect2).get_center()
			if _min_dist_to_rects(ca, footprints) > 5.8:
				continue
			for j in range(i + 1, _neighbors.size()):
				var b: Dictionary = _neighbors[j]
				var cb: Vector2 = (b.rect as Rect2).get_center()
				var dist := ca.distance_to(cb)
				if dist >= 3.2 and dist <= 6.2 and _festoon_links.size() < 12:
					_festoon_links.append({
						"a": Iso.project(ca, float(a.elev) + 0.35),
						"b": Iso.project(cb, float(b.elev) + 0.35),
						"phase": float(i * 7 + j) * 0.7,
					})
					break

	set_process(night_bazaar)
	queue_redraw()


func set_bazaar_warmth(ratio: float) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if absf(clamped - _warmth) > 0.01:
		_warmth = clamped
		queue_redraw()


func _process(delta: float) -> void:
	if UiTokens.reduced_motion():
		return
	_t += delta
	# Redraw subtly in Night Bazaar only (~12 Hz cadence via accumulator check
	# to avoid unnecessary per-frame draw overhead).
	if int(_t * 12.0) != int((_t - delta) * 12.0):
		queue_redraw()


static func _min_dist_to_rects(p: Vector2, rects: Array[Rect2]) -> float:
	var best := INF
	for r in rects:
		var clamped := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		best = minf(best, p.distance_to(clamped))
	return best


func _p(g: Vector2, z: float = GRADE) -> Vector2:
	return Iso.project(g, z)


func _draw() -> void:
	# 1. Walled avlija courtyards first (ground plane).
	for c in _courtyards:
		_draw_courtyard(c)
	# 2. Miniature cypress/linden groves.
	for g in _groves:
		_draw_grove(g)
	# 3. Hillside non-playable mahala houses (muted & pitched so playable roofs pop).
	for h in _neighbors:
		_draw_neighbor_house(h)
	# 4. Night bazaar overhead lantern festoons.
	if _is_night and not _festoon_links.is_empty():
		_draw_festoons()


func _draw_courtyard(c: Dictionary) -> void:
	var r: Rect2 = c.rect
	var z := GRADE + 0.02
	var a := r.position
	var b := r.end
	var quad := PackedVector2Array([_p(a, z), _p(Vector2(b.x, a.y), z), _p(b, z), _p(Vector2(a.x, b.y), z)])
	var grass := Color("2e3c36") if _is_night else Color("4a5a44")
	DrawBatch.colored_polygon(self, quad, grass)
	# Low whitewashed stone courtyard wall along south & east edges.
	var wall_top := GRADE + 0.36
	var wall_col := Color("59596d") if _is_night else Color("a89885")
	var sw := _p(Vector2(a.x, b.y), z)
	var se := _p(b, z)
	var ne := _p(Vector2(b.x, a.y), z)
	var sw_t := _p(Vector2(a.x, b.y), wall_top)
	var se_t := _p(b, wall_top)
	var ne_t := _p(Vector2(b.x, a.y), wall_top)
	DrawBatch.colored_polygon(self, PackedVector2Array([sw, se, se_t, sw_t]), wall_col)
	DrawBatch.colored_polygon(self, PackedVector2Array([se, ne, ne_t, se_t]), wall_col.darkened(0.22))
	# Warm tiled coping strip on wall crest.
	var tile := Color("5f3e3b") if _is_night else Color("8c4d3b")
	draw_line(sw_t, se_t, tile, 2.2, true)
	draw_line(se_t, ne_t, tile.darkened(0.18), 2.2, true)


func _draw_grove(g: Dictionary) -> void:
	var center: Vector2 = g.center
	var count: int = int(g.count)
	var seed_v: int = int(g.seed)
	var leaf_base := Color("243238") if _is_night else Color("3e5245")
	var leaf_hi := Color("35494e") if _is_night else Color("586c52")
	for i in count:
		var ang := float(seed_v % 17) * 0.5 + float(i) * 2.15
		var off := Vector2(cos(ang), sin(ang)) * (0.45 + float(i % 2) * 0.32)
		var base := _p(center + off, GRADE)
		var is_cypress := (seed_v + i) % 3 == 0
		if is_cypress:
			# Tall slender Bosnian cypress silhouette.
			var h := 34.0 + float((seed_v + i * 5) % 10)
			var w := 6.5
			var pts := PackedVector2Array([
				base + Vector2(-w, -4.0),
				base + Vector2(0.0, -h),
				base + Vector2(w, -4.0),
				base + Vector2(0.0, 1.0),
			])
			DrawBatch.colored_polygon(self, pts, leaf_base.darkened(0.12))
			DrawBatch.colored_polygon(self, PackedVector2Array([
				base + Vector2(-w * 0.3, -6.0),
				base + Vector2(0.0, -h),
				base + Vector2(w * 0.65, -6.0),
			]), leaf_hi)
		else:
			var tip := _p(center + off, GRADE + 0.55)
			draw_line(base, tip, Color("483c38"), 2.2, true)
			var rad := 10.5 + float((seed_v + i * 3) % 4)
			var crown := PackedVector2Array([
				tip + Vector2(-rad, 2.0),
				tip + Vector2(-rad * 0.6, -rad * 0.8),
				tip + Vector2(rad * 0.5, -rad * 0.85),
				tip + Vector2(rad, 1.0),
				tip + Vector2(0.0, rad * 0.45),
			])
			DrawBatch.colored_polygon(self, crown, leaf_base if i % 2 == 0 else leaf_hi)


func _draw_neighbor_house(h: Dictionary) -> void:
	var r: Rect2 = h.rect
	var z: float = float(h.elev)
	var a := r.position
	var b := r.end
	var nw := _p(a, z)
	var ne := _p(Vector2(b.x, a.y), z)
	var se := _p(b, z)
	var sw := _p(Vector2(a.x, b.y), z)

	var sw_g := _p(Vector2(a.x, b.y), GRADE)
	var se_g := _p(b, GRADE)
	var ne_g := _p(Vector2(b.x, a.y), GRADE)

	# Contact ground shadow to anchor house cleanly to the cobbles.
	var sh := PackedVector2Array([
		_p(a + Vector2(0.15, 0.15), GRADE),
		_p(Vector2(b.x + 0.35, a.y + 0.15), GRADE),
		_p(b + Vector2(0.35, 0.35), GRADE),
		_p(Vector2(a.x + 0.15, b.y + 0.35), GRADE),
	])
	DrawBatch.colored_polygon(self, sh, Color(0.04, 0.04, 0.08, 0.24))

	# Muted hillside Sarajevo plaster & stone plinths (receded relative to playable
	# rooftops, yet unmistakably Bosnian rather than plain flat boxes).
	var wall_pal := [Color("b09f89"), Color("a49583"), Color("b7a58d"), Color("9d9184")]
	var south_col: Color = wall_pal[int(h.wall_variant) % wall_pal.size()]
	if _is_night:
		south_col = south_col.lerp(Color("2b3248"), 0.58 - _warmth * 0.14)
	else:
		south_col = south_col.lerp(Color("665a6a"), 0.26)
	var east_col := south_col.darkened(0.24)
	var plinth_s := south_col.darkened(0.26)
	var plinth_e := east_col.darkened(0.24)
	var timber := Color("3b2c25") if not _is_night else Color("231e2a")

	DrawBatch.colored_polygon(self, PackedVector2Array([sw, se, se_g, sw_g]), south_col)
	DrawBatch.colored_polygon(self, PackedVector2Array([se, ne, ne_g, se_g]), east_col)

	# Stone foundation plinth along lower third of both visible faces.
	var sw_p := sw.lerp(sw_g, 0.66)
	var se_p := se.lerp(se_g, 0.66)
	var ne_p := ne.lerp(ne_g, 0.66)
	DrawBatch.colored_polygon(self, PackedVector2Array([sw_p, se_p, se_g, sw_g]), plinth_s)
	DrawBatch.colored_polygon(self, PackedVector2Array([se_p, ne_p, ne_g, se_g]), plinth_e)

	# Dark timber eaves fascia + corner vertical trim.
	draw_line(sw, se, timber, 2.2, true)
	draw_line(se, ne, timber.darkened(0.18), 2.2, true)
	draw_line(sw_p, se_p, timber.lightened(0.08), 1.1, true)

	# Framed miniature windows on South (2) and East (1) walls.
	var lit_mask: int = int(h.lit_mask)
	var win_glow := Color("f5b96b").lerp(Color("ffd98c"), _warmth * 0.5)
	var win_alpha := (0.76 + 0.22 * _warmth) if _is_night else 0.68
	var win_dark := Color(0.18, 0.21, 0.29, 0.72)
	for k in 2:
		var t := 0.30 + float(k) * 0.40
		var wc := sw.lerp(se, t).lerp(sw_g.lerp(se_g, t), 0.32)
		var frame_pts := PackedVector2Array([
			wc + Vector2(-5.2, -6.4), wc + Vector2(5.2, -3.4),
			wc + Vector2(5.2, 6.2), wc + Vector2(-5.2, 3.2),
		])
		var pane_pts := PackedVector2Array([
			wc + Vector2(-3.6, -4.6), wc + Vector2(3.6, -2.4),
			wc + Vector2(3.6, 4.4), wc + Vector2(-3.6, 2.2),
		])
		DrawBatch.colored_polygon(self, frame_pts, timber)
		var is_lit := (lit_mask & (1 << k)) != 0
		DrawBatch.colored_polygon(self, pane_pts, Pal.with_alpha(win_glow, win_alpha) if is_lit else win_dark)
	var ec := se.lerp(ne, 0.5).lerp(se_g.lerp(ne_g, 0.5), 0.32)
	var e_frame := PackedVector2Array([
		ec + Vector2(-4.4, -3.4), ec + Vector2(4.4, -6.0),
		ec + Vector2(4.4, 3.4), ec + Vector2(-4.4, 6.0),
	])
	var e_pane := PackedVector2Array([
		ec + Vector2(-2.9, -2.2), ec + Vector2(2.9, -4.2),
		ec + Vector2(2.9, 2.2), ec + Vector2(-2.9, 4.2),
	])
	DrawBatch.colored_polygon(self, e_frame, timber.darkened(0.15))
	DrawBatch.colored_polygon(self, e_pane, Pal.with_alpha(win_glow, win_alpha * 0.85) if (lit_mask & 4) != 0 else win_dark)

	# Steep pitched terracotta roof (distinctly sloped & ridged so it NEVER looks
	# like a flat playable landing square).
	var roof_pal := [Color("7e473b"), Color("6c423b"), Color("885240")]
	var roof_col: Color = roof_pal[int(h.roof_variant) % roof_pal.size()]
	if _is_night:
		roof_col = roof_col.lerp(Color("24263b"), 0.52 - _warmth * 0.10)
	else:
		roof_col = roof_col.lerp(Color("4f4252"), 0.22)

	var ridge_z := z + 0.62
	var ridge_a: Vector2
	var ridge_b: Vector2
	if int(h.ridge_axis) == 0:
		var mid_y := (a.y + b.y) * 0.5
		var inset_x := minf(0.38, (b.x - a.x) * 0.30)
		ridge_a = _p(Vector2(a.x + inset_x, mid_y), ridge_z)
		ridge_b = _p(Vector2(b.x - inset_x, mid_y), ridge_z)
		DrawBatch.colored_polygon(self, PackedVector2Array([nw, ne, ridge_b, ridge_a]), roof_col.lightened(0.08))
		DrawBatch.colored_polygon(self, PackedVector2Array([sw, ridge_a, ridge_b, se]), roof_col.darkened(0.06))
		DrawBatch.colored_polygon(self, PackedVector2Array([nw, ridge_a, sw]), roof_col.darkened(0.14))
		DrawBatch.colored_polygon(self, PackedVector2Array([ne, se, ridge_b]), roof_col.darkened(0.24))
	else:
		var mid_x := (a.x + b.x) * 0.5
		var inset_y := minf(0.38, (b.y - a.y) * 0.30)
		ridge_a = _p(Vector2(mid_x, a.y + inset_y), ridge_z)
		ridge_b = _p(Vector2(mid_x, b.y - inset_y), ridge_z)
		DrawBatch.colored_polygon(self, PackedVector2Array([nw, ridge_a, ridge_b, sw]), roof_col.lightened(0.06))
		DrawBatch.colored_polygon(self, PackedVector2Array([ne, se, ridge_b, ridge_a]), roof_col.darkened(0.18))
		DrawBatch.colored_polygon(self, PackedVector2Array([nw, ne, ridge_a]), roof_col.lightened(0.10))
		DrawBatch.colored_polygon(self, PackedVector2Array([sw, ridge_b, se]), roof_col.darkened(0.10))
	draw_line(ridge_a, ridge_b, roof_col.lightened(0.22), 1.6, true)


func _draw_festoons() -> void:
	var glow_strength := 0.35 + 0.65 * _warmth
	for link in _festoon_links:
		var pa: Vector2 = link.a
		var pb: Vector2 = link.b
		var phase: float = float(link.phase)
		var prev := pa
		for i in range(1, 7):
			var t := float(i) / 6.0
			var sag := sin(t * PI) * 14.0
			var pt := pa.lerp(pb, t) + Vector2(0.0, sag)
			draw_line(prev, pt, Color(0.14, 0.14, 0.22, 0.65), 1.1, true)
			prev = pt
			if i < 6:
				var fl := 0.82 + 0.18 * sin(_t * 2.8 + phase + float(i))
				var col := Color(1.0, 0.78, 0.42, 0.16 * glow_strength * fl)
				draw_circle(pt + Vector2(0, 2.5), 7.5 + 3.5 * _warmth, col)
				draw_circle(pt + Vector2(0, 2.5), 2.2, Color(1.0, 0.90, 0.64, (0.55 + 0.45 * _warmth) * fl))
