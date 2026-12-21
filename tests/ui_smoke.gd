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
	Collection.ledger.path = "user://ui_smoke_m2"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Loc.set_language("en")
	var main := preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	_check(main.menu._bonus_btn.disabled, "Bonus button must start locked")
	_check(not main.sarajevo_horizon.visible, "Sarajevo horizon stays hidden in the menu")
	main.menu.challenges_pressed.emit()
	_check(main.challenge_screen.is_open(), "Challenges opens")
	main.challenge_screen._set_tab("stats")
	_check(main.challenge_screen._rows.runs.text == Loc.t("challenge.stat.runs", [0]), "Local stats bind to inventory")
	main.challenge_screen._set_tab("achievements")
	_check(main.challenge_screen._achievement_rows.size() == 16, "Achievement list renders each entry")
	main.challenge_screen.close_immediately()
	_check(main.menu._bonus_note.text == Loc.t("menu.bonus_requirement"), "Show the unlock requirement")
	main.menu.collection_pressed.emit()
	var screen := main.collection_screen
	_check(screen.is_open() and screen.current_item == "sarajevo", "Collection starts on free Sarajevo")
	_check(screen._heading.text == Loc.t("collection.heading"), "Collection has a separate title")
	_check(screen._balance.text == Loc.t("collection.wallet", [0]), "Collection displays the regular balance separately")
	_check(screen._state.text == Loc.t("collection.selected"), "Selected city has a readable state")
	screen._move(1)
	_check(screen.current_item == "istanbul" and screen._use.disabled, "Istanbul has a locked preview")
	_check(screen._state.text == Loc.t("collection.locked"), "Locked preview gives a textual status")
	await get_tree().process_frame
	_check(screen.size.y < 930.0 or screen._preview.size.y >= 282.0, "Portrait preview reserves space for city art")
	screen._move(1)
	_check(screen.current_item == "paris" and screen._use.disabled, "Paris has a locked preview")
	screen._select_group("cat")
	screen._move(1)
	_check(screen.current_item == "orange" and screen._cat_view.visible and screen._use.disabled, "Locked cat can be previewed")
	Collection.ledger.settle(Collection.reserve_run(), 18)
	screen.refresh_texts()
	_check(not screen._use.disabled, "Enough coins enables purchase")
	screen._on_action("use")
	_check(Collection.selected("cat") == "orange" and Collection.balance() == 0, "Cat purchase debits and equips once")
	screen.close_immediately()
	var ad_lab := main.ad_lab
	ad_lab.present()
	await get_tree().process_frame
	_check(ad_lab._product_heading.visible and not ad_lab._selection.visible, "Test shop initially lists extras")
	ad_lab._choose("city_pack")
	_check(ad_lab._selection.visible and "Premium cities" in ad_lab._selection.text, "Purchase confirmation names its test product")
	_check(not ad_lab._product_heading.visible and ad_lab._buttons["confirm"].visible, "Confirm test purchase uses the existing single-product view")
	ad_lab._choose("back")
	_check(ad_lab._product_heading.visible and not ad_lab._selection.visible, "Back returns to the existing shop list")
	ad_lab.close_immediately()
	await main._start_run()
	_check(main.sarajevo_horizon.visible and main.sarajevo_horizon.get_parent() == main.backdrop, "Sarajevo horizon shows in Classic")
	_check(main.backdrop.is_sky_fade_enabled() and main.backdrop.material != null, "Sarajevo backdrop fades into the ground in Classic")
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
	_check(not main.sarajevo_horizon.visible, "Sarajevo horizon hides on return to menu")
	_check(not main.backdrop.is_sky_fade_enabled() and main.backdrop.material == null, "Sarajevo backdrop fade resets in the menu")
	_check(not main.menu._bonus_btn.disabled, "Bonus button must unlock after finishing main")
	_check(main.menu._bonus_note.text == Loc.t("menu.bonus_record", [0]), "Bonus should show its own empty record")
	main.menu.bonus_pressed.emit()
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "bonus" and main.hud._progress_label.text == Loc.t("hud.progress", [0, 6]), "Bonus button must start a separate six-jump run")
	_check(main.sarajevo_horizon.visible, "Sarajevo horizon shows in Bonus (street under every route)")
	_check(main.backdrop.is_sky_fade_enabled() and main.game.city_ground() != null, "Bonus runs over the continuous street")
	main._on_result_action("play_again")
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "bonus" and main.hud._progress_label.text == Loc.t("hud.progress", [0, 6]), "Retry must preserve bonus route")
	await main._show_menu()
	_check(Collection.choose("city", "sarajevo"), "Free Sarajevo can be selected for Endless")
	main._start_endless()
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "endless" and main.game.city_id == "sarajevo", "Endless starts in selected Sarajevo")
	_check(is_instance_valid(main.game.city_ground()) and main.game.city_ground().houses.size() >= 4, "Sarajevo ground follows nearby Endless roofs")
	_check(main.sarajevo_horizon.visible and main.backdrop.is_sky_fade_enabled(), "Sarajevo horizon blend is enabled in Endless")
	var initial_ground_roofs: int = main.game.city_ground().houses.size()
	main.game.index = 1
	_check(main.game._advance_endless(), "Endless can advance while updating Sarajevo ground")
	var steps: Array = main.game.city_ground().houses.map(func(h: Dictionary) -> int: return int(h.step))
	_check(main.game.city_ground().houses.size() >= initial_ground_roofs and int(steps.max()) >= main.game.index + 4, "Sarajevo ground streams with newly visible Endless roofs")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.save_path))
	print("UI_SMOKE: %d checks, %d failed" % [checks, failures])
	TestExit.quit(self, 1 if failures else 0)
