extends Node2D
## Isolated Endless scene. Logical geometry never follows a shaking facade.
const HUD = preload("res://hud.gd")
var valley := SubViewport.new()
var landscape := Sprite2D.new()
var city := Backdrop.new()
var street := Node2D.new()
var world := Node2D.new()
var facades := Node.new()
var cat := Cat.new()
var shadow := CatShadow.new()
var fx := FeedbackFx.new()
var control := InputController.new()
var timer := ChargeTimer.new()
var pressed_us: int
var hud := HUD.new()
var course: PulseRoute
var wave: PulseWave
var buildings: Dictionary[RooftopGeometry, Rooftop] = {}
var cracks: Dictionary[RooftopGeometry, RoofInstability] = {}
var deadlines := {}
var view: Vector2
var here: RooftopGeometry
var target: RooftopGeometry
var feet: Vector2
var streak := 0
var jumps := 0
var record := 0
var since_contact := 0.0
var airborne := false
var charging := false
var queued := false
var take_cut := false
var paused := false
var failure := ""
var fall_start: Vector2
var flight_time := 0.0
var elapsed := 0.0
var direction: Vector2
var distance := 0.0
var apex := 0.0
var last_hold := 0.0
var last_warning := 0
var message := ""

func _ready() -> void:
	# The distant valley never participates in collisions or collapse.
	valley.disable_3d = true
	add_child(valley)
	valley.add_child(city)
	city.set_process(false)
	landscape.centered = false
	landscape.texture = valley.get_texture()
	add_child(landscape)
	add_child(facades)
	city.set_sky_fade(true)
	city.add_child(preload("res://scripts/gameplay/sarajevo_horizon.gd").new())
	add_child(world)
	valley.add_child(street)
	var paving := ShaderMaterial.new()
	paving.shader = preload("res://scripts/gameplay/street_floor.gdshader")
	paving.set_shader_parameter("horizon_solid", 0.335)
	paving.set_shader_parameter("stone_dark", Color("322d40"))
	paving.set_shader_parameter("stone_light", Color("534659"))
	paving.set_shader_parameter("worn", Color("695762"))
	paving.set_shader_parameter("joint", Color("332e42"))
	paving.set_shader_parameter("haze", Color("766072"))
	paving.set_shader_parameter("near_shade", 0.48)
	street.material = paving
	street.draw.connect(draw_street)
	world.add_child(shadow)
	world.add_child(cat)
	cat.z_index = 1000
	cat.scale = Vector2.ONE * 1.24
	cat.set_costume("black", "dusk")
	world.add_child(fx)
	fx.z_index = 1100
	add_child(hud)
	hud.game = self
	hud.z_index = 2000
	add_child(control)
	control.pressed.connect(press)
	control.released.connect(release)
	control.cancelled.connect(cancel)
	control.branch_toggle_requested.connect(toggle_lane)
	get_viewport().size_changed.connect(resize)
	Input.use_accumulated_input = false
	restart()

func restart(seed_value: int = -1) -> void:
	cancel()
	Audio.stop_gameplay_loops()
	for b in buildings.values():
		b.hide()
		b.queue_free()
	buildings.clear()
	cracks.clear()
	deadlines.clear()
	fx.clear()
	wave = PulseWave.new()
	course = PulseRoute.new(randi() if seed_value < 0 else seed_value)
	course.extend()
	timer.max_time = course.tuning.max_charge_time
	here = course.roofs[0]
	feet = here.landing_center
	take_cut = false
	airborne = false
	jumps = 0
	streak = 0
	failure = ""
	message = ""
	since_contact = 0
	last_warning = 0
	cat.rotation = 0
	cat.modulate = Color.WHITE
	cat.set_state(Cat.State.IDLE)
	cat.set_charge(0)
	shadow.amount = 1
	shadow.foot_scale = 1
	stream()
	ground_cat()
	aim()
	resize()

func resize() -> void:
	view = get_viewport_rect().size
	var size := Vector2i(view.ceil())
	if valley.size != size:
		valley.size = size
		valley.render_target_update_mode = SubViewport.UPDATE_ONCE
		street.queue_redraw()
	if here != null:
		camera(elapsed / flight_time if airborne else 0.0)

