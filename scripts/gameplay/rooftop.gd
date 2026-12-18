class_name Rooftop
extends Node2D
## Procedural isometric rooftop. Every rooftop is drawn in code from its
## [RooftopDef]: facade + windows, the landable top surface, a centre inlay that
## anchors perfect landings, and style-specific decoration placed only in the
## reserved strips along the far edges so it never hides the landing surface.

var def: RooftopDef
var geometry: RooftopGeometry
var _rng := RandomNumberGenerator.new()
var _motion: RooftopMotion
var _target_glow: Node2D
var _inlay_strength: float = 1.0
var _pulse: Tween
var _focus_tween: Tween
## Night tint for roofs that are neither the current nor the next one, so the
## pair the player is judging stands out. Visual only.
const UNFOCUSED := Color(0.7, 0.72, 0.84)
## Z units of facade below the rim. Negative: reach the street (world roofs).
var street_drop: float = -1.0
## Fade the facade base out instead of reaching a street (menu, previews).
var fade_facade: bool = false
## Window light probability; raised at night by the atmosphere.
var lit_chance: float = 0.45
## Street and lower neighbours around this roof (gameplay world only).
var block: CityBlock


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


## Eases the roof in or out of the night tint (see [constant UNFOCUSED]).
func set_focus(on: bool, immediate: bool = false) -> void:
	var target := Color(1, 1, 1) if on else UNFOCUSED
	if _focus_tween != null:
		_focus_tween.kill()
	if immediate or not is_inside_tree():
		modulate = target
		return
	_focus_tween = create_tween()
	_focus_tween.tween_property(self, "modulate", target, 0.45).set_trans(Tween.TRANS_SINE)


func _draw_jump_glow() -> void:
	var c := geometry.landing_center - geometry.center
	# A dark halo under the amber keeps the mark readable on pale painted roofs.
	var r0 := 0.75
	var base := PackedVector2Array([_w(c.x - r0, c.y - r0), _w(c.x + r0, c.y - r0), _w(c.x + r0, c.y + r0), _w(c.x - r0, c.y + r0), _w(c.x - r0, c.y - r0)])
	_target_glow.draw_polyline(base, _a(Pal.DEEP_NAVY, 0.4), 7.0, true)
	for i in range(3):
		var r := 0.75 + float(i) * 0.14
		var outline := PackedVector2Array([_w(c.x - r, c.y - r), _w(c.x + r, c.y - r), _w(c.x + r, c.y + r), _w(c.x - r, c.y + r), _w(c.x - r, c.y - r)])
		if i == 0:
			_target_glow.draw_colored_polygon(outline.slice(0, 4), _a(Pal.AMBER, 0.34))
		_target_glow.draw_polyline(outline, _a(Pal.AMBER, [1.0, 0.32, 0.14][i]), 4.0 if i == 0 else 2.2, true)
	var r1 := 0.36
	_target_glow.draw_polyline(PackedVector2Array([_w(c.x - r1, c.y - r1), _w(c.x + r1, c.y - r1), _w(c.x + r1, c.y + r1), _w(c.x - r1, c.y + r1), _w(c.x - r1, c.y - r1)]), _a(Pal.AMBER, 0.9), 2.6, true)


func setup(p_geometry: RooftopGeometry) -> void:
	geometry = p_geometry
	def = geometry.def
	position = Iso.project(geometry.center, geometry.elevation)
	z_index = 0
	_ensure_motion()
	queue_redraw()


func _ready() -> void:
	# The painted cutouts are drawn scaled; mipmaps keep them calm in motion.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ensure_motion()


func _ensure_motion() -> void:
	if def == null or _motion != null and is_instance_valid(_motion):
		return
	if uses_art():
		return
	if def.style == RooftopDef.Style.FLAT_CHIMNEY or def.style == RooftopDef.Style.GARDEN or def.has_smoke:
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
	draw_colored_polygon(PackedVector2Array(pts), col)


func _poly_cols(pts: Array, cols: Array) -> void:
	draw_polygon(PackedVector2Array(pts), PackedColorArray(cols))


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
	draw_colored_polygon(PackedVector2Array([t3, t2, t2 + drop, t3 + drop]), south_col)
	draw_colored_polygon(PackedVector2Array([t2, t1, t1 + drop, t2 + drop]), east_col)
	draw_colored_polygon(PackedVector2Array([t0, t1, t2, t3]), top_col)
	if outline.a > 0.0:
		_polyline([t0, t1, t2, t3], outline, 1.5, true)


