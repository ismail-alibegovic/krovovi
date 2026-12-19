extends Node
## Keeps the Web end-to-end probe honest (scripts/systems/e2e_probe.gd).
##
## The Web E2E aims its "successful landing" release at the charge window that
## E2EProbe.success_window() computes from the game's launch geometry and
## landing rule. This suite plays holds just inside and just outside both ends
## of that window through the real Game and InputController (controlled clock,
## frames driven by the test, as in tests/charge_timing.gd) and checks that the
## game agrees: inside lands (Perfect or Normal), outside does not. It also
## checks the landing counters the probe publishes.

const F := 1.0 / 60.0
## Distance from a window end, in seconds of hold. The window is sampled every
## 2 ms; 1 ms inside lies between two landing samples, 3 ms outside between
## two missing ones.
const INSIDE := 0.001
const OUTSIDE := 0.003
const JUMPS := 4

var _failures := 0
var _checks := 0
var game: Game
var clk: ChargeTimer.ManualClock


func _ready() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(label)


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func frame(wall: float = F) -> void:
	clk.advance(wall)
	game._process(wall)


## Press, charge to exactly `hold` seconds with ordinary frames, release one
## frame later and let the jump resolve. Returns the outcome name.
func play(hold: float) -> String:
	var landings := game.landings
	clk.advance(F)
	key(true)
	game._process(F)
	var left := hold - F
	while left > F:
		frame(F)
		left -= F
	if left > 0.0:
		frame(left)
	check(absf(game._hold - hold) < 0.00001, "charged to %.4f s (got %.6f)" % [hold, game._hold])
	clk.advance(F)
	key(false)
	for _i in 400:
		if game.landings > landings:
			break
		frame()
	check(game.landings == landings + 1, "one landing resolved")
	var outcome := game.last_landing
	# Let a success settle back to IDLE before the next jump.
	for _i in 120:
		if game.state == Game.State.IDLE or not game.is_running():
			break
		frame()
	return outcome


func fresh_run(route: String) -> void:
	game.start_run(route, 4242)
	game.set_view_size(Vector2(720, 1280))
	for _i in 20:
		frame()
	check(game.state == Game.State.IDLE, "%s run reached IDLE" % route)


## Land the jumps before `jump` at the window's middle.
func reach(route: String, jump: int) -> bool:
	fresh_run(route)
	for j in jump:
		var w := E2EProbe.success_window(game)
		var outcome := play((w.x + w.y) * 0.5 * game.tuning.max_charge_time)
		if not (outcome == "PERFECT" or outcome == "NORMAL"):
			check(false, "%s jump %d: the window's middle lands (%s)" % [route, j, outcome])
			return false
	return true


func _trial(route: String, jump: int, hold: float, expect_success: bool, label: String) -> void:
	if not reach(route, jump):
		return
	var launches := game.launches
	var outcome := play(hold)
	var success := outcome == "PERFECT" or outcome == "NORMAL"
	check(game.launches == launches + 1, "%s jump %d %s: one launch counted" % [route, jump, label])
	check(success == expect_success, "%s jump %d %s (hold %.4f s): %s" % [route, jump, label, hold, outcome])
	game.stop_run()


func _route(route: String) -> void:
	for jump in JUMPS:
		if not reach(route, jump):
			return
		var w := E2EProbe.success_window(game)
		var max_t := game.tuning.max_charge_time
		check(w.x >= 0.0 and w.y > w.x, "%s jump %d: a landing window exists %s" % [route, jump, w])
		var target := game.tuning.charge_time_for_distance(game._next_center_distance()) / max_t
		check(target >= w.x and target <= w.y, "%s jump %d: the centre's charge %.4f is inside %s" % [route, jump, target, w])
		print("E2E_WINDOW %s jump %d window=[%.4f, %.4f] width=%.4f (%.0f ms of hold) centre=%.4f" % [
			route, jump, w.x, w.y, w.y - w.x, (w.y - w.x) * max_t * 1000.0, target])
		game.stop_run()
		var lo := w.x * max_t
		var hi := w.y * max_t
		_trial(route, jump, lo + INSIDE, true, "just inside the low end")
		_trial(route, jump, hi - INSIDE, true, "just inside the high end")
		if lo - OUTSIDE > F:
			_trial(route, jump, lo - OUTSIDE, false, "just below the window")
		if hi + OUTSIDE < max_t:
			_trial(route, jump, hi + OUTSIDE, false, "just above the window")


func _run() -> void:
	Save.save_path = "user://test_e2e_probe_check.cfg"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Save.set_value("haptics_on", false)
	ChargeTimer.use_wall_clock = true
	game = preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	for _i in 2:
		await get_tree().process_frame
	game.set_process(false)
	clk = ChargeTimer.ManualClock.new()
	game.charge_timer.clock = clk.now

	_route("main")
	_route("endless")

	game.queue_free()
	for _i in 2:
		await get_tree().process_frame
	print("E2E_PROBE_CHECK: %d checks, %d failed" % [_checks, _failures])
	TestExit.quit(self, 0 if _failures == 0 else 1)
