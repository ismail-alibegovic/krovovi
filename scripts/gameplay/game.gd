class_name Game
extends Node2D
## Gameplay controller: owns the route, the cat, the camera rig, the state
## machine (idle → charging → airborne → landing / teeter / falling /
## celebrating), scoring and the "hold to charge, release to jump" input flow.
##
## The node builds its whole world in code so the scene file stays a thin root.
## It never shows UI itself; instead it emits signals that Main forwards to the
## HUD and the modal overlays.

signal score_changed(score: int, best: int)
signal progress_changed(jumps: int, total_jumps: int, perfects: int)
signal perfect_feedback(streak_count: int, bonus: int)
signal hints_changed(tutorial_visible: bool, tutorial_text: String, hint_text: String)
signal run_ended(kind: String, summary: Dictionary)

enum State { IDLE, CHARGING, AIRBORNE, LANDING, PERFECT, TEETER, FALLING, CELEBRATING }

const TUNING_PATH := "res://resources/tuning/jump_tuning.tres"
const ROUTE_PATH := "res://resources/routes/dusk_route.tres"
const EARLY_EDGE_RELIEF := 0.14
var route_id: String = "main"
## Roofs kept behind the cat, so the one freed on landing is off screen.
const ENDLESS_BEHIND := 4
## Roofs built ahead of the cat: the one (and the infill it displaces) that
## appears on landing is far outside the framed pair, so nothing pops in view.
const ENDLESS_AHEAD := 6
const REBASE_INTERVAL := 32
var course: EndlessCourse
var _first_roof: int = 0
var _collection_run := 0
var _challenge_id := -1
var _challenge_total := 0
var _start_week := -1
var _run_started_at := 0
var _run_cat := "black"
var _run_scarf := "dusk"
var ranked_ticket: Dictionary = {}
var ranked_inputs: Array = []
var _rank_started_ms := 0
var _rank_press := -1
var city_id := "sarajevo"
var _failure_reason: String = ""
const ROOF_SCENE := preload("res://scenes/rooftops/rooftop.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")

const LANDING_HOLD := 0.26
const PERFECT_HOLD := 0.62
const TEETER_TIME := 0.9
const FALL_TIME := 1.02
const CELEBRATE_TIME := 1.75
const CAMERA_DELAY := 0.3

var tuning: JumpTuning
var route_manager: RouteManager
var score := ScoreManager.new()
var camera := CameraRig.new()
var input: InputController
var world: Node2D
var fx: FeedbackFx

var rooftops: Array[Rooftop] = []
var cat: Cat
var shadow: CatShadow

var state: State = State.IDLE
var state_time: float = 0.0
var index: int = 0
var current_ground: Vector2 = Vector2.ZERO
var _active: bool = false

# Charge state.
var _hold: float = 0.0
var _full_announced: bool = false
var _charge_ratio: float = 0.0

# Flight state.
var _flight_from: Vector2 = Vector2.ZERO
var _flight_dir: Vector2 = Vector2.RIGHT
var _flight_dist: float = 0.0
var _flight_apex: float = 2.0
var _flight_from_elevation: float = 0.0
var _flight_to_elevation: float = 0.0
var _flight_time: float = 0.5
var _flight_t: float = 0.0
var _landing_ground: Vector2 = Vector2.ZERO

# Fall state.
var _fall_ground: Vector2 = Vector2.ZERO
var _fall_dir: Vector2 = Vector2.ZERO
var _fall_t: float = 0.0

var _cam_pending: float = -1.0
var _best_at_start: int = 0
var _best_announced: bool = false
var _teeter_ground: Vector2 = Vector2.ZERO
var _teeter_out: Vector2 = Vector2.RIGHT

# Tutorial / hint state.
var _tutorial: bool = false
var _first_run: bool = false
var _hint: String = ""


func _ready() -> void:
	tuning = load(TUNING_PATH) as JumpTuning
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	fx = FeedbackFx.new()
	fx.name = "Fx"
	fx.z_index = 1100
	world.add_child(fx)
	shadow = CatShadow.new()
	shadow.name = "CatShadow"
	shadow.z_index = 990
	world.add_child(shadow)
	cat = CAT_SCENE.instantiate() as Cat
	cat.name = "Cat"
	cat.z_index = 1000
	world.add_child(cat)
	input = InputController.new()
	input.name = "Input"
	add_child(input)
	input.pressed.connect(_on_pressed)
	input.released.connect(_on_released)
	input.cancelled.connect(_on_cancelled)
	input.set_enabled(false)
	_configure_camera(get_viewport_rect().size)
	camera.apply(world)
	visible = false
	set_process(true)


