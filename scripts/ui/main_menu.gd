class_name MainMenu
extends Control
## Cinematic living-world title screen: quiet atmospheric header (city location,
## coin balance, Settings gear), refined editorial KROVOVI crest, unobstructed
## interactive rooftop stage with the equipped cat & grounded shadow, thumb-
## reachable Journey / Endless hierarchy, and a restrained bottom navigation bar.

signal journey_pressed
signal endless_pressed
signal collection_pressed
signal challenges_pressed
signal shop_pressed
signal daily_gift_pressed
signal settings_pressed
signal v2_pressed

const ROOF_DEF_PATH := "res://resources/rooftops/terracotta_wide.tres"

var _stage_aura: StageAura
var _stage: Node2D
var _neighbors: MenuNeighborRoofs
var _roof: Rooftop
var _roof_skirt: MenuTowerSkirt
var _cat_shadow: CatShadow
var _cat: Cat
var _bottom_scrim: BottomScrim
var _pet_timer: float = 0.0
var _pet_sparkles: Array[Dictionary] = []

var _city_badge: CityBadge
var _wallet_chip: WalletChip
var _settings_btn: SoftButton

var _wordmark_font: Font
var _wordmark: Label
var _crest_divider: CrestDivider
var _subtitle: Label
var _v2_btn: SoftButton
var _proto_tag: Label

## Primary Journey action (keeps _play_btn name & text contract).
var _play_btn: SoftButton
## Quiet progression note under Journey ("Journey · 0 / 180 stars · 0 / 60 levels").
var _journey_note: Label
## Secondary Endless / Rooftop Escape action + compact inline variant switcher.
var _endless_btn: SoftButton
var _escape_bar: HBoxContainer
var _mode_flow_btn: SoftButton
var _mode_rush_btn: SoftButton
var _mode_classic_btn: SoftButton
var _endless_best_note: Label
## Lightweight state mirror of Endless best for integration tests.
var _best_chip := {"value": 0}

## Restrained bottom navigation dock.
var _dock: NavDock
var _collection_btn: SoftButton
var _challenge_btn: SoftButton
var _shop_btn: SoftButton
var _gift_btn: SoftButton

var safe_top := 52.0
var safe_bottom := 36.0
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_stage()
	_build_ui()
	Loc.language_changed.connect(_on_language_changed)
	Save.best_changed.connect(_on_best_changed)
	Save.setting_changed.connect(_on_setting_changed)
	resized.connect(_layout)
	refresh()
	_layout()


func _build_stage() -> void:
	_stage_aura = StageAura.new()
	_stage_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_aura)

	_stage = Node2D.new()
	_stage.name = "Stage"
	add_child(_stage)

	_neighbors = MenuNeighborRoofs.new()
	_neighbors.name = "NeighborRoofs"
	_neighbors.z_index = -5
	_stage.add_child(_neighbors)

	var def: RooftopDef = load(ROOF_DEF_PATH)
	var geo := RooftopGeometry.new(def, Vector2.ZERO, 0)
	_roof = Rooftop.new()
	_roof.name = "MenuRoof"
	_roof.z_index = 1
	_stage.add_child(_roof)
	_roof.setup(geo)
	_roof.set_jump_target(false)
	_roof.set_grounded(-2.5)

	# Seamless architectural lower stories extending the hero building cleanly
	# down into the twilight street mist (eliminates floating-box / floating-door feel).
	_roof_skirt = MenuTowerSkirt.new()
	_roof_skirt.name = "TowerSkirt"
	_roof_skirt.z_index = 2
	_roof_skirt.geo = geo
	_stage.add_child(_roof_skirt)

	_cat_shadow = CatShadow.new()
	_cat_shadow.name = "MenuCatShadow"
	_stage.add_child(_cat_shadow)
	_cat_shadow.z_index = 3
	_cat_shadow.facing = 1.0
	_cat_shadow.amount = 0.85

	_cat = Cat.new()
	_cat.name = "RestingCat"
	_cat.z_index = 4
	_cat.set_state(Cat.State.IDLE)
	_stage.add_child(_cat)
	# Shift right by +9.5 so the midpoint of all four paws (and contact shadow)
	# sits dead-center inside the rooftop landing inlay.
	var cat_pos := Iso.project(geo.landing_center) + Vector2(9.5, 1.5)
	_cat.position = cat_pos
	_cat_shadow.position = cat_pos
	_cat.snap_facing(1.0)

	# Soft atmospheric twilight scrim behind the bottom play buttons & dock
	# so controls stay ultra-crisp over the grounded architectural scene.
	_bottom_scrim = BottomScrim.new()
	_bottom_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_scrim.z_index = 10
	add_child(_bottom_scrim)