func add_house(g: RooftopGeometry) -> void:
	if buildings.has(g):
		return
	var b := PulseTerrace.new()
	world.add_child(b)
	b.setup_picture(g,facades)
	b.set_jump_target(false)
	b.draw.connect(draw_shadow.bind(b))
	var f := RoofInstability.new()
	b.add_child(f)
	f.setup(b, g.step_index)
	buildings[g] = b
	cracks[g] = f

func stream() -> void:
	var i := here.step_index
	if i + 6 > course.tail:
		course.extend()
	for g in buildings.keys():
		if g.step_index < i-9:
			buildings[g].queue_free()
			buildings.erase(g)
			cracks.erase(g)
			deadlines.erase(g)
	for k in course.roofs.keys():
		if k < i-9:
			course.roofs.erase(k)
			course.cuts.erase(k)
	for n in range(i, i+5):
		add_house(course.roofs[n])
		if course.cuts.has(n):
			add_house(course.cuts[n])
	for g in buildings:
		var d := g.step_index - i
		var b := buildings[g]
		b.z_index = 400 - d * 12
		if d > 0 or g == here:
			b.modulate = Color.WHITE if d < 2 else Color(0.70, 0.69, 0.79, clampf(1.78 - d * 0.36, 0.0, 1.0))

func focus(g: RooftopGeometry) -> Vector2:
	var p := Iso.project(g.center, g.elevation)
	var lo := p.x - g.def.width * Iso.UNIT
	var hi := p.x + g.def.width * Iso.UNIT
	for option in course.choices(g.step_index):
		var x := Iso.project(option.center).x
		lo = minf(lo, x - option.def.width * Iso.UNIT)
		hi = maxf(hi, x + option.def.width * Iso.UNIT)
	return Vector2((lo + hi) * 0.5, p.y)

func camera(progress: float) -> void:
	# Pan while in flight. Both endpoint frames contain the entire landing
	# diamond, so the interpolated camera does too. Zoom is constant.
	var center := focus(here)
	if airborne:
		center = center.lerp(focus(target), smoothstep(0.03, 0.93, progress))
	var zoom := minf(view.x / 775.0, view.y / 1230.0)
	world.scale = Vector2.ONE * zoom
	world.position = view * Vector2(0.5, 0.61) - center * zoom


func departure() -> RooftopGeometry:
	return target if airborne else here

func on_fork() -> bool:
	return course.cuts.has(departure().step_index)

func destination() -> RooftopGeometry:
	var i := departure().step_index
	return course.cuts[i] if take_cut and course.cuts.has(i) else course.roofs[i+1]

func aim() -> void:
	var g := destination()
	for b in course.choices(departure().step_index):
		buildings[b].set_jump_target(b == g)
		buildings[b].modulate = Color.WHITE if b == g else Color("dbd4d6")
	if not airborne:
		cat.snap_facing(signf(Iso.project(g.center - feet).x))
		shadow.facing = cat.facing

func toggle_lane() -> void:
	if not paused and failure.is_empty() and on_fork() and not queued:
		take_cut = not take_cut
		aim()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_P, KEY_ESCAPE]:
		toggle_pause()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_LEFT, KEY_RIGHT]:
		if on_fork() and take_cut != (e.keycode == KEY_RIGHT):
			toggle_lane()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if is_node_ready() and not paused and failure.is_empty():
			if wave.active:
				toggle_pause()
			else:
				cancel()
				control.force_release()

func toggle_pause() -> void:
	if not failure.is_empty() or (not wave.active and not charging and not paused):
		return
	cancel()
	control.force_release()
	paused = not paused
	world.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	if paused:
		Audio.stop_gameplay_loops()

func press() -> void:
	Audio.notify_user_gesture()
	if not failure.is_empty():
		restart()
		return
	if paused or (wave.active and control.last_press_pos.is_finite() and control.last_press_pos.distance_to(hud.pause_pos()) < 51.0):
		toggle_pause()
		return
	if queued:
		return
	if on_fork() and control.last_press_pos.is_finite():
		take_cut = control.last_press_pos.x > view.x * 0.5
		aim()
	charging = true
	timer.press()
	pressed_us = timer.clock.call()
	Audio.start_charge()
	if not airborne:
		cat.set_state(Cat.State.CHARGING)

