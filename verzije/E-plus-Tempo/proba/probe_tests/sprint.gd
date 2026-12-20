extends Node
const Trial := preload("res://zalet.gd")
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
	for i in rate*2:
		if game.state != Game.State.AIRBORNE:
			return
		step()

func start(n: int, v: int) -> void:
	game.begin(n,v)
	game.set_process(false)

func aim(pickup: bool = false) -> void:
	var g := game.guide()
	if g.is_empty():
		check(false,"no guide")
		return
	var fraction: float = g.fish.range[1] if pickup else g.bounds[2]
	hold(g.get("limit",game.tuning.max_charge_time)*fraction)
	land()

func edge(far: bool = false) -> void:
	var d := game._next_center_distance()+(game.line_radius(game.index,game.current_ground)+0.21)*(1.0 if far else -1.0)
	hold(game.tuning.charge_time_for_distance(d)*Trial.Hills.effort(game.jump_dh(game.index)))

func leap() -> void:
	var g := game.guide()
	check(g.has("dash"),"lightning visible")
	if not g.has("dash"): return
	var before := game.index
	var count := game.score.score
	var fish := game.pack
	var extra := int(g.skip_fish)
	var aim_time: float = g.center
	if g.has("dash_fish"):
		aim_time = g.dash_fish[1]*g.limit
		extra += 1
	hold(aim_time)
	check(game.state==Game.State.AIRBORNE and game._span==2 and not game.ready_to_dash,"consumed on launch")
	check(game._flight_time < 1.25 and game._flight_time > 0.6,"dash duration")
	var next := game.guide()
	check(next.is_empty() if before+2==game._total_jumps() else next.jump==before+3,"next guide")
	var mid := game._roof(before+1).geometry
	for j in 2*rate:
		if game.state != Game.State.AIRBORNE: break
		var t := game._flight_t
		var pt := game._flight_from+game._flight_dir*game._flight_dist*t/game._flight_time
		if mid.def.top_rect_local().has_point(pt-mid.center):
			check(Trial.Hills.height(game._flight_from_elevation,game.peak_time,t)>mid.elevation,"tower clearance")
		step()
	check(game.index==before+2 and game._span==1,"two roofs")
	check(game.score.score-count in [1,2,5],"one score")
	check(game.pack==fish+extra,"skipped and aimed fish")
	check(game.current_ground.distance_to(game._landing_ground)<0.001,"correct destination")

func run_cases(n: int) -> void:
	start(n,6)
	hold(0.03)
	land()
	check(game.can_save() and game.finished_at == 0,"practice edge")
	step(roundi(rate*0.50))
	hold(0.05)
	check(game.paw_used and game.index==1 and game.score.score==1 and game.pack==0,"practice save")
	check(game.ready_to_dash and game.last_landing=="RESCUED","practice leap available")
	leap()
	check(game.dashes==1,"practice leap")
	start(n,5)
	aim()
	aim()
	check(game.score.streak==2 and not game.ready_to_dash,"two perfect")
	var g := game.guide()
	hold(g.bounds[2]*game.tuning.max_charge_time)
	check(game.guide().has("dash"),"prepare while earning")
	touch(true)
	step(roundi(0.125*rate))
	land()
	check(game.ready_to_dash and game.state==Game.State.CHARGING,"early charge")
	touch(false,0,true)
	check(game.ready_to_dash and game.state==Game.State.IDLE,"cancel keeps power")
	aim()
	check(game.index==4 and game.ready_to_dash,"ordinary jump saves power")
	leap()
	check(game.index==6 and game.launches==5 and game.landings==5,"one landing in stats")
	start(n,5)
	edge()
	touch(true)
	land()
	check(game.can_save() and not game.paw_used and not game.preparing,"held finger cannot rescue")
	touch(false)
	check(game.can_save(),"release does not rescue")
	game.set_paused(true)
	step(rate)
	game.set_paused(false)
	check(game.can_save(),"pause freezes timeout")
	hold(0.07)
	check(game.index==1 and game.paw_used and game._failure_reason=="" and game.finished_at==0,"save")
	edge(true)
	land()
	check(game.state==Game.State.FALLING and game.finished_at>0,"no second save")
	start(n,5)
	edge(true)
	hold(0.23)
	land()
	check(game.can_save() and not game.buffered,"far edge forgets buffered jump")
	step(ceili(rate*0.47))
	hold(0.05)
	check(game.state==Game.State.FALLING and not game.paw_used and game.finished_at>0,"too late")
	start(n,5)
	hold(0.03)
	land()
	hold(0.04)
	check(game.state==Game.State.FALLING and not game.paw_used,"full miss")
	start(n,4)
	edge()
	land()
	hold(0.05)
	check(game.state==Game.State.TEETER and game.finished_at>0 and not game.paw_used,"original E untouched")

