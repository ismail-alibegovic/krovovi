extends Node

var failures := 0
var checks := 0
var clock := 0
const DT := 1.0/60.0


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(title)


func test_flow() -> void:
	var flow := KrovoviRewardFlow.new()
	add_child(flow)
	flow.now_ms = func(): return clock
	var mock := KrovoviMockAdProvider.new()
	mock.manual = true
	flow.set_provider(mock)
	var out: Array = []
	flow.settled.connect(func(ctx,slot,earned,why): out.append([ctx,slot,earned,why]))
	check(not flow.request("a","revive"),"default consent off")
	flow.allowed = true
	check(not flow.request("a","interstitial","",900000,9,true),"interstitial default off")
	check(flow.request("a","revive"),"explicit opt in starts")
	var bus := AudioServer.get_bus_index("Master")
	check(bus >= 0 and AudioServer.is_bus_mute(bus),"pause game audio")
	check(not flow.request("a","revive"),"single request while showing")
	mock.ad_event.emit(1,"earned")
	mock.ad_event.emit(1,"closed")
	check(out.size()==1 and not out[0][2],"close without shown never rewards")
	check(flow.request("b","revive"),"new request")
	mock.ad_event.emit(2,"shown")
	mock.ad_event.emit(2,"closed")
	mock.ad_event.emit(2,"earned")
	mock.ad_event.emit(2,"earned")
	check(out.size()==2 and out[1][2],"reordered valid callback grants once")
	check(not AudioServer.is_bus_mute(bus),"restore audio state")
	check(flow.request("c","double"),"test double placement contract")
	mock.ad_event.emit(3,"shown")
	mock.ad_event.emit(3,"closed")
	clock += KrovoviRewardFlow.CLOSE_GRACE_MS + 1
	flow.tick()
	mock.ad_event.emit(3,"earned")
	check(out.size()==3 and not out[2][2],"late callback after skip ignored")
	check(flow.request("d","cosmetic"),"test cosmetic placement contract")
	mock.ad_event.emit(4,"no_fill")
	check(out.size()==4 and out[3][3]=="no_fill","no fill returns immediately")
	check(flow.request("e","revive"),"timeout request starts")
	clock += KrovoviRewardFlow.REQUEST_TIMEOUT_MS + 1
	flow.tick()
	mock.ad_event.emit(5,"shown")
	mock.ad_event.emit(5,"earned")
	check(out.size()==5 and not out[4][2] and not flow.busy,"timeout is fail closed")
	check(flow.request("f","revive"),"cancel request starts")
	flow.cancel()
	mock.ad_event.emit(6,"earned")
	check(out.size()==6 and not out[5][2],"restart cancels request")
	check(flow.request("g","revive"),"privacy revoke request starts")
	flow.allowed = false
	flow.tick()
	check(out.size()==7 and not out[6][2],"privacy revoke fails closed")
	flow.allowed = true
	flow.interstitials = true
	check(not flow.can_interstitial(100000,4,true) and not flow.can_interstitial(330000,2,true) and not flow.can_interstitial(330000,4,false),"first minutes and active gameplay protected")
	check(flow.request("h","interstitial","",330000,4,true),"eligible mock natural break")
	mock.ad_event.emit(8,"shown")
	mock.ad_event.emit(8,"earned")
	mock.ad_event.emit(8,"closed")
	check(not out[7][2] and not flow.can_interstitial(600000,5,true),"no reward or cooldown override")
	clock += KrovoviRewardFlow.COOLDOWN_MS
	check(flow.request("i","interstitial","",600001,5,true),"cooldown expires")
	mock.ad_event.emit(9,"shown")
	mock.ad_event.emit(9,"closed")
	clock += KrovoviRewardFlow.COOLDOWN_MS
	check(not flow.can_interstitial(900000,8,true),"session cap enforced")
	flow.queue_free()


func drive(game: Game, hit: bool) -> void:
	game._on_pressed()
	if hit:
		var hold := game.tuning.charge_time_for_distance(game._next_center_distance())
		for _i in 90:
			game._process(DT)
			if game._hold >= hold-DT*0.5:
				break
	game._on_released()
	for _i in 170:
		game._process(DT)
		if not game.is_running() or game.state==Game.State.IDLE:
			return


func _run() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master,false)
	test_flow()
	Save.save_path = "user://k5-test-scores"
	Save.reset_all()
	Save.set_value("music_on",false)
	Save.set_value("sfx_on",false)
	Collection.ledger.path = "user://k5-test-ledger"
	for slot in [".0",".1"]:
		DirAccess.remove_absolute(Collection.ledger.path+slot)
	Collection.ledger.read()

	check(Monetization.mode=="off" and not Monetization.can_revive(),"standard build does not expose ads")
	Monetization.enable_mock()
	check(Monetization.simulate_purchase("cosmetic_pack") and not Monetization.simulate_purchase("change_price"),"purchase preview only whitelisted and mock")
	var mock := Monetization.flow.provider as KrovoviMockAdProvider
	mock.manual = true
	var main := preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	main._route_id = "endless"
	var game := main.game
	game.start_run("endless",77)
	game.set_process(false)
	drive(game,true)
	check(game.index==1,"ordinary jump before any offer")
	drive(game,false)
	check(main.game_over.is_open() and main.game_over._revive_btn.visible,"naturally lost local Endless offers test continue")
	var original := Save.best_score("endless")
	var resume_index := game.index
	var original_coins := Collection.balance()
	var regular_runs := int(Collection.ledger.state.stats.runs)
	var ctx := game.revive_context
	main._on_result_action("revive")
	check(Monetization.flow.busy and not game.is_running() and not main.game_over._again_btn.disabled,"only result card; free restart remains enabled")
	var token := Monetization.flow._token
	mock.ad_event.emit(token,"shown")
	mock.ad_event.emit(token,"earned")
	mock.ad_event.emit(token,"closed")
	check(game.assisted and game.is_running() and game.index==resume_index and game.revive_context.is_empty(),"continues from last safe roof as assisted")
	check(not game.revive_practice(ctx),"one revive per round")
	drive(game,true)
	drive(game,false)
	check(Save.best_score("endless")==original and int(Save.get_value("assisted_best_score"))>original,"assisted best stored separately")
	check(not main.game_over._revive_btn.visible and not main.game_over._share_btn.visible,"assisted round cannot repeat offer or share regular score")
	check(Collection.balance()==original_coins and int(Collection.ledger.state.stats.runs)==regular_runs,"no double coins or standard stats")
	game.start_run("daily",77)
	game.set_process(false)
	drive(game,true)
	drive(game,false)
	check(not main.game_over._revive_btn.visible,"no Daily revive")
	game.start_run("endless",77,-1,{"id":"qa","city":"sarajevo","seed":77,"target":0,"ruleset":1})
	game.set_process(false)
	game._on_pressed()
	game._rank_press=0
	game._rank_started_ms=Time.get_ticks_msec()-roundi(game.tuning.charge_time_for_distance(game._next_center_distance())*1000.0)
	game._on_released()
	for _i in 145: game._process(DT)
	check(game.index==1,"online attempt first jump landed")
	drive(game,false)
	check(not main.game_over._revive_btn.visible,"no ranked revive")
	main.queue_free()
	await get_tree().process_frame
	print("MONETIZATION_QA: %d checks, %d failed" % [checks,failures])
	get_tree().quit(0 if failures==0 else 1)
