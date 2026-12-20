extends "res://proba.gd"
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

const EXPECTED := [1.0,1.0,0.89,0.78,0.67,0.56]

func verify_guide(n: int) -> void:
	check(game.variant==Trial.PROGRESSIVE and level==n and game.journey_level.number==n,"level selected")
	check(is_equal_approx(game.guide_fraction(),EXPECTED[n-1]),"guide fraction")
	check(game.full_guide()==(n<=2),"endpoint visibility")
	check(game.release_words()==(n==1),"text cues only at start")

func check_aim(n: int) -> void:
	var p := game._charge_plan
	var shot := game.preview()
	check(not shot.is_empty(),"predict before release")
	if shot.is_empty(): return
	var frac: float = EXPECTED[n-1]
	var dots := game.sightline()
	check(not dots.is_empty(),"visible when charging")
	if dots.is_empty(): return
	var z: float = p.a.elevation
	for j in dots.size():
		var t := (j+1)*frac/dots.size()
		var pos: Vector2 = p.origin.lerp(shot.end,t)
		var sample := Iso.project(pos,Trial.Hills.height(z,shot.arc.x,shot.arc.y*t))
		check(dots[j].distance_to(sample)<0.01,"each point on actual arc")
	var endpoint := Iso.project(shot.end,shot.arc.w)
	check((dots[-1].distance_to(endpoint)<0.01)==(n<=2),"partial arc excludes endpoint")
	if n>2: check(game._sound_cue=="","no hidden advice")

func run_route(n: int) -> void:
	verify_guide(n)
	var times := []
	for i in game._total_jumps():
		var p := game._charge_plan
		if p.is_empty():
			check(false,"missing roof")
			return
		var duration := game.hold_at(p,p.d)
		times.append(roundi(duration*1000))
		touch(true)
		step(roundi(duration*rate))
		check_aim(n)
		var shot := game.preview()
		if shot.is_empty(): return
		check(shot.kind=="perfect","aim at centre")
		check((game._sound_cue=="perfect")==(n<=2),"audio matches stage")
		touch(false)
		check(game._landing_ground.distance_to(shot.end)<0.001 and is_equal_approx(game._flight_time,shot.arc.y),"unchanged release")
		step(3)
		check(game.wake().is_empty()==(n<=2),"trace after release")
		land()
		check(game.index==i+1,"reached next roof")
	if rate==60: print("H ",n, " centre ms ",times)
	_labels()
	check(play_button.visible and play_button.kind==SoftButton.Kind.PRIMARY,"next level available")
	check(play_button.text==("Prvi nivo" if n==6 else "Idući nivo"),"result label")
	play_button.pressed.emit()

func check_rewards(n: int) -> void:
	for i in game._total_jumps():
		var moves := 0
		while game.fish_targets.has(i+1) and game._charge_plan.get("exit",0.0)>0.05 and moves<14:
			hold(0.085)
			land()
			check(game.index==i and game.last_landing=="STEP","short step stays on roof")
			moves+=1
		var p := game._charge_plan
		if p.is_empty():
			check(false,"missing plan for bonus")
			return
		hold(game.hold_at(p,p.d))
		land()
		check(game.index==i+1,"perfect from new origin")
	check(game.pack==4 and game._solved and game.gold_run(),"collect all four and win")
	check(game.golden_paws.has(n) and game.trophies.has(n),"awards recorded for this level")
	_retry()
	verify_guide(n)
	check(game.golden_paws.has(n) and not game.gold_run(),"award retained on retry")
	for j in 3:
		var p := game._charge_plan
		if p.is_empty():
			check(false,"missing dash lead-in")
			return
		hold(game.hold_at(p,p.d))
		land()
	check(game.ready_to_dash and game.index==3,"charge is available, no auto-jump")
	game.keyboard_dash()
	land()
	check(game.dashes==1 and game.index==5,"intentional dash")
	var after := game._charge_plan
	if after.is_empty():
		check(false,"missing rescue approach")
		return
	hold(game.hold_at(after,float(after.entry)-0.17))
	land()
	check(game.can_save(),"can catch the lip")
	hold(0.07)
	check(game.paw_used and game.index==6,"tap rescues")
	verify_guide(n)

func _ready() -> void:
	ChargeTimer.use_wall_clock = false
	super._ready()
	game.set_process(false)
	set_process(false)
	check(level==1 and game.index==0,"starts at first level")
	for fps in [30,60,120]:
		rate=fps
		for n in range(1,7):
			run_route(n)
			await get_tree().process_frame
		verify_guide(1)
		for n in range(1,7):
			_menu()
			level_buttons[n-1].pressed.emit()
			verify_guide(n)
			_lesson()
			check(game.variant==Trial.LESSON and game.full_guide() and game.release_words(),"lesson has full help")
			_lesson()
			verify_guide(n)
			var p := game._charge_plan
			hold(game.hold_at(p,p.d))
			touch(true)
			step(4)
			check(game.preparing,"prepare next jump in flight")
			check_aim(n)
			land()
			check(game.state==Game.State.CHARGING,"early hold transferred")
			check_aim(n)
			touch(false,0,true)
			check(game.sightline().is_empty(),"cancel resets path")
			_retry()
			verify_guide(n)
			check(game.index==0 and game._sound_cue=="","retry resets aim")
			check_rewards(n)
			await get_tree().process_frame
		_set_level(1)
	game.stop_run()
	print("PROGRESSION ",checks," checks, ",errors," failed")
	await preload("res://probe_tests/exit.gd").quit(self,errors)
