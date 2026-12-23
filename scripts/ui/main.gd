class_name Main
extends Control
## Application shell: owns the dusk backdrop, the gameplay world, the HUD, the
## menu and the modal overlays, and routes the signals between them. It also
## handles pause on focus loss, safe-area margins and web audio unlocking.

const GAME_SCENE := preload("res://scenes/gameplay/game.tscn")
const MENU_SCENE := preload("res://scenes/ui/main_menu.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const PAUSE_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const GAME_OVER_SCENE := preload("res://scenes/ui/game_over_screen.tscn")
const COMPLETE_SCENE := preload("res://scenes/ui/completion_screen.tscn")
const SARAJEVO_HORIZON := preload("res://scripts/gameplay/sarajevo_horizon.gd")
const CITY_SKYLINE := preload("res://scripts/gameplay/city_skyline.gd")

var backdrop: Backdrop
var sarajevo_horizon: Node2D
## Decorative far horizons, one per city, all children of the Backdrop. Only
## the active city's horizon is ever visible (see _sync_city_horizon).
var city_horizons: Dictionary = {}
var game: Game
var hud: Hud
var menu: MainMenu
var pause_menu: PauseMenu
var settings_screen: SettingsScreen
var game_over: GameOverScreen
var completion: CompletionScreen
var collection_screen: CollectionScreen
var challenge_screen: ChallengeScreen
var share_screen: ShareScreen
var shop_screen: ShopScreen
var daily_reward_screen: DailyRewardScreen
var ad_lab: MonetizationScreen
var _break_wait := false
var online_screen: OnlineScreen
var journey_screen: JourneyScreen
var journey_result: JourneyResultScreen
var journal_screen: JournalScreen
var postcard_screen: PostcardScreen
var v2_chapter_screen: V2ChapterScreen
var v2_result_screen: V2ResultScreen
var _next_ranked: Dictionary = {}
var _share_result: Dictionary = {}
var _friend_seed := -1
var fade: ColorRect
## Journey landmarks (behind the street, in the Backdrop) and ambient motes
## (over the world, under the HUD); idle outside Journey levels.
var journey_scenery: JourneyScenery
var journey_ambience: JourneyAmbience

var _route_id: String = "main"
var _busy: bool = false
var _pause_after_transition := false
var _gesture_done: bool = false
var _js_visibility: Variant = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	backdrop = Backdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	sarajevo_horizon = SARAJEVO_HORIZON.new()
	sarajevo_horizon.name = "SarajevoHorizon"
	sarajevo_horizon.visible = false
	backdrop.add_child(sarajevo_horizon)
	city_horizons["sarajevo"] = sarajevo_horizon

	game = GAME_SCENE.instantiate() as Game
	game.name = "Game"
	add_child(game)
	game.visible = false
	journey_scenery = JourneyScenery.new()
	journey_scenery.name = "JourneyScenery"
	backdrop.add_child(journey_scenery)
	journey_ambience = JourneyAmbience.new()
	journey_ambience.name = "JourneyAmbience"
	journey_ambience.z_index = 1500
	add_child(journey_ambience)

	# The gameplay world uses z-indices (roofs ~120..880, shadow 990, cat 1000, FX 1100),
	# so every UI layer sits cleanly above them in the same canvas.
	const UI_Z := 2000
	const OVERLAY_Z := 2100
	const FADE_Z := 3000
	const PAGE_Z := 2950

	hud = HUD_SCENE.instantiate() as Hud
	hud.name = "Hud"
	hud.z_index = UI_Z
	add_child(hud)
	hud.visible = false
	hud.pause_pressed.connect(_open_pause)
	hud.v2_bar.branch_chosen.connect(func(use_alt: bool) -> void: game.set_v2_branch(use_alt))

	menu = MENU_SCENE.instantiate() as MainMenu
	menu.name = "MainMenu"
	menu.z_index = UI_Z
	add_child(menu)
	menu.journey_pressed.connect(_open_journey)
	menu.endless_pressed.connect(_start_endless_selected)
	menu.v2_pressed.connect(_open_v2_chapter)
	collection_screen = CollectionScreen.new()
	collection_screen.name = "CollectionScreen"
	collection_screen.z_index = PAGE_Z
	add_child(collection_screen)
	menu.collection_pressed.connect(collection_screen.show_collection)
	shop_screen = ShopScreen.new()
	shop_screen.name = "ShopScreen"
	shop_screen.z_index = PAGE_Z + 3
	add_child(shop_screen)
	menu.shop_pressed.connect(shop_screen.show_shop)
	collection_screen.shop_requested.connect(shop_screen.show_shop)
	collection_screen.trial_requested.connect(_on_collection_trial)
	daily_reward_screen = DailyRewardScreen.new()
	daily_reward_screen.name = "DailyRewardScreen"
	daily_reward_screen.z_index = OVERLAY_Z + 1
	add_child(daily_reward_screen)
	menu.daily_gift_pressed.connect(daily_reward_screen.show_gift)
	daily_reward_screen.double_requested.connect(_on_daily_double)
	challenge_screen = ChallengeScreen.new()
	challenge_screen.name = "ChallengesScreen"
	challenge_screen.z_index = PAGE_Z
	add_child(challenge_screen)
	menu.challenges_pressed.connect(challenge_screen.show_panel)
	online_screen = OnlineScreen.new()
	online_screen.name = "OnlineScreen"
	online_screen.z_index = OVERLAY_Z
	add_child(online_screen)
	challenge_screen.online_requested.connect(online_screen.show_online)
	online_screen.ranked_start.connect(_start_ranked)
	challenge_screen.play.connect(_start_challenge)
	# Journey: chapter screen (with Classic and Bonus), travel journal and
	# postcards sit above the menu like the other full-screen destinations.
	journey_screen = JourneyScreen.new()
	journey_screen.name = "JourneyScreen"
	journey_screen.z_index = PAGE_Z
	add_child(journey_screen)
	journey_screen.play_level.connect(_start_journey)
	journey_screen.classic_pressed.connect(_start_main)
	journey_screen.bonus_pressed.connect(_start_bonus)
	journey_screen.v2_pressed.connect(_open_v2_chapter)
	v2_chapter_screen = V2ChapterScreen.new()
	v2_chapter_screen.name = "V2ChapterScreen"
	v2_chapter_screen.z_index = PAGE_Z + 1
	add_child(v2_chapter_screen)
	v2_chapter_screen.play_v2_level.connect(_start_v2)
	journal_screen = JournalScreen.new()
	journal_screen.name = "JournalScreen"
	journal_screen.z_index = PAGE_Z + 1
	add_child(journal_screen)
	journey_screen.journal_pressed.connect(func() -> void: journal_screen.show_journal(journey_screen.city))
	postcard_screen = PostcardScreen.new()
	postcard_screen.name = "PostcardScreen"
	postcard_screen.z_index = PAGE_Z + 2
	add_child(postcard_screen)
	journal_screen.open_postcard.connect(func(id: String) -> void: postcard_screen.show_postcard(id))
	Collection.changed.connect(_refresh_collection)
	_refresh_collection()

	pause_menu = PAUSE_SCENE.instantiate() as PauseMenu
	pause_menu.name = "PauseMenu"
	pause_menu.z_index = OVERLAY_Z
	add_child(pause_menu)
	pause_menu.action.connect(_on_pause_action)

	settings_screen = SettingsScreen.new()
	settings_screen.name = "SettingsScreen"
	settings_screen.z_index = OVERLAY_Z + 3
	add_child(settings_screen)
	menu.settings_pressed.connect(settings_screen.show_settings)

	game_over = GAME_OVER_SCENE.instantiate() as GameOverScreen
	game_over.name = "GameOver"
	game_over.z_index = OVERLAY_Z
	add_child(game_over)
	game_over.action.connect(_on_result_action)

	completion = COMPLETE_SCENE.instantiate() as CompletionScreen
	completion.name = "Completion"
	completion.z_index = OVERLAY_Z
	add_child(completion)
	completion.action.connect(_on_result_action)
	journey_result = JourneyResultScreen.new()
	journey_result.name = "JourneyResult"
	journey_result.z_index = OVERLAY_Z
	add_child(journey_result)
	journey_result.action.connect(_on_journey_action)
	v2_result_screen = V2ResultScreen.new()
	v2_result_screen.name = "V2Result"
	v2_result_screen.z_index = OVERLAY_Z
	add_child(v2_result_screen)
	v2_result_screen.action.connect(_on_v2_result_action)
	ad_lab = MonetizationScreen.new()
	ad_lab.name = "TestRewards"
	ad_lab.z_index = OVERLAY_Z + 2
	add_child(ad_lab)
	ad_lab.selected.connect(_on_lab_offer)
	share_screen = ShareScreen.new()
	share_screen.name = "ShareResult"
	share_screen.z_index = OVERLAY_Z + 1
	add_child(share_screen)

	fade = ColorRect.new()
	fade.name = "Fade"
	fade.color = Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	fade.z_index = FADE_Z
	fade.visible = false
	add_child(fade)

	game.score_changed.connect(_on_score_changed)
	game.progress_changed.connect(_on_progress_changed)
	game.perfect_feedback.connect(_on_perfect_feedback)
	game.hints_changed.connect(_on_hints_changed)
	game.run_ended.connect(_on_run_ended)
	game.achievement_unlocked.connect(_on_achievement_unlocked)
	game.v2_state_changed.connect(_on_v2_state_changed)
	game.escape_state_changed.connect(_on_escape_state_changed)
	Monetization.rewarded.connect(_on_test_reward)

	resized.connect(_layout)
	_layout()
	_setup_web_focus()
	E2EProbe.attach(self)
	# Fade the menu in from the midnight boot colour.
	fade.visible = true
	fade.color = Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 1.0)
	_fade_to(0.0, 0.55)