func _build_ui() -> void:
	# --- Minimal top utility bar -------------------------------------------
	_city_badge = CityBadge.new()
	_city_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_city_badge.z_index = 20
	add_child(_city_badge)

	_wallet_chip = WalletChip.new()
	_wallet_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallet_chip.z_index = 20
	add_child(_wallet_chip)

	_settings_btn = SoftButton.new()
	_settings_btn.name = "SettingsButton"
	_settings_btn.kind = SoftButton.Kind.ICON
	_settings_btn.icon_name = "settings"
	_settings_btn.custom_minimum_size = Vector2(54, 54)
	_settings_btn.z_index = 20
	_settings_btn.pressed.connect(func() -> void: settings_pressed.emit())
	add_child(_settings_btn)

	# --- Editorial brand lockup --------------------------------------------
	_wordmark_font = Typo.with_spacing(Typo.wordmark(), 5.0)
	_wordmark = Typo.label("KROVOVI", _wordmark_font, 94, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_CENTER, true)
	_wordmark.add_theme_color_override("font_shadow_color", Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.58))
	_wordmark.add_theme_constant_override("shadow_offset_y", 5)
	_wordmark.add_theme_constant_override("shadow_outline_size", 18)
	_wordmark.z_index = 20
	add_child(_wordmark)

	_crest_divider = CrestDivider.new()
	_crest_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest_divider.z_index = 20
	add_child(_crest_divider)

	_subtitle = Typo.label("ROOFTOPS", Typo.with_spacing(Typo.ui_medium(), 9.0), 19, Pal.with_alpha(UiTokens.INK_IVORY, 0.86), HORIZONTAL_ALIGNMENT_CENTER, true)
	_subtitle.z_index = 20
	add_child(_subtitle)

	_v2_btn = SoftButton.new()
	_v2_btn.name = "Krovovi2Entry"
	_v2_btn.kind = SoftButton.Kind.ON
	_v2_btn.font_size = 16
	_v2_btn.corner_radius_override = 18
	_v2_btn.custom_minimum_size = Vector2(220, 38)
	_v2_btn.sound = "ui_confirm"
	_v2_btn.z_index = 20
	_v2_btn.pressed.connect(func() -> void: v2_pressed.emit())
	add_child(_v2_btn)

	_proto_tag = Typo.label("v2.1-proto · b17 · Escape & Puzzles", Typo.ui_medium(), 12, Pal.with_alpha(UiTokens.INK_IVORY, 0.56), HORIZONTAL_ALIGNMENT_CENTER, true)
	_proto_tag.z_index = 20
	add_child(_proto_tag)

	# --- Primary & secondary play actions ----------------------------------
	_play_btn = SoftButton.new()
	_play_btn.name = "Journey"
	_play_btn.custom_minimum_size = Vector2(0, 62)
	_play_btn.kind = SoftButton.Kind.PRIMARY
	_play_btn.lead_icon = "compass"
	_play_btn.font_size = 30
	_play_btn.corner_radius_override = 24
	_play_btn.sound = "ui_confirm"
	_play_btn.z_index = 20
	_play_btn.pressed.connect(func() -> void: journey_pressed.emit())
	add_child(_play_btn)

	_journey_note = Typo.label("", Typo.ui_medium(), 17, Pal.with_alpha(UiTokens.INK_IVORY, 0.78), HORIZONTAL_ALIGNMENT_CENTER, true)
	_journey_note.z_index = 20
	add_child(_journey_note)

	_endless_btn = SoftButton.new()
	_endless_btn.name = "Endless"
	_endless_btn.custom_minimum_size = Vector2(0, 56)
	_endless_btn.kind = SoftButton.Kind.SECONDARY
	_endless_btn.lead_icon = "play"
	_endless_btn.font_size = 26
	_endless_btn.corner_radius_override = 22
	_endless_btn.sound = "ui_confirm"
	_endless_btn.z_index = 20
	_endless_btn.pressed.connect(func() -> void: endless_pressed.emit())
	add_child(_endless_btn)

	_escape_bar = HBoxContainer.new()
	_escape_bar.name = "EscapeVariantBar"
	_escape_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_escape_bar.add_theme_constant_override("separation", 6)
	_escape_bar.z_index = 20
	add_child(_escape_bar)
	_mode_flow_btn = _make_mode_pill("EscapeFlowMode", EscapeRules.ROUTE_FLOW)
	_mode_rush_btn = _make_mode_pill("EscapeRushMode", EscapeRules.ROUTE_RUSH)
	_mode_classic_btn = _make_mode_pill("ClassicEndlessMode", "endless")

	_endless_best_note = Typo.label("", Typo.ui_medium(), 16, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.86), HORIZONTAL_ALIGNMENT_CENTER, true)
	_endless_best_note.z_index = 20
	add_child(_endless_best_note)

	# --- Bottom secondary navigation dock ----------------------------------
	_dock = NavDock.new()
	_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock.z_index = 20
	add_child(_dock)

	_collection_btn = _make_dock_tile("Collection", "bag", func(): collection_pressed.emit())
	_challenge_btn = _make_dock_tile("Challenges", "trophy", func(): challenges_pressed.emit())
	_shop_btn = _make_dock_tile("Shop", "shop", func(): shop_pressed.emit())
	_gift_btn = _make_dock_tile("DailyGift", "gift", func(): daily_gift_pressed.emit())


