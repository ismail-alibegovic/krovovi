class_name Rooftop
extends Node2D
## Procedural isometric rooftop. Every rooftop is drawn in code from its
## [RooftopDef]: facade + windows, the landable top surface, a centre inlay that
## anchors perfect landings, and style-specific decoration placed only in the
## reserved strips along the far edges so it never hides the landing surface.

var def: RooftopDef
var geometry: RooftopGeometry
enum SarajevoFacade { NONE, MAHALA, BAZAAR, TOWNHOUSE, AVLIJA, DOKSAT }
var sarajevo_facade := SarajevoFacade.NONE
var _rng := RandomNumberGenerator.new()
var _motion: RooftopMotion
var _target_glow: Node2D
var _inlay_strength: float = 1.0
var _pulse: Tween


## The static inlay redraws only when the target changes. Pulse only the
## transparent overlay, not the procedural roof and all its windows.
func set_jump_target(active: bool) -> void:
	_inlay_strength = 1.0 if active else 0.35
	queue_redraw()
	if not active:
		if _pulse != null:
			_pulse.kill()
		if _target_glow != null:
			_target_glow.hide()
		return
	if _target_glow == null:
		_target_glow = Node2D.new()
		_target_glow.draw.connect(_draw_jump_glow)
		add_child(_target_glow)
	_target_glow.show()
	_target_glow.modulate.a = 0.64
	if _pulse != null:
		_pulse.kill()
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_target_glow, "modulate:a", 0.93, 1.0).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(_target_glow, "modulate:a", 0.64, 1.0).set_trans(Tween.TRANS_SINE)


func _draw_jump_glow() -> void:
	var c := geometry.landing_center - geometry.center
	for i in range(3):
		var r := 0.75 + float(i) * 0.14
		var outline := PackedVector2Array([_w(c.x - r, c.y - r), _w(c.x + r, c.y - r), _w(c.x + r, c.y + r), _w(c.x - r, c.y + r), _w(c.x - r, c.y - r)])
		if i == 0:
			_target_glow.draw_colored_polygon(outline.slice(0, 4), _a(Pal.AMBER, 0.20))
		_target_glow.draw_polyline(outline, _a(Pal.AMBER, [0.95, 0.26, 0.11][i]), 3.4 if i == 0 else 2.0, true)


## Street level (z) when the house stands on the continuous city street, or NAN.
## Grounded walls run opaque down to the stone plinth the street decor draws
## (PLINTH units above the street) instead of dissolving into mist.
var street_z := NAN
const PLINTH := 0.3
const STREET_SHADE := Color("2a2530")


func set_grounded(p_street_z: float) -> void:
	if is_nan(p_street_z) and is_nan(street_z) or p_street_z == street_z:
		return
	street_z = p_street_z
	queue_redraw()


func is_grounded() -> bool:
	return not is_nan(street_z) and geometry != null


## Facade height drawn by this roof: to the plinth when grounded.
func wall_depth() -> float:
	if is_grounded():
		return maxf(0.4, geometry.elevation - street_z - PLINTH)
	return def.facade_depth


## Height the painted facade art is laid out on. Grounded walls that end
## above the authored depth squeeze the art (at most to 88%) so doors and
## windows never hang below the wall onto the street.
func art_depth() -> float:
	if is_grounded():
		return clampf(wall_depth() / 0.9, def.facade_depth * 0.88, def.facade_depth)
	return def.facade_depth


## City decor aerial haze (shared material) or null. Decorative only.
func set_haze(mat: Material) -> void:
	material = mat
	if _motion != null and is_instance_valid(_motion):
		_motion.use_parent_material = mat != null


func setup(p_geometry: RooftopGeometry) -> void:
	geometry = p_geometry
	def = geometry.def
	position = Iso.project(geometry.center, geometry.elevation)
	z_index = 0
	_ensure_motion()
	queue_redraw()


func _ready() -> void:
	_ensure_motion()


func _ensure_motion() -> void:
	if sarajevo_facade in [SarajevoFacade.AVLIJA, SarajevoFacade.DOKSAT]:
		return # These two roofs replace the old style-specific decorative prop.
	if def == null or _motion != null and is_instance_valid(_motion):
		return
	if def.style == RooftopDef.Style.FLAT_CHIMNEY or def.style == RooftopDef.Style.GARDEN:
		_motion = RooftopMotion.new()
		_motion.name = "Motion"
		_motion.setup(self)
		add_child(_motion)


# ---------------------------------------------------------------------------
# Small drawing helpers (all coordinates are roof-local ground units)
# ---------------------------------------------------------------------------
func _w(u: float, v: float, z: float = 0.0) -> Vector2:
	return Iso.project(Vector2(u, v), z)


func _poly(pts: Array, col: Color) -> void:
	DrawBatch.colored_polygon(self, PackedVector2Array(pts), col)


func _poly_cols(pts: Array, cols: Array) -> void:
	DrawBatch.polygon(self, PackedVector2Array(pts), PackedColorArray(cols))


func _batch_rect(rect: Rect2, col: Color, filled: bool = true, width: float = -1.0) -> void:
	DrawBatch.rect(self, rect, col, filled, width)


func _batch_colored_polygon(points: PackedVector2Array, col: Color) -> void:
	DrawBatch.colored_polygon(self, points, col)


func _batch_polygon(points: PackedVector2Array, colors: PackedColorArray) -> void:
	DrawBatch.polygon(self, points, colors)


func _line(a: Vector2, b: Vector2, col: Color, width: float = 1.5) -> void:
	draw_line(a, b, col, width, true)


func _polyline(pts: Array, col: Color, width: float, closed: bool = false) -> void:
	var packed := PackedVector2Array(pts)
	if closed and pts.size() > 1:
		packed.append(pts[0])
	draw_polyline(packed, col, width, true)


func _a(col: Color, alpha: float) -> Color:
	return Color(col.r, col.g, col.b, alpha)


func _top_corners() -> Dictionary:
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	return {"T": _w(-hw, -hd), "R": _w(hw, -hd), "B": _w(hw, hd), "L": _w(-hw, hd)}


## A wall point: wall 0 = south (left→bottom edge), wall 1 = east (bottom→right).
## [param s] runs 0..1 along the wall, [param depth] is z units below the roof.
func _wall_point(wall: int, s: float, depth: float) -> Vector2:
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var a: Vector2
	var b: Vector2
	if wall == 0:
		a = _w(-hw, hd)
		b = _w(hw, hd)
	else:
		a = _w(hw, hd)
		b = _w(hw, -hd)
	return a.lerp(b, s) + Vector2(0.0, depth * Iso.Z_SCALE)


func _wall_quad(wall: int, s0: float, d0: float, s1: float, d1: float) -> PackedVector2Array:
	return PackedVector2Array([_wall_point(wall, s0, d0), _wall_point(wall, s1, d0), _wall_point(wall, s1, d1), _wall_point(wall, s0, d1)])


func _wall_poly(wall: int, pts_sd: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts_sd:
		out.append(_wall_point(wall, p.x, p.y))
	return out


## Draw an isometric box whose top face is at [param z_top].
func _draw_box(cu: float, cv: float, hu: float, hv: float, z_top: float, height: float, top_col: Color, south_col: Color, east_col: Color, outline: Color = Color(0, 0, 0, 0)) -> void:
	var drop := Vector2(0.0, height * Iso.Z_SCALE)
	var t0 := _w(cu - hu, cv - hv, z_top)
	var t1 := _w(cu + hu, cv - hv, z_top)
	var t2 := _w(cu + hu, cv + hv, z_top)
	var t3 := _w(cu - hu, cv + hv, z_top)
	_batch_colored_polygon(PackedVector2Array([t3, t2, t2 + drop, t3 + drop]), south_col)
	_batch_colored_polygon(PackedVector2Array([t2, t1, t1 + drop, t2 + drop]), east_col)
	_batch_colored_polygon(PackedVector2Array([t0, t1, t2, t3]), top_col)
	if outline.a > 0.0:
		_polyline([t0, t1, t2, t3], outline, 1.5, true)


# ---------------------------------------------------------------------------
# Main draw
# ---------------------------------------------------------------------------
func _draw() -> void:
	if def == null:
		return
	_rng.seed = 7919 + def.decor_seed * 104729 + int(def.id.hash() % 9973)
	match sarajevo_facade:
		SarajevoFacade.MAHALA: _draw_mahala_facade()
		SarajevoFacade.BAZAAR: _draw_bazaar_facade()
		SarajevoFacade.TOWNHOUSE: _draw_sarajevo_townhouse_facade()
		SarajevoFacade.AVLIJA: _draw_avlija_facade()
		SarajevoFacade.DOKSAT: _draw_doksat_facade()
		_: _draw_facade()
	if def.city_detail == "paris":
		_draw_paris_top()
		_draw_rim()
		return
	if sarajevo_facade == SarajevoFacade.AVLIJA:
		_draw_sarajevo_roof_material(false)
		_draw_rim()
		return
	if sarajevo_facade == SarajevoFacade.DOKSAT:
		_draw_sarajevo_roof_material(true)
		_draw_rim()
		return
	_draw_top_base()
	match def.style:
		RooftopDef.Style.TERRACOTTA:
			_draw_terracotta()
		RooftopDef.Style.TOWNHOUSE:
			_draw_townhouse()
		RooftopDef.Style.FLAT_CHIMNEY:
			_draw_flat_chimney()
		RooftopDef.Style.GARDEN:
			_draw_garden()
		RooftopDef.Style.SKYLIGHT:
			_draw_skylight()
		RooftopDef.Style.TOWER:
			_draw_tower()
	_draw_rim()


# ---------------------------------------------------------------------------
# Facade
# ---------------------------------------------------------------------------
func _draw_facade() -> void:
	if def.city_detail in ["istanbul", "paris"]:
		_draw_reference_facade(def.city_detail == "paris")
		return
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var L := _w(-hw, hd)
	var B := _w(hw, hd)
	var R := _w(hw, -hd)
	var wall := def.wall_color
	var south_col := Pal.mix(wall, Pal.CREAM, 0.07)
	var east_col := Pal.mix(wall, Pal.CHARCOAL, 0.28)
	var haze := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35)

	_draw_wall_fade(L, B, south_col, haze)
	_draw_wall_fade(B, R, east_col, haze)

	# Eave shadow right under the roof edge.
	_draw_eave_shadow(L, B)
	_draw_eave_shadow(B, R)

	# Windows and per-style facade features.
	_draw_facade_windows()
	_draw_facade_details()


## Mahala review: artwork is made in the rigid wall planes. The small
## eave and oriel offsets are decorative canvas coordinates below the roof,
## not offsets to the roof mesh, camera, character or landing geometry.
func _draw_mahala_facade() -> void:
	var c := _top_corners()
	var shade := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35)
	_draw_wall_fade(c.L, c.B, Color("d6c1a4"), shade)
	_draw_wall_fade(c.B, c.R, Color("aa9380"), shade)
	for side in 2:
		var front := side == 0
		var origin := _wall_point(side, 0.0, 0.0)
		var axis := (_wall_point(side, 1.0, 0.0) - origin) / 100.0
		var down := Vector2(0.0, Iso.Z_SCALE / 100.0)
		var face := Transform2D(axis, down, origin)
		draw_set_transform_matrix(face)

		var timber := Color("70503a") if front else Color("563b31")
		var dark := Color("3d2b27") if front else Color("302323")
		var ochre := Color("b48659") if front else Color("97704d")
		var plaster := Color("d5c0a1") if front else Color("ac947f")
		# Lime plaster and a masonry plinth. Keep every block on its wall plane.
		_batch_rect(Rect2(0, 73, 100, 150), plaster)
		for n in 52:
			var x := float((n * 47 + side * 11) % 97) + 1.0
			var y := float((n * 29 + side * 5) % 87) + 133.0
			var mark := plaster.darkened(0.15) if n % 3 != 0 else plaster.lightened(0.18)
			_batch_rect(Rect2(x, y, 0.5 + float(n % 4) * 0.32, 1.1 + float(n % 3)), _a(mark, 0.20))
		_mahala_masonry(plaster, 214.0, 2)
		_batch_rect(Rect2(0, 212, 100, 3), _a(dark, 0.20))

		# Recess behind the timber oriel, its underside and wooden brackets.
		_batch_rect(Rect2(0, 110, 100, 31), _a(dark, 0.19))
		for x in [9.0, 33.0, 66.0, 91.0]:
			_batch_colored_polygon(PackedVector2Array([Vector2(x - 2.0, 112), Vector2(x + 2.0, 112),
				Vector2(x + 1.15, 129), Vector2(x - 0.3, 139), Vector2(x - 1.7, 138)]), dark)
			draw_line(Vector2(x - 1.1, 119), Vector2(x - 0.4, 135), ochre.darkened(0.34), 0.45)

		var cladding := face
		cladding.origin += Vector2(-1.4 if front else 1.4, 2.0)
		draw_set_transform_matrix(cladding)
		_batch_rect(Rect2(0.4, 18, 99.2, 99), timber)
		for i in range(1, 31):
			var x := float(i) * 100.0 / 31.0
			draw_line(Vector2(x, 26), Vector2(x, 115), _a(dark, 0.31), 0.37)
			if i % 3 == 0:
				draw_line(Vector2(x + 0.42, 29), Vector2(x + 0.42, 110), _a(ochre, 0.26), 0.23)
		_batch_rect(Rect2(0.4, 109, 99.2, 15), dark)
		_batch_rect(Rect2(0.4, 110, 99.2, 2.9), ochre.darkened(0.26))
		_batch_rect(Rect2(1, 122, 98, 2.65), timber.lightened(0.10))
		var bays := PackedFloat32Array([14, 38, 62, 86]) if front else PackedFloat32Array([18, 50, 82])
		for i in bays.size():
			_mahala_window(Rect2(bays[i] - 7.5, 39, 15, 59), i != 1, dark, ochre)
		for i in range(1, bays.size()):
			var x := (bays[i - 1] + bays[i]) * 0.5
			_batch_rect(Rect2(x - 0.65, 30, 1.3, 78), dark)
			_batch_rect(Rect2(x + 0.50, 32, 0.5, 74), _a(ochre, 0.61))

		draw_set_transform_matrix(face)
		# An unbroken clay-tile band hugs the original eave; only painted depth.
		_mahala_eave(timber, dark, front)
		if front:
			_mahala_window(Rect2(17, 148, 12, 42), false, dark, ochre)
			_mahala_window(Rect2(72, 148, 12, 42), true, dark, ochre)
			_mahala_door(dark, timber, plaster, ochre)
			_mahala_planter(78.0, 191.0, ochre)
			_mahala_vine(9.0, 205.0)
		else:
			_mahala_window(Rect2(23, 150, 14, 42), false, dark, ochre)
			_mahala_window(Rect2(63, 150, 14, 42), true, dark, ochre)
			_mahala_planter(69.5, 193.0, ochre)
		draw_set_transform_matrix(Transform2D.IDENTITY)


