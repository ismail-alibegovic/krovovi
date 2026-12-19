extends TestCase
## ChargeTimer on a controlled clock: every case is deterministic.
##
## The helpers model one engine frame the way Godot runs it: wall time passes,
## input is dispatched at the start of the frame, then _process runs with the
## frame's delta (capped at ChargeTimer.delta_cap()). The reference for a
## stall is the time between the press and release handlers, the clock Ranked
## uses; the shipped behaviour at a steady frame rate is the plain delta sum.

const F := 1.0 / 60.0
## The clock counts whole microseconds and each advance rounds, so sums of
## frames compared with clock readings may differ by a few microseconds.
const EXACT := 0.00002

var clk: ChargeTimer.ManualClock
var timer: ChargeTimer
var press_us: int = 0
var release_us: int = 0


func setup() -> void:
	ChargeTimer.use_wall_clock = true
	clk = ChargeTimer.ManualClock.new()
	timer = ChargeTimer.new()
	timer.clock = clk.now
	timer.max_time = 1.4


func teardown() -> void:
	ChargeTimer.use_wall_clock = true


func _cap() -> float:
	return ChargeTimer.delta_cap()


## A frame that started `wall` seconds after the previous one.
func _frame(wall: float) -> void:
	clk.advance(wall)
	timer.tick(minf(wall, _cap()))


## The press is seen at the start of a frame `wall` after the previous one;
## that frame's _process then ticks with its delta.
func _press(wall: float = F) -> void:
	clk.advance(wall)
	press_us = clk.usec
	timer.press()
	timer.tick(minf(wall, _cap()))


## The release is seen at the start of a frame `gap` after the last tick.
func _release(gap: float) -> float:
	clk.advance(gap)
	release_us = clk.usec
	return timer.release()


func _handlers() -> float:
	return (release_us - press_us) / 1000000.0


func test_steady_frame_rates_keep_the_shipped_hold() -> void:
	for fps: float in [24.0, 30.0, 60.0, 120.0, 144.0]:
		var dt := 1.0 / fps
		for frames: int in [1, 2, 5, 17, 40]:
			setup()
			_press(dt)
			var expected := dt
			for _i in frames - 1:
				_frame(dt)
				expected += dt
			var shown := timer.held
			var final := _release(dt)
			check_eq(final, shown, "%d fps, %d frames: the jump uses the charge on screen" % [fps, frames])
			check_almost(final, minf(expected, 1.4), EXACT, "%d fps, %d frames: plain delta sum" % [fps, frames])
			check_eq(timer.stall_added, 0.0, "%d fps, %d frames: nothing added" % [fps, frames])


func test_jittered_frames_never_change_the_hold() -> void:
	# Realistic pacing: 60 fps with +-2 ms jitter, 60 fps with random dropped
	# frames (one release lands right after a dropped frame), 30 fps with
	# +-3 ms and 120 Hz with +-1 ms. No release is ever treated as a stall.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	var patterns := {
		"60 fps +-2 ms": func() -> float: return F + rng.randf_range(-0.002, 0.002),
		"60 fps, dropped frames": func() -> float: return (2.0 * F if rng.randf() < 0.2 else F) + rng.randf_range(-0.002, 0.002),
		"30 fps +-3 ms": func() -> float: return 2.0 * F + rng.randf_range(-0.003, 0.003),
		"120 Hz +-1 ms": func() -> float: return F * 0.5 + rng.randf_range(-0.001, 0.001),
	}
	for label: String in patterns:
		var frame: Callable = patterns[label]
		var corrected := 0
		for _i in 400:
			setup()
			_press(frame.call())
			for _j in rng.randi_range(0, 80):
				_frame(frame.call())
			var shown := timer.held
			if _release(frame.call()) != shown:
				corrected += 1
		check_eq(corrected, 0, "%s keeps the on-screen charge" % label)
	# A dropped frame right before the release is not a stall.
	setup()
	_press(F)
	for _i in 20:
		_frame(F)
	var shown := timer.held
	check_eq(_release(2.0 * F + 0.002), shown, "one dropped frame before the release adds nothing")