func _configure_camera(view: Vector2) -> void:
	if view.x < 10.0 or view.y < 10.0:
		view = Vector2(720.0, 1280.0)
	camera.configure(view, maxf(196.0, view.y * 0.155), maxf(128.0, view.y * 0.105))


## Called by Main whenever the viewport changes size.
func set_view_size(view: Vector2) -> void:
	_configure_camera(view)
	if _active:
		camera.set_target(_camera_roofs(), true)
		camera.apply(world)


func _camera_roofs() -> Array:
	var out: Array = []
	var current := _roof(index)
	var next := _roof(index + 1)
	if current != null:
		out.append(current.geometry)
	if next != null and state != State.CELEBRATING:
		out.append(next.geometry)
	return out


# ---------------------------------------------------------------------------
# Run lifecycle
# ---------------------------------------------------------------------------
func start_run(p_route_id: String = "main", seed_override: int = -1, now_override: int = -1, ticket: Dictionary = {}) -> void:
	route_id = p_route_id if p_route_id in ["endless", "daily", "weekly", "friend"] or (p_route_id == "bonus" and Save.bonus_unlocked()) else "main"
	_run_started_at = now_override if now_override >= 0 else int(Time.get_unix_time_from_system())
	var weekly := ChallengeRules.weekly(_run_started_at)
	var daily := ChallengeRules.daily(_run_started_at)
	_start_week = int(weekly.id)
	_challenge_id = int(daily.id) if route_id == "daily" else (int(weekly.id) if route_id == "weekly" else -1)
	_challenge_total = ChallengeRules.DAILY_ROOFS if route_id == "daily" else (int(weekly.target) if route_id == "weekly" and weekly.kind == "route" else 0)
	ranked_ticket = ticket.duplicate(true)
	ranked_inputs = []
	_rank_started_ms = Time.get_ticks_msec()
	_rank_press = -1
	if not ranked_ticket.is_empty():
		_challenge_id = int(ranked_ticket.get("board_period",-1))
		_challenge_total = int(ranked_ticket.get("target",0))
		if _challenge_total == 0:
			_challenge_total = RankedReplay.MAX_INPUTS

	_failure_reason = ""
	city_id = str(ranked_ticket.get("city","sarajevo")) if not ranked_ticket.is_empty() else (Collection.selected("city") if route_id == "endless" else "sarajevo")
	_run_cat = Collection.selected("cat")
	_run_scarf = Collection.selected("scarf")
	cat.set_costume(_run_cat, _run_scarf)
	_collection_run = Collection.reserve_run() if route_id != "friend" else 0
	_clear_world()
	score.reset()
	index = 0
	state = State.IDLE
	state_time = 0.0
	_hold = 0.0
	_full_announced = false
	_charge_ratio = 0.0
	_flight_t = 0.0
	_fall_t = 0.0
	_cam_pending = -1.0
	_best_at_start = Save.best_score(route_id) if route_id in ["main", "bonus", "endless"] else 0
	if route_id == "daily" and int(Collection.ledger.state.daily.period) == _challenge_id:
		_best_at_start = int(Collection.ledger.state.daily.best)
	_best_announced = false
	_tutorial = not Save.is_tutorial_done() and route_id not in ["daily", "weekly", "friend"]
	_first_run = _tutorial
	_hint = ""

	_first_roof = 0
	course = null
	if route_id in ["endless", "daily", "weekly", "friend"]:
		var chosen_seed := seed_override if seed_override >= 0 else int(randi() & EndlessCourse.MASK)
		if route_id == "daily" or route_id == "weekly":
			chosen_seed = int(daily.seed) if route_id == "daily" else int(weekly.seed)
		if not ranked_ticket.is_empty():
			chosen_seed = int(ranked_ticket.seed)
		course = EndlessCourse.new(chosen_seed)
		route_manager = null
		_add_roof(course.first())
		if not _extend_endless() and rooftops.size() < 2:
			push_error("Endless cannot start with these jump parameters.")
			return
	else:
		var route: RouteDef = load(RouteManager.BONUS_ROUTE_PATH if route_id == "bonus" else ROUTE_PATH) as RouteDef
		route_manager = RouteManager.new(route)
		for geometry in route_manager.roofs:
			_add_roof(geometry)
	rooftops[1].set_jump_target(true)
	_refresh_focus(true)
	current_ground = rooftops[0].geometry.landing_center
	cat.rotation = 0.0
	cat.set_charge(0.0)
	cat.set_state(Cat.State.IDLE)
	_set_cat_ground(current_ground, 0.0)
	shadow.amount = 1.0
	shadow.foot_scale = 1.0
	_face_next_jump()

	_active = true
	visible = true
	camera.reset()
	_configure_camera(get_viewport_rect().size)
	camera.set_target(_camera_roofs(), true)
	camera.apply(world)
	input.set_enabled(true)
	process_mode = Node.PROCESS_MODE_INHERIT
	_emit_score()
	_refresh_hints()


