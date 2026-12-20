extends "res://odraz.gd"
## A run begins on a tap and continues across landings. Each stride uses the
## actual remaining roof length. Only a fresh press commits the jump.
var use_runner := true
var training := false
var phase := 0.0
var duration := 1.0
var runway := {}
var slipped := false
var _cue := false
const GOLD_AT := 0.81
const DEADLINE := 1.055

func runner() -> bool:
	return use_runner and style==Style.FLIGHT and variant==PROGRESSIVE

func live() -> bool:
	return not use_runner and super.live()

func full_guide() -> bool:
	return not runner() and super.full_guide()

func begin(n:int,mode:int) -> void:
	super.begin(n,mode)
	slipped = false
	cat.runner = runner()
	cat.striding = false
	if runner(): _approach()
	else: training = false

func _approach() -> void:
	runway = plan(index,current_ground)
	_charge_plan = runway
	phase = 0.0
	_cue = false
	duration = clampf(0.66+0.128*float(runway.exit)-0.055*(journey_level.number-1),0.54,1.24)
	if index==0: duration += 0.24
	if training: duration *= 1.32
	_face_next_jump()

func _continue_after_landing() -> void:
	super._continue_after_landing()
	if runner() and state!=State.AIRBORNE and not _at_route_end():
		_approach()

func _on_pressed() -> void:
	if not runner() or can_save():
		super._on_pressed()
		return
	if not _active or process_mode==PROCESS_MODE_DISABLED or finished_at>0 or _at_route_end(): return
	if not started:
		started = true
		return
	if state not in [State.IDLE,State.LANDING,State.PERFECT] or phase<0.065: return
	_charge_plan = plan(index,current_ground)
	_charge_plan.bonus = not _charge_plan.fish.is_empty()
	cat.striding = false
	_hold = 0.0
	_launch_jump()

func _on_released() -> void:
	if not runner(): super._on_released()

func _normal(p:Dictionary,sec:float) -> Dictionary:
	if not runner(): return super._normal(p,sec)
	var d := float(p.d)
	var lip := float(p.entry)
	# At the amber tiles the centre is in reach. An earlier launch can
	# still touch the near side or snag the ledge with the front paws.
	var radius := tuning.perfect_radius
	if phase<0.37:
		d = maxf(float(p.exit)+0.12,lip-0.22-(0.37-phase)*6.0)
	elif phase<0.49:
		d = lerpf(lip-0.22,lip+0.31,(phase-0.37)/0.12)
	elif phase<0.71:
		d = lerpf(lip+0.31,d-radius,(phase-0.49)/0.22)
	else:
		d += (phase-GOLD_AT)*radius/0.1
	return _at_distance(p,d)

func _process(delta:float) -> void:
	super._process(delta)
	if not runner() or not _active or not started or finished_at>0 or _at_route_end(): return
	if state not in [State.LANDING,State.PERFECT,State.IDLE] or _pull>0: return
	if state!=State.IDLE and state_time<0.095: return
	phase += delta/duration
	if training: phase = minf(phase,GOLD_AT)
	if phase>=0.71 and not _cue:
		_cue = true
		Audio.play_sfx("ui_click",0.0,-7.0,1.3)
		Audio.haptic("charge_full")
	if phase>DEADLINE:
		slipped = true
		cat.striding = false
		_flight_to_elevation = runway.a.elevation
		_start_fall(current_ground+runway.dir*0.3,runway.dir,runway.dir)
		return
	current_ground = runway.origin+runway.dir*float(runway.exit)*minf(phase,1.0)
	cat.position = Iso.project(current_ground,runway.a.elevation)
	shadow.position = cat.position
	shadow.amount = 0.88
	shadow.foot_scale = 1.0
	cat.striding = phase<1.0 and not (training and phase>=GOLD_AT)
	cat.stride = phase*TAU*maxf(2.0,roundf(duration*3.45))
	cat.set_state(Cat.State.IDLE)
	cat.rotation = 0.0
	cat.scale = Vector2.ONE
	if not cat.striding: cat.set_state(Cat.State.CHARGING)

func _unlock_kitten() -> void:
	if not training: super._unlock_kitten()

func target_for(i:int,origin:Vector2) -> Dictionary:
	var fish := super.target_for(i,origin)
	if runner() and not fish.is_empty():
		var center := _roof(i+1).geometry.landing_center
		fish.point = center
		fish.offset = 0.0
		fish.dist = origin.distance_to(center)
		fish.radius = tuning.perfect_radius
	return fish
