extends "res://trag.gd"
## The three controls share collision, rewards, route geometry and the
## uncontrollable second leap. Flight is chosen on press in the first mode.
enum Style { FLIGHT, RHYTHM, ARC }
const STYLE_NAMES := ["U letu", "Ritam", "Luk"]
var style := Style.FLIGHT
var gliding := false
var dropping := false
var waiting := false
var next_press := false
var beat := 0.0
var _heard := ""
var _air_path := {}
var _drop_from := 0.0
var _drop_z := 0.0
var _drop_v := 0.0
var _drop_time := 0.0
var stream := PackedVector2Array()
var _departure_focus := Vector2.ZERO
var _departure_zoom := 1.0
var _push := Vector2.ZERO
var _push_t := 1.0
const BRAKE := 0.20
const GRAVITY := 26.0
var _drop_g := GRAVITY
var _incoming := 1.0
var _rebound := false
var _dust_pending := false
const COIL := 0.075
const CONTACT := 0.065
var _release_pose := 0.0

func begin(n: int, mode: int) -> void:
	stream.clear()
	gliding = false
	dropping = false
	waiting = false
	next_press = false
	_heard = ""
	beat = 0.0
	_push_t = 1.0
	_air_path = {}
	super.begin(n,mode)
	cat.pose_jump()
	_rebound = false
	_dust_pending = false

func live() -> bool:
	return variant==PROGRESSIVE and style==Style.FLIGHT

func musical() -> bool:
	return variant==PROGRESSIVE and style==Style.RHYTHM

func full_guide() -> bool:
	return not live() and not musical() and super.full_guide()

func _can_prepare_next() -> bool:
	return not can_dash() and super._can_prepare_next()

func _on_pressed() -> void:
	if not _active or process_mode==PROCESS_MODE_DISABLED or finished_at>0:
		return
	if can_save():
		super._on_pressed()
		return
	if state==State.AIRBORNE and can_dash():
		# This landing already promises a free leap. A second tap here is
		# never carried to the other side of that leap.
		return
	if live():
		if waiting:
			waiting = false
			Audio.start_air()
		elif state==State.AIRBORNE:
			next_press = not gliding and not _charge_plan.is_empty() and _can_prepare_next()
		elif state in [State.IDLE,State.LANDING,State.PERFECT] and not _charge_plan.is_empty():
			_take_off()
		return
	_heard = ""
	beat = 0.0
	super._on_pressed()

func _on_released() -> void:
	if not _active or process_mode==PROCESS_MODE_DISABLED: return
	if live():
		next_press = false
		if gliding and not waiting: _commit_drop()
		return
	super._on_released()

func _on_cancelled() -> void:
	next_press = false
	if gliding:
		waiting = true
		Audio.stop_air()
	super._on_cancelled()

func set_paused(paused: bool) -> void:
	if paused:
		next_press = false
		if gliding: waiting = true
	super.set_paused(paused)
	if waiting: Audio.stop_air()

func _continue_after_landing() -> void:
	_incoming = cat.facing
	# The scorer processes the third landing before this hook. Launch in
	# that same simulation step, without a timer, UI event or extra hold.
	if variant==PROGRESSIVE and ready_to_dash and index+2<=_total_jumps():
		next_press = false
		_clear_buffer()
		_hold = 0.0
		_launch_jump()
		_rebound = true
		return
	if live() and next_press and input.is_held() and not _charge_plan.is_empty() and not _at_route_end():
		next_press = false
		_take_off()
		_rebound = true
		return
	next_press = false
	super._continue_after_landing()

func _save() -> void:
	super._save()
	if variant==LESSON and tutorial==2 and ready_to_dash:
		_hold = 0.0
		_launch_jump()

