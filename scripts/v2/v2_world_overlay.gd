class_name V2WorldOverlay
extends Node2D
## World-space interactive visual cues for KROVOVI 2.0:
##   - First-jump micro-onboarding pulsing target reticle & auto-fading
##     ground-projected charge arc (exact JumpCalculator math)
##   - Crisp landing-surface rim glow so walkable planes read cleanly at dusk/night
##   - Diamond branch route selection cues (aim tether + Safe / Risk★ badges)
##   - Hovering collectible Copper Charms with roof-plane shadow alignment
##   - Interactive Baščaršija Bazaar Lanterns (unlit silhouette -> warm bloom)
##   - Sebilj-inspired miniature wooden/copper pavilion at Level 5's finale
##
## Ground-plane elements draw at z_index = 986 (above rooftops, strictly below
## CatShadow at 990 and Cat at 1000). Floating badges & charm sparkles draw via a
## lightweight foreground child at z_index = 1040.

var _fg: Node2D
var _t := 0.0
var _font: Font

# Live state pushed from Game each frame / event.
var active := false
var cat_ground := Vector2.ZERO
var cat_elev := 0.0
var charging := false
var charge_preview_ground := Vector2.ZERO
var charge_preview_elev := 0.0
var charge_ratio := 0.0
var guide_alpha := 0.0
var flow_tier := 0

var target_geo: RooftopGeometry = null
var alt_geo: RooftopGeometry = null
var branch_active := false
var branch_selected_alt := false

var collectibles: Array[Dictionary] = []
var lanterns: Array[Dictionary] = []
var sebilj_pos := Vector2.ZERO
var sebilj_enabled := false
var sebilj_arrived := false
var sebilj_arrive_t := 0.0

## Brief miss-spot marker so players immediately see whether they fell short/far.
var _miss_timer := 0.0
var _miss_pos := Vector2.ZERO
var _miss_kind := ""


class ForegroundLayer extends Node2D:
	var owner_overlay: V2WorldOverlay
	func _draw() -> void:
		if owner_overlay != null:
			owner_overlay._draw_foreground(self)


func _ready() -> void:
	z_as_relative = false
	z_index = 986
	_font = Typo.ui_semibold()
	_fg = ForegroundLayer.new()
	_fg.name = "V2OverlayFg"
	_fg.owner_overlay = self
	_fg.z_as_relative = false
	_fg.z_index = 1040
	add_child(_fg)


func reset() -> void:
	active = false
	charging = false
	guide_alpha = 0.0
	flow_tier = 0
	target_geo = null
	alt_geo = null
	branch_active = false
	branch_selected_alt = false
	collectibles.clear()
	lanterns.clear()
	sebilj_enabled = false
	sebilj_arrived = false
	sebilj_arrive_t = 0.0
	_miss_timer = 0.0
	_redraw()


func setup_level(p_collectibles: Array[Dictionary], p_lanterns: Array[Dictionary], p_sebilj_enabled: bool, p_sebilj_geo: RooftopGeometry) -> void:
	active = true
	collectibles = p_collectibles
	lanterns = p_lanterns
	sebilj_enabled = p_sebilj_enabled and p_sebilj_geo != null
	sebilj_arrived = false
	sebilj_arrive_t = 0.0
	if sebilj_enabled:
		var back := p_sebilj_geo.center + Vector2(-p_sebilj_geo.def.width * 0.28, -p_sebilj_geo.def.depth * 0.28)
		sebilj_pos = Iso.project(back, p_sebilj_geo.elevation)
	_redraw()


func set_targets(p_primary: RooftopGeometry, p_alt: RooftopGeometry, p_selected_alt: bool) -> void:
	target_geo = p_primary
	alt_geo = p_alt
	branch_active = p_primary != null and p_alt != null
	branch_selected_alt = p_selected_alt and branch_active
	_redraw()


func show_miss_marker(world_pos: Vector2, reason: String) -> void:
	_miss_pos = world_pos
	_miss_kind = reason
	_miss_timer = 1.6
	_redraw()


func trigger_sebilj_arrival() -> void:
	if sebilj_enabled:
		sebilj_arrived = true
		sebilj_arrive_t = 0.0
		_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	var reduced := UiTokens.reduced_motion()
	if not reduced:
		_t += delta
	if sebilj_arrived:
		sebilj_arrive_t += delta
	if _miss_timer > 0.0:
		_miss_timer = maxf(0.0, _miss_timer - delta)
	if not reduced or charging or _miss_timer > 0.0 or sebilj_arrived:
		_redraw()


func _redraw() -> void:
	queue_redraw()
	if _fg != null:
		_fg.queue_redraw()


func _active_target() -> RooftopGeometry:
	return alt_geo if (branch_active and branch_selected_alt) else target_geo


