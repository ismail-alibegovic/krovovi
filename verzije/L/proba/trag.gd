extends "res://zalet.gd"
## The F/G comparison and the six-stage game share all jump and reward logic.
## Only presentation and the charging sound/haptic hints use the guide flag.
const TRAIL := 7
const LESSON := 8
const PROGRESSIVE := 9
const EXTRA_GAP := 1.50
var original_spans := PackedFloat32Array()
# Percentage of flight time shown. This table is also read by the web packer.
const GUIDE_PERCENT := [100, 100, 89, 78, 67, 56]
const LIFT := 82.0
const SHORT := 0.17
const MAX_TIME := 2.44
const SOFTEN := 0.15
const CATCH := 0.43
var steps := 0
var primed := false
var tutorial := 0
var learned_grip := false
var _grip_time := 0.0
var _charge_plan := {}
var _shot := {}
var _sound_cue := ""
var _dash_pending := false
var _flying_outcome := ""
var assisted_aim := false
var golden_paws := {}
const SIGHT := 0.56

func automatic() -> bool:
	return variant in [PROGRESSIVE, LESSON]

func _route_for(n: int, mode: int) -> JourneyLevel:
	var route_level := super._route_for(n,mode)
	original_spans.clear()
	if mode in [PROGRESSIVE, LESSON]:
		var reference := RouteManager.new(route_level.route)
		var path := route_level.route.steps
		for j in range(1,path.size()):
			var old := reference.center_distance(j-1)
			original_spans.append(old)
			var prev: RouteStep = path[j-1]
			var dest: RouteStep = path[j]
			# When a turn climbs sharply, its second roof can hide the first.
			# Straighten that part of the run, keeping both original heights.
			if j>=2 and dest.elevation-path[j-2].elevation>0.8:
				dest.direction = prev.direction
			var extent := prev.rooftop.half_extent(dest.direction)+dest.rooftop.half_extent(dest.direction)
			dest.gap = maxf(dest.gap+0.60, old+EXTRA_GAP-extent)
	return route_level

func guide_fraction() -> float:
	if variant == PROGRESSIVE and journey_level != null:
		return GUIDE_PERCENT[journey_level.number-1] / 100.0
	return 1.0 if assisted_aim or variant == LESSON else SIGHT

func full_guide() -> bool:
	return guide_fraction() >= 1.0

func release_words() -> bool:
	return variant == LESSON or (variant == PROGRESSIVE and journey_level.number == 1)

func use_guide(enabled: bool) -> void:
	assisted_aim = enabled
	_sound_cue = ""

func gold_run() -> bool:
	return variant in [TRAIL, PROGRESSIVE] and _solved and score.best_streak >= 3

func _unlock_kitten() -> void:
	if variant != LESSON:
		super._unlock_kitten()
		if gold_run():
			golden_paws[journey_level.number]=true

## The partial guide only receives a sequence of points.
## Samples stop partway along the true parabola. No landing classifier,
## contact point, timing bounds or target-dependent colour goes to the HUD.
func sightline() -> PackedVector2Array:
	var dots := PackedVector2Array()
	if _charge_plan.is_empty() or primed or not (preparing or buffered or state==State.CHARGING):
		return dots
	var shot := preview()
	if shot.is_empty(): return dots
	var src: Vector2 = _charge_plan.origin
	var z: float = _charge_plan.a.elevation
	var curve: Vector4 = shot.arc
	var fraction := guide_fraction()
	var points := roundi(13.0 * fraction / SIGHT)
	for i in range(1,points+1):
		var f := fraction*i/float(points)
		var pos := src.lerp(shot.end,f)
		dots.append(Iso.project(pos,Hills.height(z,curve.x,curve.y*f)))
	return dots

