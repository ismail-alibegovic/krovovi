extends "res://ritam.gd"
## C recreates the first playtest. D and E share the same ballistic solver.
## E adds physical targets on the approach line and a kitten at the destination.
signal caught(total: int, at: Vector2)
signal delivered(coat: String)
const HUNT := 4
const LITTER := ["white", "tabby", "calico", "siamese", "black", "orange"]
const NAMES := ["Pahulja", "Milo", "Luna", "Sultan", "Ponoć", "Mrvica"]
const SPOTS := [
	{1:-1, 2:1, 4:-1, 5:1},
	{2:-1, 4:1, 5:-1, 7:1},
	{2:1, 5:-1, 6:1, 9:-1},
	{2:-1, 4:1, 7:-1, 10:1},
	{1:-1, 3:1, 5:-1, 8:1},
	{1:-1, 3:1, 5:-1, 7:1},
]
var _span := 1
# The ballistic solver and guide stay in their original time coordinates.
# Only map elapsed flight time onto the solved trajectory. The input timer,
# rescue window and charge handoff continue to use real seconds.
var flight_ratio := 1.0
var air_seconds := 0.0
var pack := 0
var fish_targets := {}
var trophies := {}
var next_coat := "black"
var kitten: Cat
var kitten_pos := Vector2.ZERO
var peak_time := 0.0
var peak_height := 0.0
var _cam_from := Vector2.ZERO
var _cam_zoom := 1.0
var _cam_goal := Vector2.ZERO
var _cam_goal_zoom := 1.0
var _flight_fish := {}
var _impact_left := 0.0
var _impact_strength := 0.0
var _home := Vector2.ZERO
var _greeting := -1.0
var _solved := false
var _last_jump := false
var _views: Array[PackedByteArray] = []
var _street_frame := -1

func begin(n: int, mode: int) -> void:
	if is_instance_valid(kitten):
		kitten.visible = false
		kitten.queue_free()
	kitten = null
	_greeting = -1.0
	_solved = false
	_span = 1
	pack = 0
	_impact_left = 0.0
	cat.scale = Vector2.ONE
	_flight_fish = {}
	fish_targets = SPOTS[n-1] if mode >= HUNT else {}
	var base := load(TUNING_PATH) as JumpTuning
	tuning = Hills.tuning_for(base) if mode >= 3 else base
	super.begin(n, mode)
	if mode < 3:
		return
	shadow.z_index = 990
	_build_views()
	_update_visibility(0.0)
	if mode >= HUNT:
		cat.set_costume(next_coat, _run_scarf)
		journey_destination.visible = false
		kitten = CAT_SCENE.instantiate() as Cat
		world.add_child(kitten)
		kitten.set_costume(kitten_coat(), _run_scarf)
		kitten.scale = Vector2.ONE * 0.74
		kitten.z_index = 991
		kitten.facing = -1
		kitten.set_state(Cat.State.IDLE)
		var end := rooftops.back() as Rooftop
		var r := end.geometry.landing_rect
		kitten_pos = Iso.project(r.position + r.size*Vector2(0.81,0.18),end.geometry.elevation)
		kitten.position = kitten_pos
		kitten.visible = false

func kitten_coat() -> String:
	return LITTER[journey_level.number-1]

func kitten_name() -> String:
	return NAMES[journey_level.number-1]

func jump_dh(i: int) -> float:
	return _roof(i + 1).geometry.elevation - _roof(i).geometry.elevation

func _next_roof() -> RooftopGeometry:
	var roof := _roof(index + _span)
	return roof.geometry if roof != null else null

func _flight_solution() -> Vector4:
	return Hills.solve(_roof(index).geometry,_next_roof(),_flight_from,_flight_dist)

