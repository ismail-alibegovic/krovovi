class_name EscapeCourse
extends RefCounted
## Deterministic seeded rooftop generator for Rooftop Escape (Flow & Rush).
## Separate from EndlessCourse so legacy Endless & Ranked replay verification
## remain byte-for-byte unchanged.
##
## Escalates challenge through BOTH timing pressure (EscapeRules) AND rhythmic
## rooftop geometry: mixed short-snap / long-arc cadence, varied roof widths,
## and stepped elevation changes — never just stretching every gap to max.

const MASK := 0x7fffffff
const POOL := EndlessCourse.POOL

var seed_value: int
var variant: EscapeRules.Variant
var _state: int
var _last_gap_long := false
var _same_axis_run := 0
var _last_axis := Vector2i(1, 0)


func _init(seed: int, p_variant: EscapeRules.Variant = EscapeRules.Variant.FLOW) -> void:
	seed_value = seed & MASK
	variant = p_variant
	_state = seed_value ^ (0x51a7c3 if p_variant == EscapeRules.Variant.RUSH else 0x19e3b5)


func _roll() -> float:
	_state = (1103515245 * _state + 12345) & MASK
	return float(_state) / 2147483648.0


func clone_state() -> Dictionary:
	return {
		"state": _state,
		"last_gap_long": _last_gap_long,
		"same_axis_run": _same_axis_run,
		"last_axis": _last_axis,
	}


func restore_state(snap: Dictionary) -> void:
	_state = int(snap.get("state", _state))
	_last_gap_long = bool(snap.get("last_gap_long", false))
	_same_axis_run = int(snap.get("same_axis_run", 0))
	_last_axis = snap.get("last_axis", Vector2i(1, 0))


func first() -> RooftopGeometry:
	return RooftopGeometry.new(POOL[0], Vector2.ZERO, 0, 0.0)


func next(previous: RooftopGeometry, t: JumpTuning) -> RooftopGeometry:
	var step := previous.step_index + 1
	var p := EscapeRules.profile(variant)
	var d := EscapeRules.intensity(step, variant)

	# Keep turns lively: cap straight runs at 2 so players read spatial corners.
	var axis := Vector2i(1, 0) if _roll() < 0.5 else Vector2i(0, 1)
	if axis == _last_axis and _same_axis_run >= 2:
		axis = Vector2i(0, 1) if _last_axis == Vector2i(1, 0) else Vector2i(1, 0)
	if axis == _last_axis:
		_same_axis_run += 1
	else:
		_same_axis_run = 1
		_last_axis = axis

	# Early 3 rooftops use friendlier wide silhouettes; later steps mix narrow
	# towers, gardens, skylights, and townhouses for distinct read shapes.
	var pool_cap := 4 if step <= 3 else POOL.size()
	var pick := int(floor(_roll() * float(pool_cap)))
	var def := (POOL[pick] as RooftopDef).duplicate() as RooftopDef
	var width_scale := lerpf(1.06, float(p.width_scale_late), d)
	# Occasionally contrast a wide landing pad with a tighter rhythm pad.
	if step > 4 and _roll() < 0.28 * d:
		width_scale *= 0.93
	var min_side := (t.perfect_radius + t.edge_safe + 0.08) * 2.0 + 0.36
	def.width = maxf(def.width * width_scale, min_side)
	def.depth = maxf(def.depth * width_scale, min_side)

	# Rhythmic elevation stepping: gentle on roofs 1..3, lively terrace climbs
	# and drops thereafter so geometry itself creates tension alongside time.
	var elev_t := clampf(float(step - 1) / float(p.elev_ramp_steps), 0.0, 1.0)
	var target_h := EndlessCourse._style_elevation_target(def.style, _roll())
	var max_up := lerpf(0.38, 0.92, elev_t)
	var max_down := lerpf(0.42, 1.02, elev_t)
	var elevation := 0.0
	if step >= 2:
		elevation = clampf(previous.elevation + clampf(target_h - previous.elevation, -max_down, max_up), -0.90, 1.70)

	# Rhythmic cadence: alternate snappy short-to-medium jumps with longer arcs
	# rather than linearly making every jump longer.
	var climb := maxf(0.0, elevation - previous.elevation)
	var want_short := _last_gap_long or (step <= 2) or (_roll() < 0.42)
	_last_gap_long = not want_short
	var desired_gap: float
	if want_short:
		desired_gap = lerpf(float(p.gap_min_early), 1.48, d) + _roll() * 0.34 + climb * 0.22
	else:
		desired_gap = lerpf(1.42, float(p.gap_max_late), d) + _roll() * (0.48 + 0.32 * d) + climb * 0.34

	var minimum := 0.96 + climb * 0.28
	var roof := EndlessCourse._place(previous, def, axis, minimum, elevation)
	if not EscapeRules.is_fair_transition(step, previous, roof, t, variant):
		def = (POOL[1] as RooftopDef).duplicate() as RooftopDef
		roof = EndlessCourse._place(previous, def, axis, 0.96, previous.elevation)
	if not EscapeRules.is_fair_transition(step, previous, roof, t, variant):
		return null

	var candidate := EndlessCourse._place(previous, roof.def, axis, desired_gap, roof.elevation)
	if EscapeRules.is_fair_transition(step, previous, candidate, t, variant):
		return candidate

	var lo := minimum
	var hi := desired_gap
	for _i in range(9):
		var mid := (lo + hi) * 0.5
		candidate = EndlessCourse._place(previous, roof.def, axis, mid, roof.elevation)
		if EscapeRules.is_fair_transition(step, previous, candidate, t, variant):
			lo = mid
		else:
			hi = mid
	return EndlessCourse._place(previous, roof.def, axis, lo, roof.elevation)