## A short trace follows the real flight after release to teach the arc.
func wake() -> PackedVector2Array:
	var dots := PackedVector2Array()
	if full_guide() or state!=State.AIRBORNE or _span!=1 or _flight_time<=0.0:
		return dots
	var end := _flight_t/_flight_time
	var start := maxf(0.0,end-0.42)
	var origin := _flight_from
	for i in 14:
		var f := lerpf(start,end,i/14.0)
		var pos := origin.lerp(_landing_ground,f)
		dots.append(Iso.project(pos,Hills.height(_flight_from_elevation,peak_time,_flight_time*f)))
	return dots


func _ready() -> void:
	super._ready()
	input.dragged.connect(_dragged)

func begin(n: int, mode: int) -> void:
	steps = 0
	primed = false
	tutorial = 0
	_dash_pending = false
	_sound_cue = ""
	_charge_plan = {}
	_shot = {}
	_flying_outcome = ""
	super.begin(n,mode)
	if mode >= TRAIL:
		_charge_plan = plan(index,current_ground)

func _configure_camera(view: Vector2) -> void:
	if view.x < 10 or view.y < 10:
		view = Vector2(720,1280)
	camera.configure(view,maxf(210.0,view.y*0.16),maxf(175.0,view.y*0.15))

func save_time() -> float:
	return _grip_time

func _teeter_timeout() -> float:
	return INF

func _land_teeter(result: LandingEvaluator.LandingResult) -> void:
	_grip_time = INF if variant == LESSON else (1.05 if learned_grip else 2.2)
	super._land_teeter(result)
	if can_save() and variant != LESSON:
		learned_grip = true
	primed = false
	_dash_pending = false

func _save() -> void:
	if variant == LESSON and tutorial == 1:
		tutorial = 2
		ready_to_dash = true
	super._save()
	_charge_plan = plan(index,current_ground) if index < _total_jumps() else {}

func _clear_buffer() -> void:
	super._clear_buffer()
	primed = false
	_dash_pending = false

func _can_prepare_next() -> bool:
	return index+_span < _total_jumps()

func _on_pressed() -> void:
	_sound_cue = ""
	if variant == LESSON and (tutorial==4 or state == State.AIRBORNE and tutorial < 4):
		return
	super._on_pressed()
	if state == State.CHARGING or preparing:
		charge_timer.max_time = MAX_TIME
		if automatic() and can_dash():
			_arm_dash()
		if variant == LESSON and tutorial==3 and not _charge_plan.is_empty():
			charge_timer.max_time = hold_at(_charge_plan,_charge_plan.d)

func _on_cancelled() -> void:
	super._on_cancelled()
	if ready_to_dash and state==State.IDLE: _update_visibility(0.0)

func _dragged(offset: Vector2) -> void:
	if automatic() or not _active or process_mode == PROCESS_MODE_DISABLED or primed:
		return
	if -offset.y >= LIFT and -offset.y > absf(offset.x)*0.82:
		_arm_dash()

func _arm_dash() -> void:
	if (preparing or state == State.CHARGING) and can_dash():
		primed = true
		if not preparing: _update_visibility(0.0)
		Audio.haptic("charge_full")
		Audio.play_sfx("ui_confirm",0.02,-4.0,1.28)

func can_dash() -> bool:
	var flying := state == State.AIRBORNE
	if index+(_span if flying else 0)+2 > _total_jumps() or finished_at > 0 or can_save():
		return false
	return ready_to_dash or (flying and _flying_outcome == "perfect" and score.streak==2)

func keyboard_dash() -> void:
	if automatic() or not _active or not can_dash() or process_mode == PROCESS_MODE_DISABLED or buffered:
		return
	if not input.is_held():
		_on_pressed()
		_arm_dash()
		if primed: _on_released()
	else:
		_arm_dash()

func _on_released() -> void:
	if not _active:
		return
	if primed and (preparing or state == State.CHARGING):
		charge_timer.release()
		_dash_pending = true
		if preparing:
			preparing = false
			buffered = true
		else:
			_hold = charge_timer.held
			_launch_jump()
		return
	if variant==LESSON and tutorial==3 and state==State.CHARGING and preview().get("kind","")!="perfect":
		charge_timer.release()
		_abort_charge()
		_clear_buffer()
		return
	if variant == LESSON and tutorial==2 and state==State.CHARGING:
		charge_timer.release()
		_abort_charge()
		_clear_buffer()
		return
	super._on_released()