func _refresh_collection() -> void:
	if menu.visible:
		backdrop.set_city(Collection.selected("city"))
		menu.refresh()


func _layout() -> void:
	var view := size
	if view.x < 10.0 or view.y < 10.0:
		return
	fade.size = view
	fade.position = Vector2.ZERO
	hud.safe_top = maxf(52.0, view.y * 0.055)
	hud.safe_bottom = maxf(36.0, view.y * 0.04)
	# Web already applies CSS safe-area insets to its canvas.
	if OS.has_feature("ios") or OS.has_feature("android"):
		var window_px := DisplayServer.window_get_size()
		if window_px.y > 0:
			var safe_area := DisplayServer.get_display_safe_area()
			if safe_area.size.y > 0:
				var window_top := DisplayServer.window_get_position().y
				var scale_y := view.y / float(window_px.y)
				hud.safe_top = maxf(hud.safe_top, (safe_area.position.y - window_top) * scale_y + 12.0)
				hud.safe_bottom = maxf(hud.safe_bottom, (window_top + window_px.y - safe_area.end.y) * scale_y + 12.0)
	hud.refresh_layout()
	menu.safe_top = hud.safe_top
	menu.safe_bottom = hud.safe_bottom
	for page: FullScreenPage in [journey_screen, journal_screen, postcard_screen, collection_screen, challenge_screen, v2_chapter_screen].filter(func(p: Variant) -> bool: return p is FullScreenPage):
		page.safe_top = hud.safe_top
		page.safe_bottom = hud.safe_bottom
		page._layout()
	game.set_view_size(view)
	menu.refresh()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_auto_pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_layout.call_deferred()