func _mahala_eave(timber: Color, dark: Color, front: bool) -> void:
	_batch_rect(Rect2(0.0, 12, 100.0, 18), dark)
	_batch_rect(Rect2(0.0, 24, 100.0, 5), timber)
	_batch_rect(Rect2(0.0, 26, 100.0, 3.6), timber.lightened(0.13))
	var clay := Color("a85437") if front else Color("814331")
	var count := 29 if front else 24
	var span := 100.0 / float(count)
	for i in count:
		var x := float(i) * span
		var tile := clay.lightened(float((i * 7) % 5) * 0.038)
		var points := PackedVector2Array([Vector2(x, 1.4), Vector2(x + span, 1.4),
			Vector2(x + span - 0.16, 14), Vector2(x + span * 0.64, 19.5),
			Vector2(x + span * 0.25, 19.5), Vector2(x + 0.1, 15)])
		_batch_colored_polygon(points, tile)
		draw_line(Vector2(x + span * 0.25, 4), Vector2(x + span * 0.28, 16.8), tile.lightened(0.25), 0.48)
		draw_line(Vector2(x + span - 0.10, 3), Vector2(x + span - 0.18, 14.5), clay.darkened(0.32), 0.37)
	_batch_rect(Rect2(0, 3.0, 100, 2.5), _a(clay.lightened(0.30), 0.66))


func _mahala_masonry(plaster: Color, height: float, rows: int) -> void:
	var mortar := plaster.darkened(0.43)
	for row in rows:
		var y := height + float(row) * 15.0
		_batch_rect(Rect2(0, y, 100, 14), _a(mortar, 0.84 - 0.09 * float(row)))
		for i in range(-1, 13):
			var offset := 4.3 if row % 2 != 0 else 0.0
			var left := clampf(float(i) * 8.55 + offset + 0.52, 0.3, 99.7)
			var right := clampf(float(i + 1) * 8.55 + offset - 0.32, 0.3, 99.7)
			if right <= left:
				continue
			var color := plaster.darkened(0.255 + float((i * i + 3 * row) % 6) * 0.024)
			_batch_rect(Rect2(left, y + 1.25, right - left, 11.95), color)
			_batch_rect(Rect2(left + 0.15, y + 1.38, maxf(0.0, right - left - 0.30), 1.45), color.lightened(0.16))


func _mahala_arch_path(center: float, half: float, spring: float, rise: float, bottom: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(center - half, bottom), Vector2(center - half, spring)])
	for i in range(1, 13):
		var a := PI * (1.0 - float(i) / 12.0)
		points.append(Vector2(center + cos(a) * half, spring - sin(a) * rise))
	points.append(Vector2(center + half, bottom))
	return points


func _mahala_door(dark: Color, timber: Color, plaster: Color, ochre: Color) -> void:
	var frame := _mahala_arch_path(50.0, 11.1, 168.0, 28.0, 239.0)
	_batch_colored_polygon(frame, plaster.darkened(0.30))
	_batch_colored_polygon(_mahala_arch_path(50.0, 8.65, 170.0, 23.0, 237.5), dark)
	_batch_colored_polygon(_mahala_arch_path(50.0, 7.3, 170.5, 19.5, 235.5), timber.darkened(0.12))
	for i in range(1, frame.size() - 2, 2):
		var edge := frame[i]
		var toward := edge.lerp(Vector2(50.0, 172.0), 0.22)
		draw_line(edge, toward, _a(dark, 0.65), 0.42)
	for x in [45.2, 47.6, 50.0, 52.4, 54.8]:
		var y := 170.5 - 19.0 * sqrt(maxf(0.0, 1.0 - pow((x - 50.0) / 7.4, 2)))
		draw_line(Vector2(x, y + 2.9), Vector2(x, 234.0), _a(dark, 0.8), 0.46)
	_batch_rect(Rect2(43, 229.5, 14, 2.4), _a(ochre, 0.43))
	_batch_rect(Rect2(53.7, 196, 1.35, 3.65), Color("edc38b"))
	_batch_rect(Rect2(38.4, 236.5, 23.2, 6.2), plaster.darkened(0.19))
	_batch_rect(Rect2(39.6, 236.0, 20.8, 2.3), plaster.lightened(0.16))
	# Small amber porch lamp.
	_batch_rect(Rect2(34.0, 171, 2.8, 15), dark)
	_batch_rect(Rect2(34.45, 173, 1.9, 8), Color("f2bd73"))
	_batch_rect(Rect2(33.6, 169.1, 3.6, 4.0), dark)


func _mahala_window(r: Rect2, lit: bool, dark: Color, ochre: Color) -> void:
	_batch_rect(Rect2(r.position + Vector2(0.6, 2.4), r.size + Vector2(0.7, 2.2)), _a(dark, 0.32))
	_batch_rect(r.grow(1.1), dark)
	_batch_rect(r, ochre.darkened(0.08))
	var glass := r.grow(-1.15)
	_batch_rect(glass, Color("d99555") if lit else Color("414653"))
	if lit:
		var reflection := Rect2(glass.position + Vector2(1, 4), Vector2(glass.size.x * 0.70, glass.size.y - 8.0))
		_batch_rect(reflection, _a(Color("f8c580"), 0.58))
	for j in [1, 2]:
		var x := glass.position.x + glass.size.x * float(j) / 3.0
		_batch_rect(Rect2(x, glass.position.y, 0.72, glass.size.y), dark)
	var middle := glass.get_center().y
	_batch_rect(Rect2(glass.position.x, middle - 1.4, glass.size.x, 2.5), dark)
	_batch_rect(Rect2(r.position.x - 1.0, r.end.y - 0.4, r.size.x + 2.0, 4.7), ochre.darkened(0.24))
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), ochre.lightened(0.17), 0.55)


func _mahala_planter(x: float, y: float, timber: Color) -> void:
	_batch_rect(Rect2(x - 7.8, y, 15.6, 6.3), timber.darkened(0.40))
	_batch_rect(Rect2(x - 7.9, y + 0.35, 15.8, 1.4), timber.darkened(0.14))
	for i in 10:
		var u := x - 6.9 + float(i) * 1.46
		var rise := 4.0 + float((i * 7) % 5) * 1.6
		_mahala_leaf(Vector2(u, y - rise), 0.95, 3.2, Color("65744a"))
		if i % 2 == 0:
			_mahala_leaf(Vector2(u + 0.3, y - rise - 1.7), 0.75, 2.0, Color("cb7d61"))


func _mahala_vine(x: float, y: float) -> void:
	var previous := Vector2(x, y + 24.0)
	for i in 14:
		var k := float(i)
		var stem := Vector2(x + sin(k * 0.69) * 2.9 + k * 0.24, y + 24.0 - k * 4.35)
		draw_line(previous, stem, Color("554b36"), 0.72)
		for side in [-1.0, 1.0]:
			var leaf := stem + Vector2(side * (0.9 + float(i % 4) * 0.42), -1.9)
			_mahala_leaf(leaf, 0.83 + float(i % 3) * 0.28, 3.4, Color("5b6644").lightened(float(i % 5) * 0.035))
		previous = stem


func _mahala_leaf(c: Vector2, w: float, h: float, color: Color) -> void:
	_batch_colored_polygon(PackedVector2Array([c + Vector2(-w, 0), c + Vector2(-w * 0.59, -h * 0.7),
		c + Vector2(w * 0.18, -h), c + Vector2(w, -h * 0.28), c + Vector2(w * 0.83, h * 0.37),
		c + Vector2(-w * 0.12, h * 0.57)]), color)


## Draw only in existing wall planes. Different vertical budgets make
## a low shop and a two-storey townhouse legible without moving the jump plane.
func _sarajevo_wall_plane(side: int, depth_ratio: float) -> Transform2D:
	var origin := _wall_point(side, 0.0, 0.0)
	var axis := (_wall_point(side, 1.0, 0.0) - origin) / 100.0
	return Transform2D(axis, Vector2(0.0, art_depth() * Iso.Z_SCALE * depth_ratio / 250.0), origin)


func _draw_bazaar_facade() -> void:
	var corners := _top_corners()
	var dusk := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35)
	_draw_wall_fade(corners.L, corners.B, Color("c5a68a"), dusk)
	_draw_wall_fade(corners.B, corners.R, Color("a48773"), dusk)
	for side in 2:
		var front := side == 0
		draw_set_transform_matrix(_sarajevo_wall_plane(side, 0.81))
		var wood := Color("694635") if front else Color("51372c")
		var shade := Color("3d2a24") if front else Color("322320")
		var amber := Color("b58355") if front else Color("936b48")
		var lime := Color("cfb79b") if front else Color("a8917d")
		_batch_rect(Rect2(0, 24, 100, 191), lime)
		_mahala_masonry(lime, 211.0, 2)
		if front:
			# Shopfront: recessed illuminated glass, a display ledge and central door.
			_batch_rect(Rect2(4, 37, 92, 174), shade)
			_batch_rect(Rect2(5, 40, 90, 165), wood)
			for x in [9.0, 60.0]:
				_bazaar_display(x, 31.0, shade, amber)
			_batch_rect(Rect2(41, 71, 18, 140), shade)
			_batch_rect(Rect2(43, 74, 14, 137), wood.darkened(0.13))
			_batch_rect(Rect2(45, 98, 10, 67), Color("b77d49"))
			_batch_rect(Rect2(45.9, 103, 8.2, 56), Color("e4b173"))
			_batch_rect(Rect2(53, 168, 1.5, 5.3), Color("f2c887"))
			_batch_rect(Rect2(38, 207, 24, 6.1), lime.darkened(0.16))
			# Quiet copper-shop sign: no fabricated lettering or UI.
			_batch_rect(Rect2(31, 49, 38, 13), shade)
			_batch_rect(Rect2(35, 51, 30, 1.5), amber)
			_batch_rect(Rect2(44, 56, 12, 1.4), amber)
		else:
			_mahala_window(Rect2(57, 65, 14, 89), true, shade, amber)
			_mahala_window(Rect2(78, 65, 14, 89), false, shade, amber)
			_bazaar_kilim(17, 95, 20, 95)
			_batch_rect(Rect2(7, 200, 27, 7), wood)
			for x in [9.0, 30.0]:
				_batch_rect(Rect2(x, 207, 2.1, 14), shade)
		_mahala_eave(wood, shade, front)
		draw_set_transform_matrix(Transform2D.IDENTITY)


func _bazaar_display(x: float, w: float, shade: Color, amber: Color) -> void:
	_batch_rect(Rect2(x - 1, 72, w + 2, 126), shade)
	_batch_rect(Rect2(x, 75, w, 112), Color("b27343"))
	_batch_rect(Rect2(x + 1, 82, w - 2, 94), Color("d09452"))
	for i in 5:
		var u := x + 3.6 + float(i) * (w - 7.2) / 4.0
		var size := 6.0 + float((i * 3) % 5) * 2.0
		_bazaar_pot(Vector2(u, 167.0), 1.8 + float(i % 2) * 0.4, size)
	for i in 4:
		var u := x + 4.5 + float(i) * (w - 9.0) / 3.0
		_bazaar_pot(Vector2(u, 130.0), 1.55, 7.5 + float(i % 3) * 2.0)
	_batch_rect(Rect2(x, 130, w, 3), shade)
	_batch_rect(Rect2(x, 167, w, 3.6), shade)
	for i in [1, 2]:
		_batch_rect(Rect2(x + w * float(i) / 3.0, 76, 1.1, 103), shade)
	_batch_rect(Rect2(x - 1.4, 182, w + 2.8, 7), amber.darkened(0.19))


func _bazaar_pot(center: Vector2, w: float, h: float) -> void:
	var p := PackedVector2Array([center + Vector2(-w * 0.72, 0), center + Vector2(-w, -h * 0.42),
		center + Vector2(-w * 0.38, -h * 0.76), center + Vector2(-w * 0.39, -h),
		center + Vector2(w * 0.39, -h), center + Vector2(w * 0.38, -h * 0.76),
		center + Vector2(w, -h * 0.46), center + Vector2(w * 0.73, 0)])
	_batch_colored_polygon(p, Color("795035"))
	draw_line(center + Vector2(-w * 0.46, -h * 0.42), center + Vector2(-w * 0.34, -h * 0.15),
		Color("f0bf76"), 0.60)


func _bazaar_kilim(x: float, y: float, w: float, h: float) -> void:
	_batch_rect(Rect2(x - 1, y - 3, w + 2, h + 4), Color("563931"))
	_batch_rect(Rect2(x, y, w, h), Color("86493d"))
	var border := Color("c79863")
	_batch_rect(Rect2(x + 1.3, y + 4, w - 2.6, h - 8), border, false, 0.78)
	for i in 3:
		var c := Vector2(x + w / 2.0, y + 19.0 + float(i) * 26.0)
		_batch_colored_polygon(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(0, -10),
			c + Vector2(5, 0), c + Vector2(0, 10)]), border)
		_batch_colored_polygon(PackedVector2Array([c + Vector2(-2, 0), c + Vector2(0, -5),
			c + Vector2(2, 0), c + Vector2(0, 5)]), Color("5c6251"))
	for i in 10:
		draw_line(Vector2(x + float(i) * w / 10.0, y + h), Vector2(x + float(i) * w / 10.0, y + h + 3.4), border, 0.35)