func _draw() -> void:
	if not active:
		return
	# 1. Subtle walkable rim highlight on target roof(s) so landing bounds stay
	#    crystal clear under Golden Hour, Twilight, and Night Bazaar palettes.
	if target_geo != null:
		_draw_roof_rim(target_geo, not branch_selected_alt, false)
	if branch_active and alt_geo != null:
		_draw_roof_rim(alt_geo, branch_selected_alt, true)

	# 2. Gentle aim tether line from cat to currently targeted roof center.
	var sel := _active_target()
	if sel != null:
		_draw_aim_tether(sel)

	# 3. Auto-fading first-jump / assisted charge landing guide (exact JumpCalculator projection).
	if charging and guide_alpha > 0.02 and sel != null:
		_draw_charge_guide(sel)

	# 4. Ground-plane shadows for uncollected Copper Charms (so landing accuracy is exact).
	for c in collectibles:
		if bool(c.get("collected", false)):
			continue
		var gp: Vector2 = c.ground
		var ez: float = float(c.elevation)
		var pos := Iso.project(gp, ez)
		draw_circle(pos + Vector2(0, 2), 9.0, Color(0.08, 0.06, 0.12, 0.34))
		# Crisp gold alignment ring on the roof surface.
		var ring_col := Color("ffd97d") if bool(c.get("flow_bonus", false)) else Pal.AMBER
		draw_arc(pos, 12.0, 0.0, TAU, 24, Pal.with_alpha(ring_col, 0.52), 1.8, true)

	# 5. Interactive Bazaar Lanterns (posts & warm light pools on roofs).
	for l in lanterns:
		_draw_lantern(l)

	# 6. Baščaršija Sebilj-inspired finale pavilion behind Level 5's landing zone.
	if sebilj_enabled:
		_draw_sebilj(sebilj_pos)


func _draw_foreground(ci: CanvasItem) -> void:
	if not active:
		return
	# Hovering Copper Charms drawn cleanly above roofs.
	for c in collectibles:
		if bool(c.get("collected", false)):
			continue
		_draw_collectible_charm(ci, c)

	# Branch selection badges ("SAFE" / "RISK ★") above the two candidate roofs.
	if branch_active and target_geo != null and alt_geo != null:
		_draw_branch_badge(ci, target_geo, Loc.t("v2.branch.safe"), not branch_selected_alt, false)
		_draw_branch_badge(ci, alt_geo, Loc.t("v2.branch.risk"), branch_selected_alt, true)

	# Brief actionable miss indicator.
	if _miss_timer > 0.0:
		var a := clampf(_miss_timer / 0.6, 0.0, 1.0)
		ci.draw_arc(_miss_pos, 16.0 + (1.6 - _miss_timer) * 14.0, 0.0, TAU, 24, Color(1.0, 0.45, 0.36, 0.72 * a), 2.5, true)


func _draw_roof_rim(geo: RooftopGeometry, is_selected: bool, is_risk: bool) -> void:
	var r := geo.landing_rect
	var z := geo.elevation
	var pts := PackedVector2Array([
		Iso.project(r.position, z),
		Iso.project(Vector2(r.end.x, r.position.y), z),
		Iso.project(r.end, z),
		Iso.project(Vector2(r.position.x, r.end.y), z),
		Iso.project(r.position, z),
	])
	var pulse := 0.85 + 0.15 * sin(_t * 3.2)
	var col := Color("ffd97d") if (is_risk and is_selected) else (Pal.AMBER if is_selected else Color("b4c2dc"))
	var alpha := (0.68 * pulse) if is_selected else 0.32
	var width := 2.8 if is_selected else 1.8
	draw_polyline(pts, Pal.with_alpha(col, alpha), width, true)

	# Pulsing target reticle at landing_center for selected roof.
	if is_selected:
		var c := Iso.project(geo.landing_center, z)
		var rr := 14.0 + (3.0 * sin(_t * 4.2) if not UiTokens.reduced_motion() else 0.0)
		draw_arc(c, rr, 0.0, TAU, 28, Pal.with_alpha(col, 0.55 * pulse), 2.2, true)


func _draw_aim_tether(sel: RooftopGeometry) -> void:
	var a := Iso.project(cat_ground, cat_elev)
	var b := Iso.project(sel.landing_center, sel.elevation)
	var segs := 9
	var alpha := 0.44 if branch_active else (0.34 * maxf(guide_alpha, 0.35))
	var col := Color("ffd97d") if branch_selected_alt else Pal.AMBER
	for i in segs:
		var t0 := (float(i) + 0.15) / float(segs)
		var t1 := (float(i) + 0.55) / float(segs)
		var p0 := a.lerp(b, t0)
		var p1 := a.lerp(b, t1)
		draw_line(p0, p1, Pal.with_alpha(col, alpha), 2.2, true)