func _input(event: InputEvent) -> void:
	if _gesture_done:
		return
	var pressed := false
	if event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventKey:
		pressed = (event as InputEventKey).pressed
	if pressed:
		_gesture_done = true
		Audio.notify_user_gesture()


func _setup_web_focus() -> void:
	if not OS.has_feature("web"):
		return
	var doc: Variant = JavaScriptBridge.get_interface("document")
	if doc == null:
		return
	# `visibilitychange` is dispatched at the document (and bubbles to window).
	_js_visibility = JavaScriptBridge.create_callback(_on_web_visibility)
	doc.addEventListener("visibilitychange", _js_visibility)


func _on_web_visibility(_args: Array) -> void:
	var doc: Variant = JavaScriptBridge.get_interface("document")
	if doc == null:
		return
	if bool(doc.hidden):
		_auto_pause()


func _auto_pause() -> void:
	if _busy:
		_pause_after_transition = true
		return
	if game == null or not game.is_running():
		return
	if pause_menu.is_open() or game_over.is_open() or completion.is_open() or journey_result.is_open() or v2_result_screen.is_open():
		return
	_open_pause()


# ---------------------------------------------------------------------------
# Flow
# ---------------------------------------------------------------------------
func _start_main() -> void:
	if not _busy:
		_route_id = "main"
		_start_run()


