extends Node
## Deterministic charge timing through the real Game and InputController.
##
## The Game's ChargeTimer reads a controlled clock (ChargeTimer.ManualClock)
## and the test drives every frame itself: wall time passes, the input event
## is dispatched (Input.parse_input_event + flush, as at the start of an engine
## frame), then Game._process runs with the frame's delta, capped like Godot's.
## Nothing depends on how fast the host is, so every check is exact.
##
## Covers normal charging, a stall mid-hold, a stall right before the release,
## several stalls, the maximum charge, focus loss and interrupted input, pause
## and resume, and that the jump uses the charge the player saw.
## Real-clock and real-frame companions: tests/charge_clock.gd and
## tests/charge_realtime.gd.

const F := 1.0 / 60.0
## The clock counts whole microseconds; see tests/unit/test_charge_timer.gd.
const EXACT := 0.00002

var _failures := 0
var _checks := 0
var game: Game
var clk: ChargeTimer.ManualClock
var press_us := 0
var release_us := 0


func _ready() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(label)


func near(a: float, b: float, label: String) -> void:
	check(absf(a - b) <= EXACT, "%s (%.6f vs %.6f)" % [label, a, b])


func cap() -> float:
	return ChargeTimer.delta_cap()


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func touch(index: int, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = Vector2(360, 900)
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## One frame without input, `wall` seconds after the previous one.
func frame(wall: float = F) -> void:
	clk.advance(wall)
	game._process(minf(wall, cap()))


## The press is seen at the start of a frame; that frame's _process ticks.
func press_frame(wall: float = F) -> void:
	clk.advance(wall)
	press_us = clk.usec
	key(true)
	game._process(minf(wall, cap()))


## The release is seen at the start of a frame `gap` after the last tick.
## Its _process runs separately (release_process) so checks can look between.
func release(gap: float = F) -> void:
	clk.advance(gap)
	release_us = clk.usec
	key(false)


func release_process(gap: float) -> void:
	game._process(minf(gap, cap()))


func handlers() -> float:
	return (release_us - press_us) / 1000000.0


func displayed_matches_hold(label: String) -> void:
	var ratio := game.tuning.charge_ratio(game._hold)
	check(game.charge_ratio() == ratio, "%s: HUD ratio is the hold's ratio" % label)
	check(game.cat._charge == ratio, "%s: the cat shows the same charge" % label)


func launched_with(hold: float, label: String) -> void:
	check(game.state == Game.State.AIRBORNE, "%s: the release launched a jump" % label)
	near(game.last_launch_hold, hold, "%s: jump hold" % label)
	check(game.last_launch_ratio == game.tuning.charge_ratio(game.last_launch_hold), "%s: launch ratio matches its hold" % label)
	check(game._flight_dist == game.tuning.distance_for_charge(game.last_launch_hold), "%s: flight distance comes from that hold" % label)


func fresh_run() -> void:
	game.start_run("main", 0)
	game.set_view_size(Vector2(720, 1280))
	for _i in 20:
		frame()
	check(game.state == Game.State.IDLE, "run reached IDLE")


func end_run() -> void:
	game.stop_run()


func _run() -> void:
	Save.save_path = "user://test_charge_timing.cfg"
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

	_normal_charging()
	_stall_mid_hold()
	_stall_before_release()
	_multiple_stalls()
	_maximum_charge()
	_focus_loss_and_interrupted_input()
	_pause_and_resume()
	_display_follows_the_hold()
	_instant_recharge()

	game.queue_free()
	for _i in 2:
		await get_tree().process_frame
	print("CHARGE_TIMING: %d checks, %d failed" % [_checks, _failures])
	TestExit.quit(self, 0 if _failures == 0 else 1)


func _normal_charging() -> void:
	for fps: float in [30.0, 60.0, 120.0]:
		var dt := 1.0 / fps
		fresh_run()
		press_frame(dt)
		var expected := dt
		for _i in 29:
			frame(dt)
			expected += dt
		var shown := game.charge_ratio()
		var shown_hold := game._hold
		near(shown_hold, expected, "%d fps: the hold is the delta sum" % fps)
		release(dt)
		launched_with(shown_hold, "%d fps" % fps)
		check(game.last_launch_ratio == shown, "%d fps: the jump uses the charge on screen" % fps)
		check(game.charge_timer.stall_added == 0.0, "%d fps: nothing added at release" % fps)
		end_run()


func _stall_mid_hold() -> void:
	# Under the cap the delta counts the stall; over it the wall twin does.
	for stall: float in [0.100, 0.250]:
		fresh_run()
		press_frame()
		for _i in 5:
			frame()
		frame(stall)
		for _i in 5:
			frame()
		release()
		launched_with(11.0 * F + stall, "%d ms stall mid-hold" % int(stall * 1000.0))
		end_run()


func _stall_before_release() -> void:
	# The independent report's case: 33.3 ms of ticks, then 250.3 ms before the
	# release is handled.
	fresh_run()
	press_frame()
	frame()
	near(game._hold, 2.0 * F, "two ticks hold 33.3 ms")
	release(0.2503)
	launched_with(F + 0.2503, "250.3 ms stall before release")
	near(game.last_launch_hold, handlers(), "equals the press-to-release handler time (the Ranked clock)")
	check(game.charge_ratio() == game.last_launch_ratio, "the exposed charge is the launched charge")
	# The release frame's own _process (the capped delta that held the stall)
	# must not count it again.
	var dist := game._flight_dist
	release_process(0.2503)
	check(game._flight_dist == dist and absf(game.last_launch_hold - handlers()) <= EXACT, "the next frame does not count the stall twice")
	end_run()

	# A dropped frame before the release is not a stall.
	fresh_run()
	press_frame()
	for _i in 20:
		frame()
	var shown := game._hold
	release(2.0 * F)
	launched_with(shown, "one dropped frame before release")
	end_run()


func _multiple_stalls() -> void:
	fresh_run()
	press_frame()
	frame()
	frame(0.250)
	frame()
	frame(0.180)
	frame(0.120)
	frame()
	release(0.300)
	launched_with(3.0 * F + 0.250 + 0.180 + 0.120 + 0.300, "three stalls mid-hold and one before release")
	near(game.last_launch_hold, handlers(), "every stall counted once")
	release_process(0.300)
	near(game.last_launch_hold, handlers(), "the release frame adds nothing")
	end_run()


func _maximum_charge() -> void:
	var top := game.tuning.max_charge_time
	fresh_run()
	press_frame()
	for _i in 120:
		frame()
	check(game._hold == top and game.charge_ratio() == 1.0, "a 2 s hold clamps at max_charge_time")
	release()
	launched_with(top, "full charge")
	check(game._flight_dist == game.tuning.max_distance, "full charge flies the maximum distance")
	end_run()

	fresh_run()
	press_frame()
	for _i in 70:
		frame()
	release(0.500)
	launched_with(top, "a stall before release stops at max_charge_time")
	end_run()


func _focus_loss_and_interrupted_input() -> void:
	# Focus loss mid-charge cancels without a jump; the late key-up is ignored.
	fresh_run()
	press_frame()
	for _i in 10:
		frame()
	game.input.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.state == Game.State.IDLE, "focus loss cancels the charge")
	check(game.charge_ratio() == 0.0 and game.cat._charge == 0.0, "focus loss clears the charge display")
	clk.advance(5.0)
	key(false)
	frame()
	check(game.state == Game.State.IDLE, "the key-up after focus loss does not jump")
	# The next hold starts from zero: the time away is not carried over.
	press_frame()
	for _i in 9:
		frame()
	release(0.300)
	launched_with(9.0 * F + 0.300, "first hold after focus loss")
	near(game.last_launch_hold, handlers(), "no time carried over from before the focus loss")
	end_run()

	# A cancelled touch aborts; a second finger is ignored.
	fresh_run()
	clk.advance(F)
	touch(0, true)
	game._process(F)
	frame()
	touch(0, false, true)
	check(game.state == Game.State.IDLE, "a cancelled touch aborts the charge without a jump")
	clk.advance(F)
	press_us = clk.usec
	touch(0, true)
	game._process(F)
	for _i in 9:
		frame()
	touch(1, true)
	frame()
	touch(1, false)
	check(game.state == Game.State.CHARGING, "a second finger neither releases nor restarts the charge")
	frame()
	var shown := game._hold
	clk.advance(F)
	touch(0, false)
	launched_with(shown, "touch release")
	end_run()


