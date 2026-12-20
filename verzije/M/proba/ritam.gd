extends Game
## Standalone Journey playtest. The shipped Game, tuner and route data stay untouched.
## A is the original control, B changes hand-off, C also budgets effort for height.

const Hills := preload("res://visine.gd")
const HEIGHTS := [
	[0.0, 0.0, 0.55, 0.55, 0.0, -0.45, 0.0],
	[0.0, 0.0, 0.50, 1.0, 1.0, 0.45, -0.15, -0.15, 0.40],
	[0.0, 0.0, -0.55, -0.55, 0.05, 0.70, 0.70, 0.1, -0.45, 0.1, 0.70],
	[0.0, 0.55, 0.55, -0.10, -0.10, 0.45, 0.45, -0.2, 0.45, -0.15, 0.50, 0.0, 0.0],
	[0.0, 0.0, 0.55, 0.95, 0.95, 0.35, -0.25, -0.25, 0.25, 0.85, 0.85],
	[0.0, 0.55, 0.65, 0.1, 0.0, 0.65, 0.3, 0.05, 0.65],
]
const SECONDS_PER_RISE := 0.14
const ACCIDENTAL_TAP := 0.16
var variant := 1
var preparing := false
var buffered := false
var ignored := 0
var chained := 0
var transferred := false
var elapsed := 0.0
var finished_at := 0.0
var did_pan := false
var started := false

static func test_level(n: int, mode: int) -> JourneyLevel:
	var original := JourneyCatalog.level("sarajevo_%02d" % n)
	if mode < 2:
		return original
	var copy := original.duplicate(true) as JourneyLevel
	for i in copy.route.steps.size():
		copy.route.steps[i].elevation = HEIGHTS[n - 1][i] if mode == 2 else Hills.PLAN[n-1][i]
	return copy

func _route_for(n: int, mode: int) -> JourneyLevel:
	return test_level(n, mode)

func begin(n: int, mode: int) -> void:
	_clear_buffer()
	stop_run()
	variant = mode
	journey_level = _route_for(n, mode)
	launches = 0
	landings = 0
	last_launch_hold = 0.0
	last_launch_ratio = 0.0
	last_landing = ""
	ignored = 0
	chained = 0
	elapsed = 0.0
	finished_at = 0.0
	started = false
	start_run("journey")

func _configure_camera(view: Vector2) -> void:
	if view.x < 10 or view.y < 10:
		view = Vector2(720, 1280)
	camera.configure(view, maxf(190.0, view.y * 0.155), maxf(285.0, view.y * 0.19))

func _clear_buffer() -> void:
	preparing = false
	buffered = false
	transferred = false

func _on_pressed() -> void:
	if not _active:
		return
	if state == State.IDLE:
		started = true
		super._on_pressed()
		return
	if state in [State.LANDING, State.PERFECT] and not _at_route_end():
		if variant == 0:
			ignored += 1
			return
		_enter_idle()
		super._on_pressed()
	elif state == State.AIRBORNE and _can_prepare_next():
		if variant == 0:
			ignored += 1
		elif not buffered and not preparing:
			preparing = true
			charge_timer.max_time = tuning.max_charge_time
			charge_timer.press()

func _can_prepare_next() -> bool:
	return index+1 < _total_jumps()

func _on_released() -> void:
	if not _active:
		return
	if state == State.AIRBORNE and preparing:
		preparing = false
		buffered = charge_timer.release() >= ACCIDENTAL_TAP
	elif state == State.CHARGING:
		if not transferred:
			super._on_released()
			return
		_hold = charge_timer.release()
		if _hold < ACCIDENTAL_TAP:
			_abort_charge()
			_clear_buffer()
		else:
			_launch_jump()

func _on_cancelled() -> void:
	_clear_buffer()
	super._on_cancelled()

func set_paused(paused: bool) -> void:
	if paused:
		_clear_buffer()
	super.set_paused(paused)

func cost_at(i: int) -> float:
	if variant != 2 or i >= _total_jumps():
		return 0.0
	return SECONDS_PER_RISE * (_roof(i + 1).geometry.elevation - _roof(i).geometry.elevation)

## The duration shown to the player is the real hold. Only distance calculation
## receives an adjusted duration. The unmodified flight uses the original arc.
func _launch_jump() -> void:
	var actual := _hold
	if transferred:
		chained += 1
	_clear_buffer()
	did_pan = false
	_hold = clampf(actual - cost_at(index), 0.0, tuning.max_charge_time)
	super._launch_jump()
	_hold = actual
	last_launch_hold = actual
	last_launch_ratio = tuning.charge_ratio(actual)

func _update_airborne(delta: float) -> void:
	if preparing:
		charge_timer.tick(delta)
	if variant > 0 and not did_pan and _flight_t >= _flight_time * 0.35 and index + 1 < _total_jumps():
		camera.set_target([_roof(index + 1).geometry, _roof(index + 2).geometry])
		did_pan = true
	super._update_airborne(delta)

func _land_success(result: LandingEvaluator.LandingResult) -> void:
	super._land_success(result)
	_continue_after_landing()

func _continue_after_landing() -> void:
	if _at_route_end():
		finished_at = elapsed
		_clear_buffer()
		return
	if not (preparing or buffered):
		return
	var launch_now := buffered
	preparing = false
	buffered = false
	transferred = true
	_face_next_jump()
	state = State.CHARGING
	state_time = 0.0
	_hold = charge_timer.held
	_charge_ratio = tuning.charge_ratio(_hold)
	_full_announced = false
	if launch_now:
		_launch_jump()
	else:
		cat.set_state(Cat.State.CHARGING)
		cat.set_charge(_charge_ratio)
		Audio.start_charge()
		Audio.update_charge(_charge_ratio)

func _land_teeter(result: LandingEvaluator.LandingResult) -> void:
	finished_at = elapsed
	_clear_buffer()
	super._land_teeter(result)

func _start_fall(ground: Vector2, drift: Vector2, radial: Vector2) -> void:
	if finished_at <= 0:
		finished_at = elapsed
	_clear_buffer()
	super._start_fall(ground, drift, radial)

func _process(delta: float) -> void:
	if _active and started and finished_at == 0:
		elapsed += delta
	super._process(delta)

## A common, optional training overlay, computed for the actual takeoff point.
## It never changes a landing or puts the cat on the mark.
func guide() -> Dictionary:
	var flying := state == State.AIRBORNE
	var i := index + (1 if flying else 0)
	if i >= _total_jumps() or state in [State.TEETER, State.FALLING, State.CELEBRATING]:
		return {}
	var origin := _landing_ground if flying else current_ground
	var roof := _roof(i + 1).geometry
	var path := roof.landing_center - origin
	var d := path.length()
	var dir := path.normalized().abs()
	var margin := tuning.edge_safe - (EARLY_EDGE_RELIEF if journey_level.intro_relief and i < 2 else 0.0)
	var half := roof.landing_rect.size * 0.5 - Vector2.ONE * margin
	var radius := minf(half.x / maxf(dir.x, 0.0001), half.y / maxf(dir.y, 0.0001))
	var adjust := cost_at(i)
	var bounds := PackedFloat32Array()
	for edge: float in [-radius, -tuning.perfect_radius, 0.0, tuning.perfect_radius, radius]:
		bounds.append(tuning.charge_ratio(tuning.charge_time_for_distance(d + edge) + adjust))
	var amount := 0.0
	if preparing or buffered or state == State.CHARGING:
		amount = tuning.charge_ratio(charge_timer.held)
	return {"bounds": bounds, "amount": amount, "cost": adjust, "jump": i + 1}