# ---------------------------------------------------------------------------
# Main draw
# ---------------------------------------------------------------------------
func _draw() -> void:
	if def == null:
		return
	_rng.seed = 7919 + def.decor_seed * 104729 + int(def.id.hash() % 9973)
	if uses_art():
		_draw_art()
		return
	if def.city_detail.is_empty():
		_draw_facade()
	else:
		_draw_back_chimney()
		var painter := FacadePainter.new().setup(self, def.width * 0.5, def.depth * 0.5, facade_drop(), _arch(), def.city_detail, _rng.seed + def.archetype * 31)
		painter.fade_out = fade_facade
		painter.lit_chance = lit_chance
		painter.paint()
		_draw_facade_details()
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
# Painted building art
# ---------------------------------------------------------------------------
## Dressed city roofs use the painted building cutouts when one fits (see
## [method art_fit]); otherwise the roof keeps the drawn box renderer.
func uses_art() -> bool:
	return not art_fit().is_empty()


## The cutout chosen for this roof: {name, flip}. Visual seed only.
func art_choice() -> Dictionary:
	return ArtBuilding.pick(def.city_detail, Rect2(-def.width * 0.5, -def.depth * 0.5, def.width, def.depth), def.decor_seed * 7 + def.archetype * 3 + (geometry.step_index if geometry != null else 0))


func landing_corners() -> Dictionary:
	var lr := def.landing_rect_local()
	return {"top": _w(lr.position.x, lr.position.y), "right": _w(lr.end.x, lr.position.y),
		"front": _w(lr.end.x, lr.end.y), "left": _w(lr.position.x, lr.end.y)}


## {name, flip, roof}: the cutout scaled onto the old box footprint so gaps
## keep their pre-art size, with its painted flat roof ("roof", local
## corners) inside the landing rectangle. Empty when no cutout fits.
func art_fit() -> Dictionary:
	if def == null or def.city_detail.is_empty() or ArtBuilding.names_for(def.city_detail).is_empty():
		return {}
	var choice := art_choice()
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var foot := {"top": _w(-hw, -hd), "right": _w(hw, -hd), "front": _w(hw, hd), "left": _w(-hw, hd)}
	var roof := ArtBuilding.fit_to_footprint(choice.name, choice.flip, foot)
	var lr := def.landing_rect_local().grow(0.05)
	for k: String in roof:
		if not lr.has_point(Iso.unproject(roof[k])):
			return {}
	return {"name": choice.name, "flip": choice.flip, "roof": roof}


func _draw_art() -> void:
	var fit := art_fit()
	var street_y := _w(def.width * 0.5, def.depth * 0.5, -facade_drop()).y
	var haze: Color = CityStyle.palette(def.city_detail).street
	if fade_facade:
		haze = Color(haze, 0.0)
	ArtBuilding.draw(self, fit.name, fit.flip, fit.roof, street_y, Atmosphere.art_tint(), haze, FacadePainter.FOG_MAX, FacadePainter.FOG_FULL * Iso.Z_SCALE)


# ---------------------------------------------------------------------------
# Facade
# ---------------------------------------------------------------------------
func _draw_facade() -> void:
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


## The building family of this roof (empty for the legacy look).
func _arch() -> Dictionary:
	return CityStyle.archetype(def.city_detail, def.archetype) if not def.city_detail.is_empty() else {}


func _material() -> String:
	return str(_arch().get("roof", "terracotta")) if not def.city_detail.is_empty() else "terracotta"


func facade_drop() -> float:
	if street_drop >= 0.0:
		return street_drop
	var elevation := geometry.elevation if geometry != null else 0.0
	return elevation + FacadePainter.STREET_Z


## A chimney stack standing just behind the far corner. It is drawn before
## the top surface so the roof hides its base, never on the landing area.
func _draw_back_chimney() -> void:
	if def.style != RooftopDef.Style.TERRACOTTA and def.style != RooftopDef.Style.TOWNHOUSE:
		return
	var hw := def.width * 0.5
	var hd := def.depth * 0.5
	var g := Vector2(-hw + 0.45, -hd - 0.12)
	_draw_city_stack(g, 0.95, 0.26)