func _draw_sarajevo_townhouse_facade() -> void:
	var corners := _top_corners()
	var dusk := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35)
	_draw_wall_fade(corners.L, corners.B, Color("a9a593"), dusk)
	_draw_wall_fade(corners.B, corners.R, Color("878576"), dusk)
	for side in 2:
		var front := side == 0
		draw_set_transform_matrix(_sarajevo_wall_plane(side, 0.90))
		var sage := Color("8c9181") if front else Color("72786d")
		var stone := Color("c2a98a") if front else Color("9b876f")
		var dark := Color("5b5146") if front else Color("49433c")
		var trim := stone.lightened(0.18)
		_batch_rect(Rect2(0, 16, 100, 208), sage)
		_batch_rect(Rect2(0, 131, 100, 103), stone.darkened(0.08))
		# Limestone courses and corner quoins for a taller, distinct street face.
		for y in [146, 166, 186, 207, 225]:
			_batch_rect(Rect2(0, y, 100, 1.6), _a(dark, 0.36))
		for i in 9:
			var y := 28.0 + float(i) * 22.3
			var width := 6.7 if i % 2 == 0 else 4.9
			_batch_rect(Rect2(0.2, y, width, 19.0), stone)
			_batch_rect(Rect2(99.8 - width, y, width, 19.0), stone)
			_batch_rect(Rect2(0.2, y, width, 2.0), trim)
			_batch_rect(Rect2(99.8 - width, y, width, 2.0), trim)
		for y in [15.0, 118.0]:
			_batch_rect(Rect2(0, y, 100, 10.0), dark)
			_batch_rect(Rect2(0, y + 1.5, 100, 4.8), stone)
			_batch_rect(Rect2(0, y + 1, 100, 2), trim)
		_batch_rect(Rect2(0, 231, 100, 8.3), dark)
		_batch_rect(Rect2(0, 230, 100, 3.0), stone)
		var bays := PackedFloat32Array([17, 39, 61, 83]) if front else PackedFloat32Array([19, 50, 81])
		for i in bays.size():
			var x := bays[i]
			_townhouse_window(x, 42, 6.5, 63, i != 1, stone, dark)
			if i % 2 == 0:
				_mahala_planter(x, 106.0, stone)
		if front:
			_townhouse_window(21, 154, 7.7, 55, true, stone, dark)
			_townhouse_window(79, 154, 7.7, 55, false, stone, dark)
			_batch_colored_polygon(_mahala_arch_path(50, 11, 167, 28, 231), trim)
			_batch_colored_polygon(_mahala_arch_path(50, 8.6, 169, 24, 228), dark)
			_batch_rect(Rect2(43, 181, 14, 47), Color("6b4936"))
			_batch_rect(Rect2(49.8, 183, 0.65, 43), dark)
			_batch_rect(Rect2(51, 204, 1.2, 4), Color("dbaf6d"))
		else:
			for x in [20.0, 50.0, 80.0]:
				_townhouse_window(x, 155, 7.4, 53, x != 50.0, stone, dark)
		draw_set_transform_matrix(Transform2D.IDENTITY)


func _townhouse_window(x: float, y: float, half: float, h: float, lit: bool, stone: Color, dark: Color) -> void:
	var spring := y + 15.0
	_batch_colored_polygon(_mahala_arch_path(x, half + 1.6, spring, 18, y + h + 4.2), stone.lightened(0.11))
	_batch_colored_polygon(_mahala_arch_path(x, half, spring + 1.4, 14, y + h + 1.2), dark)
	_batch_colored_polygon(_mahala_arch_path(x, half - 1.05, spring + 3.2, 11.5, y + h - 1.0),
		Color("dea165") if lit else Color("54565d"))
	_batch_rect(Rect2(x - 0.40, spring - 6, 0.80, h - 8.0), dark)
	_batch_rect(Rect2(x - half + 0.7, y + h * 0.53, half * 2.0 - 1.4, 2.5), dark)
	_batch_rect(Rect2(x - half - 2.0, y + h + 2.2, half * 2.0 + 4.0, 5), stone.lightened(0.18))
	_batch_rect(Rect2(x - half - 1.8, y + h + 7.2, half * 2.0 + 3.6, 2.2), dark)


## Light stone courtyard wall and low heavy timber gate. Everything is
## drawn inside the original facade. The roof above remains one clear plane.
func _draw_avlija_facade() -> void:
	var c := _top_corners()
	var dusk := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35)
	_draw_wall_fade(c.L, c.B, Color("cbbba4"), dusk)
	_draw_wall_fade(c.B, c.R, Color("998976"), dusk)
	for side in 2:
		var front := side == 0
		draw_set_transform_matrix(_sarajevo_wall_plane(side, 0.90))
		var stone := Color("c0ac91") if front else Color("9b8b77")
		var light := stone.lightened(0.14)
		var dark := Color("534139") if front else Color("43352e")
		var wood := Color("72513e") if front else Color("5c4030")
		_batch_rect(Rect2(0, 17, 100, 166), stone.lightened(0.07))
		for i in 60:
			var u := float((i * 37) % 96) + 1.5
			var v := 43.0 + float((i * 47) % 130)
			_batch_rect(Rect2(u, v, 0.75 + float(i % 4) * 0.38, 1.2 + float(i % 3)), _a(dark, 0.10))
		_batch_rect(Rect2(0, 19, 100, 13), stone.darkened(0.20))
		_batch_rect(Rect2(0, 19, 100, 3.0), light)
		_batch_rect(Rect2(0, 28, 100, 4.0), _a(dark, 0.44))
		_mahala_masonry(stone, 181.0, 4)
		if front:
			_batch_colored_polygon(_mahala_arch_path(46, 24, 132, 54, 237), stone.darkened(0.24))
			_batch_colored_polygon(_mahala_arch_path(46, 21, 133, 48, 233), light)
			_batch_colored_polygon(_mahala_arch_path(46, 17.3, 136, 39, 232), dark)
			_batch_colored_polygon(_mahala_arch_path(46, 15.4, 138, 37, 229), wood)
			for j in range(1, 9):
				var b := -14.0 + float(j) * 3.2
				var crown := 138.0 - 36.0 * sqrt(maxf(0, 1.0 - pow(b / 15.1, 2)))
				_batch_rect(Rect2(46.0 + b, crown, 0.63, 228.0 - crown), dark)
			_batch_rect(Rect2(44.9, 104, 1.7, 125), dark)
			_batch_rect(Rect2(31, 172, 30, 4.4), dark.lightened(0.08))
			_batch_rect(Rect2(43.6, 174, 1.45, 8.5), Color("d8a976"))
			_batch_rect(Rect2(47.4, 174, 1.45, 8.5), Color("d8a976"))
			_mahala_vine(85.0, 198.0)
		else:
			for x in [29.0, 70.0]:
				_mahala_window(Rect2(x - 5.7, 75, 11.4, 55), true, dark, wood.lightened(0.28))
			_mahala_vine(12.0, 195.0)
			_mahala_vine(80.0, 211.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)


## Different silhouette from the approved Mahala: a single enclosed timber
## bay on the corner, with open plaster spanning the rest of each wall.
func _draw_doksat_facade() -> void:
	var c := _top_corners()
	var dusk := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35)
	_draw_wall_fade(c.L, c.B, Color("c8b99b"), dusk)
	_draw_wall_fade(c.B, c.R, Color("a28d77"), dusk)
	for side in 2:
		var front := side == 0
		var face := _sarajevo_wall_plane(side, 0.90)
		draw_set_transform_matrix(face)
		var plaster := Color("d0b899") if front else Color("a58b75")
		var fir := Color("77503a") if front else Color("5d3c31")
		var dark := Color("422b26") if front else Color("362723")
		var frame := Color("af855e") if front else Color("927053")
		_batch_rect(Rect2(0, 16, 100, 197), plaster)
		_mahala_masonry(plaster, 211.0, 2)
		_batch_rect(Rect2(0, 20, 100, 9), dark)
		_batch_rect(Rect2(0, 20, 100, 2.9), fir.lightened(0.18))
		var left := 51.0 if front else 0.0
		var right := 100.0 if front else 65.0
		_batch_rect(Rect2(left - 1.0, 103, right - left + 1.0, 40), _a(dark, 0.25))
		var ornament := face
		ornament.origin += Vector2(-1.1 if front else 1.1, 3.0)
		draw_set_transform_matrix(ornament)
		_batch_rect(Rect2(left, 38, right - left, 84), fir)
		_batch_rect(Rect2(left, 34, right - left, 10), dark)
		_batch_rect(Rect2(left, 111, right - left, 12), dark)
		_batch_rect(Rect2(left, 113, right - left, 2.6), frame)
		for i in range(1, 15):
			var x := lerpf(left, right, float(i) / 15.0)
			_batch_rect(Rect2(x, 44, 0.41, 66), _a(dark, 0.48))
		for i in 2:
			var x := lerpf(left + 4.5, right - 4.5, float(i + 1) / 3.0)
			_mahala_window(Rect2(x - 7.3, 49, 14.6, 52), true, dark, frame)
			_batch_colored_polygon(PackedVector2Array([Vector2(x - 2.6, 122), Vector2(x + 2.6, 122),
				Vector2(x + 0.9, 139), Vector2(x - 1.0, 143)]), dark)
		draw_set_transform_matrix(face)
		_mahala_window(Rect2(16.0 if front else 79.0, 59, 12.0, 49), false, dark, frame)
		_mahala_window(Rect2(14.0 if front else 70.0, 152, 13.0, 44), true, dark, frame)
		_mahala_planter(20.0 if front else 77.0, 196.0, fir)
		if front:
			_mahala_door(dark, fir, plaster, frame)
			_mahala_window(Rect2(76.0, 153, 12.0, 45), false, dark, frame)
		else:
			_mahala_window(Rect2(29.0, 153, 12.0, 45), false, dark, frame)
		draw_set_transform_matrix(Transform2D.IDENTITY)


## Flat stone slabs versus dark slate strips. Patterning is entirely
## coplanar and kept inside the real top bounds, leaving the landing marker
## at the authoritative centre with the same intensity and world position.
func _draw_sarajevo_roof_material(slate: bool) -> void:
	var r := def.top_rect_local()
	var base := Color("58646c") if slate else Color("b5a697")
	_batch_colored_polygon(_clipped_cell(r, r.position.x, r.end.x, r.position.y, r.end.y), base)
	var row_h := 0.34 if slate else 0.67
	var cell_w := 0.75 if slate else 1.05
	var rows := ceili(r.size.y / row_h)
	var cols := ceili(r.size.x / cell_w) + 2
	for row in rows:
		var y := r.position.y + float(row) * row_h
		for col in cols:
			var x := r.position.x + (float(col) - 0.5 * float(row % 2)) * cell_w
			var cell := _clipped_cell(r, x + 0.012, x + cell_w - 0.016, y + 0.012, y + row_h - 0.015)
			if cell.size() < 4:
				continue
			var tone := float((row * 53 + col * 17) % 9) / 8.0
			var tile := base.lerp(base.lightened(0.17), tone).lerp(base.darkened(0.28), 0.11)
			_batch_colored_polygon(cell, tile)
			draw_polyline(PackedVector2Array([cell[0], cell[1]]), _a(base.darkened(0.34), 0.63), 1.02, true)
			if not slate:
				draw_polyline(PackedVector2Array([cell[1], cell[2], cell[3]]), _a(base.lightened(0.25), 0.53), 0.98, true)
	# Shallow colour trim, no added height or non-walkable obstacles.
	for band in [
		Rect2(r.position, Vector2(r.size.x, 0.135)),
		Rect2(r.position, Vector2(0.135, r.size.y))]:
		_batch_colored_polygon(_clipped_cell(r, band.position.x, band.end.x, band.position.y, band.end.y),
			base.darkened(0.20) if slate else Color("966750"))
	var marker := geometry.landing_center - geometry.center
	_draw_inlay_square(marker, 0.52, 0.30, _a(Pal.CREAM, 0.66), base.darkened(0.25), Pal.CREAM)


## The supplied building references are interpreted on the original wall planes.
## No decorations are added to the playable roof or to collision geometry.
func _draw_reference_facade(paris: bool) -> void:
	var corners := _top_corners()
	var variant := geometry.step_index % 3
	var main_color: Color
	if paris:
		main_color = [Color("c4aa8e"), Color("a66c60"), Color("ac9b87")][variant]
	else:
		main_color = [Color("586973"), Color("667269"), Color("795b4e")][variant]
	var stone := Color("b3a18b") if paris else Color("a7977f")
	var shade := Pal.mix(Pal.LAVENDER, Pal.TWILIGHT, 0.35)
	_draw_wall_fade(corners.L, corners.B, main_color, shade)
	_draw_wall_fade(corners.B, corners.R, main_color.darkened(0.24), shade)
	for side in 2:
		var face := _sarajevo_wall_plane(side, 0.88)
		draw_set_transform_matrix(face)
		var color := main_color if side == 0 else main_color.darkened(0.24)
		var trim := stone.lightened(0.16) if side == 0 else stone.darkened(0.11)
		var dark := Color("514038") if paris else Color("303941")
		var frame := trim if paris else trim.lerp(color, 0.44)
		_batch_rect(Rect2(0, 12, 100, 219), color)
		_batch_rect(Rect2(0, 187, 100, 57), trim.darkened(0.22))
		for row in 3:
			var yy := 188.0 + float(row)*18.0
			_batch_rect(Rect2(0, yy, 100, 1.6), _a(dark, 0.45))
			for k in range(1, 8):
				var xx := float(k)*13.0 - float(row % 2)*6.0
				_batch_rect(Rect2(xx, yy, 0.65, 17), _a(dark, 0.32))
		if paris:
			# Zinc mansard band with dormers above a stone cornice (decorative,
			# on the wall plane below the roof rim; the landing top is unchanged).
			_draw_paris_mansard(side, variant, trim, dark)
			# Continuous cornice, corner quoins and a measured iron balcony rhythm.
			for j in 9:
				var y := 42.0 + j*15.4
				var width := 5.9 if j % 2 == 0 else 4.2
				_batch_rect(Rect2(0, y, width, 15.6), trim.darkened(0.08))
				_batch_rect(Rect2(100-width, y, width, 15.6), trim.darkened(0.08))
			for x in range(6, 100, 7):
				_batch_rect(Rect2(x, 42, 2.5, 3.6), trim.darkened(0.28))
		else:
			# Painted boards; the timber bay itself projects from the wall and
			# is drawn after the wall planes (_draw_istanbul_bay).
			for y in range(31, 186, 8):
				_batch_rect(Rect2(0, y, 100, 1.35), _a(dark, 0.47))
				_batch_rect(Rect2(0, y+1.4, 100, 0.8), _a(color.lightened(0.31), 0.55))
		for y in ([119.0, 183.0] if paris else [12.0, 119.0, 183.0]):
			_batch_rect(Rect2(0, y, 100, 8), dark)
			_batch_rect(Rect2(0, y, 100, 3.2), trim)
		for i in 3:
			var x := 18.5 + i*31.5
			var lit := (i + variant + side) % 3 != 2
			if paris:
				_townhouse_window(x, 46, 6.8, 49, lit, trim, dark)
				_draw_reference_iron(x, 92.0, 10.1, dark)
			else:
				_mahala_window(Rect2(x-7.2, 50, 14.4, 48), lit, dark, frame)
		if side == 0:
			var arch := _mahala_arch_path(50, 11.8, 166, 27, 231)
			_batch_colored_polygon(arch, trim)
			_batch_colored_polygon(_mahala_arch_path(50, 8.6, 168, 20, 229), dark)
			_batch_rect(Rect2(43.3, 174, 13.4, 54), Color("624638") if not paris else dark.lightened(0.14))
			_batch_rect(Rect2(49.8, 174, 0.55, 53), dark)
			_batch_rect(Rect2(52.2, 201, 0.78, 3.8), Color("dcb174"))
			if not paris and variant != 2:
				_mahala_vine(80.0, 208.0)
			for x in [19.0, 81.0]:
				_mahala_window(Rect2(x-5.6, 141, 11.2, 44), x < 50, dark, frame)
		else:
			for x in [19.0, 50.0, 81.0]:
				_mahala_window(Rect2(x-5.6, 144, 11.2, 43), x != 50.0, dark, frame)
		_batch_rect(Rect2(0, 232, 100, 4.2), _a(dark, 0.53))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if not paris:
		_draw_istanbul_bay(variant, main_color)