func _launch_jump() -> void:
	_rebound = false
	if ready_to_dash and index+2<=_total_jumps():
		_push = cat.position
		_push_t = 0.0
		fx.dust(_push,0.9)
		Audio.haptic("charge_full")
	super._launch_jump()
	if _span==2:
		# Aim the body along the tangent even if this pair turns a corner.
		var dir := Iso.project(_roof(index+1).geometry.landing_center-_flight_from,0)
		if absf(dir.x)>2.0: cat.facing = signf(dir.x)
		_update_visibility(0.0)

func _update_charge(delta: float) -> void:
	super._update_charge(delta)
	if musical() and not _charge_plan.is_empty():
		var t := charge_timer.held/hold_at(_charge_plan,_charge_plan.d)
		cat.set_charge(clampf(t,0.0,1.0))

func _process(delta: float) -> void:
	if waiting: return
	super._process(delta)
	if not _active: return
	_push_t += delta
	if musical() and (state==State.CHARGING or preparing) and not _charge_plan.is_empty():
		var p := _charge_plan
		var t := charge_timer.held
		var target := hold_at(p,p.d)
		beat = t/target
		var phase := pulse()
		if phase!=_heard and phase!="":
			if phase=="warm":
				Audio.play_sfx("ui_click",0.0,-9.0,0.84)
			else:
				Audio.play_sfx("ui_confirm",0.0,-4.0,1.48 if phase=="gold" else 1.0)
				Audio.haptic("charge_full")
		_heard = phase
	if state==State.AIRBORNE and _span==2:
		# The short gold launch has a single continuous takeoff/flight pose.
		var t := _flight_t/_flight_time
		var tangent := _travel(minf(1.0,t+0.01))-_travel(maxf(0.0,t-0.01))
		if absf(Iso.project(tangent).x)>2: cat.facing = signf(Iso.project(tangent).x)
		cat.wind = sin(PI*t)

	elif not gliding and not dropping:
		cat.wind = 0.0
	_animate_jump()

func pulse() -> String:
	if not musical() or _charge_plan.is_empty(): return ""
	var current := preview()
	if current.get("kind","")=="perfect": return "gold"
	if current.get("kind","")=="fish": return "fish"
	return "warm" if beat>=0.48 and beat<0.62 else ""

# The hold sets range. Reach the apex before crossing the target centre,
# leaving room for the player to choose a landing on either side of it.
func air_profile(p: Dictionary) -> Dictionary:
	var rise: float = p.b.elevation-p.a.elevation
	var lip := clampf(0.245+0.046*float(p.entry)+0.018*rise,0.37,0.74)
	var speed := 6.5+0.22*(journey_level.number-1)
	var limit: float = lip+(float(p.far)-p.entry+0.55)/speed
	var crest := clampf(0.36*limit+0.021*rise,0.32,0.56)
	var high := maxf(p.a.elevation,p.b.elevation)+1.57+minf(p.d*0.065,0.65)
	return {"lip":lip,"speed":speed,"crest":crest,"height":high,"limit":limit,"plan":p}

func air_time_at(p: Dictionary,d: float) -> float:
	var a := air_profile(p)
	if d<float(p.entry):
		# The approach is curved before the lip. Invert that same curve
		# for near-edge timing instead of extending the rooftop speed.
		var lo := SHORT
		var hi := float(a.lip)
		for i in 16:
			var mid := (lo+hi)*0.5
			if _distance_at(a,mid)<d: lo = mid
			else: hi = mid
		return hi-BRAKE*0.5
	return a.lip+(d-float(p.entry))/float(a.speed)-BRAKE*0.5

