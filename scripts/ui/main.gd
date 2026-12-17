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

var backdrop: Backdrop
var weather: WeatherLayer
var game: Game
var hud: Hud
var menu: MainMenu
var pause_menu: PauseMenu
var game_over: GameOverScreen
var completion: CompletionScreen
var collection_screen: CollectionScreen
var settings_screen: SettingsScreen
var challenge_screen: ChallengeScreen
var share_screen: ShareScreen
var online_screen: OnlineScreen
var _next_ranked: Dictionary = {}
var _share_result: Dictionary = {}
var _friend_seed := -1
var _run_start_best := 0
var _record_cheered := false
var fade: ColorRect

var _route_id: String = "main"
var _busy: bool = false
var _pause_after_transition := false
var _gesture_done: bool = false
var _js_visibility: Variant = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ArtBuilding.warm()

	backdrop = Backdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)

	game = GAME_SCENE.instantiate() as Game
	game.name = "Game"
	add_child(game)
	game.visible = false

	weather = WeatherLayer.new()
	weather.name = "Weather"
	weather.z_index = 1500
	add_child(weather)

	# The gameplay world uses z-indices (roofs ~100, cat 1000, FX 1100), so every
	# UI layer sits above them in the same canvas.
	const UI_Z := 2000
	const OVERLAY_Z := 2100
	const FADE_Z := 3000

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
	menu.play_pressed.connect(_start_main)
	menu.endless_pressed.connect(_start_endless)
	menu.bonus_pressed.connect(_start_bonus)
	collection_screen = CollectionScreen.new()
	collection_screen.name = "CollectionScreen"
	collection_screen.z_index = OVERLAY_Z
	add_child(collection_screen)
	menu.collection_pressed.connect(func() -> void: collection_screen.show_collection("city"))
	menu.cats_pressed.connect(func() -> void: collection_screen.show_collection("cat"))
	settings_screen = SettingsScreen.new()
	settings_screen.name = "SettingsScreen"
	settings_screen.z_index = OVERLAY_Z
	add_child(settings_screen)
	menu.settings_pressed.connect(settings_screen.show_settings)
	Save.setting_changed.connect(_on_setting_changed)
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

	resized.connect(_layout)
	_layout()
	_setup_web_focus()
	# Fade the menu in from the midnight boot colour.
	fade.visible = true
	fade.color = Color(Pal.DEEP_NAVY.r, Pal.DEEP_NAVY.g, Pal.DEEP_NAVY.b, 1.0)
	_fade_to(0.0, 0.55)


func _on_setting_changed(key: String, _value: Variant) -> void:
	if key == Atmosphere.KEY:
		backdrop.refresh_atmosphere()
		weather.refresh()
		menu.refresh()


## Opens one of the full-screen pages by name (also used by the screenshot gallery).
func open_page(page: String) -> void:
	match page:
		"settings":
			settings_screen.show_settings()
		"worlds":
			collection_screen.show_collection("city")
		"cats":
			collection_screen.show_collection("cat")
		"wardrobe":
			collection_screen.show_collection("scarf")
		"challenges":
			challenge_screen.show_panel()
		_:
			for p: ModalOverlay in [settings_screen, collection_screen, challenge_screen]:
				p.close_immediately()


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
	for p: ModalOverlay in [settings_screen, collection_screen, challenge_screen]:
		p.safe_top = hud.safe_top
		p.safe_bottom = hud.safe_bottom
		p._queue_layout()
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
	if pause_menu.is_open() or game_over.is_open() or completion.is_open():
		return
	_open_pause()


# ---------------------------------------------------------------------------
# Flow
# ---------------------------------------------------------------------------
func _start_main() -> void:
	if not _busy:
		_route_id = "main"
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
	menu.visible = false
	hud.visible = true
	hud.endless = _route_id in ["endless", "friend", "weekly"]
	hud.ranked = not _next_ranked.is_empty()
	hud.reset()
	hud.set_pause_enabled(true)
	hud.set_score(0)
	hud.set_best(Save.best_score(_route_id))
	_run_start_best = Save.best_score(_route_id)
	_record_cheered = false
	game.visible = true
	game.start_run(_route_id, _friend_seed if _route_id == "friend" else -1, -1, _next_ranked)
	_next_ranked = {}
	backdrop.set_city(game.city_id)
	backdrop.set_pan(Vector2.ZERO)
	if not instant:
		await _fade_to(0.0, 0.36)
	_busy = false
	if _pause_after_transition:
		_pause_after_transition = false
		_auto_pause()


func _show_menu() -> void:
	if _busy:
		return
	_busy = true
	get_viewport().gui_release_focus()
	await _fade_to(1.0, 0.22)
	game.stop_run()
	game.visible = false
	hud.visible = false
	pause_menu.close_immediately()
	game_over.close_immediately()
	completion.close_immediately()
	menu.visible = true
	_refresh_collection()
	backdrop.set_pan(Vector2.ZERO)
	await _fade_to(0.0, 0.4)
	_busy = false
	_pause_after_transition = false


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
			_show_menu()


func _on_result_action(action_name: String) -> void:
	match action_name:
		"play_again":
			game_over.close_immediately()
			completion.close_immediately()
			_start_run(_route_id == "endless")
		"menu":
			_show_menu()
		"share":
			if not _share_result.is_empty():
				share_screen.show_card(_share_result)


# ---------------------------------------------------------------------------
# Game signals
# ---------------------------------------------------------------------------
func _on_score_changed(score: int, best: int) -> void:
	hud.set_score(score, true)
	hud.set_best(best)
	# Cheer once, the moment a run passes an existing personal best.
	if not _record_cheered and _run_start_best > 0 and score > _run_start_best:
		_record_cheered = true
		hud.show_banner(Loc.t("gameover.new_record"), 3)
		Audio.play_sfx("new_best")


func _on_progress_changed(jumps: int, total_jumps: int, _perfects: int) -> void:
	hud.set_progress(jumps, total_jumps)


func _on_perfect_feedback(streak_count: int, bonus: int) -> void:
	hud.set_streak(streak_count)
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
	_share_result = summary.duplicate(true) if _route_id in ["endless", "daily"] and summary.has("seed") else {}
	var shareable := not _share_result.is_empty()
	var coins := int(summary.get("coins_earned", 0))
	game_over.unlock_hint = _ready_to_unlock()
	completion.unlock_hint = game_over.unlock_hint
	if kind == "complete":
		completion.show_result(score, best, int(summary.get("perfects", 0)), int(summary.get("total_jumps", 12)), record, _route_id, coins, shareable)
	else:
		game_over.show_result(score, best, record, int(summary.get("jumps", 0)), int(summary.get("total_jumps", 12)), int(summary.get("perfects", 0)), str(summary.get("failure_reason", "")), coins, shareable)


## Name of the cheapest locked cosmetic the player can now afford, or "".
func _ready_to_unlock() -> String:
	var best_id := ""
	var best_price := 1 << 30
	for group in ["cat", "scarf", "city"]:
		for id: String in CollectionCatalog.entries(group):
			var price := CollectionCatalog.price(group, id)
			if not Collection.ledger.has_item(group, id) and price <= Collection.balance() and price < best_price:
				best_id = id
				best_price = price
	return "" if best_id.is_empty() else Loc.t("result.unlock_ready", [Loc.t("collection.item." + best_id)])


func _process(_delta: float) -> void:
	if backdrop != null:
		if game != null and game.is_running():
			backdrop.set_pan(game.camera_pan())
		else:
			backdrop.set_pan(Vector2.ZERO)