func _open_journey() -> void:
	if not _busy:
		journey_screen.show_screen()


func _open_v2_chapter() -> void:
	if not _busy:
		v2_chapter_screen.show_chapter()


func _start_v2(level_id: String, instant: bool = false) -> void:
	var lv := V2Catalog.level(level_id)
	if _busy or lv == null or not V2Book.is_unlocked(Collection.v2(), lv):
		return
	game.v2_level = lv
	_route_id = "v2"
	_start_run(instant)


func _start_journey(level_id: String) -> void:
	var level := JourneyCatalog.level(level_id)
	if _busy or level == null or not JourneyBook.is_unlocked(Collection.journey(), level, Collection.has_all_chapters_pass()):
		return
	game.journey_level = level
	_route_id = "journey"
	_start_run()


func _start_bonus() -> void:
	if not _busy and Save.bonus_unlocked():
		_route_id = "bonus"
		_start_run()


func _start_endless() -> void:
	if not _busy:
		_route_id = "endless"
		_start_run()


func _start_endless_selected() -> void:
	if _busy:
		return
	var mode := Collection.escape_mode()
	if EscapeRules.is_escape_route(mode):
		_start_escape(mode)
	else:
		_start_endless()


func _start_escape(variant_route: String, instant: bool = false) -> void:
	if _busy:
		return
	_route_id = variant_route if EscapeRules.is_escape_route(variant_route) else EscapeRules.ROUTE_FLOW
	_start_run(instant)


func _start_ranked(ticket: Dictionary) -> void:
	if not _busy:
		_next_ranked = ticket
		_route_id = str(ticket.get("mode","endless"))
		_start_run()


func _start_challenge(mode: String, seed: int) -> void:
	if _busy:
		return
	_route_id = mode
	_friend_seed = seed
	_start_run()


func _start_run(instant: bool = false) -> void:
	if _busy:
		return
	_busy = true
	Audio.notify_user_gesture()
	# Let go of whatever button started the run before the fade covers it, so
	# focus can never jump to a gameplay button when the overlay is hidden.
	get_viewport().gui_release_focus()
	if not instant:
		await _fade_to(1.0, 0.2)
	menu.release_menu_focus()
	game_over.close_immediately()
	completion.close_immediately()
	pause_menu.close_immediately()
	if settings_screen != null:
		settings_screen.close_immediately()
	_close_journey_cards()
	menu.visible = false
	hud.visible = true
	hud.endless = _route_id in ["endless", "friend", "weekly", EscapeRules.ROUTE_FLOW, EscapeRules.ROUTE_RUSH]
	hud.ranked = not _next_ranked.is_empty()
	hud.assisted = false
	hud.reset()
	hud.set_pause_enabled(true)
	hud.set_score(0)
	hud.set_best(Save.best_score(_route_id))
	game_over.menu_label_key = "journey.levels" if _route_id == "journey" else "gameover.menu"
	game.visible = true
	game.start_run(_route_id, _friend_seed if _route_id == "friend" else -1, -1, _next_ranked)
	hud.set_journey(game.journey_level if game.route_id == "journey" else null)
	if _route_id in ["journey", "v2"] or EscapeRules.is_escape_route(_route_id):
		hud.set_best(game._best_at_start)
	if _route_id == "v2":
		hud.set_v2_state(game.v2_snapshot())
	elif EscapeRules.is_escape_route(_route_id):
		hud.set_escape_state(game.escape_snapshot())
	_next_ranked = {}
	backdrop.set_city(game.city_id)
	backdrop.set_pan(Vector2.ZERO)
	_sync_city_horizon()
	_sync_journey_atmosphere()
	if not instant:
		await _fade_to(0.0, 0.36)
	_busy = false
	if _pause_after_transition:
		_pause_after_transition = false
		_auto_pause()