func _roof(absolute_index: int) -> Rooftop:
	var relative := absolute_index - _first_roof
	return rooftops[relative] if relative >= 0 and relative < rooftops.size() else null


func _add_roof(geometry: RooftopGeometry) -> void:
	var roof := ROOF_SCENE.instantiate() as Rooftop
	roof.name = "Roof%d" % geometry.step_index
	world.add_child(roof)
	roof.setup(geometry)
	roof.def = CollectionCatalog.dress_roof(geometry.def, city_id, geometry.step_index)
	roof.lit_chance = Atmosphere.lit_chance()
	roof.refresh_motion()
	# Visual-only street and neighbours. Main routes know every roof up front;
	# Endless reconciles older neighbours with each new roof.
	var known: Array = []
	if route_manager != null:
		known.assign(route_manager.roofs)
	else:
		for r in rooftops:
			known.append(r.geometry)
		known.append(geometry)
		for r in rooftops:
			if r.block != null:
				r.block.reconcile(geometry)
	roof.block = CityBlock.new()
	roof.block.name = "Block"
	roof.block.lit_chance = roof.lit_chance
	roof.add_child(roof.block)
	roof.block.setup(roof, known)
	roof.z_index = 100 + (rooftops.size() - 2) * 2 if course != null else 100 + int((geometry.center.x + geometry.center.y) * 18.0)
	rooftops.append(roof)
	roof.set_jump_target(false)
	roof.set_focus(false, true)


## The roof under the cat and the next target stay at full light; the rest
## sit in the night tint. Eased, so the new target brightens as the camera
## reveals it. Visual only.
func _refresh_focus(immediate: bool) -> void:
	for i in rooftops.size():
		var absolute := _first_roof + i
		rooftops[i].set_focus(absolute == index or absolute == index + 1, immediate)


func _extend_endless() -> bool:
	var target := mini(index + ENDLESS_AHEAD, _challenge_total) if _challenge_total > 0 else index + ENDLESS_AHEAD
	while target >= _first_roof + rooftops.size():
		var geometry := course.next(rooftops.back().geometry, tuning)
		if geometry == null:
			return false
		_add_roof(geometry)
		if _active:
			# Mid-run arrivals may already be in view on a course that heads
			# toward the camera: fade them in instead of popping.
			var roof: Rooftop = rooftops.back()
			roof.modulate.a = 0.0
			roof.create_tween().tween_property(roof, "modulate:a", 1.0, 0.5)
	return true


func _advance_endless() -> bool:
	while _first_roof < index - ENDLESS_BEHIND:
		var old: Rooftop = rooftops.pop_front()
		_first_roof += 1
		# Leaving roofs may still be on screen: fade them out, never pop.
		var fade := old.create_tween()
		fade.tween_property(old, "modulate:a", 0.0, 0.4)
		fade.tween_callback(old.queue_free)
	if index % REBASE_INTERVAL == 0:
		# Fading leftovers are not rebased; free them now (they are far behind).
		for child in world.get_children():
			if child is Rooftop and not rooftops.has(child):
				child.queue_free()
		var shift := _roof(index).geometry.center
		var pixels := Iso.project(shift)
		for roof in rooftops:
			roof.geometry.center -= shift
			roof.geometry.landing_rect.position -= shift
			roof.geometry.landing_center -= shift
			roof.position -= pixels
		current_ground -= shift
		camera.translate_origin(pixels)
		fx.translate_origin(pixels)
	for i in rooftops.size():
		rooftops[i].z_index = 100 + i * 2
	return _extend_endless()


