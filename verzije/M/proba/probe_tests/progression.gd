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

func time_for(p: Dictionary,at: float) -> float:
	return game.air_time_at(p,at) if game.live() else game.hold_at(p,at)

func aim_center() -> void:
	var p := game._charge_plan
	if p.is_empty():
		check(false,"missing plan")
		return
	hold(time_for(p,p.d))
	land()

func run_route(n: int, bonus: bool=false) -> void:
	if game.style==Trial.Style.ARC: verify_guide(n)
	var times := []
	for i in game._total_jumps():
		if i < game.index: continue
		if game._charge_plan.is_empty():
			check(false,"missing roof")
			return
		var moves := 0
		while bonus and game.fish_targets.has(i+1) and game._charge_plan.get("exit",0.0)>0.05 and moves<14:
			hold(0.08)
			land()
			check(game.index==i and game.last_landing=="STEP","step stays")
			moves+=1
		var p := game._charge_plan
		if p.is_empty():
			check(false,"lost plan after short step")
			return
		var duration := time_for(p,p.d)
		var expect_leap := game.score.streak==2 and i+3<=game._total_jumps()
		var before := game.launches
		var prior := game.dashes
		times.append(roundi(duration*1000))
		touch(true)
		step(roundi(duration*rate))
		if game.live():
			check(game.gliding and game.state==Game.State.AIRBORNE,"instant response")
			check(game.shadow.amount>0.0,"real shadow")
			check(game.sightline().is_empty(),"no preview")
		else:
			if game.musical():
				check(game.pulse()=="gold" and game._heard=="gold","gold beat")
			else:
				check_aim(n)
				check((game._sound_cue=="perfect")==(n<=2),"arc sound")
			check(game.preview().kind=="perfect","perfect aim")
		var vertical := 0.0
		if game.live():
			var t := game._flight_t
			vertical = (game._height_at(t)-game._height_at(t-0.0001))*10000.0
			check(vertical<0.0,"already descending before release")
		touch(false)
		if game.live():
			check(absf(game._drop_v-vertical)<0.02,"keep downward speed on release")
			check(game._flight_dist>game._drop_from+0.4,"carry forward momentum")
			var dt := game._drop_time
			var z := game._drop_z+game._drop_v*dt-0.5*game._drop_g*dt*dt
			check(absf(z-game._flight_to_elevation)<0.001,"touch down at roof height")
		check(game._flying_outcome=="perfect","perfect release")
		for tick in rate*2:
			if game.index!=i or game.state!=Game.State.AIRBORNE: break
			step()
		check(game.index==i+1,"one counted landing")
		check(game.launches==before+(2 if expect_leap else 1),"same-frame auto launch")
		if expect_leap:
			var pack := game.pack
			var fish := int(game.fish_targets.has(i+2))+int(game.fish_targets.has(i+3))
			check(game._span==2 and game.state==Game.State.AIRBORNE and game._flight_t<0.001,"launch on third contact")
			check(not game.input.is_held() and not game.ready_to_dash,"no fourth press")
			times.append("auto")
			step(roundi(rate*0.25))
			check(game._trail.size()>2,"visible trail")
			land()
			check(game.index==i+3 and game.last_landing=="PERFECT","land at second centre")
			check(game.pack==pack+fish,"collect both fish once")
			check(game.score.streak==1 and game.dashes==prior+1,"start next streak")
		else:
			check(game.state!=Game.State.AIRBORNE and game.dashes==prior,"no free leap past end")
	if rate==60 and not bonus: print("L ",game.style," ",n," centre ms ",times)
	if bonus:
		check(game.pack==4 and game._solved and game.gold_run() and game.golden_paws.has(n),"win and all treats")
	_labels()
	check(play_button.visible and play_button.kind==SoftButton.Kind.PRIMARY,"next level available")
	check(play_button.text==("Prvi nivo" if n==6 else "Idući nivo"),"result label")
	play_button.pressed.emit()