func _show_menu(open_journey: bool = false, open_v2: bool = false) -> void:
	if _busy:
		return
	_busy = true
	get_viewport().gui_release_focus()
	await _fade_to(1.0, 0.22)
	game.stop_run()
	game.visible = false
	_sync_city_horizon()
	_sync_journey_atmosphere()
	hud.visible = false
	pause_menu.close_immediately()
	if settings_screen != null:
		settings_screen.close_immediately()
	game_over.close_immediately()
	completion.close_immediately()
	_close_journey_cards()
	menu.visible = true
	_refresh_collection()
	backdrop.set_pan(Vector2.ZERO)
	if open_v2:
		v2_chapter_screen.show_chapter()
	elif open_journey:
		journey_screen.show_screen()
	await _fade_to(0.0, 0.4)
	_busy = false
	_pause_after_transition = false


func _close_journey_cards() -> void:
	journey_result.close_immediately()
	journey_screen.close_immediately()
	journal_screen.close_immediately()
	postcard_screen.close_immediately()
	v2_result_screen.close_immediately()
	v2_chapter_screen.close_immediately()


func _sync_city_horizon() -> void:
	if not is_instance_valid(sarajevo_horizon):
		return
	var active := game != null and game.city_decor_active()
	if game != null and not active:
		# Same lifecycle as the horizon: no decor kept alive behind the menu.
		game.release_city_decor()
	var city := game.city_id if active else ""
	if active and not city_horizons.has(city):
		var skyline: Node2D = CITY_SKYLINE.new()
		skyline.city = city
		skyline.name = city.capitalize() + "Horizon"
		skyline.visible = false
		backdrop.add_child(skyline)
		city_horizons[city] = skyline
	for id: String in city_horizons:
		var node: Node2D = city_horizons[id]
		if is_instance_valid(node):
			node.visible = id == city
	if backdrop != null:
		backdrop.set_sky_fade(active)
	if game != null:
		game.decor_horizon_top = Backdrop.DECOR_HORIZON - Backdrop.DECOR_BAND
		game.decor_horizon_solid = Backdrop.DECOR_HORIZON + Backdrop.DECOR_BAND
		var ground := game.city_ground()
		if ground != null:
			ground.set_horizon(game.decor_horizon_top, game.decor_horizon_solid)


## Applies (or clears) the running Journey level's sky, landmarks, motes and
## skyline light. Menus and every other mode get the shared dusk back.
func _sync_journey_atmosphere() -> void:
	var atm: JourneyAtmosphere = game.journey_atmosphere() if game != null and game.is_running() else null
	backdrop.set_atmosphere(atm)
	journey_scenery.landmark = atm.landmark if atm != null else JourneyAtmosphere.Landmark.NONE
	journey_scenery.tint = atm.skyline_grade if atm != null else Color.WHITE
	backdrop.move_child(journey_scenery, -1)
	journey_ambience.configure(atm)
	for node: Node2D in city_horizons.values():
		if is_instance_valid(node):
			node.modulate = atm.skyline_grade if atm != null else Color.WHITE


## The horizon node for the given city (created lazily), or null.
func city_horizon(id: String) -> Node2D:
	var node: Node2D = city_horizons.get(id)
	return node if is_instance_valid(node) else null


func city_horizon_visible() -> bool:
	for node: Node2D in city_horizons.values():
		if is_instance_valid(node) and node.visible:
			return true
	return false


func _fade_to(alpha: float, duration: float) -> void:
	fade.visible = true
	fade.color = Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, fade.color.a)
	var dur := minf(duration, 0.08) if UiTokens.reduced_motion() else duration
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if alpha <= 0.001:
		fade.visible = false


func _open_pause() -> void:
	if _busy or game == null or not game.is_running() or pause_menu.is_open():
		return
	game.set_paused(true)
	pause_menu.open()


func _resume() -> void:
	if not pause_menu.is_open():
		return
	if settings_screen != null and settings_screen.is_open():
		settings_screen.close_immediately()
	pause_menu.close()
	game.set_paused(false)


func _on_pause_action(action_name: String) -> void:
	match action_name:
		"resume":
			_resume()
		"settings":
			if settings_screen != null:
				settings_screen.show_settings()
		"restart":
			if settings_screen != null:
				settings_screen.close_immediately()
			pause_menu.close_immediately()
			game.set_paused(false)
			game.abandon_run()
			_start_run(_route_id == "v2" or EscapeRules.is_escape_route(_route_id))
		"menu":
			if settings_screen != null:
				settings_screen.close_immediately()
			pause_menu.close_immediately()
			game.set_paused(false)
			game.abandon_run()
			_show_menu(_route_id == "journey", _route_id == "v2")