func _launch_jump() -> void:
	if variant < 3:
		super._launch_jump()
		return
	air_seconds = 0.0
	var real_hold := _hold
	_flight_fish = target_for(index+_span-1,current_ground)
	_hold = real_hold / Hills.effort(jump_dh(index))
	_impact_left = 0.0
	cat.scale = Vector2.ONE
	super._launch_jump()
	_hold = real_hold
	last_launch_hold = real_hold
	last_launch_ratio = tuning.charge_ratio(real_hold)
	var solution := _flight_solution()
	_flight_to_elevation = solution.w
	peak_time = solution.x
	_flight_time = solution.y
	peak_height = solution.z
	_flight_apex = peak_height - _flight_from_elevation
	_cam_from = camera.focus
	_cam_zoom = camera.zoom
	_last_jump = index + _span >= _total_jumps()
	var pair := [_next_roof()]
	if not _last_jump:
		pair.append(_roof(index+_span+1).geometry)
	camera.set_target(pair)
	_cam_goal = camera._target_focus
	_cam_goal_zoom = camera._target_zoom

func _update_airborne(delta: float) -> void:
	if variant < 3:
		super._update_airborne(delta)
		return
	if preparing:
		charge_timer.tick(delta)
	air_seconds += delta
	if flight_ratio==1.0:
		_flight_t = minf(_flight_t+delta,_flight_time)
	else:
		# Ease into a slightly quicker descent, preserving roof clearance
		# even on a double jump. Position and pitch share the same clock.
		var u := minf(1.0,air_seconds/(_flight_time*flight_ratio))
		_flight_t = _flight_time*(u-0.06*u*(1.0-u))
	var k := _flight_t / _flight_time
	var p := _flight_from + _flight_dir * (_flight_dist*k)
	var z := Hills.height(_flight_from_elevation,peak_time,_flight_t)
	cat.position = Iso.project(p, z)
	var vz := Hills.G*(peak_time - _flight_t)
	# Poses change at the real crest, which is later when jumping uphill.
	cat.flight_progress = 0.5*_flight_t / peak_time if _flight_t <= peak_time else 0.5 + 0.5*(_flight_t-peak_time)/(_flight_time-peak_time)
	var angle := atan2(vz, _flight_dist / _flight_time)
	if flight_ratio<1.0:
		var pitch := clampf(-0.24*angle,-0.25,0.20)
		cat.rotation = pitch*cat.facing*smoothstep(0.0,0.13,k)*(1.0-smoothstep(0.75,1.0,k))
	else:
		cat.rotation = -0.285 * angle * cat.facing * smoothstep(0.0,0.13,k) * (1.0-smoothstep(0.84,1.0,k))
	if cat.state == Cat.State.TAKEOFF and _flight_t > 0.075:
		cat.set_state(Cat.State.AIRBORNE)
	# A shadow is only visible where there is a roof below the paws.
	var floor_z := _flight_from_elevation
	var visible_floor := _roof(index).geometry.def.top_rect_local().has_point(p-_roof(index).geometry.center)
	if _next_roof().def.top_rect_local().has_point(p-_next_roof().center):
		floor_z = _flight_to_elevation
		visible_floor = true
	var clearance := maxf(0.0, z-floor_z)
	shadow.position = Iso.project(p,floor_z)
	shadow.amount = clampf(1.0-clearance*0.32,0.0,1.0) if visible_floor and z >= floor_z - 0.01 else 0.0
	shadow.foot_scale = clampf(1.0 - clearance*0.13,0.48,1.0)
	var blend := smoothstep(0.12,1.0,k)
	camera.focus = _cam_from.lerp(_cam_goal,blend)
	camera.zoom = lerpf(_cam_zoom,_cam_goal_zoom,blend)
	var cp := camera.world_to_view(cat.position)
	var safe := Vector2(clampf(cp.x,65.0,camera.view_size.x-65.0),clampf(cp.y,245.0,camera.view_size.y-304.0))
	camera.focus += (cp-safe)/camera.zoom
	_update_visibility(k)
	if k >= 1.0:
		_impact_strength = clampf(absf(vz)/25.0,0.48,1.0)
		_resolve_landing()

