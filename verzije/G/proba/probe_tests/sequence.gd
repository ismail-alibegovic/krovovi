extends Node
const Trial := preload("res://ritam.gd")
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

func play(n: int, mode: int) -> void:
	start(n, mode)
	for j in game._total_jumps():
		if j > 0:
			if mode == 0:
				for i in rate * 2:
					if game.state == Game.State.IDLE:
						break
					step()
			else:
				step(roundi(0.15*rate))
		var g := game.guide()
		if g.is_empty():
			check(false, "Guide missing")
			return
		check(g.jump==j+1,"aiming at next landing")
		hold(g.bounds[2] * game.tuning.max_charge_time)
		check(game.launches==j+1,"one takeoff")
		check(game.state==Game.State.AIRBORNE,"airborne")
		if mode == 0 or j == game._total_jumps()-1:
			land()
	check(game.index==game._total_jumps(),"route finished")
	check(game.score.perfects==game.index,"perfect chain")
	check(game.score.score==game.journey_level.max_score(),"same score")
	check(game.chained==(0 if mode==0 else game.index-1),"chained")
	if n == 1:
		print("Prve šape | ",rate," fps | ","ABC"[mode]," | ",snappedf(game.finished_at,0.001)," s | score ",game.score.score)
	touch(true)
	step(rate/4)
	touch(false)
	check(game.launches==game._total_jumps(),"no extra jump at finish")
	step(rate*3)
	check(not game.is_running(),"result")

func edge_cases(mode: int) -> void:
	start(1,mode)
	hold(0.89)
	step(5)
	touch(true)
	step(3)
	touch(true,1)
	touch(false,1)
	land()
	check(game.state==Game.State.CHARGING,"second finger ignored")
	check(game.charge_timer.held>0.3,"time carried onto roof")
	touch(false,0,true)
	check(game.state==Game.State.IDLE and game.launches==1,"cancel after contact")
	start(1,mode)
	hold(0.89)
	hold(0.06)
	land()
	check(game.launches==1 and game.state==Game.State.PERFECT,"accidental midair tap")
	touch(true)
	check(game.state==Game.State.CHARGING,"immediate perfect acceptance")
	touch(false,0,true)
	start(1,mode)
	hold(0.65)
	land()
	check(game.state==Game.State.LANDING,"normal landing")
	touch(true)
	check(game.state==Game.State.CHARGING,"immediate normal acceptance")
	touch(false,0,true)
	start(1,mode)
	hold(0.89)
	hold(0.31)
	check(game.buffered and game.launches==1,"one buffered release")
	hold(0.05)
	for i in rate:
		if game.launches == 2: break
		step()
	check(game.index==1 and game.launches==2 and game.chained==1,"queued exactly once on contact")
	check(absf(game.last_launch_hold-0.31)<0.02,"queued hold not overwritten")
	start(1,mode)
	hold(0.89)
	touch(true)
	step(10)
	game.set_paused(true)
	step(8)
	game.set_paused(false)
	touch(false)
	land()
	check(game.state==Game.State.PERFECT and game.launches==1 and not game.preparing,"pause cancels")
	start(1,mode)
	hold(0.89)
	touch(true)
	step(12)
	touch(false,0,true)
	land()
	check(game.launches==1 and not game.buffered and not game.preparing,"cancel in flight")
	start(1,mode)
	hold(0.1)
	hold(0.27)
	land()
	check(game.state==Game.State.FALLING and game.launches==1 and not game.buffered,"miss discards queued jump")
	start(1,mode)
	hold(0.46)
	hold(0.22)
	land()
	check(game.state==Game.State.TEETER and not game.buffered,"rim discards queued jump")
	start(1,mode)
	hold(0.89)
	hold(0.25)
	start(1,mode)
	step(rate)
	check(game.state==Game.State.IDLE and game.launches==0 and not game.buffered,"retry clears all input")

func _ready() -> void:
	ChargeTimer.use_wall_clock = false
	add_child(game)
	game.set_process(false)
	for fps in [30,60,120]:
		rate = fps
		for mode in 3:
			for n in range(1,6):
				play(n,mode)
				await get_tree().process_frame
	rate = 60
	for mode in [1,2]:
		edge_cases(mode)
	start(1,0)
	hold(0.89)
	touch(true)
	step(84)
	check(game.ignored==1 and game.launches==1 and game.state==Game.State.IDLE and game.input.is_held(),"original loses an early hold")
	touch(false)
	game.stop_run()
	print("TEST ",checks," checks, ",errors," failed")
	await preload("res://probe_tests/exit.gd").quit(self, errors)