func _make_mode_pill(btn_name: String, mode_id: String) -> SoftButton:
	var b := SoftButton.new()
	b.name = btn_name
	b.kind = SoftButton.Kind.SUBTLE
	b.font_size = 14
	b.corner_radius_override = 14
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(88, 34)
	b.sound = "ui_click"
	b.pressed.connect(func() -> void:
		Collection.set_escape_mode(mode_id)
		refresh()
	)
	_escape_bar.add_child(b)
	return b


func _make_dock_tile(btn_name: String, icon: String, callback: Callable) -> SoftButton:
	var b := SoftButton.new()
	b.name = btn_name
	b.kind = SoftButton.Kind.SUBTLE
	b.tile_mode = true
	b.lead_icon = icon
	b.font_size = 17
	b.corner_radius_override = 18
	b.custom_minimum_size = Vector2(64, 64)
	b.pressed.connect(callback)
	_dock.add_child(b)
	return b


## Drop keyboard focus before the menu is hidden so Space (the jump key) can
## never activate the hidden Play button during gameplay.
func release_menu_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()


func refresh() -> void:
	var city_id := Collection.selected("city")
	_city_badge.city_label = Loc.t("collection.item." + city_id).to_upper()
	_city_badge.sub_label = Loc.t("collection.dusk").to_upper()
	_city_badge.accent = UiTokens.city_theme(city_id).get("accent", UiTokens.ACCENT_SUNSET)
	_city_badge.queue_redraw()

	_wallet_chip.coins = Collection.balance()
	_wallet_chip.queue_redraw()
	_settings_btn.tooltip_text = Loc.t("a11y.settings")

	_collection_btn.text = Loc.t("collection.heading")
	_collection_btn.tooltip_text = Loc.t("collection.heading")
	_challenge_btn.text = Loc.t("challenge.menu")
	_challenge_btn.tooltip_text = Loc.t("challenge.menu")
	_shop_btn.text = Loc.t("shop.menu")
	_shop_btn.tooltip_text = Loc.t("shop.menu")
	_shop_btn.visible = Monetization.shop_enabled()
	var gift_st := DailyRewards.status(Collection.ledger, int(Time.get_unix_time_from_system()))
	var can_claim := bool(gift_st.can_claim)
	_gift_btn.text = Loc.t("daily_gift.menu")
	_gift_btn.tooltip_text = Loc.t("daily_gift.menu_ready" if can_claim else "daily_gift.menu")
	_gift_btn.kind = SoftButton.Kind.SUBTLE
	_gift_btn.badge_dot = can_claim

	_cat.set_costume(Collection.selected("cat"), Collection.selected("scarf"))
	_roof.def = CollectionCatalog.dress_roof(_roof.geometry.def, city_id)
	_roof.queue_redraw()
	if _neighbors != null:
		_neighbors.city_id = city_id
		_neighbors.queue_redraw()
	if _roof_skirt != null:
		_roof_skirt.city_id = city_id
		_roof_skirt.def = _roof.def
		_roof_skirt.queue_redraw()
	_subtitle.text = Loc.t("brand.subtitle")
	if _v2_btn != null:
		var v2 := Collection.v2()
		_v2_btn.text = Loc.t("v2.menu.entry", [V2Book.total_stars(v2), V2Book.total_max_stars()])
		_v2_btn.tooltip_text = Loc.t("v2.chapter.title")

	_play_btn.text = Loc.t("menu.journey")
	_play_btn.tooltip_text = Loc.t("a11y.journey")
	var journey := Collection.journey()
	_journey_note.text = Loc.t("menu.journey_progress", [JourneyBook.total_stars(journey), JourneyBook.total_max_stars(), JourneyBook.total_cleared(journey), JourneyBook.total_levels()])

	var mode := Collection.escape_mode()
	if mode == EscapeRules.ROUTE_RUSH:
		_endless_btn.text = Loc.t("escape.menu.rush_btn")
	elif mode == EscapeRules.ROUTE_FLOW:
		_endless_btn.text = Loc.t("escape.menu.flow_btn")
	else:
		_endless_btn.text = Loc.t("menu.endless")
	_endless_btn.tooltip_text = _endless_btn.text

	if _mode_flow_btn != null:
		_mode_flow_btn.text = Loc.t("escape.pill.flow")
		_mode_rush_btn.text = Loc.t("escape.pill.rush")
		_mode_classic_btn.text = Loc.t("escape.pill.classic")
		_mode_flow_btn.kind = SoftButton.Kind.ON if mode == EscapeRules.ROUTE_FLOW else SoftButton.Kind.SUBTLE
		_mode_rush_btn.kind = SoftButton.Kind.ON if mode == EscapeRules.ROUTE_RUSH else SoftButton.Kind.SUBTLE
		_mode_classic_btn.kind = SoftButton.Kind.ON if mode == "endless" else SoftButton.Kind.SUBTLE
		_mode_flow_btn.queue_redraw()
		_mode_rush_btn.queue_redraw()
		_mode_classic_btn.queue_redraw()

	var legacy_best := Save.best_score("endless")
	_best_chip["value"] = legacy_best
	var shown_best := EscapeBook.best_score(Collection.escape(), mode, false) if EscapeRules.is_escape_route(mode) else legacy_best
	_endless_best_note.visible = shown_best > 0
	var best_lbl := Loc.t("escape.best_label" if EscapeRules.is_escape_route(mode) else "menu.endless_best")
	_endless_best_note.text = "%s · %d" % [best_lbl, shown_best]
	_layout()


