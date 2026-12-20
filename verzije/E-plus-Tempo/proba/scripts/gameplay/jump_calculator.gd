class_name JumpCalculator
extends RefCounted
## Pure jump math. Everything is expressed in ground / height units, so the
## result of a jump depends only on the charge time and never on frame rate.

## Direction and required distance from [param from_ground] to [param target_ground].
static func required_jump(from_ground: Vector2, target_ground: Vector2) -> Dictionary:
	var delta := target_ground - from_ground
	var dist := delta.length()
	var dir := Vector2.ZERO
	if dist > 0.00001:
		dir = delta / dist
	return {"distance": dist, "direction": dir}


## Ground position where a jump of [param jump_distance] along [param direction]
## lands. This is computed once on release and is the single source of truth.
static func landing_point(from_ground: Vector2, direction: Vector2, jump_distance: float) -> Vector2:
	return from_ground + direction * jump_distance


## Position on the parabolic arc for [param progress] in [0, 1].
## Returns {"ground": Vector2, "z": float}.
static func arc_point(from_ground: Vector2, direction: Vector2, jump_distance: float, apex: float, progress: float) -> Dictionary:
	var k := clampf(progress, 0.0, 1.0)
	return {
		"ground": from_ground + direction * jump_distance * k,
		"z": 4.0 * apex * k * (1.0 - k),
	}


## Vertical velocity (z units per second) along the arc; used for animation tilt.
static func vertical_speed(apex: float, air_time: float, progress: float) -> float:
	if air_time <= 0.0001:
		return 0.0
	return 4.0 * apex * (1.0 - 2.0 * progress) / air_time