func _pause_and_resume() -> void:
	fresh_run()
	press_frame()
	for _i in 15:
		frame()
	game.set_paused(true)
	check(game.state == Game.State.IDLE, "pausing cancels the charge")
	check(game.process_mode == Node.PROCESS_MODE_DISABLED, "the game is paused")
	clk.advance(10.0)
	key(false)
	game.set_paused(false)
	frame()
	check(game.state == Game.State.IDLE, "no jump on resume or from the key-up while paused")
	press_frame()
	for _i in 9:
		frame()
	var shown := game._hold
	near(shown, 10.0 * F, "the first hold after resume starts from zero")
	release()
	launched_with(shown, "first jump after resume")
	end_run()

	# Pausing between two holds never leaks paused time into the next one.
	fresh_run()
	game.set_paused(true)
	clk.advance(30.0)
	game.set_paused(false)
	press_frame()
	frame()
	release(0.250)
	near(game.last_launch_hold, handlers(), "a stall after resume counts only the real wait")
	end_run()


func _display_follows_the_hold() -> void:
	# Every rendered frame shows exactly the hold that would be launched, at
	# steady, jittered and stalled frame times.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1219
	fresh_run()
	press_frame()
	for i in 60:
		var wall := F + rng.randf_range(-0.002, 0.002)
		if i == 20:
			wall = 0.250
		frame(wall)
		displayed_matches_hold("frame %d" % i)
	var shown := game.charge_ratio()
	release(F)
	check(game.last_launch_ratio == shown, "a normal release launches the charge on the last frame")
	end_run()


