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
var game_over: GameOverScreen
var completion: CompletionScreen
var collection_screen: CollectionScreen
var challenge_screen: ChallengeScreen
var share_screen: ShareScreen
var ad_lab: MonetizationScreen
var _break_wait := false
var online_screen: OnlineScreen
var journey_screen: JourneyScreen
var journey_result: JourneyResultScreen
var journal_screen: JournalScreen
var postcard_screen: PostcardScreen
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

	# The gameplay world uses z-indices (roofs ~100, cat 1000, FX 1100), so every
	# UI layer sits above them in the same canvas.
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

	menu = MENU_SCENE.instantiate() as MainMenu
	menu.name = "MainMenu"
	menu.z_index = UI_Z
	add_child(menu)
	menu.journey_pressed.connect(_open_journey)
	menu.endless_pressed.connect(_start_endless)
	collection_screen = CollectionScreen.new()
	collection_screen.name = "CollectionScreen"
	collection_screen.z_index = OVERLAY_Z
	add_child(collection_screen)
	menu.collection_pressed.connect(collection_screen.show_collection)
	challenge_screen = ChallengeScreen.new()
	challenge_screen.name = "ChallengesScreen"
	challenge_screen.z_index = OVERLAY_Z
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
	# postcards sit above the menu like the other cards.
	journey_screen = JourneyScreen.new()
	journey_screen.name = "JourneyScreen"
	# Full-screen pages are opaque, so they sit above every world layer
	# (the cat shadow draws at 2900) and below only the fade.
	journey_screen.z_index = PAGE_Z
	add_child(journey_screen)
	journey_screen.play_level.connect(_start_journey)
	journey_screen.classic_pressed.connect(_start_main)
	journey_screen.bonus_pressed.connect(_start_bonus)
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
	for page: FullScreenPage in [journey_screen, journal_screen, postcard_screen].filter(func(p: Variant) -> bool: return p is FullScreenPage):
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
	if pause_menu.is_open() or game_over.is_open() or completion.is_open() or journey_result.is_open():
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


func _start_journey(level_id: String) -> void:
	var level := JourneyCatalog.level(level_id)
	if _busy or level == null or not JourneyBook.is_unlocked(Collection.journey(), level):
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
	_close_journey_cards()
	menu.visible = false
	hud.visible = true
	hud.endless = _route_id in ["endless", "friend", "weekly"]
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
	if _route_id == "journey":
		hud.set_best(game._best_at_start)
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


func _show_menu(open_journey: bool = false) -> void:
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
	game_over.close_immediately()
	completion.close_immediately()
	_close_journey_cards()
	menu.visible = true
	_refresh_collection()
	backdrop.set_pan(Vector2.ZERO)
	if open_journey:
		journey_screen.show_screen()
	await _fade_to(0.0, 0.4)
	_busy = false
	_pause_after_transition = false


func _close_journey_cards() -> void:
	journey_result.close_immediately()
	journey_screen.close_immediately()
	journal_screen.close_immediately()
	postcard_screen.close_immediately()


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
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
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
	pause_menu.close()
	game.set_paused(false)


func _on_pause_action(action_name: String) -> void:
	match action_name:
		"resume":
			_resume()
		"restart":
			pause_menu.close_immediately()
			game.set_paused(false)
			game.abandon_run()
			_start_run()
		"menu":
			pause_menu.close_immediately()
			game.set_paused(false)
			game.abandon_run()
			_show_menu(_route_id == "journey")


func _on_result_action(action_name: String) -> void:
	match action_name:
		"ad_lab":
			if Monetization.mode == "mock" and not _break_wait:
				ad_lab.present()
		"revive":
			var context := game.revive_context
			if game_over.is_open() and game.can_revive(context) and Monetization.can_revive():
				game_over.offer_status("ads.wait",true)
				if not Monetization.revive(context):
					game_over.offer_status("ads.unavailable",false)
		"play_again":
			if _route_id == "journey":
				# Journey stays calm: no test break between attempts.
				if not _busy:
					_start_run()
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
	if placement != "revive":
		if ad_lab.is_open() and context == Monetization.round_key:
			var granted := earned and Monetization.settle_bonus(context, placement)
			ad_lab.feedback("ads.lab.granted" if granted else ("ads.unavailable" if reason in ["no_fill","error"] else "ads.not_granted"))
		return
	if not game_over.is_open() or not game.can_revive(context):
		return
	if not earned:
		game_over.offer_status("ads.unavailable" if reason in ["no_fill","error"] else "ads.not_granted",false)
		return
	if game.revive_practice(context):
		_share_result = {}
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
		text = "%s ×3   %s" % [Loc.t("feedback.perfect"), Loc.t("feedback.streak_bonus", [bonus])]
		kind = 2
	elif streak_count >= 2:
		text = Loc.t("feedback.combo", [streak_count])
		kind = 1
	hud.show_banner(text, kind)


func _on_hints_changed(tutorial_visible: bool, tutorial_text: String, hint_text: String) -> void:
	hud.set_tutorial(tutorial_visible, tutorial_text)
	hud.set_hint(hint_text)


func _on_run_ended(kind: String, summary: Dictionary) -> void:
	hud.set_pause_enabled(false)
	hud.set_hint("")
	var best := int(summary.get("best", Save.best_score(_route_id)))
	var score := int(summary.get("score", 0))
	var record := bool(summary.get("new_record", false))
	_share_result = summary.duplicate(true) if _route_id in ["endless", "daily"] and summary.has("seed") and not bool(summary.get("assisted",false)) else {}
	var shareable := not _share_result.is_empty()
	var coins := int(summary.get("coins_earned", 0))
	summary["revive_token"] = game.revive_context
	var journey := _route_id == "journey"
	Monetization.prepare_result(summary, not bool(summary.get("assisted",false)) and game.ranked_ticket.is_empty() and _route_id != "friend" and not journey)
	var show_lab := Monetization.mode == "mock" and not Monetization.round_key.is_empty() and not journey
	if kind == "complete" and journey:
		journey_result.show_result(summary)
	elif journey and summary.has("journey"):
		journey_result.show_fall(summary)
	elif kind == "complete":
		completion.show_result(score, best, int(summary.get("perfects", 0)), int(summary.get("total_jumps", 12)), record, _route_id, coins, shareable)
		completion.show_ad_lab(show_lab)
	else:
		game_over.show_result(score, best, record, int(summary.get("jumps", 0)), int(summary.get("total_jumps", 12)), int(summary.get("perfects", 0)), str(summary.get("failure_reason", "")), coins, shareable, bool(summary.get("assisted",false)))
		game_over.show_offer(game.can_revive(game.revive_context) and Monetization.can_revive())
		game_over.show_ad_lab(show_lab)


func _process(_delta: float) -> void:
	# An opaque full-screen page hides the menu and the sky completely; stop
	# drawing them until it starts to close.
	var covered := false
	for page: FullScreenPage in [journey_screen, journal_screen, postcard_screen]:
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