## Paris top storey: zinc mansard with dormer windows, then a stone cornice.
## Wall-plane coordinates (x 0..100 along the wall, y down from the rim).
func _draw_paris_mansard(side: int, variant: int, trim: Color, dark: Color) -> void:
	var zinc := Color("6b727f") if side == 0 else Color("596070")
	_batch_rect(Rect2(0, 0, 100, 37), zinc)
	for x in range(4, 100, 6):
		_batch_rect(Rect2(x, 0, 0.7, 37), _a(zinc.darkened(0.35), 0.7))
		_batch_rect(Rect2(x + 0.8, 0, 0.5, 37), _a(zinc.lightened(0.28), 0.45))
	_batch_rect(Rect2(0, 0, 100, 2.4), zinc.lightened(0.24))
	for i in 3:
		var x := 18.5 + i * 31.5
		var lit := (i + variant + side + 1) % 3 != 0
		_batch_rect(Rect2(x - 6.6, 11, 13.2, 23), zinc.lightened(0.12))
		_batch_colored_polygon(PackedVector2Array([Vector2(x - 8.2, 11.5), Vector2(x + 8.2, 11.5), Vector2(x, 4.5)]), trim.darkened(0.10))
		_batch_rect(Rect2(x - 4.6, 14.5, 9.2, 17.5), dark)
		_batch_rect(Rect2(x - 3.5, 15.5, 7.0, 15.5), Color("f2c27c") if lit else Color("3a4252"))
		_batch_rect(Rect2(x - 0.3, 15.5, 0.6, 15.5), _a(dark, 0.8))
		_batch_rect(Rect2(x - 3.5, 22.5, 7.0, 0.6), _a(dark, 0.6))
	# Cornice under the mansard.
	_batch_rect(Rect2(0, 36, 100, 4.0), trim.lightened(0.08))
	_batch_rect(Rect2(0, 40, 100, 2.0), _a(dark, 0.55))


## Istanbul timber bay window (cumba): a closed box that projects from the
## upper storey with brackets underneath. Decorative only: it sits below the
## roof rim in canvas space and never on the landing surface.
func _draw_istanbul_bay(variant: int, wall_color: Color) -> void:
	var side := 1 if variant == 1 else 0
	var s0 := 0.52 if side == 0 else 0.04
	var s1 := 0.97 if side == 0 else 0.49
	var depth_of := func(y: float) -> float: return y * art_depth() * 0.88 / 250.0
	var y0 := 36.0
	var y1 := 112.0
	var proj := 0.24
	var off := Iso.project(Vector2(0, proj) if side == 0 else Vector2(proj, 0)) - Iso.project(Vector2.ZERO)
	var w := func(t: float, y: float) -> Vector2: return _wall_point(side, t, depth_of.call(y))
	var timber: Color = [Color("b98352"), Color("8f4f3e"), Color("c9b08a")][variant]
	var dark := Color("2f2626")
	var end_s := s1 if side == 0 else s0
	# Shadow cast on the wall under the bay, then brackets.
	_batch_colored_polygon(PackedVector2Array([w.call(s0, y1), w.call(s1, y1), w.call(s1, y1 + 24), w.call(s0, y1 + 24)]), _a(dark, 0.22))
	for t in [0.12, 0.5, 0.88]:
		var st := lerpf(s0, s1, t)
		_batch_colored_polygon(PackedVector2Array([w.call(st, y1), w.call(st, y1) + off, w.call(st, y1 + 2) + off, w.call(st, y1 + 22)]), dark.lightened(0.08))
	# Visible end face, front face and lid.
	_batch_colored_polygon(PackedVector2Array([w.call(end_s, y0), w.call(end_s, y0) + off, w.call(end_s, y1) + off, w.call(end_s, y1)]), timber.darkened(0.30))
	var f := func(t: float, y: float) -> Vector2: return w.call(lerpf(s0, s1, t), y) + off
	_batch_colored_polygon(PackedVector2Array([f.call(0.0, y0), f.call(1.0, y0), f.call(1.0, y1), f.call(0.0, y1)]), timber)
	for y in range(int(y0) + 8, int(y1), 9):
		draw_line(f.call(0.0, float(y)), f.call(1.0, float(y)), _a(timber.darkened(0.35), 0.45), 0.8, true)
	for k in 3:
		var a := 0.08 + float(k) * 0.31
		var b := a + 0.22
		var lit := (k + variant) % 3 != 1
		var glass := Color("f3c27a") if lit else Color("394250")
		_batch_colored_polygon(PackedVector2Array([f.call(a - 0.02, y0 + 13), f.call(b + 0.02, y0 + 13), f.call(b + 0.02, y0 + 50), f.call(a - 0.02, y0 + 50)]), timber.lightened(0.25))
		_batch_colored_polygon(PackedVector2Array([f.call(a, y0 + 15), f.call(b, y0 + 15), f.call(b, y0 + 48), f.call(a, y0 + 48)]), glass)
		draw_line(f.call((a + b) * 0.5, y0 + 15), f.call((a + b) * 0.5, y0 + 48), _a(dark, 0.7), 0.8, true)
		draw_line(f.call(a, y0 + 28), f.call(b, y0 + 28), _a(dark, 0.55), 0.7, true)
	draw_line(f.call(0.0, y1), f.call(1.0, y1), dark, 1.6, true)
	var lid := PackedVector2Array([w.call(s0 - 0.015, y0), w.call(s1 + 0.015, y0), w.call(s1 + 0.015, y0) + off * 1.18, w.call(s0 - 0.015, y0) + off * 1.18])
	_batch_colored_polygon(lid, Color("9a5a45").lerp(wall_color, 0.15))
	draw_line(lid[2], lid[3], _a(Color("d39a7a"), 0.7), 1.0, true)


func _draw_reference_iron(x: float, y: float, half: float, iron: Color) -> void:
	_batch_rect(Rect2(x-half, y+10.5, half*2, 1.95), iron)
	_batch_rect(Rect2(x-half, y, half*2, 1.75), iron)
	for j in 7:
		var u := x-half+float(j)*half/3.0
		_batch_rect(Rect2(u, y+1.4, 0.60, 9.6), iron)
		if j < 6:
			draw_line(Vector2(u, y+3), Vector2(u+half/3.0, y+8), iron, 0.57)


func _draw_paris_top() -> void:
	var r := def.top_rect_local()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var marker := geometry.landing_center - geometry.center
	match def.style:
		RooftopDef.Style.TOWNHOUSE:
			_draw_paris_slate_mansard(r, hw, hd, marker)
		RooftopDef.Style.FLAT_CHIMNEY:
			_draw_paris_limestone_terrace(r, hw, hd, marker)
			_draw_chimney(Vector2(-hw + 0.44, -hd + 0.42), 1.12, 0.3)
		RooftopDef.Style.GARDEN:
			_draw_paris_bistro_garden(r, hw, hd, marker)
		RooftopDef.Style.SKYLIGHT:
			_draw_paris_atelier_skylight(r, hw, hd, marker)
		RooftopDef.Style.TOWER:
			_draw_paris_verdigris_cupola(r, hw, hd, marker)
		_:
			_draw_paris_zinc_base(r, Color("6b727f"), marker)
			_draw_paris_iron_crest(hw, hd)
			_draw_chimney_pot(Vector2(-hw + 0.36, -hd + 0.28), 0.52, 0.22)
			_draw_chimney_pot(Vector2(-hw + 0.74, -hd + 0.26), 0.44, 0.20)


func _draw_paris_zinc_base(r: Rect2, base: Color, marker: Vector2) -> void:
	_batch_colored_polygon(_clipped_cell(r, r.position.x, r.end.x, r.position.y, r.end.y), base)
	var inset := r.grow(-0.22)
	if inset.size.x > 0.0 and inset.size.y > 0.0:
		_batch_colored_polygon(_clipped_cell(r, inset.position.x, inset.end.x, inset.position.y, inset.end.y),
			base.lightened(0.13))
	for col in ceili(r.size.x / 0.45):
		var x := r.position.x + float(col) * 0.45
		var x_end := minf(r.end.x, x + 0.43)
		if x_end - x < 0.03:
			continue
		var value := base.lerp(base.lightened(0.23), float((col * 11) % 7) / 8.0)
		_batch_colored_polygon(_clipped_cell(r, x, x_end, r.position.y + 0.025, r.end.y - 0.055), value)
		draw_line(_w(x, r.position.y + 0.03), _w(x, r.end.y - 0.07), _a(base.darkened(0.47), 0.63), 1.0, true)
		draw_line(_w(x + 0.023, r.position.y + 0.03), _w(x + 0.023, r.end.y - 0.07),
			_a(base.lightened(0.45), 0.52), 0.72, true)
	_draw_inlay_square(marker, 0.52, 0.30, _a(Pal.CREAM, 0.73), base.darkened(0.25), Pal.CREAM)


func _draw_paris_iron_crest(hw: float, hd: float) -> void:
	var iron := _a(Color("222733"), 0.85)
	_line(_w(-hw + 0.14, -hd + 0.12, 0.24), _w(hw - 0.14, -hd + 0.12, 0.24), iron, 2.0)
	var posts := maxi(4, int(round(def.width * 2.2)))
	for i in posts + 1:
		var u := lerpf(-hw + 0.16, hw - 0.16, float(i) / float(posts))
		_line(_w(u, -hd + 0.12, 0.0), _w(u, -hd + 0.12, 0.26), iron, 1.5)
		if i % 2 == 0:
			draw_circle(_w(u, -hd + 0.12, 0.28), 2.2, _a(Pal.AMBER, 0.72))


func _draw_paris_slate_mansard(r: Rect2, hw: float, hd: float, marker: Vector2) -> void:
	var slate := Color("4c5568")
	_batch_colored_polygon(_clipped_cell(r, r.position.x, r.end.x, r.position.y, r.end.y), slate)
	# Staggered Parisian slate shingle courses.
	var row_h := 0.38
	var rows := ceili(r.size.y / row_h)
	for row in rows:
		var v0 := r.position.y + float(row) * row_h
		var v1 := minf(r.end.y, v0 + row_h - 0.02)
		if v1 - v0 < 0.03:
			continue
		var shade := slate.lerp(Color("667085"), float((row * 5) % 4) * 0.14)
		_batch_colored_polygon(_clipped_cell(r, r.position.x + 0.04, r.end.x - 0.04, v0, v1), shade)
		_line(_w(r.position.x + 0.04, v1), _w(r.end.x - 0.04, v1), _a(Color("242936"), 0.55), 1.3)
		var off := 0.26 if row % 2 == 1 else 0.0
		var u := r.position.x + 0.45 + off
		while u < r.end.x - 0.12:
			_line(_w(u, v0 + 0.02), _w(u, v1 - 0.02), _a(Color("242936"), 0.36), 1.1)
			u += 0.54
	# Pale zinc ridge trim along far edges.
	_poly([_w(-hw, -hd), _w(hw, -hd), _w(hw, -hd + 0.16), _w(-hw, -hd + 0.16)], _a(Color("9ea7b8"), 0.72))
	_draw_inlay_square(marker, 0.50, 0.28, _a(Pal.CREAM, 0.75), Color("333a4a"), Pal.AMBER)
	# Miniature zinc lucarne dormer hood on the far edge + rooftop antenna.
	var du := 0.0
	var dv := -hd + 0.24
	_draw_box(du, dv, 0.34, 0.16, 0.36, 0.36, Color("858f9f"), Color("6c7587"), Color("4b5263"))
	draw_circle(_w(du, dv + 0.16, 0.20), 6.0, _a(Pal.AMBER, 0.85))
	_draw_roof_antenna(Vector2(-hw + 0.28, -hd + 0.20), 1.28)