# ---------------------------------------------------------------------------
# No landing pause: the next charge can begin the instant the cat lands
# ---------------------------------------------------------------------------
## A press at the start of a frame, without the frame's _process yet.
func press_only(wall: float = F) -> void:
	clk.advance(wall)
	press_us = clk.usec
	key(true)


## Holds until the charge matches the next landing centre, then releases.
## The hold lands PERFECT (the 1/60 s overshoot is well inside the radius).
func center_jump() -> void:
	var need := game.tuning.charge_time_for_distance(game._next_center_distance())
	press_frame()
	for _i in 120:
		if game._hold >= need:
			break
		frame()
	release()
	release_process(F)


## Frames until the cat is back on a roof (or the run ended); returns the state.
func frames_until_landed() -> int:
	for i in 240:
		frame()
		if game.state in [Game.State.PERFECT, Game.State.LANDING, Game.State.CHARGING, Game.State.TEETER, Game.State.FALLING] or not game.is_running():
			return game.state
	return -1


## Whole-frame hold (a multiple of F) whose landing outcome is [param want].
func hold_for_outcome(want: int) -> float:
	var next := game._next_roof()
	var from := game.current_ground
	var dir := (next.landing_center - from).normalized()
	var relief := game.landing_relief()
	for k in range(16, 84):
		var held := float(k) * F
		var point := JumpCalculator.landing_point(from, dir, game.tuning.distance_for_charge(held))
		if LandingEvaluator.evaluate(point, next, game.tuning, dir, relief).outcome == want:
			return held
	return -1.0