func _take_off() -> void:
	var p := _charge_plan
	stream.clear()
	_clear_buffer()
	_air_path = air_profile(p)
	gliding = true
	dropping = false
	waiting = false
	next_press = false
	started = true
	launches += 1
	_span = 1
	_pull = 0
	_impact_left = 0.0
	_foot_reset()
	_face_next_jump()
	_flight_from = p.origin
	_flight_from_elevation = p.a.elevation
	_flight_to_elevation = p.b.elevation
	_flight_dir = p.dir
	_flight_time = _air_path.limit
	_flight_t = 0.0
	_flight_fish = p.fish.duplicate()
	_flying_outcome = "moving"
	_shot = {"kind":"moving","bonus":false,"magnet":false}
	_cam_from = camera.focus
	_cam_zoom = camera.zoom
	_departure_focus = camera._target_focus
	_departure_zoom = camera._target_zoom
	peak_time = _air_path.crest
	peak_height = _air_path.height
	state = State.AIRBORNE
	state_time = 0.0
	cat.set_state(Cat.State.TAKEOFF)
	cat.flight_progress = 0.0
	_rebound = false
	_dust_pending = true
	cat.pose_jump("charge")
	Audio.start_air()

func _foot_reset() -> void:
	cat.rotation = 0.0
	cat.scale = Vector2.ONE
	cat.wind = 0.0
	cat.set_charge(0.0)

func _along(t: float) -> float:
	return _distance_at(_air_path,t)

func _distance_at(profile: Dictionary,t: float) -> float:
	var p: Dictionary = profile.plan
	var lip: float = profile.lip
	var speed: float = profile.speed
	if t>=lip: return p.entry+(t-lip)*speed
	# Before commitment a tap can still settle on the same roof, even at
	# its very lip. The Hermite segment matches both approach velocities.
	var walk := 6.0
	if t<=SHORT: return minf(p.exit,walk*t)
	var x0 := minf(p.exit,walk*SHORT)
	var duration := lip-SHORT
	var u := (t-SHORT)/duration
	var speed0 := walk if x0<float(p.exit) else 0.0
	return lerpf(x0,p.entry,u*u*(3.0-2.0*u))+duration*u*(1.0-u)*(speed0*(1.0-u)-speed*u)

func _vertical_accel(t: float) -> float:
	if t<peak_time:
		return 2.0*(peak_height-_flight_from_elevation)/(peak_time*peak_time)
	var descent := _flight_time-peak_time
	return 2.0*(peak_height-_flight_to_elevation)/(descent*descent)

func _height_at(t: float) -> float:
	var dt := t-peak_time
	return peak_height-0.5*_vertical_accel(t)*dt*dt

func _commit_drop() -> void:
	var p := _charge_plan
	_drop_from = _along(_flight_t)
	# Integrate the deceleration on the real approach, including the
	# change in speed at the lip. Extrapolating a single velocity can
	# overshoot the catch band at lower frame rates.
	var d := _along(_flight_t+BRAKE*0.5)
	if _flight_t<=SHORT:
		d = minf(p.exit,0.49+4.5*_flight_t)
	_shot = _at_distance(p,d)
	_flying_outcome = _shot.kind
	_shot.bonus = p.bonus and _shot.kind=="perfect"
	_shot.magnet = false
	if _shot.bonus: _flight_fish.point = _shot.end
	_span = 0 if _shot.kind=="step" else 1
	if _span==0: _flight_fish = {}
	_drop_z = _height_at(_flight_t)
	_drop_v = _vertical_accel(_flight_t)*(peak_time-_flight_t)
	_release_pose = cat.flight_progress
	_landing_ground = _shot.end
	_flight_dist = _shot.d
	_flight_to_elevation = _shot.arc.w
	if _shot.kind=="miss": _flight_to_elevation = minf(_drop_z-0.25,_flight_to_elevation)
	var fall := maxf(0.0,_drop_z-_flight_to_elevation)
	# Preserve vertical velocity at release. Limit hang time on steep
	# climbs and short hops by adjusting acceleration, never velocity.
	var cap := 0.24 if _span==0 else 0.38
	_drop_g = maxf(GRAVITY,2.0*(fall+_drop_v*cap)/(cap*cap))
	_drop_time = maxf(0.001,(_drop_v+sqrt(_drop_v*_drop_v+2*_drop_g*fall))/_drop_g)
	last_launch_hold = _flight_t
	last_launch_ratio = _flight_t/_flight_time
	_flight_time = _flight_t+_drop_time
	gliding = false
	dropping = true
	var after := index+_span
	_charge_plan = plan(after,_landing_ground) if after<_total_jumps() and _shot.kind not in ["miss","grip"] else {}
	_cam_from = camera.focus
	_cam_zoom = camera.zoom
	var pair := [_roof(after).geometry]
	if after<_total_jumps(): pair.append(_roof(after+1).geometry)
	_frame_arrival(pair)
	_cam_goal = camera._target_focus
	_cam_goal_zoom = camera._target_zoom