func _total_jumps() -> int:
	return _challenge_total if course != null else maxi(0, rooftops.size() - 1)


func _at_route_end() -> bool:
	return _total_jumps() > 0 and index >= _total_jumps()


func stop_run() -> void:
	_active = false
	state = State.IDLE
	input.set_enabled(false)
	Audio.stop_gameplay_loops()
	_cam_pending = -1.0
	fx.clear()


## Leave the current run (e.g. back to the menu). The score still counts as a
## finished run for best-score purposes, but no end screen is emitted.
func abandon_run() -> void:
	if not _active:
		return
	_finish_run("quit", false)


func is_running() -> bool:
	return _active


func can_pause() -> bool:
	return _active


func set_paused(paused: bool) -> void:
	if not _active:
		return
	if paused:
		# Drop any held pointer and cancel a charge in progress so pausing (or
		# losing focus) can never leave the cat stuck charging on resume.
		input.force_release()
		if state == State.CHARGING:
			_abort_charge()
		Audio.stop_gameplay_loops()
		process_mode = Node.PROCESS_MODE_DISABLED
	else:
		process_mode = Node.PROCESS_MODE_INHERIT
		if state == State.AIRBORNE:
			Audio.start_air()


func _clear_world() -> void:
	for r in rooftops:
		if is_instance_valid(r):
			r.queue_free()
	# Roofs still fading out after leaving the Endless window.
	for child in world.get_children():
		if child is Rooftop and not child.is_queued_for_deletion():
			child.queue_free()
	rooftops.clear()
	fx.clear()


func camera_pan() -> Vector2:
	if not _active:
		return Vector2.ZERO
	return camera.pan()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------
func _on_pressed() -> void:
	if not _active or state != State.IDLE:
		return
	state = State.CHARGING
	if not ranked_ticket.is_empty():
		_rank_press = Time.get_ticks_msec() - _rank_started_ms
	state_time = 0.0
	_hold = 0.0
	_charge_ratio = 0.0
	_full_announced = false
	cat.set_charge(0.0)
	cat.set_state(Cat.State.CHARGING)
	Audio.start_charge()
	_refresh_hints()


func _on_released() -> void:
	if state == State.CHARGING:
		if not ranked_ticket.is_empty() and _rank_press >= 0:
			var released := Time.get_ticks_msec() - _rank_started_ms
			_hold = minf((released - _rank_press) / 1000.0, tuning.max_charge_time)
			ranked_inputs.append([_rank_press, released])
			_rank_press = -1
		_launch_jump()


func _on_cancelled() -> void:
	# Interrupted touch, focus loss or an overlapping pointer: abort the charge
	# without jumping so the cat is never lost to a stray gesture.
	if state == State.CHARGING:
		_abort_charge()


func _abort_charge() -> void:
	_rank_press = -1
	Audio.stop_charge()
	_hold = 0.0
	_charge_ratio = 0.0
	cat.set_charge(0.0)
	cat.set_state(Cat.State.IDLE)
	state = State.IDLE
	state_time = 0.0
	_refresh_hints()


# ---------------------------------------------------------------------------
# Jump
# ---------------------------------------------------------------------------
func _next_roof() -> RooftopGeometry:
	var next := _roof(index + 1)
	return next.geometry if next != null else null


func _next_center_distance() -> float:
	var next := _next_roof()
	if next == null:
		return 0.0
	return current_ground.distance_to(next.landing_center)


func _face_next_jump() -> void:
	var next := _next_roof()
	if next == null:
		return
	var delta := next.landing_center - current_ground
	var screen := Iso.project(delta, 0.0)
	if absf(screen.x) > 2.0:
		cat.facing = 1.0 if screen.x > 0.0 else -1.0