func _draw_paris_limestone_terrace(r: Rect2, hw: float, hd: float, marker: Vector2) -> void:
	var stone := Color("938c84")
	_batch_colored_polygon(_clipped_cell(r, r.position.x, r.end.x, r.position.y, r.end.y), stone)
	var slab := 0.64
	var cols := ceili(r.size.x / slab)
	var rows := ceili(r.size.y / slab)
	for row in rows:
		for col in cols:
			var u0 := r.position.x + float(col) * slab
			var v0 := r.position.y + float(row) * slab
			var cell := _clipped_cell(r, u0, u0 + slab - 0.02, v0, v0 + slab - 0.02)
			if cell.size() < 4:
				continue
			var tint := stone.lerp(Color("ada59b"), float((row * 3 + col * 7) % 5) * 0.12)
			_batch_colored_polygon(cell, tint)
			_line(cell[0], cell[1], _a(Pal.CREAM, 0.18), 1.1)
	# Darker coping strips along far edges.
	_poly([_w(-hw, -hd), _w(-hw, hd), _w(-hw + 0.26, hd), _w(-hw + 0.26, -hd)], _a(Color("5d616b"), 0.65))
	_poly([_w(-hw, -hd), _w(hw, -hd), _w(hw, -hd + 0.26), _w(-hw, -hd + 0.26)], _a(Color("686c77"), 0.65))
	_draw_inlay_square(marker, 0.52, 0.30, _a(Pal.CREAM, 0.85), Color("5b544d"), Pal.AMBER)
	_draw_potted_plant(Vector2(-hw + 0.40, hd - 0.56), 0.32, 0.24)


func _draw_paris_bistro_garden(r: Rect2, hw: float, hd: float, marker: Vector2) -> void:
	var lr := def.landing_rect_local()
	var tile := 0.56
	var col_a := Color("9c948b")
	var col_b := Color("69707d")
	_batch_colored_polygon(_clipped_cell(r, r.position.x, r.end.x, r.position.y, r.end.y), col_b.darkened(0.18))
	var cols := ceili(lr.size.x / tile)
	var rows := ceili(lr.size.y / tile)
	for row in rows:
		for col in cols:
			var u0 := lr.position.x + float(col) * tile
			var v0 := lr.position.y + float(row) * tile
			var cell := _clipped_cell(lr, u0, u0 + tile, v0, v0 + tile)
			if cell.size() < 4:
				continue
			_batch_colored_polygon(cell, col_a if (row + col) % 2 == 0 else col_b)
	_draw_inlay_square(marker, 0.50, 0.28, _a(Pal.CREAM, 0.88), Color("4f5866"), Pal.AMBER)
	# Bistro string-light poles and wrought-iron parapet rail along far edge.
	_draw_paris_iron_crest(hw, hd)
	var pole_a := Vector2(-hw + 0.45, -hd + 0.36)
	var pole_b := Vector2(hw - 0.36, -hd + 0.40)
	_line(_w(pole_a.x, pole_a.y), _w(pole_a.x, pole_a.y, 1.12), _a(Pal.CHARCOAL, 0.9), 2.4)
	_line(_w(pole_b.x, pole_b.y), _w(pole_b.x, pole_b.y, 1.12), _a(Pal.CHARCOAL, 0.9), 2.4)
	_draw_potted_plant(Vector2(-hw + 0.42, -hd + 0.44), 0.30, 0.22)
	_draw_potted_plant(Vector2(hw - 0.44, -hd + 0.42), 0.28, 0.20)


func _draw_paris_atelier_skylight(r: Rect2, hw: float, hd: float, marker: Vector2) -> void:
	_draw_paris_zinc_base(r, Color("636c7c"), marker)
	# Glowing Montmartre artist studio glass skylight in the far reserved band.
	var su0 := -hw + 0.36
	var su1 := hw - 0.36
	var sv0 := -hd + 0.14
	var sv1 := -hd + 0.56
	if su1 - su0 > 0.6:
		_draw_box((su0 + su1) * 0.5, (sv0 + sv1) * 0.5, (su1 - su0) * 0.5, (sv1 - sv0) * 0.5, 0.26, 0.26, Color("3c4454"), Color("2e3542"), Color("222833"))
		var glass := PackedVector2Array([_w(su0 + 0.08, sv0 + 0.06, 0.27), _w(su1 - 0.08, sv0 + 0.06, 0.27), _w(su1 - 0.08, sv1 - 0.06, 0.27), _w(su0 + 0.08, sv1 - 0.06, 0.27)])
		_batch_colored_polygon(glass, _a(Pal.AMBER.lerp(Pal.CREAM, 0.25), 0.88))
		var panes := maxi(3, int(round((su1 - su0) / 0.48)))
		for i in range(1, panes):
			var u := lerpf(su0 + 0.08, su1 - 0.08, float(i) / float(panes))
			_line(_w(u, sv0 + 0.06, 0.27), _w(u, sv1 - 0.06, 0.27), _a(Color("28303e"), 0.85), 1.8)
		_polyline([glass[0], glass[1], glass[2], glass[3]], _a(Pal.CREAM, 0.42), 1.4, true)


func _draw_paris_verdigris_cupola(r: Rect2, hw: float, hd: float, marker: Vector2) -> void:
	var copper := Color("567d76")
	_draw_paris_zinc_base(r, copper, marker)
	# Gilded cornice frame around the rotunda top.
	var c := _top_corners()
	_polyline([c["T"], c["R"], c["B"], c["L"]], _a(Pal.AMBER, 0.45), 2.2, true)
	# Ornate mini cupola finial in the far corner.
	var fx := -hw + 0.42
	var fy := -hd + 0.36
	_draw_box(fx, fy, 0.26, 0.26, 0.42, 0.42, copper.lightened(0.18), copper, copper.darkened(0.24))
	var tip := _w(fx, fy, 1.05)
	_line(_w(fx, fy, 0.42), tip, _a(Pal.AMBER, 0.9), 2.4)
	draw_circle(tip, 3.8, Pal.AMBER)
	draw_circle(_w(fx, fy, 0.56), 9.0, copper.lightened(0.14))


func _draw_wall_fade(a: Vector2, b: Vector2, col: Color, haze: Color) -> void:
	var fd := wall_depth()
	var stops: Array[float] = [0.0, 0.42, 0.74, 1.0]
	var alphas: Array[float] = [1.0, 0.95, 0.6, 0.0]
	var tints: Array[float] = [0.08, 0.24, 0.52, 0.9]
	if is_grounded():
		# Solid wall to the plinth, a little darker where it meets the street.
		alphas = [1.0, 1.0, 1.0, 1.0]
		tints = [0.0, 0.04, 0.1, 0.24]
		haze = STREET_SHADE
	for i in stops.size() - 1:
		var d0 := stops[i] * fd * Iso.Z_SCALE
		var d1 := stops[i + 1] * fd * Iso.Z_SCALE
		var c0 := _a(Pal.mix(col, haze, tints[i]), alphas[i])
		var c1 := _a(Pal.mix(col, haze, tints[i + 1]), alphas[i + 1])
		_poly_cols(
			[a + Vector2(0, d0), b + Vector2(0, d0), b + Vector2(0, d1), a + Vector2(0, d1)],
			[c0, c0, c1, c1])


func _draw_eave_shadow(a: Vector2, b: Vector2) -> void:
	var d1 := 0.2 * Iso.Z_SCALE
	_poly_cols(
		[a, b, b + Vector2(0, d1), a + Vector2(0, d1)],
		[_a(Pal.CHARCOAL, 0.30), _a(Pal.CHARCOAL, 0.30), _a(Pal.CHARCOAL, 0.0), _a(Pal.CHARCOAL, 0.0)])


func _draw_facade_windows() -> void:
	var wall := def.wall_color
	match def.style:
		RooftopDef.Style.TERRACOTTA:
			var cols := maxi(3, int(round(def.width / 1.05)))
			_draw_window_rows(0, def.width, [0.5, 1.42], cols, 0.55, false, 0.44, 0.5)
			_draw_window_rows(1, def.depth, [0.55, 1.45], maxi(2, int(round(def.depth / 1.1))), 0.45, false, 0.44, 0.5)
		RooftopDef.Style.TOWNHOUSE:
			_draw_window_rows(0, def.width, [1.35, 2.2], 2, 0.5, false, 0.4, 0.5)
			_draw_window_rows(1, def.depth, [0.55, 1.45, 2.35], 4, 0.55, false, 0.4, 0.5)
		RooftopDef.Style.FLAT_CHIMNEY:
			_draw_window_rows(0, def.width, [0.55, 1.45], 3, 0.55, false, 0.44, 0.5)
			_draw_window_rows(1, def.depth, [0.55, 1.45], 3, 0.45, false, 0.44, 0.5)
		RooftopDef.Style.GARDEN:
			_draw_window_rows(0, def.width, [0.5, 1.45], 4, 0.6, true, 0.4, 0.55)
			_draw_window_rows(1, def.depth, [0.55, 1.45], 4, 0.5, true, 0.4, 0.55)
		RooftopDef.Style.SKYLIGHT:
			_draw_window_rows(0, def.width, [0.55, 1.55], 3, 0.8, true, 0.72, 0.72)
			_draw_window_rows(1, def.depth, [0.55, 1.55], 2, 0.7, true, 0.72, 0.72)
		RooftopDef.Style.TOWER:
			_draw_window_rows(0, def.width, [2.15, 3.1], 2, 0.7, true, 0.42, 0.58)
			_draw_window_rows(1, def.depth, [1.3, 2.25, 3.15], 2, 0.5, true, 0.42, 0.58)
			# Stone course lines.
			for d in [0.9, 1.75, 2.6, 3.4]:
				if is_grounded() and d > wall_depth():
					continue
				_line(_wall_point(0, 0.0, d), _wall_point(0, 1.0, d), _a(Pal.CHARCOAL, 0.16), 1.4)
				_line(_wall_point(1, 0.0, d), _wall_point(1, 1.0, d), _a(Pal.CHARCOAL, 0.2), 1.4)
	var _unused := wall


func _draw_window_rows(wall: int, wall_units: float, rows: Array, cols: int, lit_chance: float, arched: bool, win_units: float, win_h: float) -> void:
	var s_half := win_units / wall_units * 0.5
	var d_top_offset := 0.05
	for d_top_v in rows:
		var d_top: float = float(d_top_v)
		if is_grounded() and d_top + d_top_offset + win_h > wall_depth() - 0.06:
			continue # this row would sit on the plinth or below the street
		var fade := clampf(1.2 - d_top / (def.facade_depth * 0.92), 0.2, 1.0)
		if is_grounded():
			fade = maxf(fade, 0.92)
		for c in cols:
			var s_c := (float(c) + 0.5) / float(cols)
			var lit := _rng.randf() < lit_chance
			_draw_wall_window(wall, s_c, s_half, d_top + d_top_offset, d_top + d_top_offset + win_h, lit, arched, fade)


func _draw_wall_window(wall: int, s_c: float, s_half: float, d_top: float, d_bottom: float, lit: bool, arched: bool, fade: float) -> void:
	var frame_col := _a(Pal.mix(def.wall_color, Pal.CHARCOAL, 0.5), 0.92 * fade)
	var recess_col := _a(Pal.mix(def.wall_color, Pal.DEEP_NAVY, 0.35), 0.9 * fade)
	var glass_col: Color
	if lit:
		glass_col = _a(def.accent_color, minf(1.0, fade * 1.1))
		# Soft glow halo around lit windows.
		_poly(_wall_quad(wall, s_c - s_half * 1.45, d_top - 0.1, s_c + s_half * 1.45, d_bottom + 0.08), _a(Pal.AMBER, 0.075 * fade))
		_poly(_wall_quad(wall, s_c - s_half * 1.15, d_top - 0.04, s_c + s_half * 1.15, d_bottom + 0.03), _a(Pal.AMBER, 0.10 * fade))
	else:
		glass_col = _a(Pal.mix(Pal.TWILIGHT, Pal.DEEP_NAVY, 0.55), 0.9 * fade)
	var pad := s_half * 0.15
	# Recess frame and glass.
	_poly(_wall_quad(wall, s_c - s_half, d_top, s_c + s_half, d_bottom), frame_col)
	if arched:
		_draw_wall_arch(wall, s_c, d_top + 0.01, s_half, 0.13, frame_col)
	_poly(_wall_quad(wall, s_c - s_half + pad, d_top + 0.05, s_c + s_half - pad, d_bottom - 0.04), recess_col)
	_poly(_wall_quad(wall, s_c - s_half + pad * 1.7, d_top + 0.085, s_c + s_half - pad * 1.7, d_bottom - 0.075), glass_col)
	if arched:
		_draw_wall_arch(wall, s_c, d_top + 0.085, s_half - pad * 1.7, 0.11, glass_col)
	if lit:
		# Warm core and a mullion cross.
		_poly(_wall_quad(wall, s_c - s_half * 0.42, d_top + 0.14, s_c + s_half * 0.42, d_bottom - 0.12), _a(Pal.CREAM, 0.32 * fade))
		_line(_wall_point(wall, s_c, d_top + 0.085), _wall_point(wall, s_c, d_bottom - 0.075), _a(Pal.mix(def.wall_color, Pal.CHARCOAL, 0.4), 0.6 * fade), 1.4)
	else:
		# A quiet diagonal reflection on dark glass.
		_line(_wall_point(wall, s_c - s_half * 0.4, d_bottom - 0.12), _wall_point(wall, s_c - s_half * 0.1, d_top + 0.16), _a(Pal.LAVENDER, 0.25 * fade), 1.6)