func test_stall_right_before_release_is_counted() -> void:
	# The independent report: two ticks (33.3 ms), then 250.3 ms before the
	# release is handled. The shipped clock kept 33.3 ms.
	_press(F)
	_frame(F)
	check_almost(timer.held, 2.0 * F, EXACT, "two ticks hold 33.3 ms")
	var final := _release(0.2503)
	check_almost(final, F + 0.2503, EXACT, "the stall replaces the press frame's stand-in")
	check_almost(final, _handlers(), EXACT, "equals the time between press and release handlers (the Ranked clock)")
	check_almost(timer.stall_added, final - 2.0 * F, EXACT, "stall_added reports the time added")
	check_almost(timer.release_gap, 0.2503, EXACT, "release_gap is the wait after the last tick")


func test_stall_threshold_is_two_and_a_half_frames() -> void:
	_press(F)
	for _i in 9:
		_frame(F)
	var shown := timer.held
	check_eq(_release(2.4 * F), shown, "a release 2.4 frames after the last tick is not a stall")
	setup()
	_press(F)
	for _i in 9:
		_frame(F)
	var final := _release(2.6 * F)
	check_almost(final, _handlers(), EXACT, "a release 2.6 frames after the last tick is a stall")
	check(final > timer.plain, "the stall adds time")


func test_stall_mid_hold_under_the_cap_is_counted_by_its_delta() -> void:
	_press(F)
	for _i in 5:
		_frame(F)
	_frame(0.100)
	for _i in 5:
		_frame(F)
	var shown := timer.held
	check_almost(shown, 11.0 * F + 0.100, EXACT, "a 100 ms frame counts in full")
	check_eq(_release(F), shown, "a normal release adds nothing")
	check(not timer.long_frame, "no wall-clock twin needed under the cap")


func test_stall_mid_hold_over_the_cap_uses_the_wall_twin() -> void:
	_press(F)
	for _i in 5:
		_frame(F)
	_frame(0.250)
	check(timer.long_frame, "a capped delta switches on the wall twin")
	check_almost(timer.held, 6.0 * F + 0.250, EXACT, "the capped frame keeps the 250 ms really held")
	for _i in 5:
		_frame(F)
	var final := _release(F)
	check_almost(final, 11.0 * F + 0.250, EXACT, "counted once, then deltas again")
	check_almost(final, _handlers(), EXACT, "at a steady rate equals the handler clock")


func test_multiple_stalls_are_each_counted_once() -> void:
	_press(F)
	_frame(F)
	_frame(0.250)
	_frame(F)
	_frame(0.180)
	_frame(0.120)
	_frame(F)
	var final := _release(0.300)
	check_almost(final, _handlers(), EXACT, "three stalls mid-hold and one before release")
	check_almost(final, 3.0 * F + 0.250 + 0.180 + 0.120 + 0.300, EXACT, "every stall exactly once")
	check_eq(timer.release(), final, "handling the release again changes nothing")


func test_long_frame_before_the_press() -> void:
	# The press is seen after a 200 ms hitch: its frame's delta is capped and
	# stands in for the end of the hold, as at any frame rate.
	_press(0.200)
	for _i in 10:
		_frame(F)
	check_almost(_release(F), _cap() + 10.0 * F, EXACT, "a normal release keeps the delta sum")
	setup()
	_press(0.200)
	for _i in 10:
		_frame(F)
	var final := _release(0.300)
	check_almost(final, _cap() - _cap() + 10.0 * F + 0.300, EXACT, "a later stall replaces the stand-in")
	check_almost(final, _handlers(), EXACT, "equals the handler clock")


func test_hold_clamps_at_max_charge() -> void:
	_press(F)
	for _i in 120:
		_frame(F)
	check_eq(timer.held, 1.4, "a 2 s hold clamps at max_charge_time")
	check_eq(_release(F), 1.4, "the release keeps the clamp")
	setup()
	_press(F)
	for _i in 70:
		_frame(F)
	check_eq(_release(0.500), 1.4, "a stall before release never passes max_charge_time")
	setup()
	_press(F)
	_frame(1.500)
	check_eq(timer.held, 1.4, "a stall mid-hold never passes max_charge_time")


func test_release_before_any_tick_holds_nothing() -> void:
	clk.advance(F)
	timer.press()
	check_eq(_release(0.300), 0.0, "press and release in one frame: no charge, as before")


func test_engine_time_only_ignores_the_wall_clock() -> void:
	ChargeTimer.use_wall_clock = false
	_press(F)
	_frame(F)
	check_almost(_release(0.2503), 2.0 * F, EXACT, "--fixed-fps harnesses follow engine time only")
	setup()
	ChargeTimer.use_wall_clock = false
	_press(F)
	_frame(0.250)
	check_almost(timer.held, F + _cap(), EXACT, "no wall twin in engine-time mode")