func _select_dash() -> bool:
	_dash_offset = 0.0
	return _dash_pending and index+2<=_total_jumps()

# Extra response time while the paw crosses a fish or the perfect circle.
# Each segment maps monotonically to the unmodified distance curve.
func plan(i: int, origin: Vector2) -> Dictionary:
	if i >= _total_jumps(): return {}
	var a := _roof(i).geometry
	var b := _roof(i+1).geometry
	var dir := origin.direction_to(b.landing_center)
	var d := origin.distance_to(b.landing_center)
	var effort := Hills.effort(b.elevation-a.elevation)
	var fish := target_for(i,origin)
	var p := {"i":i,"origin":origin,"a":a,"b":b,"dir":dir,"d":d,"effort":effort,"fish":fish,
		"exit":maxf(0.0,Hills.boundary(a,origin,dir)),"entry":d-Hills.boundary(b,b.landing_center,-dir),
		"far":d+Hills.boundary(b,b.landing_center,dir),"zones":[]}
	# Scale the charge curve and its inverse together. From the centre of
	# each roof the old timing still reaches the centre across a wider gap.
	# Limit the gain near the lip so a small movement stays controllable.
	p.reach_scale = 1.0
	if automatic():
		var span := a.landing_center.distance_to(b.landing_center)
		var original := float(original_spans[i])
		p.reach_scale = minf(maxf(1.34,span/original),d/maxf(0.01,d-span+original))
	p.bonus = p.exit <= 0.08 and not fish.is_empty()
	var r := tuning.perfect_radius
	var targets := [Vector3(d-r,d+r,SOFTEN)]
	if not fish.is_empty():
		var interval := Vector3(fish.dist-fish.radius,fish.dist+fish.radius,0.095)
		if fish.offset < 0: targets.push_front(interval)
		else: targets.append(interval)
	var extra := 0.0
	for interval: Vector3 in targets:
		var lo := _seconds(p,interval.x)+extra
		var hi := _seconds(p,interval.y)+extra+interval.z
		p.zones.append(Vector3(lo,hi,interval.z))
		extra += interval.z
	return p

func _seconds(p: Dictionary,d: float) -> float:
	var raw := tuning.charge_time_for_distance(d/float(p.reach_scale))*float(p.effort)
	return 0.90*raw

func hold_at(p: Dictionary, d: float) -> float:
	var s := _seconds(p,d)
	for zone: Vector3 in p.zones:
		s += zone.z*clampf((s-zone.x)/maxf(0.001,zone.y-zone.x-zone.z),0.0,1.0)
	return s

func _distance(p: Dictionary,sec: float) -> float:
	var raw := sec
	for zone: Vector3 in p.zones:
		raw -= zone.z*clampf((sec-zone.x)/(zone.y-zone.x),0.0,1.0)
	var d := tuning.distance_for_charge(raw/(0.90*float(p.effort)))*float(p.reach_scale)
	# Even a tap from half a paw away is allowed to stop at the lip.
	if sec<=SHORT:
		return minf(p.exit,0.55+3.75*sec)
	return d

func _contact(b: RooftopGeometry,pt: Vector2) -> String:
	if pt.distance_to(b.landing_center) <= tuning.perfect_radius+0.0001:
		return "perfect"
	var r := b.def.top_rect_local()
	var local := pt-b.center
	var outside := local.distance_to(local.clamp(r.position,r.end))
	if outside <= 0.0001: return "safe"
	return "grip" if outside <= CATCH else "miss"

func _normal(p: Dictionary,sec: float) -> Dictionary:
	return _at_distance(p,_distance(p,sec))