func _on_language_changed(_lang: String) -> void:
	refresh()


func _on_best_changed(_best: int) -> void:
	refresh()


func _on_setting_changed(_key: String, _value: Variant) -> void:
	refresh()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var tap := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		tap = true
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
		pos = (event as InputEventScreenTouch).position
	if tap and _stage != null:
		var cat_screen := _stage.position + _cat.position * _stage.scale + Vector2(0, -36.0 * _stage.scale.y)
		if pos.distance_to(cat_screen) <= 95.0 * _stage.scale.x:
			_pet_cat(cat_screen)
			accept_event()


func _pet_cat(origin: Vector2) -> void:
	_pet_timer = 0.72
	_cat.set_state(Cat.State.PERFECT)
	Audio.play_sfx("ui_confirm", 0.08, -7.0, 1.25)
	Audio.haptic("landing")
	if not UiTokens.reduced_motion():
		for i in 6:
			var ang := -PI * 0.85 + float(i) * (PI * 0.7 / 5.0) + randf_range(-0.15, 0.15)
			_pet_sparkles.append({
				"pos": origin + Vector2(randf_range(-24, 24), randf_range(-24, 6)),
				"vel": Vector2.from_angle(ang) * randf_range(38.0, 74.0),
				"life": 0.65,
				"max_life": 0.65,
				"size": randf_range(5.0, 8.5),
			})
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var reduced := UiTokens.reduced_motion()
	if not reduced:
		_t += delta
	if _pet_timer > 0.0:
		_pet_timer = maxf(0.0, _pet_timer - delta)
		if _pet_timer <= 0.0:
			_cat.set_state(Cat.State.IDLE)
	if not _pet_sparkles.is_empty():
		var next: Array[Dictionary] = []
		for sp in _pet_sparkles:
			sp.life -= delta
			if sp.life > 0.0:
				sp.pos += sp.vel * delta
				sp.vel.y += 45.0 * delta
				next.append(sp)
		_pet_sparkles = next
		queue_redraw()
	if _stage_aura != null:
		_stage_aura.time = _t
		_stage_aura.reduced = reduced
		if not reduced:
			_stage_aura.queue_redraw()


func _draw() -> void:
	for sp in _pet_sparkles:
		var a := clampf(float(sp.life) / float(sp.max_life), 0.0, 1.0)
		UiDraw.sparkle(self, sp.pos, float(sp.size) * (0.4 + 0.6 * a), Pal.with_alpha(UiTokens.ACCENT_SUNSET, a * 0.92))