func _launch_jump() -> void:
	var held := clampf(_hold, 0.0, tuning.max_charge_time)
	var distance := tuning.distance_for_charge(held)
	var next := _next_roof()
	var from := current_ground
	var dir := Vector2.RIGHT
	if next != null:
		var delta := next.landing_center - from
		if delta.length() > 0.0001:
			dir = delta.normalized()
	# Face the direction of travel on screen.
	var screen_dir := Iso.project(dir, 0.0)
	if absf(screen_dir.x) > 2.0:
		cat.facing = 1.0 if screen_dir.x > 0.0 else -1.0

	_flight_from_elevation = _current_elevation()
	_flight_to_elevation = next.elevation if next != null else _flight_from_elevation
	_flight_from = from
	_flight_dir = dir
	_flight_dist = distance
	_flight_apex = tuning.apex_for_distance(distance)
	_flight_time = maxf(tuning.air_time_for_distance(distance), 0.12)
	_flight_t = 0.0
	_landing_ground = JumpCalculator.landing_point(from, dir, distance)

	state = State.AIRBORNE
	state_time = 0.0
	cat.set_charge(0.0)
	cat.set_state(Cat.State.TAKEOFF)
	Audio.stop_charge()
	Audio.play_sfx("takeoff", 0.05, -3.0, 0.95 + 0.2 * tuning.distance_norm(distance))
	Audio.start_air()
	_refresh_hints()


func _update_airborne(delta: float) -> void:
	_flight_t += delta
	var k := clampf(_flight_t / _flight_time, 0.0, 1.0)
	var arc := JumpCalculator.arc_point(_flight_from, _flight_dir, _flight_dist, _flight_apex, k)
	var ground: Vector2 = arc["ground"]
	var z: float = arc["z"]
	var surface := lerpf(_flight_from_elevation, _flight_to_elevation, k)
	cat.position = Iso.project(ground, surface + z)
	# Subtle tilt: nose up on the way up, nose down on the way down.
	var slope := (0.5 - k) * 0.42
	cat.rotation = slope * cat.facing * -1.0
	shadow.position = Iso.project(ground, surface)
	shadow.amount = clampf(1.0 - z / (_flight_apex * 1.9), 0.22, 1.0)
	shadow.foot_scale = clampf(1.0 - z * 0.16, 0.5, 1.0)
	if cat.state == Cat.State.TAKEOFF and _flight_t > 0.08:
		cat.set_state(Cat.State.AIRBORNE)
	if _flight_t >= _flight_time:
		_resolve_landing()


func _resolve_landing() -> void:
	var next := _next_roof()
	if next == null:
		return
	var relief := EARLY_EDGE_RELIEF if route_id == "main" and index < 2 else 0.0
	var result := LandingEvaluator.evaluate(_landing_ground, next, tuning, _flight_dir, relief)
	_failure_reason = result.failure_key()
	Audio.stop_air()
	cat.rotation = 0.0
	cat.position = Iso.project(_landing_ground, _flight_to_elevation)
	shadow.position = Iso.project(_landing_ground, _flight_to_elevation)
	shadow.amount = 1.0
	shadow.foot_scale = 1.0
	_charge_ratio = 0.0

	match result.outcome:
		LandingEvaluator.Outcome.PERFECT, LandingEvaluator.Outcome.NORMAL:
			_land_success(result)
		LandingEvaluator.Outcome.TEETER:
			_land_teeter(result)
		_:
			_start_fall(_landing_ground, _flight_dir, result.radial_dir)