func _at_distance(p: Dictionary,d: float) -> Dictionary:
	var a: RooftopGeometry = p.a
	var b: RooftopGeometry = p.b
	var end: Vector2 = p.origin+p.dir*d
	var kind := "step" if d <= float(p.exit)+0.0001 else _contact(b,end)
	var arc: Vector4
	if kind == "step":
		var up := 0.105+0.048*minf(d,2.4)
		arc = Vector4(up,2*up,Hills.height(a.elevation,up,up),a.elevation)
	elif kind == "miss" and d < p.entry:
		var up := 0.18+0.02*minf(d,5)
		arc = Vector4(up,2*up,Hills.height(a.elevation,up,up),a.elevation)
	else:
		arc = Hills.solve(a,b,p.origin,d)
		if kind == "grip" and absf(arc.w-b.elevation)>0.001:
			var fly := Hills.flight(a.elevation,b.elevation,d)
			arc = Vector4(fly.x,fly.y,fly.z,b.elevation)
	if kind=="safe" and not p.fish.is_empty() and end.distance_to(p.fish.point)<=float(p.fish.radius)+0.0001:
		kind = "fish"
	return {"end":end,"kind":kind,"arc":arc,"d":d}

func _boost(p: Dictionary) -> Dictionary:
	var end := _roof(p.i+2).geometry.landing_center
	var dir: Vector2 = p.origin.direction_to(end)
	var distance: float = p.origin.distance_to(end)
	return {"end":end,"kind":"dash","arc":boost_arc(p.i,p.origin,dir,distance),"d":distance}

func golden_point(at: int, start: Vector2, end: Vector2, t: float) -> Vector2:
	# Bend around a corner to keep the intermediate roof on the flight path.
	# A straight line through a turn can look like a vertical jump in iso.
	var via := _roof(at+1).geometry.landing_center
	var bend := via - start.lerp(end,0.5)
	return start.lerp(end,t) + bend*(2.0*t*(1.0-t))

func _travel(k: float) -> Vector2:
	if automatic() and _span==2:
		return golden_point(index,_flight_from,_landing_ground,k)
	return super._travel(k)

func _frame_arrival(pair: Array) -> void:
	if automatic() and can_dash() and index+_span+2<=_total_jumps():
		pair.append(_roof(index+_span+2).geometry)
	super._frame_arrival(pair)

func preview() -> Dictionary:
	if _charge_plan.is_empty() or finished_at > 0 or state in [State.TEETER,State.FALLING]:
		return {}
	if (primed or automatic()) and can_dash(): return _boost(_charge_plan)
	return _normal(_charge_plan,charge_timer.held if preparing or state==State.CHARGING or buffered else 0.0)

func _launch_jump() -> void:
	if automatic() and ready_to_dash and index+2<=_total_jumps():
		_dash_pending = true
	_shot = _normal(_charge_plan,_hold)
	if variant == LESSON and tutorial < 2:
		if tutorial==0:
			_shot = _normal(_charge_plan,0.07)
		else:
			var s := hold_at(_charge_plan,float(_charge_plan.entry)-0.18)
			_shot = _normal(_charge_plan,s)
	if _dash_pending and ready_to_dash:
		_shot = _boost(_charge_plan)
	_shot.bonus = _charge_plan.bonus and _shot.kind=="perfect"
	# A forced skip must not cut off the fish beside the second centre.
	_shot.magnet = automatic() and _shot.kind=="dash" and fish_targets.has(index+2)
	_flying_outcome = "perfect" if _shot.kind == "dash" else _shot.kind
	_sound_cue = ""
	super._launch_jump()
	var next := index+_span
	_charge_plan = plan(next,_landing_ground) if next < _total_jumps() and _flying_outcome not in ["grip","miss"] else {}

func _flight_solution() -> Vector4:
	if _shot.bonus or _shot.magnet:
		# A perfect leap from the lip sweeps the fish into the centre.
		_flight_fish.point = _shot.end
	_landing_ground = _shot.end
	_flight_dist = _shot.d
	if _flying_outcome == "step":
		_span = 0
		_flight_fish = {}
	return _shot.arc