func _on_result_action(action_name: String) -> void:
	match action_name:
		"ad_lab":
			if Monetization.mode == "mock" and not _break_wait:
				ad_lab.present()
		"double_coins":
			if Monetization.is_live_commerce() and Monetization.can_offer_reward("double"):
				if game_over.is_open():
					game_over.offer_status("ads.wait", true)
				elif completion.is_open():
					completion.offer_status("ads.wait", true)
				if not Monetization.request_reward(Monetization.round_key, "double"):
					if game_over.is_open():
						game_over.offer_status("ads.unavailable", false)
					elif completion.is_open():
						completion.offer_status("ads.unavailable", false)
		"revive":
			var context := game.revive_context
			if game_over.is_open() and game.can_revive(context) and Monetization.can_revive():
				game_over.offer_status("ads.wait", true)
				if not Monetization.revive(context):
					game_over.offer_status("ads.unavailable", false)
		"switch_escape_variant":
			if not _busy and EscapeRules.is_escape_route(_route_id):
				var next_route := EscapeRules.ROUTE_FLOW if _route_id == EscapeRules.ROUTE_RUSH else EscapeRules.ROUTE_RUSH
				Collection.set_escape_mode(next_route)
				_route_id = next_route
				_start_run(true)
		"play_again":
			if _route_id == "journey" or EscapeRules.is_escape_route(_route_id):
				# Immediate restart for Escape and Journey (no forced break).
				if not _busy:
					_start_run(EscapeRules.is_escape_route(_route_id))
				return
			if _break_wait:
				return
			Monetization.cancel()
			_break_wait = true
			if not Monetization.test_break():
				_restart_from_result()
		"menu":
			_break_wait = false
			Monetization.cancel()
			_show_menu(_route_id == "journey")
		"share":
			if not _share_result.is_empty():
				share_screen.show_card(_share_result)


func _on_journey_action(action_name: String) -> void:
	if _busy:
		return
	match action_name:
		"next":
			var next := JourneyCatalog.next_level(journey_result.level_id)
			if next != null:
				_start_journey(String(next.id))
		"replay":
			_start_run()
		"levels":
			_show_menu(true)
		"postcard":
			var id := str(journey_result._result.get("postcard", ""))
			if id != "":
				postcard_screen.show_postcard(id, true)
		"revive":
			var context := game.revive_context
			if journey_result.is_open() and game.can_revive(context) and Monetization.can_revive():
				journey_result.offer_status("ads.wait", true)
				if not Monetization.revive(context):
					journey_result.offer_status("ads.unavailable", false)
		"revive_coins":
			var context := game.revive_context
			if journey_result.is_open() and game.can_revive(context) and Collection.spend_coins(KrovoviStoreCatalog.JOURNEY_CONTINUE_COINS):
				if game.revive_practice(context):
					Audio.play_unlock()
					journey_result.close_immediately()
					hud.set_pause_enabled(true)
		"double_coins":
			if Monetization.is_live_commerce() and Monetization.can_offer_reward("double"):
				journey_result.offer_status("ads.wait", true)
				if not Monetization.request_reward(Monetization.round_key, "double"):
					journey_result.offer_status("ads.unavailable", false)


func _on_collection_trial(group: String, item: String) -> void:
	if not Monetization.request_trial(group, item):
		collection_screen.set_trial_feedback("ads.unavailable")


func _on_daily_double(day_id: int) -> void:
	daily_reward_screen.set_feedback("ads.wait", [], true)
	if not Monetization.request_daily_double(day_id):
		daily_reward_screen.set_feedback("ads.unavailable", [], false)


func _restart_from_result() -> void:
	# A deferred ad callback must not restart after the player chose Menu.
	if not _break_wait or _busy or not (game_over.is_open() or completion.is_open()):
		return
	_break_wait = false
	ad_lab.close_immediately()
	game_over.close_immediately()
	completion.close_immediately()
	_start_run(_route_id == "endless")