func _land_success(result: LandingEvaluator.LandingResult) -> void:
	var perfect := result.outcome == LandingEvaluator.Outcome.PERFECT
	var ground := result.resolved_ground
	current_ground = ground
	index += 1
	_roof(index).set_jump_target(false)
	if course != null and not _advance_endless():
		_finish_run("course_unavailable", true)
		return
	var next := _roof(index + 1)
	if next != null:
		next.set_jump_target(true)
	_refresh_focus(false)
	ground = current_ground
	state_time = 0.0
	cat.position = Iso.project(ground, _current_elevation())
	shadow.position = Iso.project(ground, _current_elevation())
	var feet := Iso.project(ground, _current_elevation())
	var gained := 0
	var bonus := 0
	var streak_count := 0

	if perfect:
		state = State.PERFECT
		cat.set_state(Cat.State.PERFECT)
		Audio.play_landing(true)
		Audio.play_sfx("perfect", 0.03, -2.0)
		camera.pulse(1.0)
		fx.dust(feet, 1.0)
		fx.perfect(feet + Vector2(0, -8))
	else:
		state = State.LANDING
		cat.set_state(Cat.State.LANDING)
		Audio.play_landing(false)
		fx.dust(feet, 0.8)

	var outcome := score.register_landing(perfect)
	gained = int(outcome["gained"])
	bonus = int(outcome["bonus"])
	if perfect:
		streak_count = int(outcome["streak_before"]) + 1
	var gain_text := Loc.t("feedback.gain", [gained])
	fx.popup(gain_text, feet + Vector2(0.0, -52.0), Pal.AMBER if perfect else Pal.CREAM, 34 if perfect else 28)
	if bonus > 0:
		Audio.play_sfx("perfect_combo", 0.02, -1.0)
		fx.bonus_confetti(feet + Vector2(0.0, -16.0))
		fx.popup(Loc.t("feedback.gain", [bonus]), feet + Vector2(74.0, -78.0), Pal.CREAM, 30, 0.12)
		camera.pulse(0.8)
	Audio.haptic("perfect" if perfect else "landing")

	# Live best announcement.
	if not _best_announced and score.score > _best_at_start:
		_best_announced = true
		Audio.play_sfx("new_best", 0.02, -2.0)

	# Tutorial completion and gentle hints for the first jumps.
	if index == 1 and _tutorial and not Save.is_tutorial_done():
		Save.mark_tutorial_done()
		_tutorial = false
	if _first_run and index == 1:
		_hint = "hint.perfect"
	elif _first_run and index == 2:
		_hint = "hint.streak"
	else:
		_hint = ""

	_emit_score()
	# Score/banner signals after the base numbers have been updated.
	if perfect:
		perfect_feedback.emit(streak_count, bonus)

	# Move the camera once the landing pose has settled.
	if _at_route_end():
		_cam_pending = 0.34
	else:
		_cam_pending = CAMERA_DELAY
	_refresh_hints()


func _land_teeter(result: LandingEvaluator.LandingResult) -> void:
	state = State.TEETER
	state_time = 0.0
	_charge_ratio = 0.0
	cat.position = Iso.project(result.resolved_ground, _flight_to_elevation)
	shadow.position = Iso.project(result.resolved_ground, _flight_to_elevation)
	cat.set_state(Cat.State.TEETER)
	Audio.play_sfx("teeter", 0.04, -2.0)
	Audio.haptic("landing")
	camera.bump(0.8)
	fx.teeter(Iso.project(result.resolved_ground, _flight_to_elevation))
	_teeter_ground = result.resolved_ground
	_teeter_out = result.radial_dir
	_refresh_hints()


func _start_fall(ground: Vector2, drift_dir: Vector2, radial: Vector2) -> void:
	state = State.FALLING
	state_time = 0.0
	_fall_t = 0.0
	_fall_ground = ground - drift_dir * 0.2
	_fall_dir = radial if radial.length() > 0.01 else drift_dir
	cat.position = Iso.project(_fall_ground, _flight_to_elevation)
	shadow.position = Iso.project(_fall_ground, _flight_to_elevation)
	cat.set_state(Cat.State.FALLING)
	Audio.stop_air()
	Audio.play_sfx("fall", 0.05, -2.0)
	Audio.haptic("fall")
	camera.bump(0.55)
	_refresh_hints()


# ---------------------------------------------------------------------------
# Per-frame update
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not _active:
		return
	state_time += delta

	if _cam_pending > 0.0:
		_cam_pending -= delta
		if _cam_pending <= 0.0:
			camera.set_target(_camera_roofs())

	camera.update(delta)

	match state:
		State.CHARGING:
			_update_charge(delta)
		State.AIRBORNE:
			_update_airborne(delta)
		State.LANDING:
			if state_time >= LANDING_HOLD:
				if _at_route_end():
					_start_celebration()
				else:
					_enter_idle()
		State.PERFECT:
			if state_time >= PERFECT_HOLD:
				if _at_route_end():
					_start_celebration()
				else:
					_enter_idle()
		State.TEETER:
			# Wobble on the rim, then slip off.
			var wob := sin(state_time * 19.0) * 0.085 * clampf(1.0 - state_time / 1.6, 0.2, 1.0)
			cat.rotation = wob * cat.facing
			cat.position = Iso.project(_teeter_ground, _flight_to_elevation)
			if state_time >= TEETER_TIME:
				cat.rotation = 0.0
				_start_fall(_teeter_ground, _teeter_out, _teeter_out)
		State.FALLING:
			_update_falling(delta)
		State.CELEBRATING:
			if state_time >= CELEBRATE_TIME:
				_finish_run("complete", true)

	camera.apply(world)


