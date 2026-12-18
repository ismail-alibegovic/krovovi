extends Node
## The charge clock under long frames. Godot caps one process delta at
## max_physics_steps_per_frame / physics_ticks_per_second, so Game keeps a
## wall-clock twin of the hold and uses it only once a delta reaches the cap.
## Checks that frames under the cap use the plain sum of deltas (so every
## --fixed-fps harness stays deterministic even when the host is slow), that a
## capped frame keeps the time the key was really held without counting it
## twice, and that the hold still clamps at the maximum charge. Ranked takes
## its hold from the input timestamps on release (Ranked replay parity suite).

var _failures := 0
var _checks := 0
var game: Game
const STEP := 1.0 / 60.0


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


func _fresh_run() -> void:
	game.start_run("main", 0)
	game.set_view_size(Vector2(720, 1280))
	for _i in 20:
		game._process(STEP)


func _run() -> void:
	Save.save_path = "user://test_charge_clock.cfg"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Save.set_value("haptics_on", false)
	game = preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	for _i in 2:
		await get_tree().process_frame
	game.set_process(false)
	var cap := float(Engine.max_physics_steps_per_frame) / float(Engine.physics_ticks_per_second)

	# 1. A slow host: every frame takes 3x its delta of wall time. The hold must
	#    still be the exact sum of deltas.
	_fresh_run()
	key(true)
	var expected := 0.0
	for _i in 30:
		OS.delay_msec(50)
		game._process(STEP)
		expected += STEP
	check(game.state == Game.State.CHARGING, "still charging after 30 slow frames")
	check(game._hold == expected, "frames under the cap use the plain delta sum (%.6f vs %.6f)" % [game._hold, expected])
	key(false)
	game.stop_run()

	# 2. A long frame on a real-time loop (each frame takes its delta of wall
	#    time): the engine reports the capped delta, the key was held for
	#    300 ms of wall time across it.
	_fresh_run()
	key(true)
	for _i in 10:
		OS.delay_msec(17)
		game._process(STEP)
	var before := game._hold
	OS.delay_msec(300)
	game._process(cap)
	var gained := game._hold - before
	check(gained >= 0.29, "a capped frame keeps the 300 ms really held (gained %.3f s)" % gained)
	check(gained <= 0.40, "a capped frame does not count it twice (gained %.3f s)" % gained)
	var after := game._hold
	for _i in 5:
		OS.delay_msec(17)
		game._process(STEP)
	check(absf(game._hold - after - 5.0 * STEP) < 0.008, "after the long frame the hold goes on in deltas (%.4f)" % (game._hold - after))
	key(false)
	game.stop_run()

	# 3. The cap never pushes the hold past the maximum charge.
	_fresh_run()
	key(true)
	game._process(STEP)
	OS.delay_msec(int(game.tuning.max_charge_time * 1000.0) + 200)
	game._process(cap)
	check(game._hold == game.tuning.max_charge_time, "hold clamps at max_charge_time (%.3f)" % game._hold)
	key(false)
	game.stop_run()

	game.queue_free()
	for _i in 2:
		await get_tree().process_frame
	print("CHARGE_CLOCK: %d checks, %d failed" % [_checks, _failures])
	TestExit.quit(self, 0 if _failures == 0 else 1)
