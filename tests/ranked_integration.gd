extends Node

const DT := 1.0 / 60.0
var failures := 0
var checks := 0


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, caption: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(caption)


func _run() -> void:
	Save.save_path = "user://k4-ranked-fixture-score.cfg"
	Save.reset_all()
	for key in ["music_on","sfx_on","haptics_on"]:
		Save.set_value(key,false)
	Collection.ledger.path = "user://k4-ranked-fixture-wallet"
	for slot in [".0",".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()

	var game := preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	await get_tree().process_frame
	var actual: Array[Dictionary] = []
	game.run_ended.connect(func(_kind, summary): actual.append(summary))
	for case in [[9,96],[417,160],[815731,512]]:
		var ticket := {"id":"offline_qa","seed":case[0],"target":case[1],"ruleset":RankedReplay.PROTOCOL,"mode":"daily","city":"sarajevo","board_period":ChallengeRules.day(int(Time.get_unix_time_from_system()))}
		game.start_run("daily",-1,-1,ticket)
		game.set_process(false)
		for step in int(case[1]):
			var distance := game._next_center_distance()
			if step % 9 == 4:
				distance -= 0.75
			var hold := roundi(game.tuning.charge_time_for_distance(distance)*1000.0)
			game._on_pressed()
			game._rank_press = step * 2500
			game._rank_started_ms = Time.get_ticks_msec() - (game._rank_press + hold)
			game._on_released()
			for _f in 160:
				game._process(DT)
				if game.state==Game.State.IDLE or not game.is_running():
					break
			check(game.index==step+1, "client real landing %d" % (step+1))
			if not game.is_running() and step+1<int(case[1]):
				break
			await get_tree().process_frame
		var proof := RankedReplay.verify(ticket,game.ranked_inputs,RankedReplay.LIMIT_MS)
		check(bool(proof.ok),"server replay completes shared deterministic course")
		if proof.ok:
			check(int(proof.roofs)==game.index and int(proof.points)==game.score.score and int(proof.perfects)==game.score.perfects,"exact engine result parity through rebasing")
		check(not RankedReplay.verify(ticket,game.ranked_inputs,20).ok,"future timing impossible")
		var broken := game.ranked_inputs.duplicate(true)
		if broken.size()>1:
			broken[1]=[0,10]
			check(not RankedReplay.verify(ticket,broken,RankedReplay.LIMIT_MS).ok,"client timings must be ordered")
		var mutated := ticket.duplicate(true)
		mutated.ruleset=9
		check(not RankedReplay.verify(mutated,game.ranked_inputs,RankedReplay.LIMIT_MS).ok,"unknown ruleset fails closed")
		game.stop_run()
	# Backup recovery merges maxima and copies a single balance; ranked routes are independent.
	var snapshot := CloudProgress.snapshot()
	snapshot.collection.coins=19
	snapshot.collection.owned.city.append("istanbul")
	snapshot.collection.selected.city="istanbul"
	snapshot.scores.best_score=99
	check(CloudProgress.restore(snapshot),"explicit cloud restore")
	check(Collection.balance()==19 and Collection.selected("city")=="istanbul" and Save.best_score()==99,"offline value and cosmetic restored")
	check(CloudProgress.restore(snapshot) and Collection.balance()==19,"retry does not add balances")
	check(Online.enabled()==false,"no built-in endpoint or credentials")
	print("RANKED_INTEGRATION: %d checks, %d failed" % [checks,failures])
	TestExit.quit(self, 0 if failures==0 else 1)
