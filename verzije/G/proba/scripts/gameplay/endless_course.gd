class_name EndlessCourse
extends RefCounted
## Versioned local generator. Depends only on seed, step and previous geometry.
## Cache nothing: Game owns the bounded scene window.
const RULESET := 1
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
	var desired_gap := lerpf(0.65, 1.60, d) + _roll() * (0.54 + 0.94 * d)
	var elevation := clampf(previous.elevation + (_roll() - 0.5) * lerpf(0.26, 0.90, d), -0.6, 1.2)
	var minimum := 0.56
	# With shipped geometry, the closest allowed candidate always passes.
	# Search shortest-to-longest bounds rather than rolling an arbitrary fallback.
	var roof := _place(previous, def, axis, minimum, elevation)
	if not has_safe_window(previous, roof, t):
		def = POOL[1]
		roof = _place(previous, def, axis, minimum, previous.elevation)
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