func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0 or _wordmark == null:
		return
	var cx := w * 0.5
	var pad := clampf(w * 0.048, 20.0, 34.0)
	var compact_h := h < 900.0
	var top_bar_y := maxf(20.0, safe_top - 10.0)

	# --- Quiet top utility bar ---------------------------------------------
	var gear_sz := 50.0 if not compact_h else 46.0
	_settings_btn.custom_minimum_size = Vector2(gear_sz, gear_sz)
	_settings_btn.size = Vector2(gear_sz, gear_sz)
	_settings_btn.position = Vector2(w - pad - gear_sz, top_bar_y)

	var coin_tw := Typo.ui_semibold().get_string_size(str(Collection.balance()), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var wallet_w := clampf(coin_tw + 50.0, 78.0, 140.0)
	var wallet_h := 40.0
	_wallet_chip.size = Vector2(wallet_w, wallet_h)
	_wallet_chip.position = Vector2(_settings_btn.position.x - 10.0 - wallet_w, top_bar_y + (gear_sz - wallet_h) * 0.5)
	_wallet_chip.queue_redraw()

	var city_w := maxf(120.0, _wallet_chip.position.x - pad - 12.0)
	_city_badge.position = Vector2(pad, top_bar_y + (gear_sz - 40.0) * 0.5)
	_city_badge.size = Vector2(city_w, 40.0)
	_city_badge.queue_redraw()

	# --- Balanced brand lockup ---------------------------------------------
	var title_top := top_bar_y + gear_sz + (12.0 if compact_h else 26.0)
	var max_wm_w := minf(w - pad * 2.4, 520.0)
	var wm_size := 78 if compact_h else 94
	var measured := _wordmark_font.get_string_size("KROVOVI", HORIZONTAL_ALIGNMENT_LEFT, -1, wm_size).x
	if measured > max_wm_w:
		wm_size = int(floor(float(wm_size) * max_wm_w / measured))
	if _wordmark.get_theme_font_size("font_size") != wm_size:
		_wordmark.add_theme_font_size_override("font_size", wm_size)
	var wm_h := float(wm_size) * 1.12
	_wordmark.position = Vector2(0, title_top)
	_wordmark.size = Vector2(w, wm_h)

	var sub_y := title_top + wm_h + 2.0
	_subtitle.position = Vector2(0, sub_y)
	_subtitle.size = Vector2(w, 26.0)
	_crest_divider.position = Vector2(pad + 20.0, sub_y)
	_crest_divider.size = Vector2(w - (pad + 20.0) * 2.0, 26.0)
	_crest_divider.gap_half = maxf(82.0, _subtitle.get_minimum_size().x * 0.58)
	_crest_divider.queue_redraw()

	if _v2_btn != null:
		var v2_w := clampf(w - pad * 2.4, 240.0, 324.0)
		var v2_h := 38.0
		_v2_btn.custom_minimum_size = Vector2(v2_w, v2_h)
		_v2_btn.size = Vector2(v2_w, v2_h)
		_v2_btn.position = Vector2(cx - v2_w * 0.5, sub_y + 34.0)
	if _proto_tag != null:
		_proto_tag.position = Vector2(16.0, sub_y + 76.0)
		_proto_tag.size = Vector2(w - 32.0, 18.0)

	# --- Bottom navigation dock --------------------------------------------
	var bottom_pad := maxf(16.0, safe_bottom - 6.0)
	var dock_w := minf(w - pad * 2.0, 600.0)
	var dock_h := 84.0 if compact_h else 92.0
	var dock_y := h - bottom_pad - dock_h
	_dock.position = Vector2(cx - dock_w * 0.5, dock_y)
	_dock.size = Vector2(dock_w, dock_h)

	var tiles: Array[SoftButton] = [_collection_btn, _challenge_btn]
	if _shop_btn.visible:
		tiles.append(_shop_btn)
	tiles.append(_gift_btn)
	var inner_pad := 7.0
	var tile_gap := 6.0
	var tile_w := (dock_w - inner_pad * 2.0 - tile_gap * float(tiles.size() - 1)) / float(tiles.size())
	var tile_h := dock_h - inner_pad * 2.0
	var tile_fs := 13 if tile_w < 115.0 else (15 if tile_w < 140.0 else 17)
	for i in tiles.size():
		var b := tiles[i]
		b.font_size = tile_fs
		b.custom_minimum_size = Vector2(tile_w, tile_h)
		b.position = Vector2(inner_pad + float(i) * (tile_w + tile_gap), inner_pad)
		b.size = Vector2(tile_w, tile_h)

	# --- Thumb-reachable play actions above the dock -----------------------
	var hero_w := minf(w - pad * 2.0, 440.0)
	var cursor_y := dock_y - (12.0 if compact_h else 18.0)

	if _endless_best_note.visible:
		_endless_best_note.size = Vector2(w - 32.0, 20.0)
		cursor_y -= 20.0
		_endless_best_note.position = Vector2(16.0, cursor_y)
		cursor_y -= 6.0
	else:
		_endless_best_note.position = Vector2(16.0, cursor_y)
		_endless_best_note.size = Vector2(w - 32.0, 0.0)

	if _escape_bar != null:
		var bar_h := 34.0
		cursor_y -= bar_h
		_escape_bar.position = Vector2(cx - hero_w * 0.5, cursor_y)
		_escape_bar.size = Vector2(hero_w, bar_h)
		cursor_y -= 8.0

	var endless_h := 58.0 if compact_h else 64.0
	cursor_y -= endless_h
	_endless_btn.size = Vector2(hero_w, endless_h)
	_endless_btn.position = Vector2(cx - hero_w * 0.5, cursor_y)

	cursor_y -= (26.0 if compact_h else 32.0)
	_journey_note.size = Vector2(w - 32.0, 24.0)
	_journey_note.position = Vector2(16.0, cursor_y)

	var play_h := 66.0 if compact_h else 74.0
	cursor_y -= (play_h + 6.0)
	_play_btn.size = Vector2(hero_w, play_h)
	_play_btn.position = Vector2(cx - hero_w * 0.5, cursor_y)

	# --- Center living rooftop hero stage ----------------------------------
	var stage_top := sub_y + 92.0
	var stage_bot := _play_btn.position.y - 12.0
	var stage_y := lerpf(stage_top, stage_bot, 0.54)
	_stage.position = Vector2(cx, stage_y)
	var avail_stage_h := maxf(170.0, stage_bot - stage_top)
	var s := clampf(minf((w - 52.0) / 390.0, avail_stage_h / 230.0), 0.78, 1.24)
	_stage.scale = Vector2(s, s)
	if _roof_skirt != null:
		_roof_skirt.drop_px = maxf(480.0, (h - stage_y + 80.0) / maxf(s, 0.5))
		_roof_skirt.queue_redraw()
	if _neighbors != null:
		_neighbors.drop_px = maxf(480.0, (h - stage_y + 80.0) / maxf(s, 0.5))
		_neighbors.queue_redraw()
	_stage_aura.position = Vector2.ZERO
	_stage_aura.size = size
	_stage_aura.center = Vector2(cx, stage_y - 26.0 * s)
	_stage_aura.radius = 175.0 * s
	_stage_aura.queue_redraw()
	if _bottom_scrim != null:
		var scrim_top := maxf(stage_y + 42.0 * s, _play_btn.position.y - 96.0)
		_bottom_scrim.position = Vector2(0.0, scrim_top)
		_bottom_scrim.size = Vector2(w, maxf(120.0, h - scrim_top))
		_bottom_scrim.queue_redraw()


# ---------------------------------------------------------------------------
class MenuNeighborRoofs:
	extends Node2D
	var city_id := "sarajevo"
	var drop_px := 620.0

	func _draw() -> void:
		var th := UiTokens.city_theme(city_id)
		var wall_l: Color = Pal.mix(th.land, UiTokens.BG_MIDNIGHT, 0.42)
		var wall_r: Color = wall_l.darkened(0.24)
		var roof_c: Color = Pal.mix(th.roof, UiTokens.BG_MIDNIGHT, 0.46)
		var win_c: Color = Pal.with_alpha(th.accent, 0.34)
		# Left & right lower twilight neighboring rooftops grounding the hero building.
		_draw_neighbor(Vector2(-248.0, 96.0), 175.0, 108.0, roof_c, wall_l, wall_r, win_c, true)
		_draw_neighbor(Vector2(252.0, 108.0), 175.0, 104.0, roof_c.darkened(0.08), wall_l.darkened(0.06), wall_r.darkened(0.06), win_c, false)

	func _draw_neighbor(origin: Vector2, half_w: float, half_h: float, roof_col: Color, south_col: Color, east_col: Color, win_col: Color, left_side: bool) -> void:
		var T := origin + Vector2(0.0, -half_h * 0.5)
		var R := origin + Vector2(half_w, 0.0)
		var B := origin + Vector2(0.0, half_h * 0.5)
		var L := origin + Vector2(-half_w, 0.0)
		var deep := UiTokens.BG_MIDNIGHT
		# South & east walls extending smoothly down into the twilight floor.
		draw_polygon(
			PackedVector2Array([L, B, B + Vector2(0, drop_px), L + Vector2(0, drop_px)]),
			PackedColorArray([south_col, south_col, deep, deep]))
		draw_polygon(
			PackedVector2Array([B, R, R + Vector2(0, drop_px), B + Vector2(0, drop_px)]),
			PackedColorArray([east_col, east_col, deep, deep]))
		# Roof plane + subtle cornice rim.
		draw_colored_polygon(PackedVector2Array([T, R, B, L]), roof_col)
		draw_polyline(PackedVector2Array([L, T, R]), Pal.with_alpha(UiTokens.INK_IVORY, 0.14), 1.4, true)
		# Subtle warm dusk apartment windows along the visible upper stories.
		for row in 3:
			var wy := 28.0 + float(row) * 44.0
			var fade := clampf(1.0 - float(row) * 0.28, 0.25, 1.0)
			for col_i in 3:
				var s := 0.22 + float(col_i) * 0.27
				if (row + col_i + (1 if left_side else 0)) % 2 == 0:
					continue
				var base := L.lerp(B, s) if left_side else B.lerp(R, s)
				var wp := base + Vector2(0, wy)
				var d := (B - L).normalized() if left_side else (R - B).normalized()
				var q := PackedVector2Array([
					wp - d * 7.0, wp + d * 7.0,
					wp + d * 7.0 + Vector2(0, 17.0), wp - d * 7.0 + Vector2(0, 17.0),
				])
				draw_colored_polygon(q, Pal.with_alpha(win_col, win_col.a * fade))


class MenuTowerSkirt:
	extends Node2D
	var geo: RooftopGeometry
	var def: RooftopDef
	var city_id := "sarajevo"
	var drop_px := 620.0

	func _draw() -> void:
		if geo == null or def == null:
			return
		var hw := def.width * 0.5
		var hd := def.depth * 0.5
		var L := Iso.project(Vector2(-hw, hd))
		var B := Iso.project(Vector2(hw, hd))
		var R := Iso.project(Vector2(hw, -hd))
		# Begin cleanly right below the upper-floor balcony/window cornice.
		var seam_k := 0.45 if city_id in ["paris", "istanbul"] else 0.56
		var start_y := def.facade_depth * seam_k * Iso.Z_SCALE
		var L0 := L + Vector2(0, start_y)
		var B0 := B + Vector2(0, start_y)
		var R0 := R + Vector2(0, start_y)

		var south_top: Color
		var east_top: Color
		if city_id == "paris":
			south_top = Color("b69c81")
			east_top = Color("8c7762")
		elif city_id == "istanbul":
			south_top = Color("50606a")
			east_top = Color("3c4952")
		else:
			south_top = Pal.mix(def.wall_color, Pal.CREAM, 0.04)
			east_top = Pal.mix(def.wall_color, Pal.CHARCOAL, 0.30)
		var south_mid := Pal.mix(south_top, UiTokens.BG_MIDNIGHT, 0.52)
		var east_mid := Pal.mix(east_top, UiTokens.BG_MIDNIGHT, 0.56)
		var deep := UiTokens.BG_MIDNIGHT
		var mid_y := minf(190.0, drop_px * 0.40)

		# Upper continuation band (crisp architectural masonry transitioning smoothly).
		draw_polygon(
			PackedVector2Array([L0, B0, B0 + Vector2(0, mid_y), L0 + Vector2(0, mid_y)]),
			PackedColorArray([south_top, south_top, south_mid, south_mid]))
		draw_polygon(
			PackedVector2Array([B0, R0, R0 + Vector2(0, mid_y), B0 + Vector2(0, mid_y)]),
			PackedColorArray([east_top, east_top, east_mid, east_mid]))
		# Lower continuation extending cleanly past the bottom of the screen.
		draw_polygon(
			PackedVector2Array([L0 + Vector2(0, mid_y), B0 + Vector2(0, mid_y), B0 + Vector2(0, drop_px), L0 + Vector2(0, drop_px)]),
			PackedColorArray([south_mid, south_mid, deep, deep]))
		draw_polygon(
			PackedVector2Array([B0 + Vector2(0, mid_y), R0 + Vector2(0, mid_y), R0 + Vector2(0, drop_px), B0 + Vector2(0, drop_px)]),
			PackedColorArray([east_mid, east_mid, deep, deep]))

		# Subtle stone cornice band & corner edge joining upper facade to lower stories.
		var cornice_hi := Pal.with_alpha(UiTokens.INK_IVORY, 0.16)
		var cornice_sh := Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.42)
		draw_line(L0, B0, cornice_hi, 2.2, true)
		draw_line(B0, R0, Pal.with_alpha(UiTokens.INK_IVORY, 0.10), 2.0, true)
		draw_line(L0 + Vector2(0, 3.0), B0 + Vector2(0, 3.0), cornice_sh, 2.4, true)
		draw_line(B0 + Vector2(0, 3.0), R0 + Vector2(0, 3.0), cornice_sh, 2.4, true)
		draw_line(B0, B0 + Vector2(0, minf(260.0, drop_px)), Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.35), 1.6, true)

		# Warm lower-story apartment windows fading gently into twilight mist.
		var th := UiTokens.city_theme(city_id)
		for row in 3:
			var wy := 24.0 + float(row) * 52.0
			var fade := clampf(0.85 - float(row) * 0.28, 0.16, 0.85)
			# South wall (3 bays)
			for i in 3:
				var s := 0.20 + float(i) * 0.30
				var lit := (row + i) % 2 == 0
				_draw_iso_window(L0.lerp(B0, s) + Vector2(0, wy), (B0 - L0).normalized(), lit, th.accent, fade)
			# East wall (2 bays)
			for i in 2:
				var s := 0.28 + float(i) * 0.44
				var lit := (row + i) % 2 == 1
				_draw_iso_window(B0.lerp(R0, s) + Vector2(0, wy), (R0 - B0).normalized(), lit, th.accent, fade * 0.85)

	func _draw_iso_window(center: Vector2, dir: Vector2, lit: bool, accent: Color, fade: float) -> void:
		var hw := 9.0
		var h := 22.0
		var frame := PackedVector2Array([
			center - dir * (hw + 2.0) + Vector2(0, -2.0),
			center + dir * (hw + 2.0) + Vector2(0, -2.0),
			center + dir * (hw + 2.0) + Vector2(0, h + 2.0),
			center - dir * (hw + 2.0) + Vector2(0, h + 2.0),
		])
		draw_colored_polygon(frame, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.48 * fade))
		var glass := PackedVector2Array([
			center - dir * hw,
			center + dir * hw,
			center + dir * hw + Vector2(0, h),
			center - dir * hw + Vector2(0, h),
		])
		var gcol := Pal.with_alpha(accent.lerp(UiTokens.INK_IVORY, 0.18), 0.52 * fade) if lit else Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.55 * fade)
		draw_colored_polygon(glass, gcol)
		if lit:
			# Subtle sill highlight.
			draw_line(center - dir * (hw + 1.5) + Vector2(0, h + 2.5), center + dir * (hw + 1.5) + Vector2(0, h + 2.5), Pal.with_alpha(accent, 0.28 * fade), 1.6, true)