func release() -> void:
	if not charging:
		return
	charging = false
	timer.release()
	# Use the actual handler interval even if a slow web frame surrounded
	# both events. Movie Maker and fixed-step tests use the simulated clock.
	if ChargeTimer.use_wall_clock:
		timer.held = clampf((int(timer.clock.call()) - pressed_us)/1000000.0,0.0,timer.max_time)
	Audio.stop_charge()
	fx.set_charge_ring(false)
	if airborne:
		queued = true
	else:
		launch()

func cancel() -> void:
	charging = false
	queued = false
	Audio.stop_charge()
	fx.set_charge_ring(false)
	if not airborne and failure.is_empty():
		cat.set_charge(0)
		cat.set_state(Cat.State.IDLE)

func launch() -> void:
	queued = false
	last_hold = timer.held
	target = destination()
	take_cut = false
	var t := course.tuning
	direction = feet.direction_to(target.landing_center)
	distance = t.distance_for_charge(last_hold) / PulseRoute.effort(here, target)
	var dz := target.elevation - here.elevation
	apex = t.apex_for_distance(distance) + absf(dz) * 0.34
	flight_time = course.flight(distance, dz)
	elapsed = 0.0
	airborne = true
	cat.set_charge(0)
	cat.flight_progress = 0.0
	cat.set_state(Cat.State.TAKEOFF)
	cat.snap_facing(signf(Iso.project(direction).x))
	shadow.facing = cat.facing
	Audio.play_sfx("takeoff", 0.03, -3, 0.99 + 0.26*t.distance_norm(distance))
	Audio.start_air()
	if not wave.active:
		wave.start()
		deadlines[here] = Vector2(wave.due, 0.76)
	# The downstream target is already readable when preparing a second hold.
	for g in course.choices(target.step_index):
		buildings[g].modulate = Color.WHITE

func fly(dt: float) -> void:
	elapsed = minf(elapsed + dt, flight_time)
	var k := elapsed / flight_time
	var arc := JumpCalculator.arc_point(feet, direction, distance, apex, k)
	var base := lerpf(here.elevation, target.elevation, k)
	cat.position = Iso.project(arc.ground, base + arc.z)
	cat.flight_progress = k
	cat.rotation = -clampf(0.32 * (1.0-2.0*k), -0.30, 0.30) * cat.facing
	if k > 0.17:
		cat.set_state(Cat.State.AIRBORNE)
	shadow.position = Iso.project(arc.ground, base)
	shadow.amount = 1.0 - 0.83 * arc.z / apex
	shadow.foot_scale = 1.0 - 0.29 * arc.z / apex
	fx.trail_step(cat.position, "none", streak, dt)
	camera(k)
	if k >= 1.0:
		land()

func ground_cat() -> void:
	cat.rotation = 0.0
	cat.position = Iso.project(feet, here.elevation)
	shadow.position = cat.position
	shadow.amount = 1.0
	shadow.foot_scale = 1.0

func land() -> void:
	Audio.stop_air()
	var end := JumpCalculator.landing_point(feet, direction, distance)
	var hit := LandingEvaluator.evaluate(end, target, course.tuning, direction)
	if not hit.is_success():
		fail("Too short" if distance < feet.distance_to(target.center) else "Too far")
		return
	var i := here.step_index
	var shortcut := target.step_index == i+2
	var nominal := course.hold_for(here, target, here.center) + course.flight(here.center.distance_to(target.center), target.elevation-here.elevation)
	var last_perfect := hit.is_perfect()
	streak = streak + 1 if last_perfect else 0
	var relief := target.def.width > 4.4
	wave.arrive(target, course.margin(target, end), nominal, streak, shortcut, relief)
	# The abandoned fork shares the same front. It cannot remain as a fake exit.
	if course.cuts.has(i):
		var other := course.roofs[i+1] if shortcut else course.cuts[i]
		deadlines[other] = Vector2(wave.due - 0.22, wave.warning)
		if shortcut:
			deadlines[course.roofs[i+2]] = Vector2(wave.due - 0.10, wave.warning)
	deadlines[target] = Vector2(wave.due, wave.warning)
	last_warning = 0
	buildings[here].modulate = Color("d4b9b6")
	buildings[target].set_jump_target(false)
	here = target
	feet = end
	if here.center.length_squared() > 160000.0:
		rebase()
	jumps += 1
	record = maxi(record, here.step_index)
	airborne = false
	since_contact = 0.0
	ground_cat()
	cat.set_state(Cat.State.LANDING)
	Audio.play_landing(last_perfect)
	message = ""
	if last_perfect:
		fx.perfect(cat.position)
		Audio.play_perfect_streak(streak)
		message = "Perfect" if streak == 1 else "Perfect ×%d" % streak
	else:
		fx.dust(cat.position)
	if relief:
		message = "Breather"
	if shortcut:
		message = "Shortcut!"
	stream()
	aim()
	if queued:
		launch()
	elif charging:
		cat.set_state(Cat.State.CHARGING)
		cat.set_charge(course.tuning.charge_ratio(timer.held))

