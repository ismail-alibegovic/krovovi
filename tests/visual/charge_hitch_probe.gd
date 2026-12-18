extends Node
## Real-engine companion to tools/fps_charge_study.gd: runs the Game on the
## real frame loop (no --fixed-fps), presses and releases Space by wall clock
## and injects long frames, then compares the hold the game measured with the
## time the key was actually held. Not part of tools/run_tests.sh: it depends
## on host timing by design.
##
##   godot --headless --max-fps 60 --path . res://tests/visual/charge_hitch_probe.tscn

const HOLD_MS := 900
const REPEATS := 6
## [name, hitch every N frames (0 = never), hitch ms]
const SCENARIOS := [
	["60 fps steady", 0, 0],
	["60 fps + 250 ms hitch every 15 frames", 15, 250],
	["60 fps + 120 ms hitch every 10 frames", 10, 120],
	["~6 fps (160 ms every frame)", 1, 160],
]

var game: Game
var _hitch_every := 0
var _hitch_ms := 0
var _frame := 0
var _pressed_at := -1
var _released_at := -1
var _game_press_at := -1
var _game_release_at := -1


func _ready() -> void:
	process_priority = -100
	call_deferred("_run")


func _process(_delta: float) -> void:
	_frame += 1
	if _hitch_every > 0 and _frame % _hitch_every == 0:
		OS.delay_msec(_hitch_ms)


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = down
	Input.parse_input_event(event)


func _run() -> void:
	Save.save_path = "user://test_charge_hitch_probe.cfg"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Save.set_value("haptics_on", false)
	game = preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	game.input.pressed.connect(func(): _game_press_at = Time.get_ticks_usec())
	game.input.released.connect(func(): _game_release_at = Time.get_ticks_usec())
	print("CHARGE_HITCH_PROBE hold=%d ms delta_cap=%.4f s" % [HOLD_MS, float(Engine.max_physics_steps_per_frame) / Engine.physics_ticks_per_second])
	for scenario in SCENARIOS:
		_hitch_every = 0
		var errors: Array[float] = []
		var seen: Array[float] = []
		for rep in REPEATS:
			game.start_run("main", 0)
			game.set_view_size(Vector2(720, 1280))
			for _i in 20 + rep * 3:
				await get_tree().process_frame
			_hitch_every = scenario[1]
			_hitch_ms = scenario[2]
			_game_press_at = -1
			_game_release_at = -1
			_pressed_at = Time.get_ticks_usec()
			key(true)
			while Time.get_ticks_usec() - _pressed_at < HOLD_MS * 1000:
				await get_tree().process_frame
			_released_at = Time.get_ticks_usec()
			key(false)
			while _game_release_at < 0:
				await get_tree().process_frame
			_hitch_every = 0
			var finger := (_released_at - _pressed_at) / 1000.0
			var handled := (_game_release_at - _game_press_at) / 1000.0
			var measured := game._hold * 1000.0
			errors.append(measured - finger)
			seen.append(handled - finger)
			game.stop_run()
			await get_tree().process_frame
		errors.sort()
		print("PROBE %-40s game hold - key hold: min %+7.1f ms  median %+7.1f ms  max %+7.1f ms | event clock (Ranked) median %+7.1f ms" % [
			scenario[0], errors[0], errors[errors.size() / 2], errors.back(), seen[seen.size() / 2]])
	game.queue_free()
	await get_tree().process_frame
	TestExit.quit(self, 0)
