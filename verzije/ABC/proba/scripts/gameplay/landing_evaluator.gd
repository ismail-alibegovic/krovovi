class_name LandingEvaluator
extends RefCounted
## Decides the outcome of a landing from the ground-plane landing point and the
## target rooftop's landable surface.

enum Outcome { PERFECT, NORMAL, TEETER, FALL }
enum FallKind { NONE, SHORT, OVERSHOOT, EDGE }


class LandingResult:
	extends RefCounted
	var outcome: int = LandingEvaluator.Outcome.FALL
	## Where the cat's feet come down (ground coordinates).
	var landing_ground: Vector2 = Vector2.ZERO
	## Where the cat ends up standing or teetering (differs from landing_ground
	## when the paws catch the rim just outside the surface).
	var resolved_ground: Vector2 = Vector2.ZERO
	## Distance between the landing point and the rooftop's landing centre.
	var off_center: float = 0.0
	## Short or overshoot, for fall animation direction.
	var fall_kind: int = LandingEvaluator.FallKind.NONE
	## Unit direction from the landing centre toward the landing point.
	var radial_dir: Vector2 = Vector2.RIGHT

	func failure_key() -> String:
		match fall_kind:
			FallKind.SHORT:
				return "too_short"
			FallKind.OVERSHOOT:
				return "too_far"
			FallKind.EDGE:
				return "missed_edge"
		return ""

	func is_success() -> bool:
		return outcome == LandingEvaluator.Outcome.PERFECT or outcome == LandingEvaluator.Outcome.NORMAL

	func is_perfect() -> bool:
		return outcome == LandingEvaluator.Outcome.PERFECT


## Evaluate where a jump lands. [param direction] is the ground direction of the
## jump (used to tell a short jump from an overshoot).
static func evaluate(landing_ground: Vector2, roof: RooftopGeometry, tuning: JumpTuning, direction: Vector2 = Vector2.RIGHT, edge_relief: float = 0.0) -> LandingResult:
	var res := LandingResult.new()
	res.landing_ground = landing_ground
	res.resolved_ground = landing_ground
	var center := roof.landing_center
	res.off_center = landing_ground.distance_to(center)
	res.radial_dir = (landing_ground - center).normalized() if res.off_center > 0.0001 else direction
	var rect := roof.landing_rect

	if rect.has_point(landing_ground):
		if res.off_center <= tuning.perfect_radius + 0.0001:
			res.outcome = Outcome.PERFECT
			return res
		var edge_margin := clampf(tuning.edge_safe - edge_relief, 0.0, minf(rect.size.x, rect.size.y) * 0.49)
		var strict := rect.grow(-edge_margin)
		if strict.has_point(landing_ground):
			res.outcome = Outcome.NORMAL
			return res
		# Inside the surface but right on the rim: the cat teeters and slips.
		res.outcome = Outcome.TEETER
		res.fall_kind = FallKind.EDGE
		return res

	# Outside the landable surface: either the paws catch the rim, or it is a miss.
	var closest := Vector2(
		clampf(landing_ground.x, rect.position.x, rect.end.x),
		clampf(landing_ground.y, rect.position.y, rect.end.y))
	var miss := landing_ground.distance_to(closest)
	if miss <= tuning.teeter_band:
		res.outcome = Outcome.TEETER
		res.fall_kind = FallKind.EDGE
		res.resolved_ground = closest
		return res

	res.outcome = Outcome.FALL
	# Classify relative to the projected playable edges, not just the centre:
	# a lateral miss with a valid travel distance did not under-/overshoot.
	var axis := direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT
	var reach := (rect.size.x * absf(axis.x) + rect.size.y * absf(axis.y)) * 0.5
	var signed_along := (landing_ground - center).dot(axis)
	if signed_along < -reach:
		res.fall_kind = FallKind.SHORT
	elif signed_along > reach:
		res.fall_kind = FallKind.OVERSHOOT
	else:
		res.fall_kind = FallKind.EDGE
	# For an overshoot, falling continues away from the roof; for a short jump it
	# drops in the gap before the next rooftop.
	return res