func _update_airborne(delta: float) -> void:
	if not gliding and not dropping:
		super._update_airborne(delta)
		return
	_flight_t = minf(_flight_time,_flight_t+delta)
	if gliding and _flight_t>=_flight_time: _commit_drop()
	var d: float
	var z: float
	var base := _flight_from_elevation
	var shade := true
	var alpha := 0.0
	if gliding:
		d = _along(_flight_t)
		z = _height_at(_flight_t)
		var p := _charge_plan
		shade = d<=float(p.exit) or (d>=float(p.entry) and d<=float(p.far))
		if d>float(p.exit): base = p.b.elevation
		var f := clampf(_flight_t/peak_time,0.0,1.0)
		var down := clampf((_flight_t-peak_time)/(_flight_time-peak_time),0.0,1.0)
		cat.flight_progress = 0.48*f+0.46*down
		if cat.state==Cat.State.TAKEOFF and _flight_t>0.07: cat.set_state(Cat.State.AIRBORNE)
		cat.wind = f*(1.0-0.45*down)
		var arrival := smoothstep(0.0,0.29,_flight_t)
		var drift := smoothstep(0.0,p.d,d)
		var delta_view := Iso.project(p.b.landing_center,p.b.elevation)-Iso.project(p.origin,p.a.elevation)
		camera.focus = _cam_from.lerp(_departure_focus,arrival)+delta_view*drift*0.17
		camera.zoom = lerpf(_cam_zoom,_departure_zoom,arrival)*(1.0+0.035*drift)
	else:
		var t := _flight_t-last_launch_hold
		var s := clampf(t/_drop_time,0.0,1.0)
		# Move along the same curve with a slowing clock. Its initial
		# derivative is one, so releasing does not stop forward motion.
		var lead := 0.5*BRAKE
		var clock := lead*(1.0-pow(1.0-s,maxf(1.0,_drop_time/lead)))
		d = _along(last_launch_hold+clock)
		if last_launch_hold<=SHORT: d = lerpf(_drop_from,_flight_dist,s*(2.0-s))
		z = _drop_z+_drop_v*t-0.5*_drop_g*t*t
		base = _flight_to_elevation
		shade = _flying_outcome not in ["grip","miss"]
		cat.flight_progress = lerpf(_release_pose,1.0,s)
		cat.wind = (1.0-s)*minf(1.0,_release_pose/0.48)
		if cat.state==Cat.State.TAKEOFF: cat.set_state(Cat.State.AIRBORNE)
		alpha = smoothstep(0.0,1.0,s)
		var slide := alpha if can_dash() else alpha*clampf(_drop_time*2.25,0.38,0.72)
		camera.focus = _cam_from.lerp(_cam_goal,slide)
		camera.zoom = lerpf(_cam_zoom,_cam_goal_zoom,slide)
	var ground := _flight_from+_flight_dir*d
	cat.position = Iso.project(ground,z)
	# Keep the launch planted while the input clock continues. The
	# rendering catches the flight before the first attainable target.
	var origin := Iso.project(_flight_from,_flight_from_elevation)
	var leave := COIL if not _rebound else 0.052
	var catch_up := minf(0.265,_flight_time*0.79)
	var u := clampf((_flight_t-leave)/(catch_up-leave),0.0,1.0)
	var blend := u*(2.0-u)
	cat.position = origin.lerp(cat.position,blend)
	if _dust_pending and _flight_t>=leave:
		_dust_pending = false
		fx.dust(origin,0.38)
		Audio.play_sfx("takeoff",0.02,-4.0,1.08)
	var behind := cat.position+Vector2(-39*cat.facing,-29)
	if stream.is_empty() or stream[-1].distance_squared_to(behind)>16:
		stream.append(behind)
		if stream.size()>19: stream.remove_at(0)
	shadow.position = origin.lerp(Iso.project(ground,base),blend)
	shadow.amount = clampf(0.91-0.042*(z-base),0.49,0.92) if shade else 0.0
	shadow.foot_scale = clampf(1.0-(z-base)*0.044,0.68,1.0)
	var screen := camera.world_to_view(cat.position)
	var safe := screen.clamp(Vector2(54,238),camera.view_size-Vector2(54,238))
	camera.focus += (screen-safe)/camera.zoom
	if dropping: _update_visibility(alpha)
	if dropping and _flight_t>=_flight_time:
		dropping = false
		_impact_strength = clampf(_drop_time*3.0,0.44,1.0)
		_foot_reset()
		_resolve_landing()

