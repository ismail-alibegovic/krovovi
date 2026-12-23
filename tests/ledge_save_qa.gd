extends Node
## QA for the 1-per-run Paw Save (ledge grab) added in v1.2.1.
## Drives real Game frames with a deterministic hold so the cat lands on the
## next roof's rim (LandingEvaluator TEETER), then taps to grab the ledge.

var failures := 0
var checks := 0
const DT := 1.0 / 60.0


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(title)


func _drive_jump(game: Game, hold: float) -> void:
	game._on_pressed()
	for _i in 120:
		if game.state != Game.State.CHARGING:
			break
		game._process(DT)
		if game._hold >= hold - DT * 0.5:
			break
	game._on_released()
	for _i in 240:
		if game.state != Game.State.AIRBORNE:
			break
		game._process(DT)


## Returns a charge-and-release distance that catches the next roof's rim.
## Scans the full legal jump range and picks the middle of the teeter window
## nearest the roof centre, leaving the most margin for frame quantisation.
func _teeter_distance(game: Game) -> float:
	var next := game._next_roof()
	if next == null:
		return -1.0
	var from := game.current_ground
	var to := next.landing_center - from
	if to.length() <= 0.001:
		return -1.0
	var dir := to.normalized()
	var center_dist := from.distance_to(next.landing_center)
	var best := -1.0
	var best_gap := INF
	var run_start := -1.0
	var prev := -1.0
	var d := game.tuning.min_distance
	while d <= game.tuning.max_distance + 0.0001:
		var point := JumpCalculator.landing_point(from, dir, d)
		if LandingEvaluator.evaluate(point, next, game.tuning, dir, game.landing_relief()).outcome == LandingEvaluator.Outcome.TEETER:
			if run_start < 0.0:
				run_start = d
			prev = d
		elif run_start >= 0.0:
			var mid := (run_start + prev) * 0.5
			if absf(mid - center_dist) < best_gap:
				best_gap = absf(mid - center_dist)
				best = mid
			run_start = -1.0
		d += 0.005
	if run_start >= 0.0:
		var tail_mid := (run_start + prev) * 0.5
		if absf(tail_mid - center_dist) < best_gap:
			best = tail_mid
	return best


func _run() -> void:
	ChargeTimer.use_wall_clock = false
	Save.save_path = "user://k7-ledge-test-scores"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Collection.ledger.path = "user://k7-ledge-test-ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()

	var main := preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	main._route_id = "endless"
	var game := main.game
	game.start_run("endless", 77)
	game.set_process(false)
	check(game.is_running() and game.state == Game.State.IDLE, "unranked Endless starts idle on the first roof")
	check(game.ledge_saves_left == 1, "unranked run starts with one Paw Save")

	# --- First rim catch: tapping saves the run and consumes the save. --------
	var d1 := _teeter_distance(game)
	check(d1 > 0.0, "course has a reachable rim-teeter jump")
	_drive_jump(game, game.tuning.charge_time_for_distance(d1))
	check(game.state == Game.State.TEETER, "short jump catches the rim and teeters (state=%d)" % game.state)
	check(game.index == 0, "a rim catch does not advance the course by itself")
	check(game.ledge_saves_left == 1, "save is not spent until the player taps")
	check(game._hint == "ledge.tap_prompt", "rim catch shows the TAP TO GRAB prompt")
	game._on_pressed()
	check(game.state == Game.State.LANDING or game.state == Game.State.PERFECT, "tap grabs the ledge and lands the cat on the roof")
	check(game.index == 1, "Paw Save advances to the next roof")
	check(game.ledge_saves_left == 0, "Paw Save is spent for the rest of the run")
	check(game._hint != "ledge.tap_prompt", "grab prompt is cleared after the save")
	check(game.is_running(), "run stays alive after a Paw Save")
	for _i in 45:
		game._process(DT)
	check(game.is_running() and game.index == 1, "the saved landing settles into a live run")

	# --- Second rim catch: no save left, so the cat slips off. ----------------
	var d2 := _teeter_distance(game)
	check(d2 > 0.0, "next roof also has a reachable rim-teeter jump")
	_drive_jump(game, game.tuning.charge_time_for_distance(d2))
	check(game.state == Game.State.TEETER, "second short jump catches the rim (state=%d)" % game.state)
	check(game._hint != "ledge.tap_prompt", "no grab prompt once the Paw Save is spent")
	game._on_pressed()
	check(game.state == Game.State.TEETER, "tapping cannot save a second time in the same run")
	for _i in 70:
		game._process(DT)
	check(game.state == Game.State.FALLING or not game.is_running(), "an unsaved teeter slips off the rim")
	for _i in 90:
		game._process(DT)
	check(not game.is_running(), "the fall ends the run")
	check(game.index == 1, "the fallen run did not gain extra roofs")

	# --- Ranked attempts never receive a Paw Save. ---------------------------
	game.start_run("endless", 77, -1, {"id": "ledge_qa", "city": "sarajevo", "seed": 77, "target": 0, "ruleset": RankedReplay.PROTOCOL})
	game.set_process(false)
	check(not game.ranked_ticket.is_empty(), "ranked attempt carries its server ticket")
	check(game.ledge_saves_left == 0, "ranked attempt starts with zero Paw Saves")

	main.queue_free()
	await get_tree().process_frame
	ChargeTimer.use_wall_clock = true
	print("LEDGE_SAVE_QA: %d checks, %d failed" % [checks, failures])
	TestExit.quit(self, 0 if failures == 0 else 1)