func _landing_result(next: RooftopGeometry) -> LandingEvaluator.LandingResult:
	var res := super._landing_result(next)
	if _span == 0:
		res.outcome = LandingEvaluator.Outcome.NORMAL
		res.fall_kind = LandingEvaluator.FallKind.NONE
		res.resolved_ground = _landing_ground
		return res
	if _flying_outcome in ["fish","safe","perfect"]:
		res.outcome = LandingEvaluator.Outcome.PERFECT if _flying_outcome=="perfect" else LandingEvaluator.Outcome.NORMAL
		res.resolved_ground = _landing_ground
		res.fall_kind = LandingEvaluator.FallKind.NONE
	elif _flying_outcome == "grip":
		var r := next.def.top_rect_local()
		res.resolved_ground = next.center+(_landing_ground-next.center).clamp(r.position,r.end)
		res.outcome = LandingEvaluator.Outcome.TEETER
		res.fall_kind = LandingEvaluator.FallKind.EDGE
	return res

func _land_success(result: LandingEvaluator.LandingResult) -> void:
	if _span != 0:
		if variant==LESSON and tutorial==2 and _span==2: tutorial=3
		elif variant==LESSON and tutorial==3 and result.is_perfect(): tutorial=4
		super._land_success(result)
		if ready_to_dash and state!=State.AIRBORNE:
			_update_visibility(0.0)
		return
	# Reposition only. No new roof, score, fish, perfect, or used rescue.
	_span = 1
	steps += 1
	if variant==LESSON and tutorial==0: tutorial=1
	last_landing = "STEP"
	current_ground = _landing_ground
	_set_cat_ground(current_ground,0.0)
	cat.set_state(Cat.State.LANDING)
	state = State.LANDING
	state_time = 0
	_impact_strength = 0.48
	_impact_left = 0.115
	Audio.play_sfx("landing",0.03,-6.0,1.2)
	fx.dust(cat.position,0.42)
	camera.set_target(_camera_roofs())
	_continue_after_landing()

func _process(delta: float) -> void:
	super._process(delta)
	if _active and full_guide() and (preparing or state==State.CHARGING) and not primed:
		var cue: String = preview().get("kind","")
		if cue != _sound_cue and cue in ["perfect","fish"]:
			Audio.play_sfx("ui_click",0.017,-3.5,1.48 if cue=="perfect" else 0.98)
			Audio.haptic("charge_full")
		_sound_cue = cue

func _update_visibility(k: float) -> void:
	super._update_visibility(k)
	if not automatic(): return
	# Recede inactive roofs into blue dusk. A full-strength roof always
	# belongs to the current jump, or to the double leap that follows it.
	var to := index+_span
	var fade := smoothstep(0.15,0.90,k)
	var initial_end := index+(2 if ready_to_dash or _span==2 else 1)
	var final_end := to+(2 if can_dash() else 1)
	for i in rooftops.size():
		var strength := lerpf(1.0 if i>=index and i<=initial_end else 0.0,1.0 if i>=to and i<=final_end else 0.0,fade)
		var col := Color("a7a5bf").lerp(Color.WHITE,strength)
		col.a = rooftops[i].modulate.a
		rooftops[i].modulate = col

func _source_view() -> PackedByteArray:
	var mask := super._source_view()
	if not (ready_to_dash or _span==2) or index+2>=_views.size():
		return mask
	var visible_pair := mask.duplicate()
	for i in range(index+3,mask.size()):
		if _views[index+1][i]==0:
			visible_pair[i]=0
	if automatic() or primed or _span==2:
		visible_pair[index+2]=1
	return visible_pair

func _camera_roofs() -> Array:
	var pair := super._camera_roofs()
	if ready_to_dash and index+2<=_total_jumps():
		pair.append(_roof(index+2).geometry)
	return pair
