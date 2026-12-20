extends Node
const Trial := preload("res://mahala.gd")
var game := Trial.new()
var rate := 60
var errors := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ",what, " rate ",rate," mode ",game.variant," state ",game.state, " jump ",game.index," launched ",game.launches)

func step(frames: int = 1) -> void:
	for i in frames:
		if game.process_mode != PROCESS_MODE_DISABLED:
			game._process(1.0 / rate)

func touch(pressed: bool, idx: int = 0, cancel: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = Vector2(242,685)
	ev.pressed = pressed
	ev.index = idx
	ev.canceled = cancel
	game.input._unhandled_input(ev)

func hold(sec: float) -> void:
	touch(true)
	step(roundi(sec*rate))
	touch(false)

func land() -> void:
	for i in rate:
		if game.state != Game.State.AIRBORNE:
			return
		step()

func start(n: int, v: int) -> void:
	game.begin(n,v)
	game.set_process(false)

const Hills := preload("res://visine.gd")
var routes := 0
var samples := 0
var special := 0
var max_air := 0.0
var high := 0.0
var low := 9.0
var early_release := 0

func geometry(n: int) -> void:
	start(n,4)
	var route := game.route_manager
	check(route.validate(load(Game.TUNING_PATH)).is_empty(),"geometry level %d" % n)
	var t := game.tuning
	for i in route.jump_count():
		var a := route.roofs[i]
		var b := route.roofs[i+1]
		var dh := b.elevation-a.elevation
		var mult := Hills.effort(dh)
		var relief := 0.14 if game.journey_level.intro_relief and i in [1,2] else 0.0
		var r := a.landing_rect.grow(-t.edge_safe+relief)
		for pt: Vector2 in [r.get_center(),r.position,r.end,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y)]:
			samples += 1
			var path := b.landing_center-pt
			var seconds := t.charge_time_for_distance(path.length()) * mult
			low = minf(low,seconds)
			high = maxf(high,seconds)
			check(seconds <= t.max_charge_time and seconds > Trial.ACCIDENTAL_TAP, "full range %d / %d" % [n,i+1])
			var distance := t.distance_for_charge(seconds/mult)
			var dest := pt + path.normalized()*distance
			check(LandingEvaluator.evaluate(dest,b,t,path.normalized()).is_perfect(),"reachable")
			var sol := Hills.solve(a,b,pt,distance)
			check(is_equal_approx(Hills.height(a.elevation,sol.x,sol.x),sol.z),"apex")
			check(absf(Hills.height(a.elevation,sol.x,sol.y)-b.elevation)<0.0001,"touchdown")
			check(sol.x>0 and sol.x < sol.y and sol.z>maxf(a.elevation,b.elevation),"clearance")
			var unit := path.normalized()
			var radius := game.line_radius(i,pt)
			for delta_d: float in [-radius+0.005,0.0,radius-0.005]:
				var length := distance+delta_d
				var flight := Hills.solve(a,b,pt,length)
				var leave := Hills.boundary(a,pt,unit)/length
				var enter := (distance-Hills.boundary(b,b.landing_center,-unit))/length
				check(Hills.height(a.elevation,flight.x,leave*flight.y)>=a.elevation-0.0001,"launch clears edge")
				check(Hills.height(a.elevation,flight.x,enter*flight.y)>=b.elevation-0.0001,"landing clears edge")
				check(absf(Hills.height(a.elevation,flight.x,flight.y)-b.elevation)<0.0001,"landing height")
				max_air = maxf(max_air,flight.y)
			var fish := game.target_for(i,pt)
			if not fish.is_empty():
				special += 1
				for off: float in [-fish.radius,0.0,fish.radius]:
					var sec := t.charge_time_for_distance(fish.dist+off)*mult
					var end := pt + path.normalized()*t.distance_for_charge(sec/mult)
					check(sec<=t.max_charge_time and sec>Trial.ACCIDENTAL_TAP,"pickup range %d / %d" % [n,i+1])
					check(LandingEvaluator.evaluate(end,b,t,path.normalized(),0.14 if game.journey_level.intro_relief and i < 2 else 0.0).is_success(),"pickup safe %d / %d" % [n,i+1])

func run_path(n: int,mode: int,mask: int) -> void:
	start(n,mode)
	var seek := 0
	var count := 0
	var times := []
	var original_player := game.next_coat
	for i in game._total_jumps():
		if i>0:
			step(roundi(0.145*rate))
		var g := game.guide()
		if g.is_empty():
			check(false,"no target on %d / %d" % [n,i+1])
			return
		var fish: Dictionary = g.get("fish",{})
		var aim: float = g.bounds[2]
		if not fish.is_empty():
			if mask & (1<<seek):
				aim = fish.range[1]
				count += 1
			seek += 1
		hold(game.tuning.max_charge_time*aim)
		if game.buffered:
			early_release += 1
			for j in rate:
				if game.launches==i+1: break
				step()
		if game.launches != i+1 or game.state!=Game.State.AIRBORNE:
			check(false,"launch %d / %d mode %d" % [n,i+1,mode])
			return
		times.append([snappedf(game.last_launch_hold,0.001),snappedf(game._flight_time,0.001)])
		for frame in roundi(game._flight_time*rate*0.07):
			step()
			var screen := game.camera.world_to_view(game.cat.position)
			check(screen.x>23 and screen.x<game.camera.view_size.x-23 and screen.y>185 and screen.y<game.camera.view_size.y-280,"in frame")
	land()
	check(game.index == game._total_jumps(),"complete %d" % n)
	if mode==4:
		check(game.pack >= count,"got all aimed fish %d %d of %d" % [n,game.pack,count])
		check(seek==4,"4 fish")
		check(game._solved == (game.pack >= 3),"delivered only with meal")
		check(game.next_coat==(game.kitten_coat() if game._solved else original_player),"coat")
	if mask==0:
		check(game.score.perfects==game.index,"all perfect")
	check(game.chained==game.index-1,"chain")
	if rate==60 and n==6 and mask in [0,15]:
		print("L6 ",mode," mask ",mask," time ",snappedf(game.finished_at,0.01)," sequence ",times," fish ",game.pack)
	step(rate*3)
	check(not game.is_running(),"end")
	routes += 1

func _ready() -> void:
	ChargeTimer.use_wall_clock = false
	add_child(game)
	game.set_process(false)
	for n in range(1,7):
		geometry(n)
		await get_tree().process_frame
	for fps in [30,60,120]:
		rate = fps
		for n in range(1,7):
			run_path(n,2,0)
			run_path(n,3,0)
			for mask in [0,3,7,14,15]:
				run_path(n,4,mask)
			await get_tree().process_frame
	start(6,4)
	hold(0.06)
	hold(0.28)
	land()
	check(game.launches==1 and game.pack==0 and not game.buffered,"fall clears buffer and never grants fish")
	game.begin(6,4)
	check(game.pack==0 and game.trophies.size()==6,"new run resets items but keeps gifts")
	game.stop_run()
	print("Longest arc ",max_air)
	print("HUNT ",checks," checks, ",errors," failed | ",samples," starts | ",special," fish | ",routes," routes | ",early_release," prepared early | range ",low," .. ",high)
	await preload("res://probe_tests/exit.gd").quit(self,errors)