func _front_contact(seconds: float) -> void:
	var t := smoothstep(0.0,CONTACT,seconds)
	cat.pose_jump("descend",Vector2(1.0,1.0-0.15*t),0.235*(1.0-t),1.0)
	cat.jump_facing = _incoming

func _animate_jump() -> void:
	if not live():
		if cat.jump_pose!="": cat.pose_jump()
		return
	if state in [State.LANDING,State.PERFECT]:
		cat.scale = Vector2.ONE
		cat.rotation = 0.0
		if state_time<CONTACT:
			_front_contact(state_time)
		elif state_time<0.175:
			var t := smoothstep(CONTACT,0.175,state_time)
			cat.pose_jump("land",Vector2(1.045-0.045*t,0.89+0.11*t))
			cat.jump_facing = _incoming
		else:
			cat.pose_jump()
		return
	if state!=State.AIRBORNE:
		if cat.jump_pose!="": cat.pose_jump()
		return
	cat.scale = Vector2.ONE
	cat.rotation = 0.0
	var t := _flight_t
	var left := _flight_time-t
	var leave := 0.052 if _rebound else COIL
	if _span==2 and _rebound and t<0.21:
		var u := clampf((t-leave)/(0.21-leave),0.0,1.0)
		cat.position = _push.lerp(cat.position,u*(2.0-u))
		shadow.position = _push.lerp(shadow.position,u*(2.0-u))
	if t<leave:
		if _rebound:
			_front_contact(t)
		else:
			var coil := smoothstep(0.0,leave,t)
			cat.pose_jump("charge",Vector2(1.0+0.035*coil,1.0-0.105*coil))
	elif t<minf(leave+0.103,_flight_time*0.47):
		var push := smoothstep(leave,leave+0.103,t)
		cat.pose_jump("takeoff",Vector2(0.96+0.08*push,0.92+0.1*push),-0.055*sin(PI*push))
	elif left<minf(0.195,0.37*_flight_time) and (dropping or _span==2 or cat.flight_progress>0.8):
		var reach := 1.0-smoothstep(0.0,minf(0.195,0.37*_flight_time),left)
		cat.pose_jump("descend",Vector2(1.07-0.07*reach,1.0),0.065+0.17*reach,reach)
	else:
		var lengthen := smoothstep(leave+0.07,peak_time,t)
		var gather := smoothstep(0.48,0.91,cat.flight_progress)
		var extension := lengthen*(1.0-gather)
		cat.pose_jump("airborne",Vector2(1.0+0.12*extension,1.0-0.04*extension),lerpf(-0.08,0.27,smoothstep(0.17,0.83,cat.flight_progress)))