func _draw_city_stack(g: Vector2, height: float, half: float) -> void:
	var arch := _arch()
	var stone := Pal.mix(Color(arch.get("wall", def.wall_color)), Pal.CHARCOAL, 0.12)
	if def.city_detail == "paris":
		stone = Color("a65f4c")
	_draw_box(g.x, g.y, half * (1.8 if def.city_detail == "paris" else 1.0), half, height, height + 0.4, Pal.shade(stone, 0.12), Pal.mix(stone, Pal.CREAM, 0.05), Pal.mix(stone, Pal.CHARCOAL, 0.32))
	_draw_chimney_cap(g, height, half)


## City-specific chimney tops: tiled hood (Sarajevo), conical cap (Istanbul),
## a row of clay pots (Paris).
func _draw_chimney_cap(g: Vector2, height: float, half: float) -> void:
	match def.city_detail:
		"istanbul":
			var base_l := _w(g.x - half * 1.1, g.y + half * 1.1, height)
			var base_r := _w(g.x + half * 1.1, g.y - half * 1.1, height)
			var base_b := _w(g.x + half * 1.1, g.y + half * 1.1, height)
			var tip := _w(g.x, g.y, height + 0.62)
			_poly([base_l, base_b, tip], Color("8e959e"))
			_poly([base_b, base_r, tip], Color("6d747e"))
			draw_circle(tip, 2.2, Color("b8bec6"))
		"paris":
			for i in 3:
				var pu := g.x - half * 1.2 + half * 1.2 * float(i)
				_draw_chimney_pot(Vector2(pu, g.y), height + 0.34, 0.11)
		"sarajevo":
			var top := height + 0.08
			_draw_box(g.x, g.y, half * 1.35, half * 1.35, top, 0.08, Pal.shade(Pal.TERRACOTTA, 0.08), Pal.TERRACOTTA, Pal.mix(Pal.TERRACOTTA, Pal.CHARCOAL, 0.3))
			var apex := _w(g.x, g.y, top + 0.36)
			_poly([_w(g.x - half * 1.35, g.y + half * 1.35, top), _w(g.x + half * 1.35, g.y + half * 1.35, top), apex], Pal.mix(Pal.TERRACOTTA, Pal.CREAM, 0.08))
			_poly([_w(g.x + half * 1.35, g.y + half * 1.35, top), _w(g.x + half * 1.35, g.y - half * 1.35, top), apex], Pal.mix(Pal.TERRACOTTA, Pal.CHARCOAL, 0.28))


func _draw_wall_fade(a: Vector2, b: Vector2, col: Color, haze: Color) -> void:
	var fd := def.facade_depth
	var stops: Array[float] = [0.0, 0.42, 0.74, 1.0]
	var alphas: Array[float] = [1.0, 0.95, 0.6, 0.0]
	var tints: Array[float] = [0.08, 0.24, 0.52, 0.9]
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
				_line(_wall_point(0, 0.0, d), _wall_point(0, 1.0, d), _a(Pal.CHARCOAL, 0.16), 1.4)
				_line(_wall_point(1, 0.0, d), _wall_point(1, 1.0, d), _a(Pal.CHARCOAL, 0.2), 1.4)
	var _unused := wall


func _draw_window_rows(wall: int, wall_units: float, rows: Array, cols: int, lit_chance: float, arched: bool, win_units: float, win_h: float) -> void:
	var s_half := win_units / wall_units * 0.5
	var d_top_offset := 0.05
	for d_top_v in rows:
		var d_top: float = float(d_top_v)
		var fade := clampf(1.2 - d_top / (def.facade_depth * 0.92), 0.2, 1.0)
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
	draw_colored_polygon(pts, col)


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
	draw_colored_polygon(pts, gable_col)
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
	draw_colored_polygon(_wall_ellipse(0, s_c, d_c, rs * 1.06, rd * 1.06, 28), _a(Pal.mix(Pal.CHARCOAL, def.roof_color_alt, 0.3), 0.95))
	draw_colored_polygon(_wall_ellipse(0, s_c, d_c, rs * 0.94, rd * 0.94, 28), def.accent_color)
	draw_colored_polygon(_wall_ellipse(0, s_c, d_c, rs * 0.7, rd * 0.7, 24), _a(Pal.CREAM, 0.5))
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


