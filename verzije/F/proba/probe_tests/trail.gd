extends Node
const Trial := preload("res://trag.gd")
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

func swipe(quick: bool = true) -> void:
	touch(true)
	step(2)
	var ev := InputEventScreenDrag.new()
	ev.position = Vector2(240,540)
	ev.index = 0
	game.input._unhandled_input(ev)
	check(game.primed,"swipe ready")
	if not quick: step(rate)
	touch(false)

func aim(target: String) -> void:
	var p := game._charge_plan
	if p.is_empty():
		check(false,"missing next plan")
		return
	var d: float = p.d
	match target:
		"fish": d = p.fish.dist
		"grip": d = float(p.entry)-0.17
		"far": d = float(p.far)+0.18
		"miss": d = lerpf(p.exit,p.entry,0.30)
		"rim": d = float(p.entry)+0.04
	var sec := game.hold_at(p,d)
	touch(true)
	step(ceili(sec*rate) if target=="rim" else roundi(sec*rate))
	var shot := game.preview()
	if shot.is_empty():
		check(false,"no preview")
		touch(false)
		return
	check(shot.kind==({"far":"grip","rim":"safe"}.get(target,target)),"preview "+str(shot.kind)+" should be "+target)
	touch(false)
	check(game._landing_ground.distance_to(shot.end)<0.001,"preview matches release")
	land()

func lesson(n: int) -> void:
	start(n,8)
	hold(0.09)
	land()
	check(game.steps==1 and game.tutorial==1,"training step")
	hold(0.08)
	land()
	step(3*rate)
	check(game.can_save() and game.tutorial==1,"training wait")
	hold(0.05)
	check(game.tutorial==2 and game.ready_to_dash,"rescue gives lesson")
	hold(0.43)
	check(game.state==Game.State.IDLE and game.index==1,"unarmed release keeps lesson")
	swipe()
	land()
	check(game.index==3 and game.tutorial==3,"lesson dash")
	aim("perfect")
	check(game.tutorial==4 and game.index==4,"successful lesson")

func walk(n: int) -> void:
	start(n,7)
	for j in game._total_jumps():
		if game._charge_plan.is_empty(): check(false,"route interrupted"); return
		var shots := 0
		var before := game.score.score
		var num := game.pack
		var power := game.ready_to_dash
		var start_dist: float = game._charge_plan.d
		while game._charge_plan.exit > 0.005 and shots < 12:
			hold(0.05)
			land()
			check(game.state == Game.State.LANDING and game.index==j and game.last_landing=="STEP","short hop stays")
			check(game.score.score==before and game.pack==num and not game.paw_used and game.ready_to_dash==power,"no progress farm")
			check(is_equal_approx(game._current_elevation(),game._flight_to_elevation) and game.finished_at==0,"same height")
			shots+=1
		hold(0.02)
		land()
		check(game.index==j and game._charge_plan.exit < 0.005,"quick tap stops at lip")
		check(game._charge_plan.d < start_dist+0.001,"advances toward target")
		aim("fish" if game.fish_targets.has(j+1) else "perfect")
		check(game.index==j+1,"jump after walk")
	check(game.pack==4 and game._solved,"collect all after steps")

func test_run(n: int) -> void:
	start(n,7)
	for j in 3: aim("perfect")
	check(game.ready_to_dash and game.score.streak==0,"power")
	hold(0.05)
	land()
	check(game.ready_to_dash and game.index==3,"short hop keeps dash")
	swipe(false)
	land()
	check(game.index==5 and game.dashes==1 and not game.ready_to_dash,"swipe skips roof")
	aim("grip")
	check(game.can_save() and game.finished_at==0,"grip after dash")
	hold(0.07)
	check(game.paw_used and game.index==6 and game.score.streak==0,"rescue once")
	start(n,7)
	aim("miss")
	check(game.state==Game.State.FALLING and not game.can_save(),"actual gap")
	start(n,7)
	aim("rim")
	check(game.index==1 and not game.paw_used,"top edge is safe")
	aim("far")
	check(game.can_save(),"far grip")
	step(rate*2)
	check(game.state==Game.State.FALLING,"timeout")