func _build_views() -> void:
	_views.clear()
	_street_frame = -1
	# Work in the projected roof planes. A wall can cover the next target
	# even when the two buildings occupy disjoint plots.
	var walls: Array[PackedVector2Array] = []
	var targets: Array[PackedVector2Array] = []
	for roof in rooftops:
		var g := roof.geometry
		var top := g.def.top_rect_local()
		var footprint := PackedVector2Array()
		for pt in [top.position,top.end,Vector2(top.position.x,top.end.y),Vector2(top.end.x,top.position.y)]:
			footprint.append(Iso.project(g.center+pt,g.elevation))
			footprint.append(Iso.project(g.center+pt,SARAJEVO_GRADE))
		footprint.append(Iso.project(g.center,g.elevation+1.0))
		walls.append(Geometry2D.convex_hull(footprint))
		var landing := PackedVector2Array()
		var area := g.landing_rect.grow(-0.18)
		for pt in [area.position,area.end,Vector2(area.position.x,area.end.y),Vector2(area.end.x,area.position.y)]:
			landing.append(Iso.project(pt,g.elevation))
			landing.append(Iso.project(pt,g.elevation+0.54))
		targets.append(Geometry2D.convex_hull(landing))
	for at in rooftops.size():
		var view := PackedByteArray()
		for i in rooftops.size():
			var keep := true
			if i > at + 1:
				for j in [at,at+1]:
					if not Geometry2D.intersect_polygons(walls[i],targets[j]).is_empty():
						keep = false
						break
			view.append(1 if keep else 0)
		_views.append(view)

func _update_visibility(k: float) -> void:
	var a := _views[index]
	var b := _views[mini(index+_span,_views.size()-1)]
	var blend := smoothstep(0.40,0.94,k)
	for i in rooftops.size():
		var roof := rooftops[i]
		var alpha := lerpf(a[i],b[i],blend)
		roof.visible = alpha > 0.0
		roof.modulate.a = alpha
	var phase := mini(index + (_span if blend >= 0.5 else 0), _views.size()-1)
	if is_instance_valid(_city_ground) and phase != _street_frame:
		var changed := _street_frame < 0 or _views[phase] != _views[_street_frame]
		_street_frame = phase
		if changed:
			var plots: Array[RooftopGeometry] = []
			for i in rooftops.size():
				if _views[phase][i] == 1:
					plots.append(rooftops[i].geometry)
			_city_ground.configure(plots)
	if is_instance_valid(kitten):
		kitten.visible = rooftops.back().visible and index+_span>=_total_jumps()-1
		kitten.modulate.a = rooftops.back().modulate.a
	elif is_instance_valid(journey_destination):
		journey_destination.visible = rooftops.back().visible
		journey_destination.modulate.a = rooftops.back().modulate.a

func _land_success(result: LandingEvaluator.LandingResult) -> void:
	var hit := not _flight_fish.is_empty() and result.resolved_ground.distance_to(_flight_fish.point) <= float(_flight_fish.radius)+0.0001
	var point := Iso.project(result.resolved_ground,_flight_to_elevation)
	var landed_index := index + 1
	if hit:
		pack += 1
		Audio.play_sfx("ui_confirm",0.0,-3.0,0.85+0.14*pack)
		fx.perfect(point)
		caught.emit(pack,point)
	_flight_fish = {}
	super._land_success(result)
	if variant < 3:
		return
	if state != State.AIRBORNE:
		_impact_left = 0.145
	if landed_index == _total_jumps() and variant >= HUNT:
		_home = point
		if pack >= 3:
			_solved = true
			_unlock_kitten()
			_greeting = 0.0
			kitten.facing = signf(_home.x - kitten_pos.x) if absf(_home.x-kitten_pos.x)>0.01 else -1.0
			kitten.set_state(Cat.State.TAKEOFF)
			Audio.play_sfx("perfect_combo",0.0,-2.0,1.23)
			delivered.emit(next_coat)

func _unlock_kitten() -> void:
	next_coat = kitten_coat()
	trophies[journey_level.number] = maxi(pack, int(trophies.get(journey_level.number,0)))

