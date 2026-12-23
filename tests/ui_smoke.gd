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
	_check(main.menu._play_btn.text == Loc.t("menu.journey"), "Menu offers Journey in Classic's place")
	_check(main.menu._journey_note.text == Loc.t("menu.journey_progress", [0, 180, 0, 60]), "Menu shows Journey star and level totals")
	main.menu.journey_pressed.emit()
	_check(main.journey_screen.is_open() and main.journey_screen.selected_number == 1, "Journey opens on level 1")
	_check(main.journey_screen._bonus_btn.disabled, "Bonus button must start locked")
	_check(not main.journey_screen._classic_btn.disabled, "Classic stays playable from Journey")
	_check(not main.journey_screen._play_btn.disabled and main.journey_screen._title.text == Loc.t("journey.sarajevo.01.title"), "Level 1 is open")
	main.journey_screen._on_level_selected(2)
	_check(main.journey_screen._play_btn.disabled and main.journey_screen._locked_note.visible, "Level 2 starts locked")
	_check(not main.journey_screen._city_tabs[1].disabled and not main.journey_screen._city_tabs[2].disabled, "All three city tabs are open")
	main.journey_screen._select_city("istanbul")
	_check(main.journey_screen.city == "istanbul" and main.journey_screen._play_btn.disabled and main.journey_screen._locked_note.text == Loc.t("journey.chapter_locked", ["Sarajevo"]), "Istanbul waits for the Sarajevo chapter")
	_check(main.journey_screen._map.nodes.size() == 20 and main.journey_screen._map.remaining == 0, "Istanbul lays out 20 stops")
	_check(main.journey_screen._subheading.text == Loc.t("journey.map_subtitle", ["II", "Istanbul"]).to_upper(), "Map subtitle names the chapter numeral and city")
	main.journey_screen.journal_pressed.emit()
	_check(main.journal_screen.is_open() and main.journal_screen._art.sealed and main.journal_screen._sealed_note.text == Loc.t("journal.sealed", ["A Letter from Istanbul"]), "Journal follows the selected city")
	main.journal_screen.close_immediately()
	main.journey_screen._select_city("sarajevo")
	main.journey_screen._on_level_selected(2)
	await get_tree().process_frame
	await get_tree().process_frame
	var js := main.journey_screen
	_check(js._sheet.position.y > js._scroll.position.y + 120.0 and js._sheet.position.y + js._sheet_box.get_combined_minimum_size().y <= main.size.y, "Journey level sheet fits below the map")
	_check(js._play_btn.size.y >= 80.0 and js._back_btn.size.x >= 64.0, "Journey touch targets stay large")
	_check(js._map.nodes.size() == 20 and js._map.remaining == 0, "Map lays out all 20 levels and no future slots")
	var p2 := js._map.node_position(1)
	_check(js._map.node_at(p2) == 2 and js._map.node_at(Vector2(-500, -500)) == 0, "Map hit-tests its medallions")
	_check(js.z_index > main.game.shadow.z_index, "Full-screen Journey pages sit above the world (incl. cat shadow)")
	main.journey_screen.journal_pressed.emit()
	_check(main.journal_screen.is_open() and main.journal_screen.city == "sarajevo" and main.journal_screen._art.sealed and not main.journal_screen._open_btn.visible, "Journal shows a sealed postcard")
	_check(main.journal_screen._sealed_note.text == Loc.t("journal.sealed", ["A Letter from Sarajevo"]) and not main.journal_screen._ahead.visible, "Journal points at the chapter finale and hides the coming-soon note")
	var j_back := main.journal_screen._back_btn
	_check(j_back.visible and j_back.position.x >= 0.0 and j_back.position.x + j_back.size.x <= main.size.x and j_back.size.x <= 80.0, "Journal back button stays visible and inside viewport bounds")
	main.journal_screen.close_immediately()
	main.journey_screen.close_immediately()
	_check(not main.sarajevo_horizon.visible, "Sarajevo horizon stays hidden in the menu")
	main.menu.challenges_pressed.emit()
	_check(main.challenge_screen.is_open(), "Challenges opens")
	main.challenge_screen._set_tab("stats")
	_check(main.challenge_screen._rows.runs.text == Loc.t("challenge.stat.runs", [0]), "Local stats bind to inventory")
	main.challenge_screen._set_tab("achievements")
	_check(main.challenge_screen._achievement_rows.size() == 16, "Achievement list renders each entry")
	main.challenge_screen.close_immediately()
	_check(main.journey_screen._bonus_note.text == Loc.t("menu.bonus_requirement"), "Show the unlock requirement")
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
	main.journey_screen.show_screen()
	_check(not main.journey_screen._bonus_btn.disabled, "Bonus button must unlock after finishing main")
	_check(main.journey_screen._bonus_note.text == Loc.t("menu.bonus_record", [0]), "Bonus should show its own empty record")
	main.journey_screen.bonus_pressed.emit()
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "bonus" and main.hud._progress_label.text == Loc.t("hud.progress", [0, 6]), "Bonus button must start a separate six-jump run")
	_check(main.sarajevo_horizon.visible, "Sarajevo horizon shows in Bonus (street under every route)")
	_check(main.backdrop.is_sky_fade_enabled() and main.game.city_ground() != null, "Bonus runs over the continuous street")
	main._on_result_action("play_again")
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "bonus" and main.hud._progress_label.text == Loc.t("hud.progress", [0, 6]), "Retry must preserve bonus route")
	await main._show_menu()
	# Journey: a level runs on the shared route code with its own façades,
	# finishes into the star card, unlocks the next level and survives reload.
	main._start_journey("sarajevo_02")
	await get_tree().create_timer(0.3).timeout
	_check(main.game.route_id != "journey", "A locked level cannot be started")
	await get_tree().create_timer(0.6).timeout
	main._start_journey("sarajevo_01")
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "journey" and main.game.journey_level.id == &"sarajevo_01", "Level 1 starts")
	_check(main.hud._progress_label.text == Loc.t("hud.progress", [0, 6]), "Level 1 has six jumps")
	_check(main.game.landing_relief() == Game.EARLY_EDGE_RELIEF, "First Paws reuses the Classic opening relief")
	_check(main.sarajevo_horizon.visible and main.game.city_ground() != null, "Journey runs over the Sarajevo street")
	_check(main.game.rooftops[0].sarajevo_facade == Rooftop.SarajevoFacade.MAHALA, "Level façades come from level data")
	_check(main.hud._best_score == 0, "HUD best is the level's own record, not Classic's")
	main.game.score.score = 13
	main.game.score.perfects = 5
	main.game.score.best_streak = 3
	main.game.index = 6
	main.game._finish_run("complete", true)
	await get_tree().process_frame
	_check(main.journey_result.is_open() and not main.completion.is_open(), "Journey completion shows the star card")
	_check(main.journey_result._stars[0].earned and main.journey_result._stars[1].earned and main.journey_result._stars[2].earned, "Three stars for a strong run")
	_check(main.journey_result._next_btn.visible and not main.journey_result._postcard_btn.visible, "Next level is offered")
	_check(JourneyBook.is_unlocked(Collection.journey(), JourneyCatalog.level("sarajevo_02")), "Level 2 unlocked")
	_check(Save.best_score("main") == 36, "Journey leaves the Classic record alone")
	Collection.ledger.read()
	_check(JourneyBook.stars(Collection.journey(), "sarajevo_01") == 3, "Stars persist through a reload")
	main._on_journey_action("next")
	await get_tree().create_timer(0.8).timeout
	_check(main.game.route_id == "journey" and main.game.journey_level.id == &"sarajevo_02" and not main.journey_result.is_open(), "Next level starts level 2")
	_check(main.hud.journey.visible and main.hud.journey.level == main.game.journey_level and not main.hud._progress_label.visible, "Journey HUD strip replaces the roof counter")
	_check(main.backdrop.atmosphere() == main.game.journey_level.atmosphere and main.backdrop.atmosphere().mood == "mahala", "Level 2 brings its own sky")
	main.game.score.perfects = 3
	main.game.index = 2
	main.game._emit_score()
	_check(main.hud.journey.goal_met(0) and main.hud.journey.chip_text(0) == Loc.t("hud.goal.perfects", [3, 3]), "HUD chip tracks Perfect progress")
	main.game._finish_run("fall", true)
	await get_tree().process_frame
	_check(main.journey_result.is_open() and main.journey_result.mode == "fall" and not main.game_over.is_open(), "A Journey fall stays on the Journey card")
	_check(main.journey_result._retry_btn.visible and not main.journey_result._next_btn.visible and main.journey_result._progress_line.visible, "Fall card offers Try again and shows progress")
	main._on_journey_action("levels")
	await get_tree().create_timer(0.9).timeout
	_check(main.menu.visible and main.journey_screen.is_open() and main.journey_screen.selected_number == 2, "Levels returns to the chapter at level 2")
	# Level 5 is a chapter milestone; the postcard waits at level 20.
	var level5 := JourneyCatalog.level("sarajevo_05")
	var unlock := Collection.ledger.state.duplicate(true)
	for n in [2, 3, 4]:
		JourneyBook.record(unlock, JourneyCatalog.level("sarajevo_0%d" % n), {"completed": true, "score": 10, "perfects": 0, "streak": 0})
	_check(Collection.ledger.commit(unlock), "Seed levels 2-4 as cleared")
	main.journey_screen.close_immediately()
	main._start_journey("sarajevo_05")
	await get_tree().create_timer(0.8).timeout
	_check(main.game.journey_level == level5, "Level 5 starts once level 4 is cleared")
	# Regression: long Journey routes used to push far roofs past the cat's
	# z-index (1000), so the cat vanished on the last few rooftops.
	var roof_top := 0
	for roof: Rooftop in main.game.rooftops:
		roof_top = maxi(roof_top, roof.z_index)
	_check(roof_top < main.game.shadow.z_index and main.game.shadow.z_index < main.game.cat.z_index and main.game.shadow.z_index < main.pause_menu.z_index, "Shadow draws above roofs and strictly below cat and UI (roof %d, shadow %d, cat %d, pause %d)" % [roof_top, main.game.shadow.z_index, main.game.cat.z_index, main.pause_menu.z_index])
	main.game.score.score = 12
	main.game.index = 10
	main.game._finish_run("complete", true)
	await get_tree().process_frame
	_check(main.journey_result._next_btn.visible and not main.journey_result.has_postcard(), "Level 5 is a milestone, not the finale")
	main._on_journey_action("levels")
	await get_tree().create_timer(0.9).timeout
	_check(main.journey_screen.is_open() and main.journey_screen.city == "sarajevo", "Milestone returns to the Sarajevo map")
	var finale_unlock := Collection.ledger.state.duplicate(true)
	for n in range(5, 20):
		JourneyBook.record(finale_unlock, JourneyCatalog.level("sarajevo_%02d" % n), {"completed": true, "score": 10, "perfects": 0, "streak": 0})
	_check(Collection.ledger.commit(finale_unlock), "Seed levels 5-19 as cleared")
	main.journey_screen.close_immediately()
	main._start_journey("sarajevo_20")
	await get_tree().create_timer(0.8).timeout
	_check(main.game.journey_level == JourneyCatalog.level("sarajevo_20"), "Finale starts once level 19 is cleared")
	main.game.score.score = 17
	main.game.index = 10
	main.game._finish_run("complete", true)
	await get_tree().process_frame
	_check(main.journey_result.has_postcard() and main.journey_result._postcard_btn.visible and not main.journey_result._next_btn.visible, "Finale announces the postcard")
	_check(main.journey_result._subtitle.text == Loc.t("journey.chapter_complete", ["Sarajevo"]), "Finale marks the chapter")
	main._on_journey_action("postcard")
	_check(main.postcard_screen.is_open() and main.postcard_screen._title.text == Loc.t("postcard.sarajevo.title"), "Postcard opens")
	_check(main.postcard_screen._caption.text == Loc.t("postcard.caption", ["Sarajevo"]).to_upper(), "Postcard caption names its city")
	main.postcard_screen.turn_over()
	_check(main.postcard_screen._view.show_back and main.postcard_screen._turn.text == Loc.t("postcard.turn_front"), "Postcard turns over to the letter")
	main.postcard_screen.close_immediately()
	main.journal_screen.show_journal("sarajevo")
	_check(not main.journal_screen._art.sealed and main.journal_screen._open_btn.visible, "Journal holds the postcard")
	_check(main.journal_screen._levels.text == Loc.t("journal.levels", [20, 20]), "Journal counts cleared levels")
	main.journal_screen.close_immediately()
	_check(main.journal_screen._memories.size() == 20 and main.journal_screen._memories[0].text.contains(Loc.t("journal.memory.sarajevo_01")) and main.journal_screen._memories[19].text.contains(Loc.t("journal.memory.sarajevo_20")), "Journal writes a memory per cleared level")
	await main._show_menu()
	_check(main.backdrop.atmosphere() == null and not main.journey_scenery.visible and not main.journey_ambience.visible, "Menu returns to the shared dusk")
	_check(JourneyBook.total_cleared(Collection.journey()) == 20, "Sarajevo chapter counts 20 cleared levels")
	_check(main.menu._journey_note.text == Loc.t("menu.journey_progress", [JourneyBook.total_stars(Collection.journey()), 180, 20, 60]), "Menu progress follows the journey totals")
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
	# New commercial UI smoke: Shop, Daily Gift, and Trails tab.
	main.menu.shop_pressed.emit()
	_check(main.shop_screen.is_open() and main.shop_screen._sku_buttons.size() == KrovoviStoreCatalog.SKU_ORDER.size(), "Shop opens and lists all commercial SKUs")
	main.shop_screen.close_immediately()
	main.menu.daily_gift_pressed.emit()
	_check(main.daily_reward_screen.is_open() and main.daily_reward_screen._claim_btn.visible, "Daily gift opens with Day 1 ready to claim")
	var balance_before := Collection.balance()
	main.daily_reward_screen._on_action("claim")
	_check(Collection.balance() == balance_before + 15, "Claiming Day 1 daily gift adds 15 coins")
	main.daily_reward_screen.close_immediately()
	main.menu.collection_pressed.emit()
	await get_tree().process_frame
	main.collection_screen._select_group("trail")
	_check(main.collection_screen.group == "trail" and main.collection_screen.current_item == "none", "Collection opens the new Trails tab")
	var col_tabs := main.collection_screen._tabs
	var col_tabs_ok := col_tabs.size() == 4
	for i in range(col_tabs.size() - 1):
		if col_tabs[i].position.x + col_tabs[i].size.x > col_tabs[i + 1].position.x + 0.5:
			col_tabs_ok = false
	_check(col_tabs_ok and col_tabs[col_tabs.size() - 1].position.x + col_tabs[col_tabs.size() - 1].size.x <= main.size.x, "Collection category tabs fit without overlap or overflow")
	main.collection_screen.close_immediately()
	main._open_journey()
	await get_tree().process_frame
	var j_tabs := main.journey_screen._city_tabs
	var j_tabs_ok := j_tabs.size() == 3
	for i in range(j_tabs.size() - 1):
		if j_tabs[i].position.x + j_tabs[i].size.x > j_tabs[i + 1].position.x + 0.5:
			j_tabs_ok = false
	_check(j_tabs_ok and j_tabs[j_tabs.size() - 1].position.x + j_tabs[j_tabs.size() - 1].size.x <= main.size.x, "Journey city tabs fit without overlap or overflow")
	main.journey_screen.close_immediately()
	# Dedicated Settings screen & Reduced Motion persistence.
	main.menu.settings_pressed.emit()
	_check(main.settings_screen.is_open(), "Settings modal opens from MainMenu gear")
	Save.set_value("reduced_motion", true, true)
	_check(UiTokens.reduced_motion() and UiTokens.motion_scale() == 0.0, "Reduced motion preference updates UiTokens immediately")
	Save.set_value("reduced_motion", false, true)
	main.settings_screen.close_immediately()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.save_path))
	print("UI_SMOKE: %d checks, %d failed" % [checks, failures])
	TestExit.quit(self, 1 if failures else 0)
