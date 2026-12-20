extends "res://mahala.gd"
## E+ keeps the original physical hold times. A second landing interval
## appears beyond the first roof when a three-perfect combo earns a leap.
signal rescued
const SPRINT := 5
const PRACTICE := 6
const SAVE_TIME := 0.45
const PRACTICE_TIME := 0.75
const HALF_ZONE := 0.16
const LEAD := 0.30
const TAIL := 0.30
var ready_to_dash := false
var paw_used := false
var dashes := 0
var _dash_offset := 0.0
var _trail := PackedVector2Array()
var _trail_layer := Node2D.new()
var _trail_clock := 0.0
var _grip := Vector2.ZERO
var _pull := 0.0
var _slip := Vector2.ZERO

func _ready() -> void:
	super._ready()
	world.add_child(_trail_layer)
	_trail_layer.z_index = 995
	_trail_layer.draw.connect(_draw_trail)

func begin(n: int, mode: int) -> void:
	ready_to_dash = false
	paw_used = false
	dashes = 0
	_pull = 0
	_slip = Vector2.ZERO
	_trail.clear()
	_trail_layer.queue_redraw()
	super.begin(n,mode)

func _unlock_kitten() -> void:
	if variant != PRACTICE:
		super._unlock_kitten()

func save_time() -> float:
	return PRACTICE_TIME if variant == PRACTICE else SAVE_TIME

func can_save() -> bool:
	return variant >= SPRINT and not paw_used and state == State.TEETER and state_time < save_time()

func _on_pressed() -> void:
	if not _active or process_mode == PROCESS_MODE_DISABLED:
		return
	if can_save():
		_save()
		return
	if state == State.AIRBORNE and (index+_span >= _total_jumps() or (variant == PRACTICE and index == 0)):
		return
	super._on_pressed()
	if variant >= SPRINT and (preparing or state == State.CHARGING):
		charge_timer.max_time = guide().get("limit",tuning.max_charge_time)

func _on_released() -> void:
	if _active and variant == PRACTICE and index == 0 and state == State.CHARGING:
		# Aim just beyond the safe part of the first landing in training only.
		charge_timer.release()
		var d := _next_center_distance()-line_radius(0,current_ground)-0.20
		_hold = tuning.charge_time_for_distance(d)*Hills.effort(jump_dh(0))
		_launch_jump()
		return
	super._on_released()

func _land_teeter(result: LandingEvaluator.LandingResult) -> void:
	_flight_fish = {}
	super._land_teeter(result)
	if can_save():
		finished_at = 0
		# Hold the front paws on the lip while the hind legs swing below.
		var center := Iso.project(_next_roof().landing_center,_flight_to_elevation)
		var dir := _next_roof().landing_center.direction_to(_teeter_ground)
		var boundary := Hills.boundary(_next_roof(),_next_roof().landing_center,dir)
		_grip = Iso.project(_next_roof().landing_center+dir*boundary,_flight_to_elevation)
		cat.facing = 1.0 if center.x >= _grip.x else -1.0
		cat.set_state(Cat.State.FALLING)
		shadow.amount = 0.0
	elif variant >= SPRINT:
		_start_fall(_teeter_ground,_teeter_out,_teeter_out)

func _save() -> void:
	paw_used = true
	_grip = cat.position
	_pull = 0.18
	_impact_strength = 0.8
	cat.rotation = 0.0
	shadow.amount = 1
	var safe := _next_roof().landing_rect.grow(-0.46)
	var hit := LandingEvaluator.LandingResult.new()
	hit.landing_ground = _landing_ground
	hit.resolved_ground = _teeter_ground.clamp(safe.position,safe.end)
	hit.outcome = LandingEvaluator.Outcome.NORMAL
	last_landing = "RESCUED"
	_failure_reason = ""
	if variant == PRACTICE:
		ready_to_dash = true
	_land_success(hit)
	fx.perfect(cat.position)
	Audio.play_sfx("ui_confirm",0.0,-1.0,1.24)
	rescued.emit()

func _land_success(result: LandingEvaluator.LandingResult) -> void:
	if _span == 2:
		# Consume the intervening roof without inventing a second landing.
		index += 1
		_span = 1
		dashes += 1
		if last_landing != "RESCUED" and fish_targets.has(index):
			pack += 1
			var pt := Iso.project(result.resolved_ground,_flight_to_elevation)
			fx.perfect(pt)
			caught.emit(pack,pt)
			Audio.play_sfx("ui_confirm",0.0,-2.0,1.12)
	# Publish before the parent can consume an already buffered next jump.
	if variant >= SPRINT:
		if index + 3 > _total_jumps():
			ready_to_dash = false
		elif result.is_perfect() and score.streak == ScoreManager.STREAK_LENGTH-1:
			ready_to_dash = true
	super._land_success(result)