func _update_charge(delta: float) -> void:
	_hold = minf(_hold + delta, tuning.max_charge_time)
	_charge_ratio = tuning.charge_ratio(_hold)
	cat.set_charge(_charge_ratio)
	Audio.update_charge(_charge_ratio)
	if _charge_ratio >= 0.999 and not _full_announced:
		_full_announced = true
		Audio.haptic("charge_full")


func _enter_idle() -> void:
	state = State.IDLE
	state_time = 0.0
	cat.rotation = 0.0
	cat.set_charge(0.0)
	cat.set_state(Cat.State.IDLE)
	_face_next_jump()
	_refresh_hints()


func _start_celebration() -> void:
	state = State.CELEBRATING
	state_time = 0.0
	cat.set_state(Cat.State.CELEBRATE)
	camera.pulse(1.0)
	Audio.play_sfx("complete", 0.0, -1.0)
	fx.bonus_confetti(Iso.project(current_ground, _current_elevation()) + Vector2(0.0, -30.0))
	Audio.haptic("perfect")
	_refresh_hints()


func _update_falling(delta: float) -> void:
	_fall_t += delta
	var t := _fall_t
	var z := -8.4 * t * t
	var drift := minf(t * 1.5, 1.4)
	var ground := _fall_ground + _fall_dir * drift
	cat.position = Iso.project(ground, _flight_to_elevation + z)
	cat.rotation = cat.facing * minf(t * 1.15, 0.85)
	shadow.amount = clampf(1.0 - t * 2.2, 0.0, 1.0)
	shadow.position = Iso.project(ground, _flight_to_elevation)
	if t >= FALL_TIME:
		_finish_run("fall", true)


func _finish_run(kind: String, emit_signal: bool) -> void:
	if not _active:
		return
	_active = false
	input.set_enabled(false)
	Audio.stop_gameplay_loops()
	_cam_pending = -1.0
	var completed := kind == "complete"
	var is_legacy_mode := route_id in ["main", "bonus", "endless"]
	var summary := Save.submit_run(score.score, score.perfects, completed, route_id) if is_legacy_mode else {
		"score": score.score, "previous_best": _best_at_start, "best": maxi(_best_at_start, score.score), "new_record": score.score > _best_at_start,
	}
	summary.merge({
		"route_id": route_id, "failure_reason": _failure_reason if kind == "fall" else "",
		"perfects": score.perfects, "normals": score.normals, "jumps": index, "total_jumps": _total_jumps(), "kind": kind,
		"city": city_id, "cat": _run_cat, "scarf": _run_scarf,
	})
	if course != null:
		summary["seed"] = course.seed_value
		summary["ruleset"] = EndlessCourse.RULESET
		summary["period"] = _challenge_id
	var grants := Collection.finish(_collection_run, {
		"mode": route_id, "roofs": index, "perfects": score.perfects, "streak": score.best_streak, "combos": score.combos,
		"score": score.score, "record": summary["new_record"], "ended": kind, "period": _challenge_id, "week": _start_week, "city": city_id,
	}, int(Time.get_unix_time_from_system()))
	summary["coins_earned"] = int(grants.total)
	summary["grants"] = grants
	if not ranked_ticket.is_empty() and kind in ["fall","complete"]:
		Online.submit_replay(ranked_ticket, ranked_inputs)
	if emit_signal:
		_refresh_hints()
		run_ended.emit(kind, summary)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _current_elevation() -> float:
	var current := _roof(index)
	return current.geometry.elevation if current != null else 0.0


func _set_cat_ground(ground: Vector2, z: float) -> void:
	var surface := _current_elevation()
	cat.position = Iso.project(ground, surface + z)
	shadow.position = Iso.project(ground, surface)


func _emit_score() -> void:
	var best := maxi(_best_at_start, score.score)
	score_changed.emit(score.score, best)
	progress_changed.emit(index, _total_jumps(), score.perfects)


func _refresh_hints() -> void:
	var on_ground := state == State.IDLE or state == State.CHARGING
	var tutorial_visible := _tutorial and on_ground
	var tutorial_text := Loc.t("tutorial.hold_release") if tutorial_visible else ""
	var hint_text := Loc.t(_hint) if (_hint != "" and on_ground) else ""
	hints_changed.emit(tutorial_visible, tutorial_text, hint_text)


## Current charge ratio (0..1); exposed for screenshots and tests.
func charge_ratio() -> float:
	return _charge_ratio
