class_name RankedReplay
extends RefCounted
## Shared Godot ranked protocol. A server ticket authenticates the course,
## not the human origin of the submitted inputs.
const PROTOCOL := 2
const MAX_INPUTS := 512
const LIMIT_MS := 25 * 60 * 1000
const TUNING := preload("res://resources/tuning/jump_tuning.tres")


static func whole(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v == floorf(v) and v >= lo and v <= hi


static func verify(ticket: Dictionary, inputs: Array, server_elapsed_ms: int) -> Dictionary:
	var seed: Variant = ticket.get("seed")
	var target: Variant = ticket.get("target")
	if ticket.get("ruleset") != PROTOCOL or not whole(seed, 0, EndlessCourse.MASK) or not whole(target, 0, MAX_INPUTS):
		return {"ok": false, "error": "ticket"}
	if inputs.is_empty() or inputs.size() > MAX_INPUTS or server_elapsed_ms < 0:
		return {"ok": false, "error": "input_count"}
	var generator := EndlessCourse.new(int(seed))
	var previous := generator.first()
	var lookahead: Array[RooftopGeometry] = [generator.next(previous, TUNING)]
	lookahead.append(generator.next(lookahead[0], TUNING))
	var pos := previous.landing_center
	var score := ScoreManager.new()
	var min_press := 0
	var complete := false
	var failed := false
	var count := 0
	for idx in inputs.size():
		var event: Variant = inputs[idx]
		if not event is Array or event.size() != 2 or not whole(event[0], min_press, LIMIT_MS) or not whole(event[1], 0, LIMIT_MS):
			return {"ok": false, "error": "input_order"}
		var press := int(event[0])
		var release := int(event[1])
		if release < press or release > mini(LIMIT_MS, server_elapsed_ms + 250):
			return {"ok": false, "error": "input_time"}
		var roof: RooftopGeometry = lookahead.pop_front()
		var duration := minf((release - press) / 1000.0, TUNING.max_charge_time)
		var distance := TUNING.distance_for_charge(duration)
		var direction := pos.direction_to(roof.landing_center)
		var landing := LandingEvaluator.evaluate(JumpCalculator.landing_point(pos, direction, distance), roof, TUNING, direction)
		if not landing.is_success():
			if idx != inputs.size() - 1:
				return {"ok": false, "error": "after_fall"}
			failed = true
			break
		count += 1
		score.register_landing(landing.is_perfect())
		pos = landing.resolved_ground
		previous = roof
		if (int(target) > 0 and count == int(target)) or count == MAX_INPUTS:
			if idx != inputs.size() - 1:
				return {"ok": false, "error": "after_finish"}
			complete = true
			break
		var transition_ms := 620 if landing.is_perfect() else 260
		min_press = release + maxi(0, floori(TUNING.air_time_for_distance(distance) * 1000.0) + transition_ms - 50)
		if count % 32 == 0:
			# Match Game's two-ahead window exactly, including float32 rebasing.
			var shift := previous.center
			pos -= shift
			_rebase(previous, shift)
			for ahead in lookahead:
				_rebase(ahead, shift)
		lookahead.append(generator.next(lookahead.back(), TUNING))
	if not complete and not failed:
		return {"ok": false, "error": "unfinished"}
	return {"ok": true, "points": score.score, "roofs": count, "perfects": score.perfects,
		"combos": score.combos, "complete": complete, "last_ms": int(inputs.back()[1])}


static func _rebase(geometry: RooftopGeometry, shift: Vector2) -> void:
	geometry.center -= shift
	geometry.landing_center -= shift
	geometry.landing_rect.position -= shift