func trajectory(n: int) -> void:
	start(n,7)
	for at in game._total_jumps():
		var a := game._roof(at).geometry
		var p := game.plan(at,a.landing_center)
		var ideal := 0
		for tick in range(1,rate*2):
			var t := tick/float(rate)
			var shot := game._normal(p,t)
			var z := Trial.Hills.height(a.elevation,shot.arc.x,shot.arc.y)
			check(absf(z-shot.arc.w)<0.0001,"arc ends on indicated plane")
			var on_start := a.def.top_rect_local().grow(0.0001).has_point(shot.end-a.center)
			check(on_start == (shot.kind=="step"),"no fall through takeoff surface")
			if shot.kind=="perfect":
				ideal+=1
		check(ideal/float(rate)>=0.21,"visible response window")
		var next := game._roof(at+1).geometry
		check(game._contact(next,p.origin+p.dir*(p.entry+0.00001)) in ["safe","perfect"],"inside actual roof")
		check(game._contact(next,p.origin+p.dir*(p.entry-0.11))=="grip","outside lip")
		if at+2<=game._total_jumps():
			var dash := game._boost(p)
			check(dash.end==game._roof(at+2).geometry.landing_center,"boost destination")
			check(absf(Trial.Hills.height(a.elevation,dash.arc.x,dash.arc.y)-dash.arc.w)<0.0001,"boost height")

func complete() -> void:
	start(1,7)
	for j in 5:
		aim("perfect")
	hold(0.04)
	touch(true)
	land()
	check(game.state==Game.State.CHARGING and game.index==5,"last step allows preparation")
	touch(false,0,true)
	start(6,7)
	while game._charge_plan.exit > 0.06:
		hold(0.06)
		land()
	check(game._charge_plan.bonus,"lip unlocks combined catch")
	for j in 3:
		aim("perfect")
		if j==0: check(game.pack==1 and game.score.streak==1,"perfect + catch")
	check(game.ready_to_dash,"power from edge")
	aim("perfect")
	check(game.index==4 and game.ready_to_dash,"normal jump preserves power")
	game.keyboard_dash()
	land()
	check(game.index==6 and game.pack==2 and game.dashes==1,"arrow leap")
	aim("fish")
	aim("grip")
	hold(0.05)
	check(game._solved and game.pack==3 and game.index==8 and game.paw_used,"complete with all moves")
	start(6,7)
	hold(0.06)
	touch(true)
	land()
	check(game.state==Game.State.CHARGING and game.index==0,"early charge on same roof")
	var p := game._charge_plan
	var t := game.hold_at(p,p.d)
	step(roundi((t-game.charge_timer.held)*rate))
	touch(false)
	land()
	check(game.index==1 and game.score.streak==1,"measured from new position")
	aim("perfect")
	p = game._charge_plan
	hold(game.hold_at(p,p.d))
	swipe()
	check(game.buffered,"early flick remembered")
	for j in rate*2:
		if game._span==2: break
		step()
	check(game._span==2 and game.index==3,"third perfect releases swipe")
	land()
	check(game.index==5,"one buffered leap")
	start(6,7)
	aim("perfect")
	aim("perfect")
	aim("perfect")
	touch(true)
	var ev := InputEventScreenDrag.new()
	ev.index = 1
	ev.position = Vector2(220,330)
	game.input._unhandled_input(ev)
	check(not game.primed,"second touch ignored")
	ev.index=0
	game.input._unhandled_input(ev)
	check(game.primed,"first touch primes")
	touch(false,0,true)
	check(game.state==Game.State.IDLE and game.ready_to_dash and not game.primed,"cancel keeps charge")
	game.learned_grip = false
	p = game._charge_plan
	hold(game.hold_at(p,float(p.entry)-0.19))
	touch(true)
	land()
	step(roundi(rate*1.2))
	check(game.can_save() and not game.paw_used,"first grip waits for fresh contact")
	touch(false)
	game.set_paused(true)
	step(rate)
	game.set_paused(false)
	check(game.can_save(),"pause stops countdown")
	hold(0.04)
	check(game.paw_used and game.index==4 and game.ready_to_dash,"saved with stored power")
	aim("grip")
	check(game.state==Game.State.FALLING and game.index==4,"no second paw")
	start(6,7)
	check(not game.ready_to_dash and not game.paw_used and game.steps==0,"fresh attempt")
	aim("grip")
	step(ceili(rate*1.09))
	check(not game.can_save() and game.state==Game.State.FALLING,"subsequent grip times out")
	
func _ready() -> void:
	ChargeTimer.use_wall_clock = false
	add_child(game)
	game.set_process(false)
	for fps in [30,60,120]:
		rate=fps
		for n in range(1,7):
			trajectory(n)
			lesson(n)
			walk(n)
			test_run(n)
			await get_tree().process_frame
		complete()
		await get_tree().process_frame
	game.stop_run()
	print("TRAIL ",checks," checks, ",errors," failed")
	await preload("res://probe_tests/exit.gd").quit(self,errors)