func guide() -> Dictionary:
	var g := super.guide()
	if variant not in [SPRINT,PRACTICE] or g.is_empty():
		return g
	var i := int(g.jump)-1
	if i+2 > _total_jumps():
		return g
	var flying := state == State.AIRBORNE
	# The in-flight meter already refers to the following roof.
	if not ready_to_dash:
		if not flying or score.streak != ScoreManager.STREAK_LENGTH-1:
			return g
		if _landing_ground.distance_to(_next_roof().landing_center) > tuning.perfect_radius + 0.0001:
			return g
	var origin := _landing_ground if flying else current_ground
	var normal := tuning.max_charge_time
	var gate := float(g.bounds[4])*normal + 0.10
	var center := gate+LEAD
	var limit := maxf(normal,center+TAIL)
	for j in g.bounds.size():
		g.bounds[j] *= normal/limit
	if not g.fish.is_empty():
		for j in 3:
			g.fish.range[j] *= normal/limit
	g.limit = limit
	g.gate = gate
	g.center = center
	g.reach = line_radius(i+1,origin)
	g.dash = PackedFloat32Array([(center-HALF_ZONE)/limit,center/limit,(center+HALF_ZONE)/limit])
	g.amount = charge_timer.held/limit if preparing or buffered or state == State.CHARGING else 0.0
	var target := target_for(i+1,origin)
	if not target.is_empty():
		g.dash_fish = PackedFloat32Array()
		for offset: float in [-target.radius,0.0,target.radius]:
			g.dash_fish.append((center+HALF_ZONE*(target.offset+offset)/g.reach)/limit)
	g.skip_fish = fish_targets.has(i+1)
	return g

func _launch_jump() -> void:
	_pull = 0
	if ready_to_dash and _select_dash():
		ready_to_dash = false
		_span = 2
		_roof(index+1).set_jump_target(false)
		_roof(index+2).set_jump_target(true)
		_trail.clear()
		_trail_clock = 0.0
		Audio.play_sfx("perfect_combo",0.0,-3.0,1.35)
	super._launch_jump()

func _select_dash() -> bool:
	var data := guide()
	if data.has("dash") and _hold >= data.gate:
		_dash_offset = (_hold-data.center)/HALF_ZONE*data.reach
		return true
	return false

func _flight_solution() -> Vector4:
	if _span == 1:
		return super._flight_solution()
	_flight_dist = maxf(0.6,_next_center_distance()+_dash_offset)
	_landing_ground = _flight_from + _flight_dir*_flight_dist
	return boost_arc(index,_flight_from,_flight_dir,_flight_dist)

func boost_arc(at_index: int, origin: Vector2, dir: Vector2, distance: float) -> Vector4:
	var a := _roof(at_index).geometry
	var b := _roof(at_index+2).geometry
	var mid := _roof(at_index+1).geometry
	var peak := maxf(maxf(a.elevation,b.elevation),mid.elevation)+3.3
	var duration := sqrt(2.0*(peak-a.elevation)/Hills.G)+sqrt(2.0*(peak-b.elevation)/Hills.G)
	var rise := b.elevation-a.elevation
	# A parabola is concave. Clearing both ends of the overlap clears
	# the entire intervening rooftop, including on the steepest descents.
	var rect := mid.def.top_rect_local()
	var enter := 0.0
	var leave := 1.0
	for axis in 2:
		var speed := dir[axis]*distance
		var at := origin[axis]-mid.center[axis]
		if absf(speed) < 0.00001:
			if at < rect.position[axis] or at > rect.end[axis]:
				leave = -1
		else:
			var t0 := (rect.position[axis]-at)/speed
			var t1 := (rect.end[axis]-at)/speed
			enter = maxf(enter,minf(t0,t1))
			leave = minf(leave,maxf(t0,t1))
	if enter <= leave:
		for f: float in [enter,leave]:
			if f > 0.001 and f < 0.999:
				var need := mid.elevation+0.32-a.elevation-rise*f
				duration = maxf(duration,sqrt(maxf(0,2.0*need/(Hills.G*f*(1.0-f)))))
	var up := duration*0.5+rise/(Hills.G*duration)
	return Vector4(up,duration,Hills.height(a.elevation,up,up),b.elevation)

func _process(delta: float) -> void:
	var streaking := state == State.AIRBORNE and _span == 2
	super._process(delta)
	if variant < SPRINT or not _active:
		return
	if state == State.TEETER:
		cat.rotation = (-0.26+0.1*sin(state_time*15.0))*cat.facing
		cat.position = _grip-Vector2(21.0*cat.facing,-42).rotated(cat.rotation)
		if not can_save():
			var last := cat.position
			cat.rotation = 0.0
			_start_fall(_teeter_ground,_teeter_out,_teeter_out)
			_slip = last-cat.position
	if state == State.FALLING and not _slip.is_zero_approx():
		cat.position += _slip
		shadow.amount = 0
	if _pull > 0:
		_pull = maxf(0.0,_pull-delta)
		var k := 1.0-_pull/0.18
		cat.position = _grip.lerp(shadow.position,k)-Vector2(0,24.0*sin(PI*k))
	if streaking or not _trail.is_empty():
		_trail_clock += delta
		if _trail_clock >= 1.0/60.0:
			_trail_clock = fmod(_trail_clock,1.0/60.0)
			if streaking:
				_trail.append(cat.position - Vector2(0,30))
			if _trail.size() > 18 or not streaking:
				_trail.remove_at(0)
			_trail_layer.queue_redraw()

func _draw_trail() -> void:
	for i in range(1,_trail.size()):
		var t := float(i)/_trail.size()
		var a := _trail[i-1]
		var b := _trail[i]
		_trail_layer.draw_line(a,b,Color(1.0,0.49,0.08,0.28*t),50*t,true)
		_trail_layer.draw_line(a,b,Color(1.0,0.65,0.09,0.85*t),23*t,true)
		_trail_layer.draw_line(a,b,Color(1.0,0.95,0.68,t),8*t,true)
		if i%3 == 1:
			var v := (b-a).normalized().orthogonal()
			var spark := a+v*(18.0 if i%2 else -21.0)
			UiDraw.sparkle(_trail_layer,spark,5+6*t,Pal.AMBER)