func probe_controls(n: int) -> void:
	_set_level(n)
	aim_center()
	aim_center()
	var p := game._charge_plan
	if p.is_empty(): check(false,"two jumps"); return
	hold(time_for(p,p.d))
	touch(true)
	step(2)
	check(not game.buffered and not game.preparing and not game.next_press,"ignore extra press before third landing")
	touch(false)
	for tick in rate:
		if game.index==3: break
		step()
	check(game._span==2,"boost even if tapped early")
	_menu()
	var t := game._flight_t
	step(rate)
	check(game._flight_t==t,"pause suspends boost")
	_menu()
	land()
	check(game.index==5 and game.dashes==1 and game.launches==4,"no duplicate")
	p=game._charge_plan
	if p.is_empty(): check(false,"plan after boost"); return
	var d := float(p.entry)-0.18
	hold(time_for(p,d))
	land()
	check(game.can_save(),"catch ledge")
	hold(0.08)
	check(game.paw_used and game.index==6,"tap rescues")
	_retry()
	aim_center()
	aim_center()
	p=game._charge_plan
	if p.is_empty(): check(false,"missing plan"); return
	hold(time_for(p,p.d+0.83))
	land()
	check(game.index==3 and game.score.streak==0 and game.dashes==0,"ordinary landing breaks combo")
	_retry()
	if game.live():
		touch(true)
		step(4)
		touch(false,0,true)
		var pos := game.cat.position
		step(rate)
		check(game.waiting and game.cat.position==pos,"lost pointer stays suspended")
		touch(true)
		step(1)
		check(not game.waiting,"new hold resumes")
		touch(false)
		land()
		_retry()
		touch(true)
		step(rate*3)
		check(not game.gliding and game.finished_at>0,"holding too long misses")
		touch(false)
		_retry()
	aim_center()
	p=game._charge_plan
	if p.is_empty(): check(false,"missing second"); return
	hold(time_for(p,p.d))
	touch(true)
	for tick in 2*rate:
		if game.index==2: break
		step()
	if game.live(): check(game.gliding and game.index==2,"hold to launch on next roof")
	else: check(game.state==Game.State.CHARGING,"held input passes through landing")
	touch(false,0,true)
	_retry()
	check(game.index==0 and game.dashes==0 and not game.waiting,"fresh attempt")
func check_geometry(n: int) -> void:
	var old := RouteManager.new(Trial.test_level(n,7).route)
	var fresh := RouteManager.new(game.journey_level.route)
	for j in game._total_jumps():
		var a := game._roof(j).geometry
		var b := game._roof(j+1).geometry
		var at := game.plan(j,a.landing_center)
		check(fresh.route.steps[j+1].gap >= old.route.steps[j+1].gap+0.599,"wider real gap")
		check(absf(float(at.d)/at.reach_scale-old.center_distance(j))<0.001,"centre rhythm")
		var r := a.def.top_rect_local()
		for edge in [r.position,r.end,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y)]:
			var plan := game.plan(j,a.center+edge)
			var duration := game.hold_at(plan,plan.d)
			check(duration<=Trial.MAX_TIME and game._normal(plan,duration).kind=="perfect","every roof corner can reach next centre")
		if j+2>game._total_jumps(): continue
		var boost := game._boost(at)
		var jump_view := Iso.project(boost.end,boost.arc.w)-Iso.project(a.landing_center,a.elevation)
		if j>=3: check(jump_view.length()>105.0,"visible distance on boosted turns")
		var arc: Vector4 = boost.arc
		for tick in range(1,61):
			var k := tick/60.0
			var ground := game.golden_point(j,a.landing_center,boost.end,k)
			var z := Trial.Hills.height(a.elevation,arc.x,arc.y*k)
			if b.def.top_rect_local().has_point(ground-b.center):
				check(z>b.elevation,"clears intermediate roof")
			if tick==60:
				check(ground.distance_to(boost.end)<0.001 and absf(z-arc.w)<0.001,"exact gold arc")

func check_air_path(n: int) -> void:
	_set_level(n)
	for j in game._total_jumps():
		var a := game._roof(j).geometry
		var p := game.plan(j,a.landing_center)
		game._charge_plan=p
		game._air_path=game.air_profile(p)
		game._flight_from_elevation = a.elevation
		game._flight_to_elevation = p.b.elevation
		game.peak_time = game._air_path.crest
		game.peak_height = game._air_path.height
		game._flight_time = game._air_path.limit
		var prev := 0.0
		var grabs := 0
		for tick in range(1,ceili(game._flight_time*rate)):
			var sec := tick/float(rate)
			var x := game._along(sec)
			var d := game._along(sec+Trial.BRAKE*0.5)
			if sec<=Trial.SHORT: d=minf(p.exit,0.49+4.5*sec)
			check(x<=d+0.0001 and x+0.0001>=prev,"continuous forward motion")
			prev=x
			if d< p.entry and float(p.entry)-d<0.43: grabs+=1
			if d>=float(p.entry)-0.43 and d<=float(p.far)+0.43:
				check(game._height_at(sec)>=float(p.b.elevation),"clear top on descent")
		check(grabs>0,"reachable near-edge rescue")
		if not p.fish.is_empty():
			var t := roundf(game.air_time_at(p,p.fish.dist)*rate)/rate
			check(game._at_distance(p,game._along(t+Trial.BRAKE*0.5)).kind=="fish","live fish in reach")
	_retry()