func all_pairs(n: int) -> void:
	# Every eligible pair, including the pairs ending at a kitten.
	start(n,5)
	var total := game._total_jumps()
	for at in range(3,total-1):
		start(n,5)
		for j in at: aim()
		check(game.ready_to_dash,"held from first three perfect jumps")
		leap()
		check(game.index==at+2,"right pair")
		if game.index==total:
			check(game.finished_at>0 and game.guide().is_empty(),"final dash finishes")
		else:
			aim()
			check(game.index==at+3,"normal jump after dash")
		await get_tree().process_frame

func combo() -> void:
	start(6,5)
	aim(true)
	for i in 3: aim()
	leap()
	aim(true)
	edge()
	land()
	check(game.can_save() and game.pack==3 and game.index == 7,"missed last edge")
	step(roundi(rate*0.31))
	hold(0.05)
	check(game._solved and game.dashes==1 and game.paw_used and game.score.streak==0,"save and deliver on last roof")
	check(game.index==8 and game.launches==7 and game.landings==7 and game.finished_at>0,"correct final result")
	start(6,5)
	check(not game.ready_to_dash and not game.paw_used and not game.dashes,"restart")
	for i in 3: aim()
	var g := game.guide()
	hold(g.center-Trial.HALF_ZONE*(1+0.25/g.reach))
	land()
	check(game.can_save() and game._span==2,"save during a boost")
	hold(0.05)
	check(game.index==5 and game.score.streak==0 and game.score.score==10 and game.pack==0,"one normal rescue on boost")
	check(game.guide().jump==6 and not game.ready_to_dash,"correct handoff after save")
	start(6,5)
	for i in 3: aim()
	hold(2.5)
	land()
	check(game.state==Game.State.FALLING and game.index==3 and game.pack==0,"missed boost")
	start(6,5)
	for i in 3: aim()
	g = game.guide()
	hold(g.center)
	touch(true)
	land()
	check(game.state==Game.State.CHARGING and game.index==5,"boost handoff while held")
	touch(false,0,true)
	for i in 2: aim()
	check(game.index==7 and not game.ready_to_dash and not game.guide().has("dash"),"no offer on final jump")
	start(6,5)
	for i in 3: aim()
	g = game.guide()
	hold(g.center)
	hold(0.26)
	check(game.buffered,"buffer during boost")
	for j in rate*2:
		if game.launches==5: break
		step()
	check(game.launches==5 and game.index==5 and game._span==1,"buffer consumed once")
	start(6,5)
	aim()
	aim()
	edge()
	land()
	hold(0.05)
	check(game.score.streak==0 and not game.ready_to_dash and game.paw_used,"save resets two perfects")

func tempo(n:int) -> void:
	start(n,4)
	var guide := game.guide()
	var hold_time:float = guide.bounds[2]*game.tuning.max_charge_time
	hold(hold_time)
	var original := game._flight_time
	var end := game._landing_ground
	var peak := game.peak_height
	land()
	check(game.flight_ratio==1.0 and absf(game.air_seconds-original)<=1.001/rate,"E timing intact")
	start(n,5)
	hold(hold_time)
	check(game._landing_ground.is_equal_approx(end) and is_equal_approx(game.peak_height,peak),"same aim and height")
	var next := game.guide()
	var next_hold:float = next.bounds[2]*game.tuning.max_charge_time
	touch(true)
	land()
	check(absf(game.air_seconds-original*0.90)<=1.001/rate,"ten percent shorter")
	if rate==120: print("ROUTE ",n," first flight ms ",roundi(original*1000)," -> ",roundi(game.air_seconds*1000))
	check(game.transferred and absf(game.charge_timer.held-game.air_seconds)<0.001,"charge in real seconds")
	step(maxi(0,roundi((next_hold-game.charge_timer.held)*rate)))
	touch(false)
	check(game.flight_ratio==0.86 and game.state==Game.State.AIRBORNE,"linked launch")
	land()
	check(game.index==2 and absf(game.air_seconds-game._flight_time*0.86)<=1.001/rate,"linked duration")
	aim()
	check(game.flight_ratio==0.90,"reset after ordinary hold")

func _ready() -> void:
	ChargeTimer.use_wall_clock = false
	add_child(game)
	game.set_process(false)
	for fps in [30,60,120]:
		rate = fps
		for n in range(1,7):
			tempo(n)
			run_cases(n)
			await all_pairs(n)
			await get_tree().process_frame
		combo()
		await get_tree().process_frame
		start(6,5)
		aim(true)
		for i in 3: aim()
		leap()
		aim(true)
		aim()
		check(game._solved and game.pack==3 and game.index==8 and game.dashes==1,"winning run with dash")
		await get_tree().process_frame
	game.stop_run()
	print("SPRINT ",checks," checks, ",errors," failed")
	await preload("res://probe_tests/exit.gd").quit(self,errors)