func _draw_charge_guide(sel: RooftopGeometry) -> void:
	var a := Iso.project(cat_ground, cat_elev)
	var target_z := sel.elevation
	var land_pt := Iso.project(charge_preview_ground, target_z)
	var dist := cat_ground.distance_to(charge_preview_ground)
	var target_dist := cat_ground.distance_to(sel.landing_center)
	var delta_d := absf(dist - target_dist)
	var on_target := delta_d <= 0.60
	var col := Color("8cf2b8") if on_target else (Pal.AMBER if dist < target_dist else Color("ff8c6e"))

	# Subtle parabolic arc dots showing trajectory in world space.
	var apex := 1.45 + clampf((dist - 1.0) / 9.0, 0.0, 1.0) * 0.75
	var dots := 10
	for i in range(1, dots + 1):
		var k := float(i) / float(dots)
		var g := cat_ground.lerp(charge_preview_ground, k)
		var z := lerpf(cat_elev, target_z, k) + 4.0 * apex * k * (1.0 - k)
		var pt := Iso.project(g, z)
		draw_circle(pt, 3.0 if i < dots else 4.2, Pal.with_alpha(col, 0.65 * guide_alpha))

	# Landing footprint ring on the target plane (dual cue: shape + color).
	var rad := 11.0 if on_target else 9.0
	draw_circle(land_pt, rad * 0.45, Pal.with_alpha(col, 0.36 * guide_alpha))
	draw_arc(land_pt, rad, 0.0, TAU, 24, Pal.with_alpha(col, 0.88 * guide_alpha), 2.6, true)
	if on_target:
		# Extra crisp inner diamond when inside Perfect zone (not color-only!).
		var d := 6.5
		draw_polyline(PackedVector2Array([
			land_pt + Vector2(0, -d), land_pt + Vector2(d, 0),
			land_pt + Vector2(0, d), land_pt + Vector2(-d, 0), land_pt + Vector2(0, -d),
		]), Pal.with_alpha(Pal.CREAM, 0.92 * guide_alpha), 2.0, true)


func _draw_collectible_charm(ci: CanvasItem, c: Dictionary) -> void:
	var gp: Vector2 = c.ground
	var ez: float = float(c.elevation)
	var bob := 0.0 if UiTokens.reduced_motion() else sin(_t * 3.6 + gp.x) * 4.0
	var pos := Iso.project(gp, ez) + Vector2(0.0, -24.0 + bob)
	var is_flow := bool(c.get("flow_bonus", false))
	var glow_col := Color("ffe58f") if is_flow else Color("ffb85c")
	var pulse := 0.86 + 0.14 * sin(_t * 4.5 + gp.y)
	ci.draw_circle(pos, 18.0 * pulse, Pal.with_alpha(glow_col, 0.16))
	ci.draw_circle(pos, 11.0, Pal.with_alpha(glow_col, 0.28))

	# Stylized Bosnian copper crescent-fish charm medallion.
	var outer := PackedVector2Array([
		pos + Vector2(0, -11), pos + Vector2(9, -3), pos + Vector2(7, 8),
		pos + Vector2(0, 12), pos + Vector2(-7, 8), pos + Vector2(-9, -3),
	])
	ci.draw_colored_polygon(outer, Color("b86939") if not is_flow else Color("d89b38"))
	var inner := PackedVector2Array([
		pos + Vector2(0, -7.5), pos + Vector2(6, -1.5), pos + Vector2(4.5, 5.5),
		pos + Vector2(0, 8.2), pos + Vector2(-4.5, 5.5), pos + Vector2(-6, -1.5),
	])
	ci.draw_colored_polygon(inner, Color("ffd97d") if is_flow else Color("f6c270"))
	ci.draw_circle(pos + Vector2(-2.0, -2.5), 2.2, Pal.CREAM)


