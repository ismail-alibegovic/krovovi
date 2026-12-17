extends Node
## UI bindings in a real scene, with its own save. Physics is covered separately.

var failures := 0
var checks := 0


func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Save.save_path = "user://krovovi_ui_smoke.cfg"
	Save.reset_all()
	Loc.set_language("en")
	var main := preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	_check(main.menu._bonus_btn.disabled, "Bonus button must start locked")
	_check(main.menu._bonus_note.text == Loc.t("menu.bonus_requirement"), "Show the unlock requirement")
	await main._start_run()
	_check(main.hud._progress_label.text == Loc.t("hud.progress", [0, 12]), "HUD must start from 0/12")
	main.game.progress_changed.emit(4, 12, 2)
	_check(main.hud._progress_label.text == Loc.t("hud.progress", [4, 12]), "HUD must follow the game signal")
	for reason in ["too_short", "too_far", "missed_edge"]:
		main._on_run_ended("fall", {"jumps": 4, "total_jumps": 12, "perfects": 2, "score": 6, "best": 9, "new_record": false, "failure_reason": reason})
		_check(main.game_over._title.text == Loc.t("failure." + reason), "Wrong game-over title for " + reason)
		_check(main.game_over._progress.text == Loc.t("result.progress", [4, 12, 2]), "Wrong game-over route stats")
		_check(main.game_over._score_value.text == "6" and main.game_over._best_value.text == "9", "Current and best score must remain distinct")
		main.game_over.close_immediately()
	Save.submit_run(36, 12, true)
	main._on_run_ended("complete", {"score": 36, "best": 36, "jumps": 12, "perfects": 12, "total_jumps": 12, "new_record": true})
	_check(main.completion._record_chip.visible, "A new personal best must be visible")
	_check(main.completion._progress_label.text == Loc.t("result.roofs", [12, 12]), "Completion must show route length")
	_check(main.completion._perfect_label.text == Loc.t("complete.perfects", [12, 12]), "Completion must show perfect jumps")
	await main._show_menu()
	_check(not main.menu._bonus_btn.disabled, "Bonus button must unlock after finishing main")
	_check(main.menu._bonus_note.text == Loc.t("menu.bonus_record", [0]), "Bonus should show its own empty record")
	main.menu.bonus_pressed.emit()
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "bonus" and main.hud._progress_label.text == Loc.t("hud.progress", [0, 6]), "Bonus button must start a separate six-jump run")
	main._on_result_action("play_again")
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "bonus" and main.hud._progress_label.text == Loc.t("hud.progress", [0, 6]), "Retry must preserve bonus route")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.save_path))
	print("UI_SMOKE: %d checks, %d failed" % [checks, failures])
	get_tree().quit(1 if failures else 0)