## Roofing pattern for the city's material: clay tiles, zinc standing seams,
## slate courses or lead sheets. Only the pattern differs; the surface itself
## is the same flat landing plane.
func _draw_roof_surface(u0: float, u1: float, v0: float, v1: float, row_h: float, tile_len: float, course_col: Color, seam_col: Color, scallop_col: Color) -> void:
	match _material():
		"zinc", "lead":
			var step := 0.36 if _material() == "zinc" else 0.62
			var u := u0 + step
			while u < u1 - 0.05:
				_line(_w(u, v0), _w(u, v1), _a(Pal.shade(def.roof_color, -0.25), 0.5), 1.6)
				_line(_w(u + 0.04, v0), _w(u + 0.04, v1), _a(Pal.CREAM, 0.16), 1.0)
				u += step
			var v := v0 + 1.3
			while v < v1 - 0.2:
				_line(_w(u0, v), _w(u1, v), _a(Pal.shade(def.roof_color, -0.25), 0.22), 1.0)
				v += 1.3
		"slate":
			_draw_tiles_region(u0, u1, v0, v1, row_h * 0.6, tile_len * 0.55, course_col, seam_col, Color(0, 0, 0, 0))
		"alaturka":
			_draw_tiles_region(u0, u1, v0, v1, row_h * 1.1, tile_len * 0.8, course_col, seam_col, _a(scallop_col, scallop_col.a * 1.3))
		_:
			_draw_tiles_region(u0, u1, v0, v1, row_h, tile_len, course_col, seam_col, scallop_col)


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
	_draw_roof_surface(-hw + 0.02, hw - 0.02, -hd + 0.02, hd - 0.02, 0.42, 0.68,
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
	_draw_roof_surface(-hw + 0.02, hw - 0.02, -hd + 0.02, hd - 0.02, 0.4, 0.62,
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
	# City chimney top, or the classic terracotta pot on the flue.
	if def.city_detail in ["istanbul", "paris"]:
		_draw_chimney_cap(g, height + 0.13, half)
	else:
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
			draw_colored_polygon(cell, _a(col, 0.82))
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
				draw_colored_polygon(cell, _a(Pal.shade(base, 0.1), 0.4))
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
	draw_colored_polygon(_ground_circle(c, 0.68), _a(Pal.mix(Pal.CREAM, def.roof_color, 0.2), 0.8))
	draw_polyline(_closed(_ground_circle(c, 0.68)), outline, 2.0, true)
	draw_colored_polygon(_ground_circle(c, 0.56), _a(Pal.mix(Pal.TERRACOTTA, def.roof_color_alt, 0.35), 0.9))
	draw_polyline(_closed(_ground_circle(c, 0.56)), _a(Pal.CREAM, 0.4), 1.6, true)
	# Eight-point star: two overlapping squares.
	var r1 := 0.46
	var r2 := 0.3
	_poly([_w(c.x - r1, c.y), _w(c.x, c.y - r1), _w(c.x + r1, c.y), _w(c.x, c.y + r1)], _a(Pal.CREAM, 0.85))
	_poly([_w(c.x - r2, c.y - r2), _w(c.x + r2, c.y - r2), _w(c.x + r2, c.y + r2), _w(c.x - r2, c.y + r2)], _a(Pal.mix(Pal.CREAM, def.accent_color, 0.4), 0.85))
	draw_colored_polygon(_ground_circle(c, 0.16), _a(Pal.mix(Pal.TERRACOTTA, Pal.CHARCOAL, 0.3), 0.95))
	draw_colored_polygon(_ground_circle(c, 0.07), Pal.AMBER)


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
	if not def.city_detail.is_empty() and (def.style == RooftopDef.Style.TERRACOTTA or def.style == RooftopDef.Style.TOWNHOUSE):
		return _w(-hw + 0.45, -hd - 0.12, 1.6)
	return Vector2.ZERO


## Re-check ambient motion after the definition has been dressed for a city.
func refresh_motion() -> void:
	_ensure_motion()