class BottomScrim:
	extends Control

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 2.0 or h < 2.0:
			return
		var deep := UiTokens.BG_MIDNIGHT
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.55), Vector2(0, h * 0.55)]),
			PackedColorArray([Pal.with_alpha(deep, 0.0), Pal.with_alpha(deep, 0.0), Pal.with_alpha(deep, 0.72), Pal.with_alpha(deep, 0.72)]))
		draw_polygon(
			PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([Pal.with_alpha(deep, 0.72), Pal.with_alpha(deep, 0.72), Pal.with_alpha(deep, 0.90), Pal.with_alpha(deep, 0.90)]))


class StageAura:
	extends Control
	var center := Vector2(360, 560)
	var radius := 160.0
	var time := 0.0
	var reduced := false

	func _draw() -> void:
		# Smooth warm twilight lantern glow using radial triangle fan (zero banding).
		UiTokens.draw_radial_fan(self, center, radius * 1.45, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.16), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), 1e9, 40)
		if reduced:
			return
		# Subtle dusk fireflies drifting around the rooftop.
		for k in 8:
			var seed_a := float(k) * 1.47
			var px := center.x + sin(time * (0.38 + float(k % 3) * 0.12) + seed_a) * radius * (0.52 + float(k % 4) * 0.16)
			var py := center.y + cos(time * (0.30 + float(k % 2) * 0.14) + seed_a * 1.3) * radius * 0.48
			var tw := 0.30 + 0.70 * (0.5 + 0.5 * sin(time * 2.0 + seed_a * 2.1))
			draw_circle(Vector2(px, py), 4.2, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.13 * tw))
			draw_circle(Vector2(px, py), 1.8, Pal.with_alpha(UiTokens.INK_IVORY, 0.72 * tw))