func check_poses() -> void:
	_retry()
	var start := game.cat.position
	touch(true)
	step(roundi(rate*0.04))
	check(game.cat.position.is_equal_approx(start) and game.cat.sprite_pose()=="charge","planted crouch")
	step(roundi(rate*0.08))
	check(game.cat.sprite_pose()=="takeoff","push off")
	while game._flight_t<game.peak_time: step()
	check(game.cat.sprite_pose()=="airborne" and game.cat.jump_scale.x>1.09,"extend at apex")
	var p := game._charge_plan
	step(roundi(rate*(time_for(p,p.d)-game._flight_t)))
	touch(false)
	while game._flight_time-game._flight_t>0.055 and game.dropping: step()
	check(game.cat.sprite_pose()=="descend" and game.cat.jump_pitch>0.17,"reach")
	land()
	check(game.cat.sprite_pose()=="descend" and game.cat.paw_lock==1.0,"front paws first")
	step(roundi(rate*0.10))
	check(game.cat.sprite_pose()=="land","rear paws settle")
	step(roundi(rate*0.11))
	check(game.cat.jump_pose=="","return to normal rewards")
	_retry()

func run_roofs(n:int) -> void:
	_set_level(n)
	touch(true)
	touch(false)
	check(game.started and game.launches==0,"start by tapping once")
	for i in game._total_jumps():
		if i<game.index: continue
		for frame in rate*3:
			if game.phase>=0.80: break
			step()
		check(game.phase>=0.80 and game.phase<=0.91,"reachable gold")
		touch(true)
		check(game.state==Game.State.AIRBORNE,"instant tap")
		touch(false)
		land()
		check(game.index>i and game.last_landing=="PERFECT","perfect jump or dash")
		if game.index<=i: return
	check(game.dashes>0 and game._solved and game.pack==4,"run reaches kitten with all fish")

func _ready() -> void:
	ChargeTimer.use_wall_clock = false
	super._ready()
	game.set_process(false)
	set_process(false)
	check(level==1 and game.runner(),"starts in runner")
	for fps in [30,60,120]:
		rate=fps
		for n in range(1,7):
			run_roofs(n)
			await get_tree().process_frame
		_set_level(1)
		touch(true)
		step(rate*2)
		check(game.slipped and game.finished_at>0,"holding does not auto jump")
		touch(false)
		_lesson()
		hold(0.05)
		step(rate*3)
		check(game.training and game.phase==Trial.GOLD_AT,"wait on gold")
		hold(0.05)
		land()
		check(game.index==1,"practice jump")
		_lesson()
		_set_level(1)
		hold(0.05)
		step(roundi(rate*game.duration*0.38)-roundi(rate*0.05))
		hold(0.04)
		land()
		check(game.can_save(),"early tap can catch ledge")
		hold(0.05)
		check(game.paw_used and game.index==1,"tap rescues runner")
		step(roundi(rate/3.0))
		var progress := game.phase
		_menu()
		step(rate)
		check(progress==game.phase,"pause holds stride")
		_menu()
		step(3)
		check(game.phase>progress,"runner resumes")
	game.use_runner = false
	_set_level(1)
	for fps in [30,60,120]:
		rate=fps
		for mode in 3:
			_set_level(1)
			style_buttons[mode].pressed.emit()
			check(game.style==mode,"mode chosen")
			if game.live(): check_poses()
			for n in range(1,7):
				run_route(n)
				await get_tree().process_frame
			for n in range(1,7):
				run_route(n,true)
				await get_tree().process_frame
			for n in range(1,7):
				probe_controls(n)
				if mode==2: check_geometry(n)
				if mode==0: check_air_path(n)
				await get_tree().process_frame
			_lesson()
			hold(0.09)
			land()
			hold(0.08)
			land()
			check(game.can_save(),"lesson ledge")
			hold(0.05)
			land()
			check(game.index==3 and game.tutorial==3 and game.dashes==1,"lesson automatic")
			aim_center()
			check(game.tutorial==4,"lesson complete")
			_lesson()
			check(game.style==mode and game.index==0,"return to selected mode")
	game.stop_run()
	print("PROGRESSION ",checks," checks, ",errors," failed")
	await preload("res://probe_tests/exit.gd").quit(self,errors)
