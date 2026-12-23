class_name EndlessCourse
extends RefCounted
## Versioned local generator. Depends only on seed, step and previous geometry.
## Cache nothing: Game owns the bounded scene window.
const RULESET := 2
const MASK := 0x7fffffff
const SAFETY := 0.22
const POOL := [
	preload("res://resources/rooftops/terracotta_wide.tres"),
	preload("res://resources/rooftops/terracotta_small.tres"),
	preload("res://resources/rooftops/townhouse.tres"),
	preload("res://resources/rooftops/flat_chimney.tres"),
	preload("res://resources/rooftops/garden.tres"),
	preload("res://resources/rooftops/skylight_hall.tres"),
	preload("res://resources/rooftops/old_tower.tres"),
]

var seed_value: int
var _state: int


func _init(seed: int) -> void:
	seed_value = seed & MASK
	_state = seed_value


func _roll() -> float:
	# Explicit generator, stable across Godot releases. Not for security.
	_state = (1103515245 * _state + 12345) & MASK
	return float(_state) / 2147483648.0


func first() -> RooftopGeometry:
	return RooftopGeometry.new(POOL[0], Vector2.ZERO)


static func difficulty(step: int) -> float:
	return clampf(float(step - 1) / 34.0, 0.0, 1.0)


func next(previous: RooftopGeometry, t: JumpTuning) -> RooftopGeometry:
	var step := previous.step_index + 1
	var d := difficulty(step)
	var axis := Vector2i(1, 0) if _roll() < 0.5 else Vector2i(0, 1)
	var pick := int(floor(_roll() * float(POOL.size() - (3 if step < 4 else 0))))
	var def := (POOL[pick] as RooftopDef).duplicate() as RooftopDef
	def.width *= lerpf(1.05, 0.91, d)
	def.depth *= lerpf(1.05, 0.91, d)
	var target_h := _style_elevation_target(def.style, _roll())
	var max_step_up := lerpf(0.70, 0.95, d)
	var max_step_down := lerpf(0.75, 1.05, d)
	var elevation := clampf(previous.elevation + clampf(target_h - previous.elevation, -max_step_down, max_step_up), -0.95, 1.75)
	var climb := maxf(0.0, elevation - previous.elevation)
	var desired_gap := lerpf(1.12, 2.05, d) + _roll() * (0.68 + 0.92 * d) + climb * 0.42
	var minimum := 0.96 + climb * 0.32
	# With shipped geometry, the closest allowed candidate always passes.
	# Search shortest-to-longest bounds rather than rolling an arbitrary fallback.
	var roof := _place(previous, def, axis, minimum, elevation)
	if not has_safe_window(previous, roof, t):
		def = POOL[1]
		roof = _place(previous, def, axis, 0.96, previous.elevation)
	if not has_safe_window(previous, roof, t):
		# Bad developer tuning must not create an impossible jump silently.
		return null
	var candidate := _place(previous, roof.def, axis, desired_gap, roof.elevation)
	if has_safe_window(previous, candidate, t):
		return candidate
	var lo := minimum
	var hi := desired_gap
	for _i in range(9):
		var mid := (lo + hi) * 0.5
		candidate = _place(previous, roof.def, axis, mid, roof.elevation)
		if has_safe_window(previous, candidate, t):
			lo = mid
		else:
			hi = mid
	return _place(previous, roof.def, axis, lo, roof.elevation)


static func _place(previous: RooftopGeometry, def: RooftopDef, axis: Vector2i, gap: float, elevation: float) -> RooftopGeometry:
	var distance := previous.def.half_extent(axis) + gap + def.half_extent(axis)
	return RooftopGeometry.new(def, previous.center + Vector2(axis) * distance, previous.step_index + 1, elevation)


static func _style_elevation_target(style: RooftopDef.Style, r: float) -> float:
	match style:
		RooftopDef.Style.TOWER:
			return lerpf(0.85, 1.68, r)
		RooftopDef.Style.TOWNHOUSE:
			return lerpf(0.25, 1.05, r)
		RooftopDef.Style.SKYLIGHT:
			return lerpf(0.10, 0.80, r)
		RooftopDef.Style.GARDEN:
			return lerpf(-0.85, -0.05, r)
		RooftopDef.Style.FLAT_CHIMNEY:
			return lerpf(-0.45, 0.30, r)
		_:
			return lerpf(-0.30, 0.48, r)


static func has_safe_window(previous: RooftopGeometry, candidate: RooftopGeometry, t: JumpTuning) -> bool:
	# Bound all possible points in the previous landing rectangle (including the
	# rim) by exact nearest distance and farthest of the corners. Auto-aim
	# targets the new centre. Both sides of the perfect radius remain reachable.
	var r := previous.landing_rect
	var c := candidate.landing_center
	var nearest := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
	var farthest := Vector2(maxf(absf(c.x - r.position.x), absf(c.x - r.end.x)), maxf(absf(c.y - r.position.y), absf(c.y - r.end.y)))
	var margin := t.perfect_radius + SAFETY
	var half := minf(candidate.landing_rect.size.x, candidate.landing_rect.size.y) * 0.5
	return nearest.distance_to(c) >= t.min_distance + margin and farthest.length() <= t.max_distance - margin and half >= t.perfect_radius + t.edge_safe
