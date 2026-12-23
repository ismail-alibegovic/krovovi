extends Node
var faults := 0
var legs := 0
var max_hold := 0.0
var min_range := INF
var clearance := INF
var worst := ""
var min_window := INF
var g = preload("res://pulse.tscn").instantiate()

func check(ok: bool, why: String) -> void:
	if not ok:
		if faults < 8:
			printerr(why)
		faults += 1

func inspect_leg(r: PulseRoute, a: RooftopGeometry, b: RooftopGeometry) -> void:
	legs += 1
	var rect := a.landing_rect
	var effort := r.effort(a,b)
	var closest := b.center.clamp(rect.position,rect.end)
	min_range = minf(min_range, closest.distance_to(b.center)*effort)
	var worst_hold := 0.0
	for p in [rect.position,rect.end,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y)]:
		worst_hold = maxf(worst_hold, r.hold_for(a,b,p))
	max_hold = maxf(max_hold, worst_hold)
	check(worst_hold <= r.tuning.max_charge_time, "unreachable %d" % b.step_index)
	check(min_range >= r.tuning.min_distance,"minimum charge too high")
	# Conservative lower bound from the inscribed safe circle at either end.
	var radius := (b.def.width*0.5-r.tuning.edge_safe)*effort
	for d in [closest.distance_to(b.center)*effort,r.tuning.distance_for_charge(worst_hold)]:
		var w := r.tuning.time_window_for_radius(d,radius)
		min_window = minf(min_window,w.y-w.x)
	check(not a.landing_rect.intersects(b.landing_rect),"overlapping roofs")

func coverage(a: RooftopGeometry,b: RooftopGeometry) -> void:
	if a.step_index >= b.step_index:
		return
	var d := Iso.project(a.center,a.elevation)-Iso.project(b.center,b.elevation)
	var span := (a.def.width+b.def.width)*Iso.UNIT
	if absf(d.x) > span:
		return
	var gap := d.y+(absf(d.x)-span)*Iso.SLOPE*0.5
	if gap < clearance:
		clearance = gap
		worst = "%d -> %d" % [a.step_index,b.step_index]

func route_test() -> void:
	for i in 50:
		var r := PulseRoute.new(i+913)
		for n in 16:
			r.extend()
		for b in r.roofs.values()+r.cuts.values():
			if b.step_index < r.tail:
				for next in r.choices(b.step_index):
					inspect_leg(r,b,next)
			for k in range(maxi(0,b.step_index-10),b.step_index):
				coverage(r.roofs[k],b)
				if r.cuts.has(k):
					coverage(r.cuts[k],b)
	check(clearance >= 0, "masked %s gap=%.2f" % [worst,clearance])
	print("ROUTE legs=%d max_hold=%.4f min_effort=%.4f min_window=%.4f min_clearance=%.3f %s" % [legs,max_hold,min_range,min_window,clearance,worst])

func finger(down: bool, canceled := false, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = Vector2(get_window().size) * Vector2(0.25,0.78)
	e.pressed = down
	e.canceled = canceled
	e.index = index
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _ready() -> void:
	add_child(g)
	call_deferred("run")

func run() -> void:
	route_test()
	var clock := ChargeTimer.ManualClock.new()
	g.timer.clock = clock.now
	g.set_process(false)
	for fps: int in [30,60,120]:
		var dt := 1.0/fps
		clock.usec = 1000000
		g.restart(42)
		finger(true)
		finger(true,false,1)
		finger(false,false,1)
		check(g.charging,"lost pointer")
		finger(false,true)
		check(not g.charging and not g.airborne,"canceled touch")
		finger(true)
		for j in roundi(0.1*fps):
			g._process(dt)
			clock.advance(dt)
		clock.advance(0.20)
		finger(false)
		check(absf(g.last_hold-0.30)<0.00005 and g.airborne,"stalled release")
		g._process(dt)
		check(g.cat.position != Iso.project(g.feet),"no visible movement")
		finger(true)
		g._process(dt)
		finger(false,true)
		check(not g.queued and not g.charging,"canceled flight buffer")
		finger(true)
		for j in roundi(0.1*fps):
			g._process(dt)
			clock.advance(dt)
		finger(false)
		check(g.queued,"lost queue")
		for j in fps:
			g._process(dt)
			if g.jumps == 1:
				break
		check(g.airborne and not g.queued and g.elapsed == 0, "landing was locked")
		finger(true)
		for j in fps:
			clock.advance(dt)
			g._process(dt)
			if g.jumps == 2:
				break
		check(g.charging and g.jumps == 2 and g.timer.held > 0.28, "lost hold")
		g.toggle_pause()
		var t: float = g.wave.clock
		g._process(0.3)
		check(g.wave.clock == t and not g.charging,"pause")
		g.toggle_pause()
		g._process(0.30)
		check(absf(g.wave.clock-t-0.05)<0.0001,"stall consumed warning")
		var focus: Vector2 = g.world.position
		var next: Vector2 = g.buildings[g.destination()].position
		var warning_at := -1.0
		for j in 4*fps:
			g._process(dt)
			if g.last_warning > 0 and warning_at < 0:
				warning_at = g.wave.clock
			if not g.failure.is_empty():
				break
		check(g.failure=="Roof collapsed" and g.world.position==focus and g.buildings[g.destination()].position==next,"collapse moved camera or neighbor")
		var warning: float = g.wave.clock-warning_at
		check(warning_at>0 and warning>=g.course.margin(g.here,g.feet)-dt,"insufficient warning")
		finger(true)
		finger(false)
		check(g.jumps == 0 and not g.wave.active and g.failure.is_empty(),"restart")
		print("INPUT fps=%d warning=%.4f faults=%d" % [fps,warning,faults])
	Audio.silence()
	await get_tree().process_frame
	OS.delay_msec(200)
	get_tree().quit(1 if faults else 0)