# Recenter at contact while keeping all positions relative to the same camera.
func rebase() -> void:
	var delta := here.center
	var px := Iso.project(delta)
	var all_roofs := course.roofs.values() + course.cuts.values()
	for g in buildings:
		if not all_roofs.has(g):
			all_roofs.append(g)
	for g: RooftopGeometry in all_roofs:
		g.center -= delta
		g.landing_center -= delta
		g.landing_rect.position -= delta
		if buildings.has(g):
			buildings[g].position -= px
			cracks[g].sync_base_position(Iso.project(g.center, g.elevation))
	feet -= delta
	world.position += px * world.scale
	fx.translate_origin(px)

func update_wave(dt: float) -> void:
	wave.advance(dt)
	for g in deadlines.keys():
		var f := cracks[g]
		var left: float = deadlines[g].x - wave.clock
		var span: float = deadlines[g].y
		if left > span:
			continue
		var underfoot: bool = g == here and not airborne
		if left <= 0.0:
			f.trigger_collapse()
			deadlines.erase(g)
			if underfoot:
				Audio.play_escape_collapse()
				fail("Roof collapsed")
				return
			Audio.play_sfx("landing", 0.05, -8.0, 0.56)
			continue
		if f.phase == RoofInstability.Phase.SAFE:
			f.activate_unstable()
		f.set_urgency(1.0 - 0.62 * left / span)
		if underfoot:
			var stage := 2 if left < 0.44 else 1
			if stage > last_warning:
				last_warning = stage
				Audio.play_escape_crack(stage)

func fail(reason: String) -> void:
	failure = reason
	airborne = false
	cancel()
	control.force_release()
	Audio.stop_gameplay_loops()
	Audio.play_sfx("fall")
	fall_start = cat.position
	cat.set_state(Cat.State.FALLING)
	shadow.amount = 0
	elapsed = 0

func _process(delta: float) -> void:
	hud.queue_redraw()
	if paused:
		return
	var dt := minf(delta, EscapeRules.MAX_TIMER_STEP)
	if not failure.is_empty():
		elapsed += dt
		cat.position = fall_start + Vector2(cat.facing * 40.0 * elapsed, elapsed * elapsed * 1160.0)
		cat.modulate.a = 1.0 - smoothstep(0.15, 0.46, elapsed)
		return
	if charging:
		var ratio := course.tuning.charge_ratio(timer.tick(delta))
		Audio.update_charge(ratio)
		if not airborne:
			cat.set_charge(ratio)
			fx.set_charge_ring(true, cat.position, ratio)
	if wave.active:
		update_wave(dt)
	if airborne:
		fly(dt)
	elif failure.is_empty():
		since_contact += dt
		if since_contact > 0.12 and cat.state == Cat.State.LANDING:
			cat.set_state(Cat.State.IDLE)

func draw_street() -> void:
	street.draw_rect(Rect2(Vector2.ZERO,view), Color.WHITE)

func draw_shadow(b: Rooftop) -> void:
	var ground_y := b.wall_depth() * Iso.Z_SCALE
	var radius := b.def.width * Iso.UNIT
	var pts := PackedVector2Array([Vector2(-radius,0),Vector2(0,radius*0.275),Vector2(radius,0)])
	for d in [18,9,4]:
		var offset := Vector2(0,ground_y + d*0.5)
		var rim := PackedVector2Array()
		for p in pts:
			rim.append(p+Vector2(0,ground_y))
		for j in [2,1,0]:
			rim.append(pts[j]*(1.0+float(d)/radius)+offset)
		b.draw_colored_polygon(rim,Color(0.06,0.05,0.11,0.22))