func _draw_wall_arch(wall: int, s_c: float, d_top: float, rs: float, rd: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 12
	pts.append(_wall_point(wall, s_c - rs, d_top))
	for i in range(1, steps):
		var ang := PI - PI * float(i) / float(steps)
		pts.append(_wall_point(wall, s_c + cos(ang) * rs, d_top - sin(ang) * rd))
	pts.append(_wall_point(wall, s_c + rs, d_top))
	_batch_colored_polygon(pts, col)


func _draw_facade_details() -> void:
	match def.style:
		RooftopDef.Style.TOWNHOUSE:
			_draw_townhouse_dormer()
		RooftopDef.Style.TOWER:
			_draw_tower_clock()
		RooftopDef.Style.GARDEN:
			_draw_garden_balcony()


func _draw_townhouse_dormer() -> void:
	# A little gabled dormer window glowing on the south wall.
	var s_c := 0.5
	var s_half := 0.17
	var d_top := 0.42
	var d_bot := 1.02
	var gable_col := Pal.mix(def.roof_color_alt, Pal.CHARCOAL, 0.2)
	var pts := PackedVector2Array([
		_wall_point(0, s_c - s_half * 1.45, d_bot + 0.06),
		_wall_point(0, s_c + s_half * 1.45, d_bot + 0.06),
		_wall_point(0, s_c + s_half * 1.45, d_top),
		_wall_point(0, s_c, d_top - 0.3),
		_wall_point(0, s_c - s_half * 1.45, d_top),
	])
	_batch_colored_polygon(pts, gable_col)
	_polyline([pts[4], pts[3], pts[2]], _a(Pal.CREAM, 0.35), 2.0)
	# Warm glass with cross mullions.
	_poly(_wall_quad(0, s_c - s_half, d_top + 0.08, s_c + s_half, d_bot), _a(Pal.CHARCOAL, 0.55))
	_poly(_wall_quad(0, s_c - s_half * 0.82, d_top + 0.13, s_c + s_half * 0.82, d_bot - 0.07), _a(def.accent_color, 0.95))
	_poly(_wall_quad(0, s_c - s_half * 0.36, d_top + 0.22, s_c + s_half * 0.36, d_bot - 0.16), _a(Pal.CREAM, 0.38))
	_line(_wall_point(0, s_c, d_top + 0.13), _wall_point(0, s_c, d_bot - 0.07), _a(Pal.CHARCOAL, 0.45), 1.6)
	_line(_wall_point(0, s_c - s_half * 0.82, (d_top + d_bot) * 0.5 + 0.03), _wall_point(0, s_c + s_half * 0.82, (d_top + d_bot) * 0.5 + 0.03), _a(Pal.CHARCOAL, 0.45), 1.6)


func _draw_garden_balcony() -> void:
	# A warm balcony door on the south wall with a thin iron rail.
	var s_c := 0.5
	var s_half := 0.07
	var d_top := 0.42
	var d_bot := 1.15
	_poly(_wall_quad(0, s_c - s_half * 1.15, d_top, s_c + s_half * 1.15, d_bot), _a(Pal.CHARCOAL, 0.55))
	_poly(_wall_quad(0, s_c - s_half, d_top + 0.05, s_c + s_half, d_bot - 0.03), _a(def.accent_color, 0.95))
	_line(_wall_point(0, s_c, d_top + 0.05), _wall_point(0, s_c, d_bot - 0.03), _a(Pal.CHARCOAL, 0.5), 1.5)
	for i in 7:
		var s := s_c - 0.11 + 0.22 * float(i) / 6.0
		_line(_wall_point(0, s, d_bot + 0.14), _wall_point(0, s, d_bot + 0.36), _a(Pal.CHARCOAL, 0.55), 1.4)
	_line(_wall_point(0, s_c - 0.12, d_bot + 0.14), _wall_point(0, s_c + 0.12, d_bot + 0.14), _a(Pal.CHARCOAL, 0.65), 2.0)


func _draw_tower_clock() -> void:
	# Glowing clock face on the south wall near the top of the tower.
	var s_c := 0.5
	var d_c := 0.85
	var rs := 0.115
	var rd := 0.36
	# halo
	for i in 3:
		var grow := 1.0 + 0.16 * float(i + 1)
		_poly(_wall_ellipse(0, s_c, d_c, rs * grow, rd * grow, 24), _a(Pal.AMBER, 0.055))
	_batch_colored_polygon(_wall_ellipse(0, s_c, d_c, rs * 1.06, rd * 1.06, 28), _a(Pal.mix(Pal.CHARCOAL, def.roof_color_alt, 0.3), 0.95))
	_batch_colored_polygon(_wall_ellipse(0, s_c, d_c, rs * 0.94, rd * 0.94, 28), def.accent_color)
	_batch_colored_polygon(_wall_ellipse(0, s_c, d_c, rs * 0.7, rd * 0.7, 24), _a(Pal.CREAM, 0.5))
	# Tick marks at 12, 3, 6, 9.
	var ticks := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for t in ticks:
		_line(_wall_point(0, s_c + t.x * rs * 0.72, d_c + t.y * rd * 0.72), _wall_point(0, s_c + t.x * rs * 0.9, d_c + t.y * rd * 0.9), _a(Pal.mix(Pal.CHARCOAL, Pal.TERRACOTTA, 0.3), 0.85), 2.0)
	# Hands: about ten past eight.
	_line(_wall_point(0, s_c, d_c), _wall_point(0, s_c - rs * 0.42, d_c + rd * 0.42), _a(Pal.CHARCOAL, 0.9), 2.6)
	_line(_wall_point(0, s_c, d_c), _wall_point(0, s_c + rs * 0.34, d_c - rd * 0.68), _a(Pal.CHARCOAL, 0.9), 2.0)
	draw_circle(_wall_point(0, s_c, d_c), 3.2, _a(Pal.CHARCOAL, 0.9))


func _wall_ellipse(wall: int, s_c: float, d_c: float, rs: float, rd: float, segments: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(_wall_point(wall, s_c + cos(a) * rs, d_c + sin(a) * rd))
	return pts


# ---------------------------------------------------------------------------
# Top surface base and rim
# ---------------------------------------------------------------------------
func _draw_top_base() -> void:
	var c := _top_corners()
	var base := def.roof_color
	_poly_cols(
		[c["T"], c["R"], c["B"], c["L"]],
		[Pal.shade(base, -0.04), Pal.shade(base, -0.02), Pal.shade(base, -0.12), Pal.shade(base, -0.07)])


func _draw_rim() -> void:
	var c := _top_corners()
	# Lip shadow that falls onto the facade just under the near edges.
	var lip := Vector2(0, 5.0)
	draw_polyline(PackedVector2Array([c["L"] + lip, c["B"] + lip, c["R"] + lip]), _a(Pal.CHARCOAL, 0.28), 5.0, true)
	# Near edges: thin warm lip. Far edges: bright sky-side highlight.
	_polyline([c["L"], c["B"], c["R"]], _a(Pal.CREAM, 0.26), 2.2)
	_polyline([c["L"], c["T"], c["R"]], _a(Pal.CREAM, 0.46), 2.8)


func _draw_inlay_square(center: Vector2, outer: float, inner: float, outer_col: Color, inner_col: Color, dot_col: Color) -> void:
	outer_col.a *= _inlay_strength
	inner_col.a *= _inlay_strength
	dot_col.a *= _inlay_strength
	_poly([_w(center.x - outer, center.y - outer), _w(center.x + outer, center.y - outer), _w(center.x + outer, center.y + outer), _w(center.x - outer, center.y + outer)], outer_col)
	# subtle rim
	_polyline([_w(center.x - outer, center.y - outer), _w(center.x + outer, center.y - outer), _w(center.x + outer, center.y + outer), _w(center.x - outer, center.y + outer)], _a(Pal.CREAM, 0.35 * _inlay_strength), 1.6, true)
	_poly([_w(center.x - inner, center.y - inner), _w(center.x + inner, center.y - inner), _w(center.x + inner, center.y + inner), _w(center.x - inner, center.y + inner)], inner_col)
	var d := inner * 0.34
	_poly([_w(center.x - d, center.y), _w(center.x, center.y - d), _w(center.x + d, center.y), _w(center.x, center.y + d)], dot_col)


func _draw_tiles_region(u0: float, u1: float, v0: float, v1: float, row_h: float, tile_len: float, course_col: Color, seam_col: Color, scallop_col: Color) -> void:
	var rows := int(ceil((v1 - v0) / row_h - 0.001))
	for r in rows:
		var va := v0 + r * row_h
		var vb := minf(va + row_h, v1)
		_line(_w(u0, va), _w(u1, va), course_col, 1.5)
		var edges: Array[float] = [u0]
		var u := u0 + (tile_len * (0.5 if r % 2 == 0 else 1.0))
		if r % 2 == 1:
			u -= tile_len * 0.25
		while u < u1 - 0.06:
			if u > u0 + 0.08:
				edges.append(u)
				_line(_w(u, va + 0.03), _w(u, vb - 0.03), seam_col, 1.3)
			u += tile_len
		edges.append(u1)
		# Rounded lower edge of every tile.
		for i in edges.size() - 1:
			var a := edges[i]
			var b := edges[i + 1]
			if b - a < 0.14:
				continue
			var mid := (a + b) * 0.5
			var rad := minf((b - a) * 0.5 * Iso.UNIT * 0.82, 16.0)
			var c := _w(mid, vb) + Vector2(0.0, -rad * 0.62)
			draw_arc(c, rad, deg_to_rad(22.0), deg_to_rad(158.0), 10, scallop_col, 1.6, true)


## Fills the intersection of [param rect] with a ground square [u0..u1] x [v0..v1].
func _clipped_cell(rect: Rect2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	var a := maxf(u0, rect.position.x)
	var b := minf(u1, rect.end.x)
	var c := maxf(v0, rect.position.y)
	var d := minf(v1, rect.end.y)
	if b <= a + 0.0001 or d <= c + 0.0001:
		return PackedVector2Array()
	return PackedVector2Array([_w(a, c), _w(b, c), _w(b, d), _w(a, d)])


# ---------------------------------------------------------------------------
# Style: TERRACOTTA
# ---------------------------------------------------------------------------
func _draw_terracotta() -> void:
	var lr := def.landing_rect_local()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var base := def.roof_color
	var alt := def.roof_color_alt
	# Tile rows across the whole top surface, clipped by the roof bounds.
	_draw_tiles_region(-hw + 0.02, hw - 0.02, -hd + 0.02, hd - 0.02, 0.42, 0.68,
		_a(Pal.mix(alt, Pal.TILE_DARK, 0.4), 0.42),
		_a(Pal.mix(alt, Pal.TILE_DARK, 0.5), 0.38),
		_a(Pal.shade(base, 0.34), 0.38))
	# Ridge caps along the two far edges.
	var cap := 0.16
	_poly([_w(-hw, -hd), _w(-hw, hd), _w(-hw + cap, hd), _w(-hw + cap, -hd)], _a(Pal.shade(base, 0.14), 0.5))
	_poly([_w(-hw, -hd), _w(hw, -hd), _w(hw, -hd + cap), _w(-hw, -hd + cap)], _a(Pal.shade(base, 0.1), 0.5))
	_line(_w(-hw + cap, -hd + 0.05), _w(-hw + cap, hd - 0.02), _a(Pal.mix(alt, Pal.TILE_DARK, 0.5), 0.5), 2.0)
	_line(_w(-hw + 0.05, -hd + cap), _w(hw - 0.02, -hd + cap), _a(Pal.mix(alt, Pal.TILE_DARK, 0.5), 0.5), 2.0)
	# A few darker replacement tiles for a hand-laid feel.
	for i in 5:
		var tu := _rng.randf_range(lr.position.x + 0.6, lr.end.x - 0.6)
		var tv := _rng.randf_range(lr.position.y + 0.6, lr.end.y - 0.6)
		if Vector2(tu, tv).distance_to(_vec2(lr.get_center())) < 1.0:
			continue
		_poly([_w(tu, tv), _w(tu + 0.5, tv), _w(tu + 0.5, tv + 0.32), _w(tu, tv + 0.32)], _a(alt, 0.33))
	# Centre inlay.
	_draw_inlay_square(lr.get_center(), 0.52, 0.3, _a(Pal.mix(Pal.CREAM, base, 0.22), 0.72), _a(alt, 0.85), _a(Pal.CREAM, 0.95))


func _vec2(v: Vector2) -> Vector2:
	return v


# ---------------------------------------------------------------------------
# Style: TOWNHOUSE
# ---------------------------------------------------------------------------
func _draw_townhouse() -> void:
	var lr := def.landing_rect_local()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var base := def.roof_color
	var alt := def.roof_color_alt
	_draw_tiles_region(-hw + 0.02, hw - 0.02, -hd + 0.02, hd - 0.02, 0.4, 0.62,
		_a(Pal.mix(alt, Pal.TILE_DARK, 0.4), 0.46),
		_a(Pal.mix(alt, Pal.TILE_DARK, 0.5), 0.42),
		_a(Pal.shade(base, 0.34), 0.36))
	# Raised ridge tiles along both long edges.
	for side: float in [-1.0, 1.0]:
		var u: float = side * (hw - 0.11)
		_poly([_w(u - 0.11, -hd + 0.04), _w(u + 0.11, -hd + 0.04), _w(u + 0.11, hd - 0.04), _w(u - 0.11, hd - 0.04)], _a(Pal.shade(base, 0.16), 0.55))
		_line(_w(u + side * 0.11, -hd + 0.04), _w(u + side * 0.11, hd - 0.04), _a(Pal.mix(alt, Pal.TILE_DARK, 0.4), 0.55), 1.8)
	# Centre inlay, long and narrow like the house.
	_draw_inlay_square(lr.get_center(), 0.48, 0.28, _a(Pal.mix(Pal.CREAM, base, 0.22), 0.7), _a(alt, 0.85), _a(Pal.CREAM, 0.95))
	# Antenna and chimney pot rising from the far top corner.
	_draw_roof_antenna(Vector2(-hw + 0.24, -hd + 0.16), 1.5)
	_draw_chimney_pot(Vector2(-hw + 0.72, -hd + 0.16), 0.42, 0.5)


func _draw_roof_antenna(g: Vector2, height: float) -> void:
	var base := _w(g.x, g.y)
	var top := _w(g.x, g.y, height)
	draw_circle(base + Vector2(0, 2), 6.0, _a(Pal.CHARCOAL, 0.2))
	_line(base, top, _a(Pal.CHARCOAL, 0.92), 2.6)
	# Two angled crossbars.
	for i in 2:
		var t := 0.72 - 0.16 * float(i)
		var c := base.lerp(top, t)
		var s := 15.0 - 4.0 * float(i)
		_line(c + Vector2(-s, 3.0), c + Vector2(s, -3.0), _a(Pal.CHARCOAL, 0.9), 2.0)
	_line(base, base.lerp(top, 0.42) + Vector2(16.0, 6.0), _a(Pal.CHARCOAL, 0.75), 1.6)
	# Tiny amber signal light at the tip.
	draw_circle(top + Vector2(0, 4), 5.0, _a(Pal.AMBER, 0.22))
	draw_circle(top, 2.6, _a(Pal.AMBER, 0.95))


func _draw_chimney_pot(g: Vector2, height: float, radius: float) -> void:
	var b := _w(g.x, g.y)
	var t := _w(g.x, g.y, height)
	draw_circle(b + Vector2(0, 1.5), radius * Iso.UNIT * 0.62, _a(Pal.CHARCOAL, 0.2))
	var col := Pal.mix(def.wall_color, Pal.TERRACOTTA, 0.3)
	# Cylinder body as a tapered quad + ellipse rim.
	var dx := Vector2(radius * Iso.UNIT * 0.72, 0)
	_poly([t - dx, t + dx, b + dx * 1.12, b - dx * 1.12], Pal.mix(col, Pal.CHARCOAL, 0.25))
	_poly([t - dx * 0.2, t + dx, b + dx * 1.12, b + dx * 0.2], Pal.mix(col, Pal.CREAM, 0.08))
	draw_set_transform(t, 0.0, Vector2(1.0, 0.52))
	draw_circle(Vector2.ZERO, radius * Iso.UNIT * 0.72, Pal.mix(col, Pal.CREAM, 0.22))
	draw_circle(Vector2.ZERO, radius * Iso.UNIT * 0.5, Pal.mix(Pal.CHARCOAL, Pal.MIDNIGHT, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------------------
# Style: FLAT_CHIMNEY
# ---------------------------------------------------------------------------
func _draw_flat_chimney() -> void:
	var lr := def.landing_rect_local()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var base := def.roof_color
	var alt := def.roof_color_alt
	# Reserved decor strips are slightly darker and speckled like old plaster.
	_poly([_w(-hw, -hd), _w(-hw, hd), _w(-hw + def.landing_inset_u, hd), _w(-hw + def.landing_inset_u, -hd)], _a(Pal.shade(base, -0.12), 0.55))
	_poly([_w(-hw + def.landing_inset_u, -hd), _w(hw, -hd), _w(hw, -hd + def.landing_inset_v), _w(-hw + def.landing_inset_u, -hd + def.landing_inset_v)], _a(Pal.shade(base, -0.1), 0.5))
	# Landing panel (gravel roof): lighter, with soft inner shadow near the decor edge.
	_poly([_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), _w(lr.end.x, lr.end.y), _w(lr.position.x, lr.end.y)], _a(Pal.shade(base, 0.1), 0.75))
	_line(_w(lr.position.x, lr.position.y), _w(lr.position.x, lr.end.y), _a(Pal.CHARCOAL, 0.22), 3.0)
	_line(_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), _a(Pal.CHARCOAL, 0.22), 3.0)
	# Gravel speckles.
	for i in 120:
		var p := Vector2(_rng.randf_range(lr.position.x, lr.end.x), _rng.randf_range(lr.position.y, lr.end.y))
		var sp := _w(p.x, p.y)
		var r := _rng.randf_range(1.0, 2.3)
		var lighter := _rng.randf() < 0.5
		draw_circle(sp, r, _a(Pal.shade(base, 0.3) if lighter else alt, 0.4))
	# Centre inlay: painted tile medallion.
	_draw_inlay_square(lr.get_center(), 0.5, 0.3, _a(Pal.mix(Pal.CREAM, base, 0.25), 0.8), _a(Pal.mix(def.wall_color, alt, 0.4), 0.85), _a(Pal.CREAM, 0.95))
	# Border lip between the decor strips and the landing surface.
	var lip := _a(Pal.CREAM, 0.3)
	_line(_w(lr.position.x, lr.position.y), _w(lr.position.x, lr.end.y), lip, 2.0)
	_line(_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), lip, 2.0)
	# Chimney in the far corner.
	_draw_chimney(Vector2(-hw + 0.44, -hd + 0.42), 1.12, 0.3)
	# A small potted shrub at the other end of the decor strip.
	_draw_potted_plant(Vector2(-hw + 0.42, hd - 0.6), 0.34, 0.26)


func _draw_chimney(g: Vector2, height: float, half: float) -> void:
	var stone := Pal.mix(def.roof_color_alt, def.wall_color, 0.45)
	var top_col := Pal.shade(stone, 0.16)
	var south := Pal.mix(stone, Pal.CREAM, 0.05)
	var east := Pal.mix(stone, Pal.CHARCOAL, 0.3)
	# soft cast shadow on the roof
	_poly([_w(g.x + half * 0.4, g.y + half * 0.4), _w(g.x + half * 1.9, g.y + half * 0.5), _w(g.x + half * 1.8, g.y + half * 1.5), _w(g.x + half * 0.4, g.y + half * 1.2)], _a(Pal.CHARCOAL, 0.16))
	_draw_box(g.x, g.y, half, half * 0.92, height, height, top_col, south, east)
	# Brick courses on the chimney walls.
	for i in 3:
		var z := height * (0.22 + 0.25 * float(i))
		_line(_w(g.x - half, g.y + half * 0.92, z), _w(g.x + half, g.y + half * 0.92, z), _a(Pal.CHARCOAL, 0.18), 1.2)
		_line(_w(g.x + half, g.y + half * 0.92, z), _w(g.x + half, g.y - half * 0.92, z), _a(Pal.CHARCOAL, 0.22), 1.2)
	# Cap slab.
	_draw_box(g.x, g.y, half * 1.2, half * 1.1, height + 0.13, 0.13, Pal.shade(stone, 0.24), Pal.mix(stone, Pal.CREAM, 0.12), Pal.mix(stone, Pal.CHARCOAL, 0.24))
	# Dark flue opening on the cap.
	var fl := half * 0.5
	_poly([_w(g.x - fl, g.y - fl * 0.9, height + 0.135), _w(g.x + fl, g.y - fl * 0.9, height + 0.135), _w(g.x + fl, g.y + fl * 0.9, height + 0.135), _w(g.x - fl, g.y + fl * 0.9, height + 0.135)], _a(Pal.mix(Pal.CHARCOAL, Pal.MIDNIGHT, 0.4), 0.92))
	# Terracotta pot on the flue.
	_draw_chimney_pot(Vector2(g.x, g.y), height + 0.42, 0.2)


func _draw_potted_plant(g: Vector2, height: float, radius: float) -> void:
	var base := _w(g.x, g.y)
	draw_set_transform(base + Vector2(0, 2), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius * Iso.UNIT * 0.95, _a(Pal.CHARCOAL, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var top := _w(g.x, g.y, height)
	var dx := Vector2(radius * Iso.UNIT * 0.9, 0)
	var pot_col := Pal.TERRACOTTA
	_poly([top - dx, top + dx, base + dx * 0.7, base - dx * 0.7], Pal.mix(pot_col, Pal.CHARCOAL, 0.22))
	_poly([top - dx * 0.15, top + dx, base + dx * 0.7, base + dx * 0.1], Pal.mix(pot_col, Pal.CREAM, 0.12))
	_line(top - dx * 1.1, top + dx * 1.1, Pal.mix(pot_col, Pal.CREAM, 0.25), 5.0)
	# Leaves.
	var leaves := [
		{"o": Vector2(0.0, -22.0), "r": 17.0, "c": Pal.SAGE},
		{"o": Vector2(-14.0, -9.0), "r": 13.0, "c": Pal.mix(Pal.SAGE_DARK, Pal.SAGE, 0.4)},
		{"o": Vector2(15.0, -10.0), "r": 13.0, "c": Pal.SAGE_DARK},
		{"o": Vector2(-3.0, -6.0), "r": 11.0, "c": Pal.mix(Pal.SAGE, Pal.CREAM, 0.2)},
	]
	for lf in leaves:
		draw_circle(top + lf["o"], lf["r"], lf["c"])
	draw_circle(top + Vector2(-10, -26), 3.2, Pal.AMBER)
	draw_circle(top + Vector2(10, -19), 2.8, Pal.CREAM)


# ---------------------------------------------------------------------------
# Style: GARDEN
# ---------------------------------------------------------------------------
func _draw_garden() -> void:
	var lr := def.landing_rect_local()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var base := def.roof_color
	var alt := def.roof_color_alt
	# Warm checker terrace over the landing area.
	var tile := 0.58
	var col_a := Pal.mix(Pal.CREAM, base, 0.42)
	var col_b := Pal.mix(alt, Pal.TERRACOTTA, 0.25)
	var cols := int(ceil((lr.end.x - lr.position.x) / tile))
	var rows := int(ceil((lr.end.y - lr.position.y) / tile))
	for r in rows:
		for c in cols:
			var u0 := lr.position.x + c * tile
			var v0 := lr.position.y + r * tile
			var cell := _clipped_cell(lr, u0, u0 + tile, v0, v0 + tile)
			if cell.size() < 4:
				continue
			var col := col_a if (r + c) % 2 == 0 else col_b
			_batch_colored_polygon(cell, _a(col, 0.82))
			# bevel highlight on the top edges of each tile
			_line(cell[0], cell[3], _a(Pal.CREAM, 0.16), 1.4)
	# Grout lines across the landing rect.
	var gu := lr.position.x
	while gu <= lr.end.x + 0.001:
		_line(_w(gu, lr.position.y), _w(gu, lr.end.y), _a(alt, 0.45), 1.2)
		gu += tile
	var gv := lr.position.y
	while gv <= lr.end.y + 0.001:
		_line(_w(lr.position.x, gv), _w(lr.end.x, gv), _a(alt, 0.45), 1.2)
		gv += tile
	# Warm wash over the terrace for cohesion.
	_poly([_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), _w(lr.end.x, lr.end.y), _w(lr.position.x, lr.end.y)], _a(Pal.AMBER, 0.06))
	# Centre inlay: terracotta flower tile.
	_draw_inlay_square(lr.get_center(), 0.5, 0.3, _a(Pal.mix(Pal.CREAM, base, 0.15), 0.9), _a(Pal.mix(Pal.TERRACOTTA, alt, 0.3), 0.92), _a(Pal.CREAM, 0.95))
	# Decor strips: soil base under the planters.
	_poly([_w(-hw, -hd), _w(-hw, hd), _w(-hw + def.landing_inset_u, hd), _w(-hw + def.landing_inset_u, -hd)], _a(Pal.mix(alt, Pal.CHARCOAL, 0.25), 0.85))
	_poly([_w(-hw + def.landing_inset_u, -hd), _w(hw, -hd), _w(hw, -hd + def.landing_inset_v), _w(-hw + def.landing_inset_u, -hd + def.landing_inset_v)], _a(Pal.mix(alt, Pal.CHARCOAL, 0.22), 0.85))

	# String-light poles behind the planters.
	var pole_a := Vector2(-hw + 0.5, -hd + 0.4)
	var pole_b := Vector2(hw - 0.38, -hd + 0.45)
	var top_a := _w(pole_a.x, pole_a.y, 1.18)
	var top_b := _w(pole_b.x, pole_b.y, 1.18)
	_line(_w(pole_a.x, pole_a.y), top_a, _a(Pal.CHARCOAL, 0.9), 2.6)
	_line(_w(pole_b.x, pole_b.y), top_b, _a(Pal.CHARCOAL, 0.9), 2.6)

	# Planter boxes (back first).
	var planter_col := Pal.mix(alt, Pal.CHARCOAL, 0.3)
	# Planter B runs along the far v strip (right-back of the terrace).
	_draw_box(-0.1 + 1.62, -hd + 0.5, 1.74, 0.33, 0.0, 0.3, Pal.mix(Pal.CHARCOAL, Pal.SAGE_DARK, 0.35), Pal.mix(planter_col, Pal.CREAM, 0.06), Pal.mix(planter_col, Pal.CHARCOAL, 0.3))
	# Planter A runs along the far u strip (left-back of the terrace).
	_draw_box(-hw + 0.5, 0.22, 0.33, 1.86, 0.0, 0.3, Pal.mix(Pal.CHARCOAL, Pal.SAGE_DARK, 0.35), Pal.mix(planter_col, Pal.CREAM, 0.06), Pal.mix(planter_col, Pal.CHARCOAL, 0.3))

	# Foliage: draw planter B's plants then planter A's, back-to-front.
	_draw_foliage(-0.2 + 1.62, -hd + 0.52, 0.42, 1.58, 0.16, 13, 15.0)
	_draw_foliage(-hw + 0.52, 0.22, 0.42, 0.16, 1.62, 12, 14.0)

	# String lights: a sagging line of warm bulbs across the back of the terrace.
	draw_polyline(_sag_curve(top_a, top_b, 34.0, 14), _a(Pal.CHARCOAL, 0.55), 1.8, true)
	for p in garden_bulb_points():
		draw_circle(p + Vector2(0, 5), 9.5, _a(Pal.AMBER, 0.13))
		draw_circle(p + Vector2(0, 5), 5.4, _a(Pal.AMBER, 0.3))
		draw_circle(p + Vector2(0, 5), 2.9, Pal.mix(Pal.AMBER, Pal.CREAM, 0.45))


## Local positions of the garden string-light bulbs (shared with RooftopMotion).
func garden_bulb_points() -> Array[Vector2]:
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var top_a := _w(-hw + 0.5, -hd + 0.4, 1.18)
	var top_b := _w(hw - 0.38, -hd + 0.45, 1.18)
	var points: Array[Vector2] = []
	var count := 7
	for i in range(1, count + 1):
		var t := float(i) / float(count)
		points.append(top_a.lerp(top_b, t) + Vector2(0, 34.0 * sin(t * PI)))
	return points


func _sag_curve(a: Vector2, b: Vector2, sag: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / float(steps)
		pts.append(a.lerp(b, t) + Vector2(0, sag * sin(t * PI)))
	return pts


func _draw_foliage(cu: float, cv: float, base_z: float, half_u: float, half_v: float, count: int, size: float) -> void:
	var blobs: Array = []
	for i in count:
		var gu := cu + _rng.randf_range(-half_u, half_u)
		var gv := cv + _rng.randf_range(-half_v, half_v)
		var p := _w(gu, gv, base_z)
		blobs.append({
			"pos": p,
			"r": size * _rng.randf_range(0.72, 1.28),
			"tone": _rng.randf(),
			"lift": _rng.randf_range(0.0, 20.0),
		})
	blobs.sort_custom(func(a, b): return a["pos"].y < b["pos"].y)
	# One soft shadow under the whole mass.
	_poly_cols([_w(cu - half_u - 0.1, cv - half_v - 0.1, 0.31), _w(cu + half_u + 0.1, cv - half_v - 0.1, 0.31), _w(cu + half_u + 0.1, cv + half_v + 0.25, 0.31), _w(cu - half_u - 0.1, cv + half_v + 0.25, 0.31)],
		[_a(Pal.CHARCOAL, 0.25), _a(Pal.CHARCOAL, 0.25), _a(Pal.CHARCOAL, 0.25), _a(Pal.CHARCOAL, 0.25)])
	for b in blobs:
		var tone: float = b["tone"]
		var col: Color = Pal.SAGE_DARK.lerp(Pal.SAGE, clampf(tone * 1.5, 0.15, 1.0))
		if tone > 0.82:
			col = col.lerp(Pal.CREAM, 0.14)
		var pos: Vector2 = b["pos"] - Vector2(0, b["lift"])
		var r: float = b["r"]
		draw_circle(pos, r, col)
		draw_circle(pos + Vector2(-r * 0.28, -r * 0.3), r * 0.42, _a(Pal.mix(col, Pal.CREAM, 0.4), 0.38))
	# A few blossoms.
	for i in maxi(4, count / 2):
		var gu := cu + _rng.randf_range(-half_u, half_u)
		var gv := cv + _rng.randf_range(-half_v, half_v)
		var p := _w(gu, gv, base_z) + Vector2(_rng.randf_range(-8, 8), -_rng.randf_range(8, 26))
		var fc: Color = [Pal.AMBER, Pal.CREAM, Pal.PLUM, Pal.AMBER][i % 4]
		draw_circle(p, _rng.randf_range(2.4, 3.8), fc)


# ---------------------------------------------------------------------------
# Style: SKYLIGHT
# ---------------------------------------------------------------------------
func _draw_skylight() -> void:
	var lr := def.landing_rect_local()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var base := def.roof_color
	var alt := def.roof_color_alt
	# Decor strips: darker stone border.
	_poly([_w(-hw, -hd), _w(-hw, hd), _w(-hw + def.landing_inset_u, hd), _w(-hw + def.landing_inset_u, -hd)], _a(Pal.shade(base, -0.13), 0.55))
	_poly([_w(-hw + def.landing_inset_u, -hd), _w(hw, -hd), _w(hw, -hd + def.landing_inset_v), _w(-hw + def.landing_inset_u, -hd + def.landing_inset_v)], _a(Pal.shade(base, -0.11), 0.5))
	# Landing: light stone pavers with a subtle diagonal checker.
	var tile := 0.64
	var cols := int(ceil((lr.end.x - lr.position.x) / tile))
	var rows := int(ceil((lr.end.y - lr.position.y) / tile))
	for r in rows:
		for c in cols:
			if (r + c) % 2 == 0:
				continue
			var cell := _clipped_cell(lr, lr.position.x + c * tile, lr.position.x + (c + 1) * tile, lr.position.y + r * tile, lr.position.y + (r + 1) * tile)
			if cell.size() >= 4:
				_batch_colored_polygon(cell, _a(Pal.shade(base, 0.1), 0.4))
	_poly([_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), _w(lr.end.x, lr.end.y), _w(lr.position.x, lr.end.y)], _a(Pal.AMBER, 0.07))
	for c in range(1, cols):
		var u := lr.position.x + c * tile
		_line(_w(u, lr.position.y), _w(u, lr.end.y), _a(alt, 0.5), 1.3)
	for r in range(1, rows):
		var v := lr.position.y + r * tile
		_line(_w(lr.position.x, v), _w(lr.end.x, v), _a(alt, 0.5), 1.3)
	# Inner shadow lines along the decor boundary.
	_line(_w(lr.position.x, lr.position.y), _w(lr.position.x, lr.end.y), _a(Pal.CHARCOAL, 0.2), 3.0)
	_line(_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), _a(Pal.CHARCOAL, 0.2), 3.0)
	_line(_w(lr.position.x, lr.position.y), _w(lr.position.x, lr.end.y), _a(Pal.CREAM, 0.3), 1.8)
	_line(_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), _a(Pal.CREAM, 0.3), 1.8)
	# Centre inlay: amber glass mosaic.
	_draw_inlay_square(lr.get_center(), 0.5, 0.3, _a(Pal.mix(Pal.CREAM, base, 0.2), 0.85), _a(Pal.mix(def.accent_color, Pal.TERRACOTTA, 0.35), 0.9), _a(Pal.CREAM, 0.95))
	# Two glowing glass skylights in the decor strips.
	_draw_skylight_dome(Vector2(-hw + 0.5, 0.25), 0.36, 0.78, 0.56)
	_draw_skylight_dome(Vector2(0.42, -hd + 0.5), 0.82, 0.34, 0.56)


func _draw_skylight_dome(g: Vector2, hu: float, hv: float, height: float) -> void:
	var b0 := _w(g.x - hu, g.y - hv)
	var b1 := _w(g.x + hu, g.y - hv)
	var b2 := _w(g.x + hu, g.y + hv)
	var b3 := _w(g.x - hu, g.y + hv)
	var apex := _w(g.x, g.y, height)
	# Glow spilled onto the roof.
	for i in 3:
		var grow := 0.16 * float(i + 1)
		_poly([_w(g.x - hu - grow, g.y - hv - grow), _w(g.x + hu + grow, g.y - hv - grow), _w(g.x + hu + grow, g.y + hv + grow), _w(g.x - hu - grow, g.y + hv + grow)], _a(Pal.AMBER, 0.05))
	# Curb frame.
	_draw_box(g.x, g.y, hu + 0.05, hv + 0.05, 0.1, 0.1, Pal.mix(def.roof_color, Pal.CHARCOAL, 0.25), Pal.mix(def.roof_color, Pal.CHARCOAL, 0.15), Pal.mix(def.roof_color, Pal.CHARCOAL, 0.4))
	# Glass faces (back faces first then the two lit front faces).
	var warm := Pal.mix(def.accent_color, Pal.DUSK_ROSE, 0.12)
	_poly([b3, b0, apex], Pal.mix(warm, Pal.LAVENDER, 0.35))
	_poly([b0, b1, apex], Pal.mix(warm, Pal.CREAM, 0.22))
	_poly([b2, b3, apex], Pal.mix(warm, Pal.TERRACOTTA, 0.28))
	_poly([b1, b2, apex], warm)
	# Bright pane highlights.
	_poly([b0.lerp(b1, 0.5), b1.lerp(b2, 0.5), apex.lerp(b1, 0.45)], _a(Pal.CREAM, 0.22))
	_poly([b2.lerp(b3, 0.45), b3.lerp(b0, 0.5), apex.lerp(b3, 0.55)], _a(Pal.CREAM, 0.12))
	# Frame bars and mullions.
	var frame := _a(Pal.mix(Pal.CREAM, Pal.CHARCOAL, 0.35), 0.9)
	for base_pt in [b0, b1, b2, b3]:
		_line(base_pt, apex, frame, 2.6)
	_line(b0.lerp(b1, 0.5), apex, _a(frame, 0.55), 1.5)
	_line(b2.lerp(b3, 0.5), apex, _a(frame, 0.55), 1.5)
	_line(b0.lerp(b3, 0.5), apex, _a(frame, 0.55), 1.5)
	_line(b1.lerp(b2, 0.5), apex, _a(frame, 0.55), 1.5)
	draw_circle(apex, 4.2, Pal.mix(Pal.CREAM, Pal.CHARCOAL, 0.2))


# ---------------------------------------------------------------------------
# Style: TOWER
# ---------------------------------------------------------------------------
func _draw_tower() -> void:
	var lr := def.landing_rect_local()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var base := def.roof_color
	var alt := def.roof_color_alt
	# Landing surface: smooth pale stone.
	_poly([_w(lr.position.x, lr.position.y), _w(lr.end.x, lr.position.y), _w(lr.end.x, lr.end.y), _w(lr.position.x, lr.end.y)], _a(Pal.shade(base, 0.1), 0.85))
	# Stone joints.
	for i in 4:
		var u := lr.position.x + (lr.size.x) * float(i + 1) / 5.0
		_line(_w(u, lr.position.y), _w(u, lr.end.y), _a(alt, 0.3), 1.3)
		var v := lr.position.y + (lr.size.y) * float(i + 1) / 5.0
		_line(_w(lr.position.x, v), _w(lr.end.x, v), _a(alt, 0.3), 1.3)
	# Compass rosette at the landing centre.
	_draw_tower_rosette(lr.get_center())

	# Raised parapet occupying the decor strips.
	var wall_top := Pal.mix(def.wall_color, Pal.CREAM, 0.2)
	var wall_south := Pal.mix(def.wall_color, Pal.CREAM, 0.06)
	var wall_east := Pal.mix(def.wall_color, Pal.CHARCOAL, 0.3)
	# Long side along the far u strip, then the far v strip.
	_draw_box(-hw + def.landing_inset_u * 0.5, 0.0, def.landing_inset_u * 0.5, hd - 0.02, 0.24, 0.24, wall_top, wall_south, wall_east)
	_draw_box((lr.position.x + lr.end.x) * 0.5, -hd + def.landing_inset_v * 0.5, lr.size.x * 0.5, def.landing_inset_v * 0.5, 0.24, 0.24, wall_top, wall_south, wall_east)
	# Corner posts with pyramid caps.
	for post in [Vector2(-hw + 0.16, -hd + 0.16), Vector2(-hw + 0.16, hd - 0.16), Vector2(hw - 0.16, -hd + 0.16)]:
		_draw_box(post.x, post.y, 0.17, 0.17, 0.4, 0.4, Pal.shade(base, 0.12), Pal.mix(def.wall_color, Pal.CREAM, 0.04), Pal.mix(def.wall_color, Pal.CHARCOAL, 0.32))
		var apex := _w(post.x, post.y, 0.58)
		_poly([_w(post.x - 0.17, post.y - 0.17, 0.4), _w(post.x + 0.17, post.y - 0.17, 0.4), apex], Pal.shade(base, 0.2))
		_poly([_w(post.x + 0.17, post.y - 0.17, 0.4), _w(post.x + 0.17, post.y + 0.17, 0.4), apex], Pal.mix(base, Pal.CHARCOAL, 0.2))
		_poly([_w(post.x + 0.17, post.y + 0.17, 0.4), _w(post.x - 0.17, post.y + 0.17, 0.4), apex], Pal.mix(base, Pal.CHARCOAL, 0.1))
	# Weathervane rising from the far corner.
	_draw_weathervane(Vector2(-hw + 0.16, -hd + 0.16))


func _draw_tower_rosette(c: Vector2) -> void:
	var outline := _a(Pal.mix(Pal.TERRACOTTA, Pal.CHARCOAL, 0.25), 0.85)
	_batch_colored_polygon(_ground_circle(c, 0.68), _a(Pal.mix(Pal.CREAM, def.roof_color, 0.2), 0.8))
	draw_polyline(_closed(_ground_circle(c, 0.68)), outline, 2.0, true)
	_batch_colored_polygon(_ground_circle(c, 0.56), _a(Pal.mix(Pal.TERRACOTTA, def.roof_color_alt, 0.35), 0.9))
	draw_polyline(_closed(_ground_circle(c, 0.56)), _a(Pal.CREAM, 0.4), 1.6, true)
	# Eight-point star: two overlapping squares.
	var r1 := 0.46
	var r2 := 0.3
	_poly([_w(c.x - r1, c.y), _w(c.x, c.y - r1), _w(c.x + r1, c.y), _w(c.x, c.y + r1)], _a(Pal.CREAM, 0.85))
	_poly([_w(c.x - r2, c.y - r2), _w(c.x + r2, c.y - r2), _w(c.x + r2, c.y + r2), _w(c.x - r2, c.y + r2)], _a(Pal.mix(Pal.CREAM, def.accent_color, 0.4), 0.85))
	_batch_colored_polygon(_ground_circle(c, 0.16), _a(Pal.mix(Pal.TERRACOTTA, Pal.CHARCOAL, 0.3), 0.95))
	_batch_colored_polygon(_ground_circle(c, 0.07), Pal.AMBER)


func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	if out.size() > 0:
		out.append(out[0])
	return out


func _ground_circle(center: Vector2, radius: float, segments: int = 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(_w(center.x + cos(a) * radius, center.y + sin(a) * radius))
	return pts


func _draw_weathervane(g: Vector2) -> void:
	var base := _w(g.x, g.y, 0.55)
	var top := _w(g.x, g.y, 1.75)
	_line(base, top, _a(Pal.CHARCOAL, 0.95), 2.8)
	# compass cross bars
	_line(top + Vector2(-16, 6), top + Vector2(16, -6), _a(Pal.CHARCOAL, 0.9), 2.2)
	# arrow pointing right, with a small amber pennant
	var a0 := top + Vector2(-8, 3)
	var a1 := top + Vector2(26, -10)
	_line(a0, a1, _a(Pal.CHARCOAL, 0.95), 3.0)
	_poly([a1 + Vector2(12, -5), a1 + Vector2(-4, -8), a1 + Vector2(-1, 5)], _a(Pal.CHARCOAL, 0.95))
	_poly([a0 + Vector2(1, 1), a0 + Vector2(4, -14), a0 + Vector2(13, -5)], Pal.AMBER)
	draw_circle(top + Vector2(4, 16), 6.0, _a(Pal.AMBER, 0.18))
	draw_circle(top + Vector2(4, 16), 2.8, _a(Pal.AMBER, 0.95))


# ---------------------------------------------------------------------------
# Introspection helpers used by RooftopMotion and tests
# ---------------------------------------------------------------------------
func smoke_origin() -> Vector2:
	# World-local position of the chimney top, matching _draw_chimney / _draw_chimney_pot.
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	if def.style == RooftopDef.Style.FLAT_CHIMNEY:
		return _w(-hw + 0.44, -hd + 0.42, 1.12 + 0.42 + 0.62)
	return Vector2.ZERO
