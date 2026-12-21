extends Node
## Charge timing on the real engine loop with real input events.
##
## No --fixed-fps and no controlled clock: Godot computes every delta, input
## is buffered and dispatched at the start of the next frame, and stalls are
## real OS.delay_msec calls placed exactly where they hurt:
##
##  * mid-hold: a node that processes before the Game sleeps, so the next
##    delta reaches Godot's cap (8/60 s) and the wall twin must keep the time;
##  * before release: this node processes after the Game, queues the key-up
##    and then sleeps, so the release is handled at the start of the next
##    frame before any charge tick has seen the stall.
##
## The reference is the time between the Game's press and release handlers
## (the clock Ranked uses). Tolerances are a frame of timing slack, far below
## the 230 ms the RC1 clock lost before a release. Host-timing dependent by
## design; deterministic coverage is tests/charge_timing.gd.
##
##   godot --headless --max-fps 60 --path . res://tests/charge_realtime.tscn

const SLACK_MS := 22.0
## [name, frames held, mid-hold stall frame (-1 none), mid ms, stall before release ms]
const SCENARIOS := [
	["steady", 40, -1, 0, 0],
	["250 ms stall mid-hold", 40, 18, 250, 0],
	["250 ms stall before release", 3, -1, 0, 250],
	["120 ms stall before release", 25, -1, 0, 120],
	["stalls mid-hold and before release", 30, 12, 300, 200],
]

var game: Game
var _failures := 0
var _checks := 0
var _early: Node
var _frames := 0
var _hold_frames := 0
var _release_stall_ms := 0
var _mid_frame := -1
var _mid_ms := 0
var _charging_frames := 0
var _released := false
var _press_us := -1
var _release_us := -1


class EarlyStall:
	extends Node
	var stall_ms := 0

	func _process(_delta: float) -> void:
		if stall_ms > 0:
			OS.delay_msec(stall_ms)
			stall_ms = 0


func _ready() -> void:
	process_priority = 100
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


func _process(_delta: float) -> void:
	if game == null or _hold_frames <= 0 or _released:
		return
	if game.state != Game.State.CHARGING:
		return
	_charging_frames += 1
	if _charging_frames == _mid_frame:
		_early.stall_ms = _mid_ms
	if _charging_frames >= _hold_frames:
		_released = true
		key(false)
		if _release_stall_ms > 0:
			OS.delay_msec(_release_stall_ms)


func _run() -> void:
	ChargeTimer.use_wall_clock = true
	Save.save_path = "user://test_charge_realtime.cfg"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Save.set_value("haptics_on", false)
	_early = EarlyStall.new()
	_early.process_priority = -100
	add_child(_early)
	game = preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	game.input.pressed.connect(func() -> void: _press_us = Time.get_ticks_usec())
	game.input.released.connect(func() -> void: _release_us = Time.get_ticks_usec())
	for scenario: Array in SCENARIOS:
		game.start_run("main", 0)
		game.set_view_size(Vector2(720, 1280))
		for _i in 30:
			await get_tree().process_frame
		_press_us = -1
		_release_us = -1
		_charging_frames = 0
		_released = false
		_hold_frames = scenario[1]
		_mid_frame = scenario[2]
		_mid_ms = scenario[3]
		_release_stall_ms = scenario[4]
		key(true)
		var waited := 0
		while game.state != Game.State.AIRBORNE and waited < 600:
			await get_tree().process_frame
			waited += 1
		_hold_frames = 0
		var name: String = scenario[0]
		check(game.state == Game.State.AIRBORNE and _press_us > 0 and _release_us > 0, "%s: the real release launched a jump" % name)
		var handlers := (_release_us - _press_us) / 1000.0
		var hold := game.last_launch_hold * 1000.0
		var expected := minf(handlers, game.tuning.max_charge_time * 1000.0)
		print("CHARGE_REALTIME %-36s game %7.1f ms  handlers %7.1f ms  diff %+6.1f ms  stall_added %6.1f ms" % [
			name, hold, handlers, hold - expected, game.charge_timer.stall_added * 1000.0])
		check(absf(hold - expected) <= SLACK_MS, "%s: hold %.1f ms is the handler time %.1f ms" % [name, hold, expected])
		if int(scenario[4]) > 0:
			check(game.charge_timer.stall_added > 0.0, "%s: the release counted the stall" % name)
		else:
			check(game.charge_timer.stall_added == 0.0, "%s: a normal release adds nothing" % name)
		# The frames after the release never change the launched hold.
		var launched := game.last_launch_hold
		for _i in 3:
			await get_tree().process_frame
		check(game.last_launch_hold == launched, "%s: no double count after the release" % name)
		game.stop_run()
		await get_tree().process_frame
	game.queue_free()
	await get_tree().process_frame
	print("CHARGE_REALTIME: %d checks, %d failed" % [_checks, _failures])
	TestExit.quit(self, 0 if _failures == 0 else 1)