func _draw_lantern(l: Dictionary) -> void:
	var gp: Vector2 = l.ground
	var ez: float = float(l.elevation)
	var lit := bool(l.get("lit", false))
	var col: Color = l.get("color", Color("ffb85c"))
	var base := Iso.project(gp, ez)
	var post_col := Color("231f2e")
	var top := base + Vector2(0.0, -54.0)
	var hook := top + Vector2(12.0, 2.0)
	var sway := 0.0 if UiTokens.reduced_motion() else sin(_t * 2.4 + gp.x) * 1.8
	var lamp_c := hook + Vector2(sway, 12.0)

	# Wrought-iron Baščaršija bracket post.
	draw_line(base, top, post_col, 3.2, true)
	draw_line(top, hook, post_col, 2.4, true)
	draw_line(top + Vector2(0, 8), top + Vector2(8, 1), post_col, 1.8, true)

	if lit:
		var fl := 0.90 + 0.10 * sin(_t * 5.8 + gp.y)
		# Warm blooming light pool on the roof surface and around the lantern.
		draw_circle(base + Vector2(8, 2), 48.0 * fl, Pal.with_alpha(col, 0.10))
		draw_circle(base + Vector2(8, 2), 28.0 * fl, Pal.with_alpha(col, 0.14))
		draw_circle(lamp_c, 42.0 * fl, Pal.with_alpha(col, 0.14))
		draw_circle(lamp_c, 24.0 * fl, Pal.with_alpha(col, 0.24))
		draw_circle(lamp_c, 12.0 * fl, Pal.with_alpha(Pal.CREAM, 0.36))
	else:
		# Subtle inviting unlit halo so players notice interactive lanterns.
		var inv_pulse := 0.5 + 0.5 * sin(_t * 3.0 + gp.x)
		draw_arc(lamp_c, 12.0, 0.0, TAU, 18, Color(0.72, 0.80, 0.96, 0.24 * inv_pulse), 1.4, true)

	# Octagonal copper lantern cage.
	var body := PackedVector2Array([
		lamp_c + Vector2(-5.5, -7.5), lamp_c + Vector2(5.5, -7.5),
		lamp_c + Vector2(7.0, 0.0), lamp_c + Vector2(4.5, 8.5),
		lamp_c + Vector2(-4.5, 8.5), lamp_c + Vector2(-7.0, 0.0),
	])
	var glass := col.lightened(0.25) if lit else Color("3b4459")
	draw_colored_polygon(body, glass)
	draw_polyline(body, post_col, 1.6, true)
	# Copper cap & finial.
	draw_colored_polygon(PackedVector2Array([
		lamp_c + Vector2(-7.5, -7.5), lamp_c + Vector2(7.5, -7.5), lamp_c + Vector2(0.0, -13.5),
	]), Color("9c5d3a") if lit else Color("4a4552"))


func _draw_sebilj(at: Vector2) -> void:
	# Stylized miniature octagonal Baščaršija Sebilj pavilion (purely decorative).
	var glow := 0.45 + (0.55 * minf(sebilj_arrive_t / 0.8, 1.0) if sebilj_arrived else 0.0)
	var wood := Color("5f3e30")
	var stone := Color("c6b8a5")
	var dome := Color("4f6e6b")
	draw_circle(at + Vector2(0, -24), 56.0, Color(1.0, 0.78, 0.42, 0.12 * glow))
	# Stone fountain base.
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-24, 4), at + Vector2(24, 4), at + Vector2(20, -16), at + Vector2(-20, -16),
	]), stone)
	# Timber lattice columns & warm glowing interior.
	draw_rect(Rect2(at + Vector2(-17, -44), Vector2(34, 28)), Color(0.98, 0.78, 0.44, 0.72 * glow))
	for x in [-16.0, -6.0, 6.0, 16.0]:
		draw_line(at + Vector2(x, -16), at + Vector2(x, -44), wood, 2.6, true)
	# Wide overhanging eaves & copper cupola.
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-32, -42), at + Vector2(32, -42), at + Vector2(20, -54), at + Vector2(-20, -54),
	]), wood.darkened(0.14))
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-18, -54), at + Vector2(18, -54), at + Vector2(12, -68),
		at + Vector2(0, -76), at + Vector2(-12, -68),
	]), dome)
	draw_line(at + Vector2(0, -76), at + Vector2(0, -86), Color("f4c77d"), 2.2, true)
	draw_circle(at + Vector2(0, -86), 2.8, Color("ffe29c"))


func _draw_branch_badge(ci: CanvasItem, geo: RooftopGeometry, text: String, is_selected: bool, is_risk: bool) -> void:
	var anchor := Iso.project(geo.landing_center, geo.elevation) + Vector2(0.0, -56.0)
	var font_sz := 16
	var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_sz).x
	var pad_x := 12.0
	var bw := tw + pad_x * 2.0
	var bh := 28.0
	var rect := Rect2(anchor - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh))
	var bg := Color("202c46") if not is_selected else (Color("5a3b20") if is_risk else Color("2b3e5e"))
	var border := Color("ffd97d") if (is_risk and is_selected) else (Pal.AMBER if is_selected else Color("8fa2c4"))
	UiDraw.round_rect(ci, rect, 12, Pal.with_alpha(bg, 0.92), border, 2.0 if is_selected else 1.2)
	var txt_col := Pal.CREAM if is_selected else Pal.with_alpha(Pal.CREAM, 0.78)
	ci.draw_string(_font, Vector2(rect.position.x, rect.position.y + 19.0), text, HORIZONTAL_ALIGNMENT_CENTER, bw, font_sz, txt_col)