class CityBadge:
	extends Control
	var city_label := "SARAJEVO"
	var sub_label := "DUSK"
	var accent := UiTokens.ACCENT_SUNSET

	func _draw() -> void:
		var cy := size.y * 0.5
		# Quiet editorial location indicator — warm lantern dot + crisp type, no heavy capsule.
		draw_circle(Vector2(10.0, cy), 5.5, Pal.with_alpha(accent, 0.26))
		draw_circle(Vector2(10.0, cy), 2.8, accent)
		var f := Typo.with_spacing(Typo.ui_semibold(), 2.2)
		var fs := 16 if size.x >= 165.0 else 13
		var text := "%s · %s" % [city_label, sub_label] if size.x >= 205.0 else city_label
		var base := Typo.baseline(f, fs, size.y)
		draw_string_outline(f, Vector2(24.0, base), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 26.0, fs, 4, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.65))
		draw_string(f, Vector2(24.0, base), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 26.0, fs, Pal.with_alpha(UiTokens.INK_IVORY, 0.92))


class WalletChip:
	extends Control
	var coins: int = 0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, int(size.y * 0.5), Pal.with_alpha(UiTokens.SURFACE_TWILIGHT, 0.84), UiTokens.BORDER_ACCENT, 1)
		var cc := Vector2(18.0, size.y * 0.5)
		draw_circle(cc, 8.5, UiTokens.ACCENT_SUNSET)
		draw_circle(cc, 5.4, Pal.mix(UiTokens.ACCENT_SUNSET, UiTokens.INK_IVORY, 0.42))
		draw_circle(cc, 2.5, UiTokens.ACCENT_TERRACOTTA)
		var f: Font = Typo.ui_semibold()
		var fs := 18
		var base := Typo.baseline(f, fs, size.y)
		draw_string(f, Vector2(33.0, base), str(coins), HORIZONTAL_ALIGNMENT_LEFT, size.x - 40.0, fs, UiTokens.INK_IVORY)