func _on_lab_offer(slot: String) -> void:
	ad_lab.feedback("ads.wait", true)
	if not Monetization.take_offer(slot):
		ad_lab.feedback("ads.unavailable")


func _on_test_reward(context: String, placement: String, earned: bool, reason: String) -> void:
	if placement == "interstitial":
		if _break_wait:
			_restart_from_result.call_deferred()
		return
	if placement == "daily_double":
		if daily_reward_screen.is_open():
			if earned:
				var st := DailyRewards.status(Collection.ledger, int(Time.get_unix_time_from_system()))
				daily_reward_screen.set_feedback("daily_gift.doubled", [int(st.coins)], false)
			else:
				daily_reward_screen.set_feedback("ads.unavailable" if reason in ["no_fill", "error"] else "ads.not_granted", [], false)
		return
	if placement == "trial":
		if collection_screen.is_open():
			collection_screen.set_trial_feedback("collection.trial_granted" if earned else "ads.unavailable")
		return
	if placement == "free_coins":
		return
	if placement == "double" and Monetization.is_live_commerce():
		var msg := "ads.double_granted" if earned else ("ads.unavailable" if reason in ["no_fill", "error"] else "ads.not_granted")
		if game_over.is_open():
			if earned:
				game_over.show_double_offer(0)
			game_over.offer_status(msg, earned)
		elif completion.is_open():
			if earned:
				completion.show_double_offer(0)
			completion.offer_status(msg, earned)
		elif journey_result.is_open():
			if earned:
				journey_result.show_double_offer(0)
			journey_result.offer_status(msg, earned)
		return
	if placement != "revive":
		if ad_lab.is_open() and context == Monetization.round_key:
			var granted := earned and Monetization.settle_bonus(context, placement)
			ad_lab.feedback("ads.lab.granted" if granted else ("ads.unavailable" if reason in ["no_fill","error"] else "ads.not_granted"))
		return
	var in_journey := journey_result.is_open()
	if (not game_over.is_open() and not in_journey) or not game.can_revive(context):
		return
	if not earned:
		var fail_key := "ads.unavailable" if reason in ["no_fill","error"] else "ads.not_granted"
		if in_journey:
			journey_result.offer_status(fail_key, false)
		else:
			game_over.offer_status(fail_key, false)
		return
	if game.revive_practice(context):
		_share_result = {}
		if in_journey:
			journey_result.close_immediately()
		else:
			game_over.close_immediately()
			hud.assisted = true
		hud.ranked = false
		hud.refresh_texts()
		hud.set_pause_enabled(true)


# ---------------------------------------------------------------------------
# Game signals
# ---------------------------------------------------------------------------
func _on_score_changed(score: int, best: int) -> void:
	hud.set_score(score, true)
	hud.set_best(best)


func _on_progress_changed(jumps: int, total_jumps: int, perfects: int) -> void:
	hud.set_progress(jumps, total_jumps)
	if game.route_id == "journey":
		hud.journey.update_run(jumps, game.score.score, perfects, game.score.best_streak)


func _on_perfect_feedback(streak_count: int, bonus: int) -> void:
	if streak_count <= 0:
		return
	var text := Loc.t("feedback.perfect")
	var kind := 0
	if bonus > 0:
		if streak_count >= 9:
			text = "%s ×%d   %s" % [Loc.t("feedback.legendary"), streak_count, Loc.t("feedback.streak_bonus", [bonus])]
		elif streak_count >= 6:
			text = "%s ×%d   %s" % [Loc.t("feedback.on_fire"), streak_count, Loc.t("feedback.streak_bonus", [bonus])]
		else:
			text = "%s ×%d   %s" % [Loc.t("feedback.perfect"), streak_count, Loc.t("feedback.streak_bonus", [bonus])]
		kind = 2
	elif streak_count >= 2:
		text = Loc.t("feedback.combo", [streak_count])
		kind = 1
	hud.show_banner(text, kind)


func _on_achievement_unlocked(achievement_id: String) -> void:
	Audio.play_unlock()
	hud.show_toast(Loc.t("achievement.toast_title"), Loc.t("achievement." + achievement_id + ".name"))


func _on_hints_changed(tutorial_visible: bool, tutorial_text: String, hint_text: String) -> void:
	hud.set_tutorial(tutorial_visible, tutorial_text)
	hud.set_hint(hint_text)


