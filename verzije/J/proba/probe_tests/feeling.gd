extends "res://probe_tests/trail.gd"
## Exercise the actual view switch, including a press transferred from the air.
func compare(n: int) -> void:
	var summary := []
	for exact in [false,true]:
		game.use_guide(exact)
		start(n,7)
		for i in game._total_jumps():
			var p := game._charge_plan
			if p.is_empty(): check(false,"missing plan"); return
			var sec := game.hold_at(p,p.d)
			touch(true)
			step(roundi(sec*rate))
			var current := game.preview()
			if current.is_empty(): check(false,"no prediction"); return
			check(current.kind=="perfect","centre available")
			check((game._sound_cue=="perfect") == exact,"no G sound cue")
			var initial := game.charge_timer.held
			game.use_guide(not exact)
			check(game.preview()==current and initial==game.charge_timer.held,"switch keeps exact trajectory")
			game.use_guide(exact)
			if not exact:
				var dots := game.sightline()
				check(dots.size()==13,"partial path")
				var t: float = current.arc.y*Trial.SIGHT
				var pos: Vector2 = p.origin.lerp(current.end,Trial.SIGHT)
				var cap := Iso.project(pos,Trial.Hills.height(p.a.elevation,current.arc.x,t))
				check(dots[-1].distance_to(cap)<0.01 and Trial.SIGHT<0.60,"visible arc ends early")
			touch(false)
			step(3)
			check(game.wake().is_empty()==exact,"trail only after launch in G")
			land()
			check(game.index==i+1,"advances")
			var snap := [game.current_ground,game.pack,game.score.score,game._flight_time,game.ready_to_dash]
			if not exact: summary.append(snap)
			else: check(snap==summary[i],"same timing, outcome and position")
		check(not game.gold_run(),"perfect run without fish has no medal")
		await get_tree().process_frame

func award(n:int) -> void:
	game.use_guide(false)
	start(n,7)
	for i in game._total_jumps():
		var cap := 0
		while game._charge_plan.get("exit",0.0)>0.05 and cap<14 and game.fish_targets.has(i+1):
			hold(0.085)
			land()
			cap+=1
		aim("perfect")
	check(game._solved and game.gold_run() and game.golden_paws.has(n),"golden paw")
	check(game.pack==4 and game.score.best_streak==game._total_jumps(),"full combo")
	start(n,7)
	check(not game.gold_run() and game.golden_paws.has(n),"level unlock kept, result reset")
	for i in game._total_jumps():
		if game._charge_plan.is_empty(): check(false,"route interrupted"); return
		if game.fish_targets.has(i+1):
			if game._charge_plan.fish.is_empty(): check(false,"missing fish"); return
			aim("fish")
		else:
			var p := game._charge_plan
			# Aim just beyond the gold centre, clear of the tap-to-step band.
			hold(game.hold_at(p,float(p.d)+0.85))
			land()
			check(game.index==i+1 and game.last_landing=="NORMAL","ordinary jump")

	check(game._solved and not game.gold_run(),"fish alone still finish")
	start(n,8)
	check(game.full_guide(),"guided lesson")
	start(n,7)
	check(not game.full_guide(),"lesson preserves G choice")

func _ready() -> void:
	ChargeTimer.use_wall_clock = false
	add_child(game)
	game.set_process(false)
	check(not game.full_guide(),"default G")
	for fps in [30,60,120]:
		rate=fps
		for n in range(1,7):
			await compare(n)
			award(n)
			await get_tree().process_frame
		check(game.golden_paws.size()==6,"all awards possible")
	start(6,7)
	var p := game._charge_plan
	hold(game.hold_at(p,p.d))
	touch(true)
	step(4)
	var old := game.preview()
	game.use_guide(true)
	check(game.preparing and game.preview()==old,"guide change in flight")
	game.use_guide(false)
	land()
	check(game.state==Game.State.CHARGING and game.charge_timer.held>0.1,"early hold transferred")
	touch(false,0,true)
	check(game.sightline().is_empty(),"cancel clears path")
	game.stop_run()
	print("FEELING ",checks," checks, ",errors," failed")
	await preload("res://probe_tests/exit.gd").quit(self,errors)