class CrestDivider:
	extends Control
	var gap_half := 86.0

	func _draw() -> void:
		var cy := size.y * 0.5
		var cx := size.x * 0.5
		var left_end := cx - gap_half
		var right_start := cx + gap_half
		if left_end > 16.0:
			draw_line(Vector2(16.0, cy), Vector2(left_end, cy), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.42), 1.2, true)
			UiDraw.diamond(self, Vector2(left_end + 5.0, cy), 3.4, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.82))
		if right_start < size.x - 16.0:
			draw_line(Vector2(right_start, cy), Vector2(size.x - 16.0, cy), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.42), 1.2, true)
			UiDraw.diamond(self, Vector2(right_start - 5.0, cy), 3.4, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.82))


class NavDock:
	extends Control

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.soft_shadow(self, r.grow(-4.0), 24, Color(UiTokens.SURFACE_DEEP.r, UiTokens.SURFACE_DEEP.g, UiTokens.SURFACE_DEEP.b, 0.58), 14.0, 3)
		UiDraw.round_rect(self, r, 24, Pal.with_alpha(UiTokens.BG_MIDNIGHT.lerp(UiTokens.SURFACE_TWILIGHT, 0.45), 0.88), UiTokens.BORDER_SUBTLE, 1)
		draw_line(Vector2(28, 1.5), Vector2(size.x - 28, 1.5), Pal.with_alpha(UiTokens.INK_IVORY, 0.16), 1.2, true)
