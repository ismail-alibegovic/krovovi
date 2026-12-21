extends Node

var game: Game
var _fails := 0
var _checks := 0
var _events: Array[Dictionary] = []
const DT := 1.0 / 60.0


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, title: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		push_error(title)


func key(pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func drive_success() -> void:
	var target := game.tuning.charge_time_for_distance(game._next_center_distance())
	key(true)
	for _f in 120:
		game._process(DT)
		if game._hold >= target - DT * 0.5:
			break
	key(false)
	for _f in 150:
		game._process(DT)
		if not game.is_running() or game.state == Game.State.IDLE:
			break


func _run() -> void:
	Save.save_path = "user://m3_challenge_scene_scores.cfg"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Collection.ledger.path = "user://m3_challenge_scene"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	game = preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	game.run_ended.connect(func(_kind, summary): _events.append(summary))
	await get_tree().process_frame
	var now := int(Time.get_unix_time_from_system())
	var first_distance := 0.0
	for attempt in 2:
		game.start_run("daily", -1, now)
		game.set_process(false)
		check(game._total_jumps() == 12 and game.city_id == "sarajevo", "Daily rules and starting city")
		var d := game._next_center_distance()
		if attempt == 0:
			first_distance = d
			print("DAILY_FIRST_HOLD_MS: %d" % int(game.tuning.charge_time_for_distance(d) * 1000))
		else:
			check(is_equal_approx(d, first_distance), "daily retry has identical geometry")
		check(game.course.seed_value == int(ChallengeRules.daily(now).seed), "versioned daily seed")
		for i in range(1, 13):
			if game._next_roof() == null:
				check(false, "route prematurely exhausted")
				break
			drive_success()
			check(game.index == i, "real daily landing %d" % i)
			await get_tree().process_frame
		for _f in 180:
			game._process(DT)
			if not game.is_running():
				break
		check(_events.size() == attempt + 1, "daily clears on the last real landing")
		if _events.size() == attempt + 1:
			var e := _events.back() as Dictionary
			check(e.kind == "complete" and e.jumps == 12 and e.perfects == 12, "complete daily result")
			check(int(e.grants.daily) == (20 if attempt == 0 else 0), "one daily payment even after replay")
	Collection.ledger.read()
	check(int(Collection.ledger.state.stats.dailies) == 1 and int(Collection.ledger.state.daily.played) == 2, "daily progress survives reload")
	check(int(Collection.ledger.state.stats.streak) == 12, "longest streak is independent from three-skip combo resets")
	check(Save.best_score() == 0 and Save.best_score("endless") == 0, "legacy records not overwritten")
	game.start_run("friend", int(ChallengeRules.daily(now).seed))
	check(is_equal_approx(game._next_center_distance(), first_distance) and game._total_jumps() == 0, "friend code shares first route geometry")
	game.stop_run()
	game.queue_free()
	await get_tree().process_frame
	print("CHALLENGE_INTEGRATION: %d checks, %d failed" % [_checks, _fails])
	TestExit.quit(self, 0 if _fails == 0 else 1)