func _instant_recharge() -> void:
	# 1. A press during the PERFECT pose starts the next charge at once.
	fresh_run()
	center_jump()
	check(frames_until_landed() == Game.State.PERFECT and game.index == 1, "jump 1 lands PERFECT")
	press_only()
	check(game.state == Game.State.CHARGING, "a press during the PERFECT pose starts charging at once")
	check(game._hold == 0.0 and game.charge_ratio() == 0.0, "the early charge starts from zero")
	game._process(minf(F, cap()))
	for _i in 19:
		frame()
	release()
	launched_with(20.0 * F, "charge begun during the PERFECT pose")
	check(game.index == 1, "jump 2 launches from roof 2")
	end_run()

	# 2. Holding through the flight starts the next charge on contact. The hold
	#    counts from the landing, not from the mid-air press.
	fresh_run()
	center_jump()
	check(game.state == Game.State.AIRBORNE, "jump 1 is airborne")
	for _i in 4:
		frame()
	press_only()
	check(game.state == Game.State.AIRBORNE and game._pending_press, "a mid-air press is held for the landing")
	var landing_frame := -1
	for i in 240:
		frame()
		if game.state == Game.State.CHARGING:
			landing_frame = i
			break
	check(landing_frame >= 0, "holding through the landing starts charging on contact")
	check(game.index == 1 and game._hold == 0.0, "the charge starts on the landing frame")
	check(game.cat.state == Cat.State.CHARGING, "the cat is already in its charging pose")
	for _i in 24:
		frame()
	var shown := game._hold
	near(shown, 24.0 * F, "the hold counts from the landing, not from the mid-air press")
	release()
	launched_with(shown, "charge held through the landing")
	end_run()

	# 3. A press let go before the landing does not carry over.
	fresh_run()
	center_jump()
	var launches_before := game.launches
	for _i in 3:
		frame()
	press_only()
	check(game._pending_press, "mid-air press buffered")
	release()
	check(game.state == Game.State.AIRBORNE and not game._pending_press, "letting go mid-air drops the buffered press")
	check(frames_until_landed() in [Game.State.PERFECT, Game.State.LANDING], "the landing pose plays when the pointer was let go mid-air")
	check(game.index == 1 and game.launches == launches_before, "no jump was launched from the dropped press")
	end_run()

	# 4. A NORMAL landing pose is skipped the same way by an early press.
	fresh_run()
	var normal_hold := hold_for_outcome(LandingEvaluator.Outcome.NORMAL)
	check(normal_hold > 0.0, "the first roof has a NORMAL landing hold")
	if normal_hold > 0.0:
		press_frame()
		for _i in range(1, int(round(normal_hold / F))):
			frame()
		release()
		release_process(F)
		check(frames_until_landed() == Game.State.LANDING, "the chosen hold lands NORMAL")
		press_only()
		check(game.state == Game.State.CHARGING, "a press during the LANDING pose starts charging at once")
		game._process(minf(F, cap()))
		for _i in 9:
			frame()
		release()
		launched_with(10.0 * F, "charge begun during the LANDING pose")
	end_run()

	# 5. The last roof still leads into the celebration: no charge, no jump.
	fresh_run()
	var last := game._total_jumps() - 1
	game.index = last
	game.current_ground = game._roof(last).geometry.landing_center
	game.cat.position = Iso.project(game.current_ground, game._roof(last).geometry.elevation)
	center_jump()
	check(frames_until_landed() in [Game.State.PERFECT, Game.State.LANDING], "landing pose on the last roof")
	check(game.index == game._total_jumps(), "the cat reached the last roof")
	var last_launches := game.launches
	press_only()
	check(game.state in [Game.State.PERFECT, Game.State.LANDING], "no charge starts on the last roof")
	var celebrated := false
	for _i in 120:
		frame()
		if game.state == Game.State.CELEBRATING:
			celebrated = true
			break
	check(celebrated, "the last roof still leads into the celebration")
	key(false)
	frame()
	check(game.launches == last_launches and game.state != Game.State.CHARGING, "the press on the last roof never launches a jump")
	end_run()

	# 6. Pausing while a mid-air press is buffered drops the buffer.
	fresh_run()
	center_jump()
	frame()
	press_only()
	check(game._pending_press, "mid-air press buffered before pause")
	game.set_paused(true)
	check(not game._pending_press, "pausing drops the buffered press")
	game.set_paused(false)
	key(false)
	frame()
	check(game.state == Game.State.AIRBORNE, "no charge starts after resume")
	check(frames_until_landed() in [Game.State.PERFECT, Game.State.LANDING], "the landing is not charged after resume")
	end_run()