func _process(delta: float) -> void:
	super._process(delta)
	if variant < 3:
		return
	if _impact_left > 0:
		_impact_left = maxf(_impact_left-delta,0.0)
		var wave := sin(PI*_impact_left/0.145)*_impact_strength
		if flight_ratio<1.0:
			# Contact is already drawn in the painted landing pose. Avoid
			# compressing it twice and release smoothly into the next hold.
			var t := 1.0-_impact_left/0.145
			wave = _impact_strength*smoothstep(0.0,0.29,t)*(1.0-smoothstep(0.29,1.0,t))
			cat.impact = 0.0
			cat.scale = Vector2(1.0+0.035*wave,1.0-0.066*wave)
		else:
			cat.scale = Vector2(1.0+0.045*wave,1.0-0.09*wave)
	if _greeting >= 0.0 and is_instance_valid(kitten):
		_greeting += delta
		var k := minf(_greeting/0.52,1.0)
		var dir := 1.0 if _home.x < kitten_pos.x else -1.0
		var to := _home + Vector2(dir*70.0,-3.0)
		kitten.position = kitten_pos.lerp(to,k) + Vector2(0,-210.0*k*(1.0-k))
		kitten.flight_progress = k
		if k > 0.15 and k < 1:
			kitten.set_state(Cat.State.AIRBORNE)
		elif k == 1:
			kitten.set_state(Cat.State.CELEBRATE)
			cat.facing = dir

## Safe interval along the actual incoming line, including early edge relief.
func line_radius(i: int, origin: Vector2) -> float:
	var roof := _roof(i+1).geometry
	var unit := origin.direction_to(roof.landing_center).abs()
	var margin := tuning.edge_safe - (EARLY_EDGE_RELIEF if journey_level.intro_relief and i<2 else 0.0)
	var half := roof.landing_rect.size*0.5 - Vector2.ONE*margin
	return minf(half.x/maxf(unit.x,0.0001),half.y/maxf(unit.y,0.0001))

func target_for(i: int, origin: Vector2) -> Dictionary:
	if not fish_targets.has(i+1) or i >= _total_jumps():
		return {}
	var roof := _roof(i+1).geometry
	var d := origin.distance_to(roof.landing_center)
	var dir := origin.direction_to(roof.landing_center)
	var reach := line_radius(i,origin)
	var radius := minf(0.55,(reach-0.72)*0.5)
	var offset := minf(reach-radius-0.035, 1.27)
	var side: int = fish_targets[i+1]
	var factor := Hills.effort(jump_dh(i))
	var max_d := tuning.distance_for_charge(tuning.max_charge_time/factor)
	# Keep the entire treat reachable even after a very off-centre landing.
	if side > 0 and d+offset+radius > max_d:
		side = -1
	if side < 0 and d-offset-radius < 1.36:
		side = 1
	offset *= side
	return {"point":roof.landing_center+dir*offset, "radius":radius, "offset":offset, "dist":d+offset}

func guide() -> Dictionary:
	if variant < 3:
		return super.guide()
	var flying := state == State.AIRBORNE
	var i := index + (_span if flying else 0)
	if i >= _total_jumps() or state in [State.TEETER, State.FALLING, State.CELEBRATING]:
		return {}
	var origin := _landing_ground if flying else current_ground
	var d := origin.distance_to(_roof(i+1).geometry.landing_center)
	var radius := line_radius(i,origin)
	var dh := jump_dh(i)
	var factor := Hills.effort(dh)
	var bounds := PackedFloat32Array()
	for edge: float in [-radius,-tuning.perfect_radius,0.0,tuning.perfect_radius,radius]:
		bounds.append(tuning.charge_ratio(tuning.charge_time_for_distance(d+edge) * factor))
	var extra := target_for(i,origin)
	if not extra.is_empty():
		extra.range = PackedFloat32Array()
		for edge: float in [-extra.radius,0.0,extra.radius]:
			extra.range.append(tuning.charge_ratio(tuning.charge_time_for_distance(extra.dist+edge)*factor))
	var amount := tuning.charge_ratio(charge_timer.held) if preparing or buffered or state == State.CHARGING else 0.0
	return {"bounds":bounds,"amount":amount,"cost":dh,"jump":i+1,"fish":extra}