func _on_v2_state_changed(snap: Dictionary) -> void:
	if hud != null and _route_id == "v2":
		hud.set_v2_state(snap)


func _on_escape_state_changed(snap: Dictionary) -> void:
	if hud != null and EscapeRules.is_escape_route(_route_id):
		hud.set_escape_state(snap)


func _on_v2_result_action(action_name: String) -> void:
	if _busy:
		return
	var resolved := v2_result_screen.resolved_primary_action() if action_name == "primary" else action_name
	match resolved:
		"next":
			var next := V2Catalog.next_level(v2_result_screen.level_id)
			if next != null:
				_start_v2(next.id, false)
		"replay":
			# Instant, zero-friction free retry on KROVOVI 2.0 short handcrafted levels.
			_start_run(true)
		"chapter":
			_show_menu(false, true)


func _on_run_ended(kind: String, summary: Dictionary) -> void:
	hud.set_pause_enabled(false)
	hud.set_hint("")
	if _route_id == "v2":
		if kind == "complete":
			v2_result_screen.show_complete(summary)
		else:
			v2_result_screen.show_fall(summary)
		return
	var is_escape := EscapeRules.is_escape_route(_route_id)
	var best := int(summary.get("best", Save.best_score(_route_id)))
	var score := int(summary.get("score", 0))
	var record := bool(summary.get("new_record", false))
	_share_result = summary.duplicate(true) if _route_id in ["endless", "daily"] and summary.has("seed") and not bool(summary.get("assisted",false)) else {}
	var shareable := not _share_result.is_empty()
	var coins := int(summary.get("coins_earned", 0))
	summary["revive_token"] = game.revive_context
	var journey := _route_id == "journey"
	var eligible_commerce := not bool(summary.get("assisted", false)) and game.ranked_ticket.is_empty() and _route_id != "friend"
	Monetization.prepare_result(summary, eligible_commerce and (not journey or Monetization.is_live_commerce()))
	var show_lab := Monetization.mode == "mock" and not Monetization.round_key.is_empty() and not journey and not is_escape
	var double_bonus := int(summary.get("base_coins", 0)) if Monetization.is_live_commerce() and Monetization.can_offer_reward("double") else 0
	if kind == "complete" and journey:
		journey_result.show_result(summary)
		journey_result.show_double_offer(double_bonus)
	elif journey and summary.has("journey"):
		journey_result.show_fall(summary)
		var can_j_rev := game.can_revive(game.revive_context)
		journey_result.show_revive_options(
			can_j_rev and Monetization.can_revive(),
			can_j_rev and Collection.balance() >= KrovoviStoreCatalog.JOURNEY_CONTINUE_COINS
		)
	elif kind == "complete":
		completion.show_result(score, best, int(summary.get("perfects", 0)), int(summary.get("total_jumps", 12)), record, _route_id, coins, shareable)
		completion.show_double_offer(double_bonus)
		completion.show_ad_lab(show_lab)
	else:
		game_over.show_result(score, best, record, int(summary.get("jumps", 0)), int(summary.get("total_jumps", 12)), int(summary.get("perfects", 0)), str(summary.get("failure_reason", "")), coins, shareable, bool(summary.get("assisted",false)))
		if is_escape:
			game_over.show_escape_variant_switch(_route_id)
		game_over.show_offer(game.can_revive(game.revive_context) and Monetization.can_revive())
		game_over.show_double_offer(double_bonus)
		game_over.show_ad_lab(show_lab)


func _process(_delta: float) -> void:
	# An opaque full-screen page hides the menu and the sky completely; stop
	# drawing them until it starts to close.
	var covered := false
	for page: FullScreenPage in [journey_screen, journal_screen, postcard_screen, v2_chapter_screen]:
		if page != null and page.is_open() and page.appear() >= 0.999:
			covered = true
	if backdrop != null and backdrop.visible == covered:
		backdrop.visible = not covered
		menu.modulate.a = 0.0 if covered else 1.0
	if backdrop != null:
		if game != null and game.is_running():
			backdrop.set_pan(game.camera_pan())
		else:
			backdrop.set_pan(Vector2.ZERO)
