class_name RouteManager
extends RefCounted
## Places the rooftops of a [RouteDef] on the ground plane and exposes the
## ordered geometry list used by the game, camera and tests.

const BONUS_ROUTE_PATH := "res://resources/routes/bonus_route.tres"

var route: RouteDef
var roofs: Array[RooftopGeometry] = []


func _init(p_route: RouteDef = null) -> void:
	if p_route != null:
		build(p_route)


func build(p_route: RouteDef) -> void:
	route = p_route
	roofs.clear()
	if route == null:
		return
	var cursor := Vector2.ZERO
	for i in route.steps.size():
		var step: RouteStep = route.steps[i]
		if step == null or step.rooftop == null:
			push_warning("Route '%s' has an empty step at index %d" % [route.id, i])
			continue
		if i == 0:
			cursor = Vector2.ZERO
		else:
			var prev_def: RooftopDef = route.steps[i - 1].rooftop
			var dir := Vector2(step.direction)
			cursor += dir * (prev_def.half_extent(step.direction) + step.gap + step.rooftop.half_extent(step.direction))
		roofs.append(RooftopGeometry.new(step.rooftop, cursor, i, step.elevation))


func jump_count() -> int:
	return maxi(roofs.size() - 1, 0)


## Ground distance from the centre of one rooftop's landing surface to the next.
func center_distance(jump_index: int) -> float:
	if jump_index < 0 or jump_index + 1 >= roofs.size():
		return 0.0
	return roofs[jump_index].landing_center.distance_to(roofs[jump_index + 1].landing_center)


## Checks that a route is geometrically completable with the given tuning.
## Returns a list of human-readable warnings (empty when everything is fine).
## A jump is considered fair when it can be completed from the centre of the
## previous rooftop, and can still be perfected after any safe landing on a
## previous rooftop that was within reach.
func validate(tuning: JumpTuning, max_perfect_radius_extra: float = 0.0) -> PackedStringArray:
	var warnings := PackedStringArray()
	if roofs.size() < 2:
		warnings.append("Route has no jumps.")
		return warnings
	for i in jump_count():
		var a := roofs[i]
		var b := roofs[i + 1]
		var step := route.steps[i + 1]
		var dir := Vector2(step.direction)
		if absi(step.direction.x) + absi(step.direction.y) != 1:
			warnings.append("Jump %d: direction %s is not cardinal." % [i + 1, step.direction])
		if step.gap <= 0.0:
			warnings.append("Jump %d: gap must be positive." % (i + 1))
		var required := a.landing_center.distance_to(b.landing_center)
		if required + tuning.perfect_radius > tuning.max_distance:
			warnings.append("Jump %d: needs %.2f units but max distance is %.2f." % [i + 1, required + tuning.perfect_radius, tuning.max_distance])
		if required - tuning.perfect_radius < tuning.min_distance:
			warnings.append("Jump %d: too short to control (needs %.2f, min %.2f)." % [i + 1, required, tuning.min_distance])
		# Worst case: the cat landed as far back as safely possible along the jump axis.
		var back_offset := a.landing_half_extent(step.direction) - tuning.edge_safe
		if required + back_offset + tuning.perfect_radius > tuning.max_distance + 0.0001:
			warnings.append("Jump %d: unreachable after an edge landing on the previous rooftop (needs %.2f, max %.2f)." % [i + 1, required + back_offset, tuning.max_distance])
		# The landing surface must be wide enough to be landable at all.
		var lateral_half := b.landing_half_extent(Vector2i(step.direction.y, step.direction.x))
		if lateral_half - tuning.edge_safe <= 0.1:
			warnings.append("Jump %d: landing surface too narrow." % (i + 1))
		# Landing centre must sit inside its own landing rect.
		if not b.landing_rect.has_point(b.landing_center):
			warnings.append("Jump %d: landing centre lies outside the surface." % (i + 1))
	return warnings
