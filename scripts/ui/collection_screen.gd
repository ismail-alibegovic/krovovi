class_name CollectionScreen
extends FullScreenPage
## Dedicated full-screen interactive wardrobe and travel collection for Cities,
## Cats, Scarves, and Trails.
## - Cities: live atmospheric city skyline preview + panoramic destination cards.
## - Cats & Scarves: clean twilight studio portrait stage (no mismatched building
##   behind the cat), tap-to-pet sparkles, illustrated draped scarf art.
## - Trails: dedicated starry midnight leap showcase with luminous ribbon arc &
##   live particles, plus wide illustrated trail cards.

signal shop_requested
signal trial_requested(group: String, item: String)

const GROUPS := ["city", "cat", "scarf", "trail"]

var group := "city"
var current_item := ""

var _back: SoftButton
var _heading: Label
var _count_lbl: Label
var _balance: Label
var _tabs: Array[SoftButton] = []

var _preview: Control
var _city_view: Backdrop
var _studio_bg: StudioStage
var _preview_shadow: CatShadow
var _preview_fx: FeedbackFx
var _cat_view: Cat
var _preview_frame: PreviewOverlay
var _preview_hint: Label

var _item_name: Label
var _state: Label
var _item_note: Label
var _status: Label

var _card_scroll: ScrollContainer
var _card_grid: GridContainer
var _cards: Dictionary = {}

var _equipped_pill: EquippedPill
var _use: SoftButton
var _trial_btn: SoftButton
var _shop_btn: SoftButton

var _preview_t := 0.0
var _pet_timer := 0.0
var _pet_sparkles: Array[Dictionary] = []
var _swipe_start := Vector2.INF
var _busy_buy := false


func _build() -> void:
	# --- Header ------------------------------------------------------------
	_back = SoftButton.new()
	_back.name = "Back"
	_back.kind = SoftButton.Kind.ICON
	_back.icon_name = "back"
	_back.custom_minimum_size = Vector2(58, 58)
	_back.pressed.connect(func() -> void: _on_action("close"))
	add_child(_back)

	_heading = Typo.label("", Typo.heading(), 34, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_heading)

	_count_lbl = Typo.label("", Typo.ui_medium(), 16, UiTokens.INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_count_lbl)

	_balance = Typo.label("", Typo.ui_semibold(), 19, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(_balance)

	# --- Category tabs -----------------------------------------------------
	for g: String in GROUPS:
		var b := SoftButton.new()
		b.name = "Tab_" + g
		b.custom_minimum_size = Vector2(0, 46)
		b.kind = SoftButton.Kind.SUBTLE
		b.font_size = 18
		b.corner_radius_override = 18
		b.pressed.connect(func() -> void: _select_group(g))
		add_child(b)
		_tabs.append(b)

	# --- Central interactive showcase --------------------------------------
	_preview = Control.new()
	_preview.name = "PreviewStage"
	_preview.clip_contents = true
	_preview.mouse_filter = Control.MOUSE_FILTER_PASS
	_preview.gui_input.connect(_on_preview_input)
	add_child(_preview)

	_city_view = Backdrop.new()
	_preview.add_child(_city_view)
	_city_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_studio_bg = StudioStage.new()
	_studio_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.add_child(_studio_bg)

	_preview_shadow = CatShadow.new()
	_preview.add_child(_preview_shadow)
	_preview_shadow.z_index = 2
	_preview_shadow.facing = 1.0
	_preview_shadow.amount = 0.78

	_preview_fx = FeedbackFx.new()
	_preview_fx.z_index = 3
	_preview.add_child(_preview_fx)

	_cat_view = Cat.new()
	_cat_view.z_index = 5
	_cat_view.set_state(Cat.State.IDLE)
	_preview.add_child(_cat_view)

	_preview_frame = PreviewOverlay.new()
	_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.add_child(_preview_frame)

	_preview_hint = Typo.label("", Typo.ui_medium(), 15, Pal.with_alpha(UiTokens.INK_IVORY, 0.74), HORIZONTAL_ALIGNMENT_CENTER, true)
	_preview.add_child(_preview_hint)

	# --- Selected item details ---------------------------------------------
	_item_name = Typo.label("", Typo.heading_soft(), 32, UiTokens.INK_IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_item_name)

	_state = Typo.label("", Typo.ui_semibold(), 17, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(_state)

	_item_note = Typo.label("", Typo.ui_regular(), 18, UiTokens.INK_SECONDARY, HORIZONTAL_ALIGNMENT_LEFT)
	_item_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_item_note)

	_status = Typo.label("", Typo.ui_medium(), 17, UiTokens.ACCENT_SUNSET, HORIZONTAL_ALIGNMENT_CENTER)
	_status.hide()
	add_child(_status)

	# --- Browsable scrollable card inventory -------------------------------
	_card_scroll = ScrollContainer.new()
	_card_scroll.name = "ItemScroll"
	_card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(_card_scroll)

	_card_grid = GridContainer.new()
	_card_grid.columns = 3
	_card_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_grid.add_theme_constant_override("h_separation", 12)
	_card_grid.add_theme_constant_override("v_separation", 12)
	_card_scroll.add_child(_card_grid)

	# --- Bottom contextual action bar --------------------------------------
	_equipped_pill = EquippedPill.new()
	_equipped_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_equipped_pill)

	_use = SoftButton.new()
	_use.name = "UseAction"
	_use.custom_minimum_size = Vector2(0, 62)
	_use.kind = SoftButton.Kind.PRIMARY
	_use.font_size = 24
	_use.corner_radius_override = 22
	_use.sound = "ui_confirm"
	_use.pressed.connect(func() -> void: _on_action("use"))
	add_child(_use)

	_trial_btn = SoftButton.new()
	_trial_btn.name = "TrialAction"
	_trial_btn.custom_minimum_size = Vector2(0, 48)
	_trial_btn.kind = SoftButton.Kind.SECONDARY
	_trial_btn.font_size = 19
	_trial_btn.corner_radius_override = 18
	_trial_btn.pressed.connect(func() -> void: _on_action("trial"))
	_trial_btn.hide()
	add_child(_trial_btn)

	_shop_btn = SoftButton.new()
	_shop_btn.name = "ShopAction"
	_shop_btn.custom_minimum_size = Vector2(0, 48)
	_shop_btn.kind = SoftButton.Kind.SECONDARY
	_shop_btn.font_size = 19
	_shop_btn.corner_radius_override = 18
	_shop_btn.pressed.connect(func() -> void: _on_action("shop"))
	_shop_btn.hide()
	add_child(_shop_btn)

	Loc.language_changed.connect(func(_l: String) -> void:
		if _heading != null:
			refresh_texts()
	)


func _draw() -> void:
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([UiTokens.SURFACE_TWILIGHT.darkened(0.22), UiTokens.SURFACE_TWILIGHT.darkened(0.22), UiTokens.BG_MIDNIGHT, UiTokens.BG_MIDNIGHT]))


func _layout() -> void:
	if _heading == null or size.x < 10.0:
		return
	var w := size.x
	var h := size.y
	var pad := clampf(w * 0.045, 18.0, 44.0)
	var cw := minf(w - pad * 2.0, 640.0)
	var left := (w - cw) * 0.5
	var top := maxf(20.0, safe_top - 8.0)
	var bottom_pad := maxf(18.0, safe_bottom - 4.0)

	# Header
	_back.position = Vector2(left - 4.0, top)
	_back.size = Vector2(58, 58)
	_heading.position = Vector2(left + 64.0, top - 2.0)
	_heading.size = Vector2(cw * 0.52, 40)
	_count_lbl.position = Vector2(left + 66.0, top + 37.0)
	_count_lbl.size = Vector2(cw * 0.52, 22)
	_balance.position = Vector2(left + cw * 0.55, top + 12.0)
	_balance.size = Vector2(cw * 0.45, 36)

	# Category tabs
	var tabs_y := top + 68.0
	var tab_gap := 6.0
	var tab_w := (cw - tab_gap * float(GROUPS.size() - 1)) / float(GROUPS.size())
	var tab_fs := 15 if tab_w < 110.0 else 18
	for i in _tabs.size():
		_tabs[i].font_size = tab_fs
		_tabs[i].position = Vector2(left + float(i) * (tab_w + tab_gap), tabs_y)
		_tabs[i].size = Vector2(tab_w, 46)

	# Preview stage (>= 282 px height on standard portrait screens for smoke check & spacious showcase)
	var preview_y := tabs_y + 56.0
	var preview_h := 224.0 if h < 930.0 else clampf(h * 0.255, 286.0, 340.0)
	_preview.position = Vector2(left, preview_y)
	_preview.size = Vector2(cw, preview_h)
	_preview_hint.position = Vector2(0, preview_h - 28.0)
	_preview_hint.size = Vector2(cw, 22.0)
	_layout_preview()

	# Selected item header
	var info_y := preview_y + preview_h + 14.0
	_item_name.position = Vector2(left, info_y)
	_item_name.size = Vector2(cw * 0.68, 38)
	_state.position = Vector2(left + cw * 0.66, info_y + 8.0)
	_state.size = Vector2(cw * 0.34, 26)
	_item_note.position = Vector2(left, info_y + 40.0)
	_item_note.size = Vector2(cw, 26)

	# Action bar anchored at bottom
	var cursor_y := h - bottom_pad
	var has_extra := _trial_btn.visible or _shop_btn.visible
	if has_extra:
		cursor_y -= 50.0
		if _trial_btn.visible and _shop_btn.visible:
			var hw := (cw - 8.0) * 0.5
			_trial_btn.position = Vector2(left, cursor_y)
			_trial_btn.size = Vector2(hw, 50)
			_shop_btn.position = Vector2(left + hw + 8.0, cursor_y)
			_shop_btn.size = Vector2(hw, 50)
		elif _trial_btn.visible:
			_trial_btn.position = Vector2(left, cursor_y)
			_trial_btn.size = Vector2(cw, 50)
		else:
			_shop_btn.position = Vector2(left, cursor_y)
			_shop_btn.size = Vector2(cw, 50)
		cursor_y -= 8.0

	cursor_y -= 66.0
	_use.position = Vector2(left, cursor_y)
	_use.size = Vector2(cw, 66)
	_equipped_pill.position = Vector2(left, cursor_y + 4.0)
	_equipped_pill.size = Vector2(cw, 58)
	_equipped_pill.queue_redraw()

	if _status.visible:
		cursor_y -= 28.0
		_status.position = Vector2(left, cursor_y)
		_status.size = Vector2(cw, 24)
		cursor_y -= 4.0

	# Scrollable card grid fills remaining height with category-optimized proportions
	var grid_top := info_y + 76.0
	var grid_h := maxf(130.0, cursor_y - grid_top - 12.0)
	_card_scroll.position = Vector2(left, grid_top)
	_card_scroll.size = Vector2(cw, grid_h)

	var cols := 3
	var sep := 12.0
	var card_h := 148.0
	match group:
		"city":
			# Wide panoramic destination cards fill the tall canvas gracefully (zero empty void).
			cols = 1
			sep = 14.0
			card_h = clampf((grid_h - sep * 2.0 - 8.0) / 3.0, 108.0, 152.0)
		"cat":
			cols = 2 if cw < 420.0 else 3
			var rows := ceili(float(CollectionCatalog.CATS.size()) / float(cols))
			card_h = clampf((grid_h - sep * float(rows - 1) - 8.0) / float(rows), 132.0, 186.0)
		"scarf":
			cols = 2 if cw < 420.0 else 3
			card_h = clampf((grid_h - sep * 2.0 - 8.0) / 3.0, 124.0, 158.0)
		"trail":
			# Two-column wide sweeping trail cards showcase the full luminous arc.
			cols = 2
			var rows := ceili(float(CollectionCatalog.TRAILS.size()) / 2.0)
			card_h = clampf((grid_h - sep * float(rows - 1) - 8.0) / float(rows), 116.0, 156.0)

	_card_grid.columns = cols
	_card_grid.add_theme_constant_override("h_separation", int(sep))
	_card_grid.add_theme_constant_override("v_separation", int(sep))
	var card_w := floorf((cw - sep * float(cols - 1) - 4.0) / float(cols))
	for card: CollectionCard in _cards.values():
		if is_instance_valid(card):
			card.custom_minimum_size = Vector2(card_w, card_h)
			card.queue_redraw()


func _layout_preview() -> void:
	if _preview == null or _preview.size.x < 10.0:
		return
	var ps := minf(_preview.size.x / 540.0, _preview.size.y / 282.0)
	if group == "trail":
		_cat_view.scale = Vector2.ONE * 1.26 * ps
		_preview_shadow.scale = Vector2.ONE * 1.26 * ps
	elif group == "scarf":
		_cat_view.scale = Vector2.ONE * 1.72 * ps
		_preview_shadow.scale = Vector2.ONE * 1.64 * ps
	else:
		_cat_view.scale = Vector2.ONE * 1.62 * ps
		_preview_shadow.scale = Vector2.ONE * 1.56 * ps

	# Center the cat's four paws cleanly on the studio plinth (accounting for
	# Cat's front-paw sprite anchor offset of ~9.5 local units).
	var plinth_center := Vector2(_preview.size.x * 0.5, _preview.size.y * 0.77)
	var cat_pos := plinth_center + Vector2(10.0 * _cat_view.scale.x, 0.0)
	if group != "trail":
		_cat_view.position = cat_pos
		_preview_shadow.position = cat_pos
	_studio_bg.plinth_center = plinth_center
	_studio_bg.plinth_scale = ps
	_studio_bg.queue_redraw()
	_preview_frame.queue_redraw()


func _on_preview_input(event: InputEvent) -> void:
	var pressed := false
	var released := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		released = not event.pressed
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch:
		pressed = event.pressed
		released = not event.pressed
		pos = (event as InputEventScreenTouch).position
	else:
		return
	if pressed:
		_swipe_start = pos
	elif released and _swipe_start != Vector2.INF:
		var dx := pos.x - _swipe_start.x
		_swipe_start = Vector2.INF
		if absf(dx) > 42.0:
			_move(-1 if dx > 0.0 else 1)
			accept_event()
		elif group in ["cat", "scarf"]:
			_pet_timer = 0.68
			_cat_view.set_state(Cat.State.PERFECT)
			Audio.play_sfx("ui_confirm", 0.08, -7.0, 1.25)
			Audio.haptic("landing")
			if not UiTokens.reduced_motion():
				var origin := Vector2(_preview.size.x * 0.5, _preview.size.y * 0.48)
				for i in 7:
					var ang := -PI * 0.88 + float(i) * (PI * 0.76 / 6.0) + randf_range(-0.14, 0.14)
					_pet_sparkles.append({
						"pos": origin + Vector2(randf_range(-28, 28), randf_range(-20, 12)),
						"vel": Vector2.from_angle(ang) * randf_range(44.0, 86.0),
						"life": 0.65,
						"max_life": 0.65,
						"size": randf_range(5.5, 9.0),
					})
			accept_event()


func _animate(delta: float) -> void:
	var reduced := UiTokens.reduced_motion()
	if _pet_timer > 0.0:
		_pet_timer = maxf(0.0, _pet_timer - delta)
		if _pet_timer <= 0.0 and group != "trail":
			_cat_view.set_state(Cat.State.IDLE)
	if not _pet_sparkles.is_empty():
		var next: Array[Dictionary] = []
		for sp in _pet_sparkles:
			sp.life -= delta
			if sp.life > 0.0:
				sp.pos += sp.vel * delta
				sp.vel.y += 45.0 * delta
				next.append(sp)
		_pet_sparkles = next
		_preview_frame.sparkles = _pet_sparkles
		_preview_frame.queue_redraw()
	if group != "city":
		if not reduced:
			_preview_t += delta
		_studio_bg.time = _preview_t
		_studio_bg.reduced = reduced
		if not reduced:
			_studio_bg.queue_redraw()
	if group == "trail" and is_instance_valid(_preview_fx):
		# Smooth continuous left-to-right parabolic leap loop (no awkward ping-pong).
		var phase := 0.56 if reduced else fposmod(_preview_t * 0.55, 1.0)
		var arc_p := _trail_arc_point(phase)
		_cat_view.position = arc_p
		_cat_view.snap_facing(1.0)
		_cat_view.flight_progress = phase
		_cat_view.set_state(Cat.State.AIRBORNE)
		var edge_fade := clampf(minf(phase * 5.0, (1.0 - phase) * 5.0), 0.0, 1.0)
		_cat_view.modulate.a = edge_fade
		_studio_bg.trail_phase = phase
		_studio_bg.queue_redraw()
		if not reduced and phase > 0.08 and phase < 0.90:
			_preview_fx.trail_step(arc_p + Vector2(-18.0, -14.0), current_item, 0, delta)
		elif phase <= 0.05:
			_preview_fx.clear()
	else:
		_cat_view.modulate.a = 1.0


func _trail_arc_point(t: float) -> Vector2:
	var w := _preview.size.x
	var h := _preview.size.y
	var x := lerpf(w * 0.14, w * 0.86, t)
	var y := h * 0.72 - sin(t * PI) * (h * 0.34)
	return Vector2(x, y)


func show_collection() -> void:
	get_viewport().gui_release_focus()
	_status.text = ""
	_busy_buy = false
	group = "city"
	current_item = Collection.selected(group)
	open()


func set_trial_feedback(key: String) -> void:
	_status.text = Loc.t(key)
	refresh_texts()


func _select_group(next_group: String) -> void:
	group = next_group
	current_item = Collection.selected(group)
	_status.text = ""
	_pet_timer = 0.0
	_pet_sparkles.clear()
	_preview_frame.sparkles = _pet_sparkles
	_preview_t = 0.32
	if is_instance_valid(_preview_fx):
		_preview_fx.clear()
	_rebuild_cards()
	refresh_texts()


func _select_item(item_id: String) -> void:
	if current_item == item_id:
		return
	current_item = item_id
	_status.text = ""
	if is_instance_valid(_preview_fx):
		_preview_fx.clear()
	Audio.play_sfx("ui_click", 0.04, -5.0)
	refresh_texts()


func _move(delta: int) -> void:
	var ids := CollectionCatalog.entries(group).keys()
	current_item = str(ids[posmod(ids.find(current_item) + delta, ids.size())])
	_status.text = ""
	if is_instance_valid(_preview_fx):
		_preview_fx.clear()
	refresh_texts()


func _on_action(id: String) -> void:
	if id == "close":
		close()
	elif id == "shop":
		close_immediately()
		shop_requested.emit()
	elif id == "trial":
		trial_requested.emit(group, current_item)
	elif id == "use":
		if _busy_buy:
			return
		_busy_buy = true
		var was_locked := not Collection.ledger.has_item(group, current_item)
		if Collection.choose(group, current_item, was_locked):
			if was_locked:
				Audio.play_unlock()
				Audio.haptic("perfect")
			_status.text = Loc.t("collection.unlocked") if was_locked else ""
		else:
			_status.text = Loc.t("collection.save_error")
		_busy_buy = false
		refresh_texts()


func _rebuild_cards() -> void:
	for c in _card_grid.get_children():
		c.queue_free()
	_cards.clear()
	var ids := CollectionCatalog.entries(group).keys()
	for raw_id in ids:
		var item_id := str(raw_id)
		var card := CollectionCard.new()
		card.group = group
		card.item_id = item_id
		card.pressed.connect(func() -> void: _select_item(item_id))
		_card_grid.add_child(card)
		_cards[item_id] = card


func refresh_texts() -> void:
	if _balance == null:
		return
	var ids := CollectionCatalog.entries(group).keys()
	if not current_item in ids:
		current_item = str(ids[0])
	if _cards.size() != ids.size() or not _cards.has(current_item):
		_rebuild_cards()

	for i in GROUPS.size():
		_tabs[i].text = Loc.t("collection.tab." + GROUPS[i])
		_tabs[i].kind = SoftButton.Kind.ON if group == GROUPS[i] else SoftButton.Kind.SUBTLE
		_tabs[i].queue_redraw()

	var owned_count := 0
	for raw_id in ids:
		if Collection.ledger.has_item(group, str(raw_id)):
			owned_count += 1
	_heading.text = Loc.t("collection.heading")
	_count_lbl.text = Loc.t("collection.unlocked_count", [owned_count, ids.size()])
	_balance.text = Loc.t("collection.wallet", [Collection.balance()])
	_item_name.text = Loc.t("collection.item." + current_item)
	_back.tooltip_text = Loc.t("collection.back")

	if group in ["cat", "scarf"]:
		_preview_hint.text = Loc.t("collection.preview_hint")
		_preview_hint.visible = true
	else:
		_preview_hint.text = ""
		_preview_hint.visible = false

	# Update live preview (never mutates persistence)
	var show_city := current_item if group == "city" else Collection.selected("city")
	_city_view.set_city(show_city)
	_city_view.visible = group == "city"
	_studio_bg.visible = group != "city"
	_studio_bg.mode = group
	_studio_bg.item_id = current_item
	_studio_bg.queue_redraw()

	_cat_view.visible = group != "city"
	_preview_shadow.visible = group in ["cat", "scarf"]
	if group != "trail":
		_cat_view.set_state(Cat.State.PERFECT if _pet_timer > 0.0 else Cat.State.IDLE)
		_cat_view.snap_facing(1.0)
		_cat_view.wind = 0.48 if group == "scarf" else 0.08
		_preview_shadow.facing = 1.0
	else:
		_cat_view.wind = 0.85
	_cat_view.set_costume(current_item if group == "cat" else Collection.selected("cat"), current_item if group == "scarf" else Collection.selected("scarf"))

	# Top-left badge inside the preview viewport
	_preview_frame.badge_text = "%s · %s" % [Loc.t("collection.item." + show_city).to_upper(), Loc.t("collection.dusk").to_upper()] if group == "city" else ""
	_preview_frame.swatch_colors = CollectionCatalog.SCARVES.get(current_item, {}).get("colors", []) if group == "scarf" else []
	_preview_frame.queue_redraw()
	_layout_preview()

	# Update card grid states
	var bal := Collection.balance()
	var equipped_id := Collection.selected(group)
	for raw_id in ids:
		var item_id := str(raw_id)
		var card: CollectionCard = _cards.get(item_id)
		if card == null:
			continue
		card.title = Loc.t("collection.item." + item_id)
		if group == "city":
			card.subtitle = Loc.t("collection.city." + item_id)
		elif group == "trail":
			card.subtitle = Loc.t("collection.trail." + item_id)
		else:
			card.subtitle = ""
		card.cost = CollectionCatalog.price(group, item_id)
		card.is_owned = Collection.ledger.has_item(group, item_id)
		card.is_equipped = equipped_id == item_id
		card.is_previewed = current_item == item_id
		card.can_afford = bal >= card.cost
		card.tooltip_text = card.title
		card.queue_redraw()

	# Action bar: hide disabled CTA for equipped items and display clean Equipped badge
	var selected := equipped_id == current_item
	var owned := Collection.ledger.has_item(group, current_item)
	var trial_active := str(Collection.trial_overrides.get(group, "")) == current_item
	var price := CollectionCatalog.price(group, current_item)
	_state.text = Loc.t("collection.selected" if selected else ("collection.trial_active" if trial_active else ("collection.owned" if owned else "collection.locked")))
	_state.add_theme_color_override("font_color", UiTokens.STATE_SUCCESS if selected else (UiTokens.INK_SECONDARY if owned else UiTokens.ACCENT_SUNSET))

	_use.disabled = selected or not Collection.ledger.available or (not owned and bal < price)
	_use.visible = not selected
	_equipped_pill.visible = selected
	_equipped_pill.label_text = Loc.t("collection.equipped_badge")
	_equipped_pill.queue_redraw()

	_use.kind = SoftButton.Kind.SUBTLE if _use.disabled else SoftButton.Kind.PRIMARY
	_use.lead_icon = "" if owned else ("lock" if bal < price else "")
	_use.text = Loc.t("collection.selected") if selected else (Loc.t("collection.use") if owned else Loc.t("collection.unlock", [price]))

	_trial_btn.visible = not owned and not trial_active and Monetization.can_offer_reward("trial")
	_trial_btn.text = Loc.t("collection.try_video")
	_shop_btn.visible = not owned and bal < price and Monetization.shop_enabled()
	_shop_btn.text = Loc.t("collection.get_coins")

	if not owned:
		_item_note.text = Loc.t("collection.need", [price - bal]) if price > bal else Loc.t("collection.afford")
	elif group == "city":
		_item_note.text = Loc.t("collection.city." + current_item)
	elif group == "trail":
		_item_note.text = Loc.t("collection.trail." + current_item)
	else:
		_item_note.text = Loc.t("collection.cosmetic")

	_status.visible = not _status.text.is_empty()
	_layout()


# ---------------------------------------------------------------------------
# Shared illustrated fabric scarf helper (reused by DailyRewardScreen Day 7!)
# ---------------------------------------------------------------------------
static func draw_scarf_art(ci: CanvasItem, center: Vector2, scale_w: float, colors: Array) -> void:
	if colors.size() < 3:
		return
	var main_col: Color = colors[0]
	var dark_col: Color = colors[1]
	var trim_col: Color = colors[2]
	var s := scale_w / 100.0

	# Soft warm glow behind scarf
	UiTokens.draw_radial_fan(ci, center + Vector2(0, 2.0 * s), 44.0 * s, Pal.with_alpha(main_col, 0.22), Pal.with_alpha(main_col, 0.0), 1e9, 24)

	# Back draped tail (sweeping down-right with subtle curve)
	var back_tail := PackedVector2Array([
		center + Vector2(10, 4) * s,
		center + Vector2(26, 2) * s,
		center + Vector2(36, 25) * s,
		center + Vector2(21, 29) * s,
	])
	ci.draw_colored_polygon(back_tail, dark_col)
	# Subtle fringe on back tail
	for k in 4:
		var t := float(k) / 3.0
		var fp := (center + Vector2(22, 28) * s).lerp(center + Vector2(35, 25) * s, t)
		ci.draw_line(fp, fp + Vector2(2.0, 5.5) * s, Pal.with_alpha(trim_col, 0.72), maxf(1.2, 1.5 * s), true)

	# Front draped tail (flowing gracefully forward-right)
	var front_tail := PackedVector2Array([
		center + Vector2(-2, 6) * s,
		center + Vector2(15, 5) * s,
		center + Vector2(22, 31) * s,
		center + Vector2(5, 32) * s,
	])
	ci.draw_colored_polygon(front_tail, main_col)
	# Decorative trim band near tail end
	ci.draw_line(center + Vector2(5.5, 24.5) * s, center + Vector2(20.5, 24.0) * s, Pal.with_alpha(trim_col, 0.90), maxf(1.6, 2.2 * s), true)
	ci.draw_line(center + Vector2(6.0, 28.0) * s, center + Vector2(21.2, 27.5) * s, Pal.with_alpha(dark_col, 0.55), maxf(1.2, 1.4 * s), true)
	for k in 5:
		var t := float(k) / 4.0
		var fp := (center + Vector2(6, 31.5) * s).lerp(center + Vector2(21, 30.8) * s, t)
		ci.draw_line(fp, fp + Vector2(0.8, 5.5) * s, Pal.with_alpha(trim_col, 0.85), maxf(1.2, 1.5 * s), true)

	# Main sculpted collar loop (curved silk/knit wrap)
	var collar := PackedVector2Array()
	var top_arc := PackedVector2Array()
	var bot_arc := PackedVector2Array()
	for i in 15:
		var t := float(i) / 14.0
		var x := lerpf(-34.0, 32.0, t)
		var sag := sin(t * PI) * 8.5
		top_arc.append(center + Vector2(x, -17.0 + sag * 0.65) * s)
		bot_arc.append(center + Vector2(x, 4.0 + sag) * s)
	for p in top_arc:
		collar.append(p)
	for i in range(bot_arc.size() - 1, -1, -1):
		collar.append(bot_arc[i])
	ci.draw_colored_polygon(collar, main_col)

	# Soft lower shadow fold & upper highlight along the wrap
	ci.draw_polyline(bot_arc, dark_col, maxf(1.8, 2.6 * s), true)
	ci.draw_polyline(top_arc, Pal.with_alpha(main_col.lightened(0.28), 0.75), maxf(1.5, 2.0 * s), true)

	# Woven gold/silk trim stripe running along the scarf fold
	var stripe := PackedVector2Array()
	for i in 13:
		var t := 0.08 + 0.84 * (float(i) / 12.0)
		var x := lerpf(-34.0, 32.0, t)
		var sag := sin(t * PI) * 8.5
		stripe.append(center + Vector2(x, -6.0 + sag * 0.85) * s)
	ci.draw_polyline(stripe, Pal.with_alpha(trim_col, 0.92), maxf(1.8, 2.6 * s), true)

	# Soft knot/drape highlight on the right side where the tails emerge
	var knot := PackedVector2Array([
		center + Vector2(2, -10) * s,
		center + Vector2(16, -9) * s,
		center + Vector2(18, 9) * s,
		center + Vector2(0, 10) * s,
	])
	ci.draw_colored_polygon(knot, main_col.lightened(0.10))
	ci.draw_polyline(PackedVector2Array([knot[0], knot[1], knot[2], knot[3], knot[0]]), Pal.with_alpha(dark_col, 0.65), maxf(1.2, 1.6 * s), true)


# ---------------------------------------------------------------------------
# Sub-components: StudioStage, PreviewOverlay, EquippedPill, CollectionCard
# ---------------------------------------------------------------------------
class StudioStage:
	extends Control
	var mode := "cat"
	var item_id := "black"
	var plinth_center := Vector2(300, 220)
	var plinth_scale := 1.0
	var time := 0.0
	var reduced := false
	var trail_phase := 0.5

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 8.0 or h < 8.0:
			return
		# Deep velvet twilight portrait studio backdrop
		var top_c := Color("162238") if mode != "trail" else Color("0d1426")
		var mid_c := Color("1c2a42") if mode != "trail" else Color("141e36")
		var bot_c := Color("101827")
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.62), Vector2(0, h * 0.62)]),
			PackedColorArray([top_c, top_c, mid_c, mid_c]))
		draw_polygon(
			PackedVector2Array([Vector2(0, h * 0.62), Vector2(w, h * 0.62), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([mid_c, mid_c, bot_c, bot_c]))

		# Delicate twinkling stars across the upper studio backdrop
		for i in 26:
			var sx := fposmod(float(i * 97 + 19), 101.0) / 101.0 * w
			var sy := fposmod(float(i * 53 + 11), 89.0) / 89.0 * (h * (0.68 if mode == "trail" else 0.56))
			var tw := 0.55 if reduced else (0.40 + 0.60 * (0.5 + 0.5 * sin(time * 1.6 + float(i) * 1.9)))
			var sr := 1.4 if i % 4 != 0 else 2.2
			draw_circle(Vector2(sx, sy), sr, Pal.with_alpha(UiTokens.INK_IVORY, 0.52 * tw))

		if mode == "trail":
			_draw_trail_stage(w, h)
		else:
			_draw_portrait_studio(w, h)

	func _draw_portrait_studio(w: float, h: float) -> void:
		# Subtle accent halo matched to the previewed scarf or warm sunset studio light
		var halo_col := UiTokens.ACCENT_SUNSET
		if mode == "scarf":
			var sc: Array = CollectionCatalog.SCARVES.get(item_id, CollectionCatalog.SCARVES["dusk"]).colors
			halo_col = sc[0].lerp(UiTokens.ACCENT_SUNSET, 0.35)
		var spot := Vector2(w * 0.5, h * 0.50)
		UiTokens.draw_radial_fan(self, spot, minf(w, h) * 0.58, Pal.with_alpha(halo_col, 0.24), Pal.with_alpha(halo_col, 0.0), 1e9, 36)
		UiTokens.draw_radial_fan(self, spot, minf(w, h) * 0.30, Pal.with_alpha(UiTokens.INK_IVORY, 0.12), Pal.with_alpha(UiTokens.INK_IVORY, 0.0), 1e9, 28)

		# Delicate true-polygon crescent moon in the upper right (no dark cutout disc).
		var mc := Vector2(w * 0.84, h * 0.22)
		var mr := 17.0 * plinth_scale
		UiTokens.draw_radial_fan(self, mc, mr * 2.8, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.16), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.0), 1e9, 24)
		var cut_c := mc + Vector2(mr * 0.44, -mr * 0.20)
		var cut_r := mr * 0.86
		var cpts := _crescent_poly(mc, mr, cut_c, cut_r)
		if cpts.size() >= 3:
			draw_colored_polygon(cpts, Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.92))

		# Minimalist circular twilight pedestal right beneath the cat's paws
		var pc := plinth_center + Vector2(0.0, 2.0 * plinth_scale)
		var rx := 104.0 * plinth_scale
		var ry := 24.0 * plinth_scale
		# Pedestal drop shadow
		_draw_ellipse(pc + Vector2(0, 10.0 * plinth_scale), rx * 1.08, ry * 1.12, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.65))
		# Pedestal side rim
		_draw_ellipse(pc + Vector2(0, 5.5 * plinth_scale), rx, ry, Color("1a263c"))
		# Pedestal top disc
		_draw_ellipse(pc, rx, ry, Color("263650"))
		# Subtle golden inner ring
		_draw_ellipse_ring(pc, rx * 0.88, ry * 0.84, Pal.with_alpha(halo_col, 0.44), 1.6)
		_draw_ellipse_ring(pc, rx, ry, Pal.with_alpha(UiTokens.INK_IVORY, 0.20), 1.3)

		# Ambient drifting studio dust motes
		if not reduced:
			for k in 6:
				var a := float(k) * 1.73
				var mx := w * 0.5 + sin(time * 0.42 + a) * w * 0.32
				var my := h * 0.46 + cos(time * 0.34 + a * 1.4) * h * 0.24
				var tw := 0.3 + 0.7 * (0.5 + 0.5 * sin(time * 2.2 + a))
				draw_circle(Vector2(mx, my), 3.6, Pal.with_alpha(halo_col, 0.14 * tw))
				draw_circle(Vector2(mx, my), 1.5, Pal.with_alpha(UiTokens.INK_IVORY, 0.70 * tw))

	func _draw_trail_stage(w: float, h: float) -> void:
		var cols: Array = CollectionCatalog.TRAILS.get(item_id, CollectionCatalog.TRAILS["none"]).colors
		var c0: Color = cols[0]
		var c1: Color = cols[1]
		# Subtle twilight horizon glow & low distant dark rooftop silhouettes along the very bottom
		UiTokens.draw_radial_fan(self, Vector2(w * 0.5, h * 0.92), w * 0.55, Pal.with_alpha(c1, 0.14), Pal.with_alpha(c1, 0.0), 1e9, 32)
		var roof_col := Color("0c1322")
		var x := 0.0
		var idx := 0
		while x < w:
			var bw := 36.0 + float((idx * 19) % 34)
			var bh := 18.0 + float((idx * 29) % 26)
			draw_rect(Rect2(x, h - bh, bw - 3.0, bh + 2.0), roof_col)
			if idx % 3 == 0:
				draw_rect(Rect2(x + bw * 0.35, h - bh + 7.0, 4.0, 5.0), Pal.with_alpha(UiTokens.ACCENT_SUNSET, 0.32))
			x += bw
			idx += 1

		# Luminous sweeping ribbon curve trailing behind the leaping cat
		var head_t := clampf(trail_phase, 0.02, 0.98)
		var tail_t := maxf(0.0, head_t - 0.52)
		var segs := 28
		if item_id == "none":
			# Classic Air: delicate silver-ivory motion streamlines behind the leap
			for line_i in 3:
				var y_off := float(line_i - 1) * 10.0 - 16.0
				var pts := PackedVector2Array()
				for s in 14:
					var f := float(s) / 13.0
					var tt := lerpf(maxf(0.0, head_t - 0.28), maxf(0.0, head_t - 0.04), f)
					pts.append(Vector2(lerpf(w * 0.14, w * 0.86, tt), h * 0.72 - sin(tt * PI) * (h * 0.34) + y_off))
				if pts.size() >= 2:
					draw_polyline(pts, Pal.with_alpha(UiTokens.INK_IVORY, 0.24 - absf(float(line_i - 1)) * 0.07), 2.0, true)
		else:
			for s in segs:
				var f0 := float(s) / float(segs)
				var f1 := float(s + 1) / float(segs)
				var t0 := lerpf(tail_t, head_t, f0)
				var t1 := lerpf(tail_t, head_t, f1)
				var p0 := Vector2(lerpf(w * 0.14, w * 0.86, t0), h * 0.72 - sin(t0 * PI) * (h * 0.34) - 18.0)
				var p1 := Vector2(lerpf(w * 0.14, w * 0.86, t1), h * 0.72 - sin(t1 * PI) * (h * 0.34) - 18.0)
				var col := c1.lerp(c0, f1)
				var alpha := pow(f1, 1.5)
				draw_line(p0, p1, Pal.with_alpha(col, 0.24 * alpha), lerpf(3.0, 18.0, f1), true)
				draw_line(p0, p1, Pal.with_alpha(col, 0.88 * alpha), lerpf(1.2, 6.0, f1), true)
				if s % 4 == 2 and f1 > 0.25:
					var sp := p1 + Vector2(0, sin(float(s) * 2.3 + time * 4.0) * 10.0)
					if item_id in ["stardust", "golden"]:
						UiDraw.sparkle(self, sp, lerpf(3.5, 8.5, f1), Pal.with_alpha(c0, 0.90 * alpha))
					elif item_id == "sakura":
						_draw_petal(sp, lerpf(3.5, 6.5, f1), float(s) + time * 2.0, Pal.with_alpha(c0, 0.88 * alpha))
					else:
						draw_circle(sp, lerpf(2.0, 4.2, f1), Pal.with_alpha(c0, 0.88 * alpha))

	func _draw_petal(c: Vector2, r: float, ang: float, col: Color) -> void:
		draw_set_transform(c, ang, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -r), Vector2(r * 0.65, -r * 0.1), Vector2(0, r), Vector2(-r * 0.65, -r * 0.1)
		]), col)
		draw_set_transform(Vector2.ZERO)

	func _draw_ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 36:
			var a := TAU * float(i) / 36.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _draw_ellipse_ring(c: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
		var pts := PackedVector2Array()
		for i in 37:
			var a := TAU * float(i) / 36.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col, width, true)

	func _crescent_poly(c: Vector2, r: float, cut: Vector2, cut_r: float) -> PackedVector2Array:
		var n := 64
		var outer: Array[bool] = []
		for i in n:
			var p := c + Vector2.from_angle(TAU * float(i) / float(n)) * r
			outer.append(p.distance_to(cut) > cut_r)
		var start := 0
		for i in n:
			if outer[i] and not outer[(i - 1 + n) % n]:
				start = i
				break
		var pts := PackedVector2Array()
		for k in n:
			var i := (start + k) % n
			if not outer[i]:
				break
			pts.append(c + Vector2.from_angle(TAU * float(i) / float(n)) * r)
		if pts.size() < 2:
			return pts
		var a0 := (pts[pts.size() - 1] - cut).angle()
		var a1 := (pts[0] - cut).angle()
		var sweep := wrapf(a1 - a0, -TAU, 0.0)
		var toward := (c - cut).angle()
		if absf(angle_difference(a0 + sweep * 0.5, toward)) > absf(angle_difference(a0 + (sweep + TAU) * 0.5, toward)):
			sweep += TAU
		for k in range(1, 32):
			pts.append(cut + Vector2.from_angle(a0 + sweep * float(k) / 32.0) * cut_r)
		return pts


class PreviewOverlay:
	extends Control
	var badge_text := ""
	var swatch_colors: Array = []
	var sparkles: Array[Dictionary] = []

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.y > 48.0:
			draw_polygon(
				PackedVector2Array([Vector2(0, r.size.y - 46.0), Vector2(r.size.x, r.size.y - 46.0), Vector2(r.size.x, r.size.y), Vector2(0, r.size.y)]),
				PackedColorArray([Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.0), Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.0), Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.72), Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.72)]))
		if not badge_text.is_empty():
			var f := Typo.with_spacing(Typo.ui_semibold(), 1.8)
			var fs := 13
			var tw := f.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var pr := Rect2(14.0, 14.0, tw + 26.0, 28.0)
			UiDraw.round_rect(self, pr, 14, Pal.with_alpha(UiTokens.BG_MIDNIGHT, 0.72), UiTokens.BORDER_ACCENT, 1)
			draw_circle(Vector2(pr.position.x + 12.0, pr.get_center().y), 3.0, UiTokens.ACCENT_SUNSET)
			draw_string(f, Vector2(pr.position.x + 20.0, pr.position.y + Typo.baseline(f, fs, pr.size.y)), badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTokens.INK_IVORY)
		if swatch_colors.size() >= 3:
			var sr := Rect2(14.0, 14.0, 74.0, 28.0)
			UiDraw.round_rect(self, sr, 14, Pal.with_alpha(UiTokens.BG_MIDNIGHT, 0.72), UiTokens.BORDER_MEDIUM, 1)
			for i in 3:
				var sc := Vector2(sr.position.x + 17.0 + float(i) * 20.0, sr.get_center().y)
				draw_circle(sc, 7.0, swatch_colors[i])
				draw_arc(sc, 7.0, 0.0, TAU, 18, Pal.with_alpha(UiTokens.INK_IVORY, 0.35), 1.0, true)
		for sp in sparkles:
			var a := clampf(float(sp.life) / float(sp.max_life), 0.0, 1.0)
			UiDraw.sparkle(self, sp.pos, float(sp.size) * (0.4 + 0.6 * a), Pal.with_alpha(UiTokens.ACCENT_SUNSET, a * 0.94))
		UiDraw.round_rect(self, r, UiTokens.RAD_LG, Color(0, 0, 0, 0), UiTokens.BORDER_MEDIUM, 2)


class EquippedPill:
	extends Control
	var label_text := "Equipped"

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiDraw.round_rect(self, r, 20, Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.14), Pal.with_alpha(UiTokens.STATE_SUCCESS, 0.52), 1)
		var f := Typo.ui_semibold()
		var fs := 22
		var tw := f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var total := 24.0 + 10.0 + tw
		var sx := (size.x - total) * 0.5
		var cy := size.y * 0.5
		draw_polyline(PackedVector2Array([
			Vector2(sx + 2.0, cy + 1.0), Vector2(sx + 9.0, cy + 8.0), Vector2(sx + 21.0, cy - 7.0)
		]), UiTokens.STATE_SUCCESS, 3.0, true)
		draw_string(f, Vector2(sx + 32.0, Typo.baseline(f, fs, size.y)), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTokens.STATE_SUCCESS)


class CollectionCard:
	extends BaseButton
	var group := "cat"
	var item_id := "black"
	var title := ""
	var subtitle := ""
	var cost := 0
	var is_owned := false
	var is_equipped := false
	var is_previewed := false
	var can_afford := false
	var _hovered := false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hovered = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hovered = false; queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-2.0)
		var bg := UiTokens.SURFACE_ELEVATED if is_previewed else (UiTokens.SURFACE_TWILIGHT if is_owned else UiTokens.STATE_LOCKED_BG)
		if _hovered:
			bg = bg.lightened(0.08)
		var border := UiTokens.ACCENT_SUNSET if is_previewed else (UiTokens.STATE_SUCCESS if is_equipped else (UiTokens.BORDER_MEDIUM if is_owned else UiTokens.BORDER_SUBTLE))
		var bw := 2 if (is_previewed or is_equipped) else 1
		UiDraw.round_rect(self, r, UiTokens.RAD_MD, Pal.with_alpha(bg, 0.96), border, bw)
		# Crisp inner top specular accent
		draw_line(Vector2(r.position.x + 18.0, r.position.y + 1.5), Vector2(r.end.x - 18.0, r.position.y + 1.5), Pal.with_alpha(UiTokens.INK_IVORY, 0.14 if is_previewed else 0.07), 1.2, true)

		if group == "city":
			_draw_city_banner_card(r)
		else:
			_draw_grid_card(r)

		if has_focus():
			UiDraw.round_rect(self, r.grow(2.5), UiTokens.RAD_MD + 2, Color(0, 0, 0, 0), UiTokens.ACCENT_SUNSET, 2)

	func _draw_city_banner_card(r: Rect2) -> void:
		var art_w := clampf(r.size.x * 0.42, 132.0, 236.0)
		var art := Rect2(r.position.x + 10.0, r.position.y + 10.0, art_w, r.size.y - 20.0)
		_draw_city_panorama(art)

		var tx := art.end.x + 16.0
		var tw := maxf(80.0, r.end.x - tx - 14.0)
		var f_title := Typo.heading_soft()
		var fs_title := 24 if r.size.y >= 115.0 else 21
		draw_string(f_title, Vector2(tx, r.position.y + 36.0), title, HORIZONTAL_ALIGNMENT_LEFT, tw - 32.0, fs_title, UiTokens.INK_IVORY)

		var f_sub := Typo.ui_regular()
		var fs_sub := 14 if r.size.x < 420.0 else 15
		draw_string(f_sub, Vector2(tx, r.position.y + 60.0), subtitle, HORIZONTAL_ALIGNMENT_LEFT, tw, fs_sub, UiTokens.INK_SECONDARY)

		# Bottom status / price pill
		var pill_h := 28.0
		var pill_y := r.end.y - pill_h - 12.0
		var f_pill := Typo.ui_semibold()
		var p_txt := Loc.t("collection.equipped_badge") if is_equipped else (Loc.t("collection.owned") if is_owned else Loc.t("collection.wallet", [cost]))
		var p_col := UiTokens.STATE_SUCCESS if is_equipped else (UiTokens.INK_SECONDARY if is_owned else (UiTokens.ACCENT_SUNSET if can_afford else UiTokens.INK_MUTED))
		var p_bg := Pal.with_alpha(p_col, 0.15)
		var p_w := minf(tw, f_pill.get_string_size(p_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0)
		var pill := Rect2(tx, pill_y, p_w, pill_h)
		UiDraw.round_rect(self, pill, 14, p_bg, Pal.with_alpha(p_col, 0.42), 1)
		draw_string(f_pill, Vector2(pill.position.x, pill.position.y + Typo.baseline(f_pill, 13, pill_h)), p_txt, HORIZONTAL_ALIGNMENT_CENTER, p_w, 13, p_col)

		_draw_corner_badge(Vector2(r.end.x - 22.0, r.position.y + 22.0))

	func _draw_grid_card(r: Rect2) -> void:
		var swatch := Rect2(r.position.x + 8.0, r.position.y + 8.0, r.size.x - 16.0, r.size.y * 0.58)
		_draw_swatch(swatch)
		_draw_corner_badge(Vector2(r.end.x - 18.0, r.position.y + 18.0))

		var f_name := Typo.ui_semibold()
		var fs_name := 15 if r.size.x < 145.0 else 17
		var name_y := swatch.end.y + 22.0
		draw_string(f_name, Vector2(r.position.x + 8.0, name_y), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0, fs_name, UiTokens.INK_IVORY if is_owned or is_previewed else UiTokens.INK_SECONDARY)

		var f_sub := Typo.ui_medium()
		var sub_y := r.end.y - 12.0
		if is_equipped:
			draw_string(f_sub, Vector2(r.position.x + 8.0, sub_y), Loc.t("collection.equipped_badge"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0, 13, UiTokens.STATE_SUCCESS)
		elif is_owned:
			draw_string(f_sub, Vector2(r.position.x + 8.0, sub_y), Loc.t("collection.owned"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0, 13, UiTokens.INK_MUTED)
		else:
			var c_col := UiTokens.ACCENT_SUNSET if can_afford else UiTokens.INK_MUTED
			var label := "%d" % cost
			var tw := f_sub.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var cx := r.get_center().x
			draw_circle(Vector2(cx - tw * 0.5 - 8.0, sub_y - 4.5), 4.5, c_col)
			draw_string(f_sub, Vector2(cx - tw * 0.5 + 1.0, sub_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c_col)

	func _draw_corner_badge(badge_c: Vector2) -> void:
		if is_equipped:
			draw_circle(badge_c, 11.5, UiTokens.STATE_SUCCESS)
			draw_polyline(PackedVector2Array([badge_c + Vector2(-5, 0), badge_c + Vector2(-1, 4), badge_c + Vector2(5, -4)]), UiTokens.BG_MIDNIGHT, 2.4, true)
		elif not is_owned:
			draw_circle(badge_c, 11.0, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.84))
			var lc := UiTokens.ACCENT_SUNSET if can_afford else UiTokens.INK_MUTED
			draw_arc(badge_c + Vector2(0, -2), 3.6, PI, TAU, 12, lc, 1.8, true)
			draw_rect(Rect2(badge_c.x - 4.8, badge_c.y - 2.0, 9.6, 6.8), lc)

	func _draw_city_panorama(rect: Rect2) -> void:
		var th := UiTokens.city_theme(item_id)
		# Twilight sky gradient box
		UiDraw.round_rect(self, rect, 12, th.paper_top)
		var inset := rect.grow(-1.0)
		var horizon := inset.position.y + inset.size.y * 0.64
		draw_polygon(
			PackedVector2Array([inset.position, Vector2(inset.end.x, inset.position.y), Vector2(inset.end.x, horizon), Vector2(inset.position.x, horizon)]),
			PackedColorArray([th.paper_top, th.paper_top, Pal.mix(th.paper_top, th.accent, 0.28), Pal.mix(th.paper_top, th.accent, 0.28)]))
		# Smooth sunset glow & sun disc
		var sun := Vector2(inset.position.x + inset.size.x * (0.72 if item_id != "istanbul" else 0.30), horizon - inset.size.y * 0.08)
		UiTokens.draw_radial_fan(self, sun, inset.size.y * 0.56, Pal.with_alpha(th.accent, 0.42), Pal.with_alpha(th.accent, 0.0), horizon + 4.0, 24)
		UiTokens.draw_radial_fan(self, sun, inset.size.y * 0.20, UiTokens.INK_IVORY, th.accent, horizon + 1.0, 24)
		# Tiny stars
		for k in 7:
			var sx := inset.position.x + inset.size.x * (0.10 + float((k * 37) % 80) / 100.0)
			var sy := inset.position.y + inset.size.y * (0.12 + float((k * 23) % 34) / 100.0)
			draw_circle(Vector2(sx, sy), 1.2, Pal.with_alpha(UiTokens.INK_IVORY, 0.65))
		# Distant hill ridge
		var hill_pts := PackedVector2Array()
		for k in 17:
			var t := float(k) / 16.0
			var hx := lerpf(inset.position.x, inset.end.x, t)
			var hy := horizon - sin(t * PI * 1.4 + (0.4 if item_id == "sarajevo" else 1.2)) * (inset.size.y * 0.14)
			hill_pts.append(Vector2(hx, hy))
		hill_pts.append(Vector2(inset.end.x, inset.end.y))
		hill_pts.append(Vector2(inset.position.x, inset.end.y))
		draw_colored_polygon(hill_pts, th.hill)

		# City-specific landmark silhouettes & rooftops
		var base_y := inset.end.y
		var dark: Color = th.paper_bot
		if item_id == "sarajevo":
			# Minaret + dome on right, Sebilj & hipped Bosnian terracotta roofs across foreground
			var mx := inset.position.x + inset.size.x * 0.78
			draw_rect(Rect2(mx - 2.0, horizon - 30.0, 4.0, base_y - (horizon - 30.0)), dark)
			draw_colored_polygon(PackedVector2Array([Vector2(mx - 3, horizon - 30), Vector2(mx + 3, horizon - 30), Vector2(mx, horizon - 39)]), dark)
			draw_circle(Vector2(mx - 14.0, horizon - 6.0), 10.0, dark)
			# Sebilj silhouette on left
			var sx2 := inset.position.x + inset.size.x * 0.24
			draw_rect(Rect2(sx2 - 11.0, horizon - 10.0, 22.0, base_y - (horizon - 10.0)), dark)
			draw_circle(Vector2(sx2, horizon - 12.0), 10.0, dark)
			draw_line(Vector2(sx2 - 14.0, horizon - 10.0), Vector2(sx2 + 14.0, horizon - 10.0), th.accent, 1.4, true)
			# Clustered terracotta Bosnian roofs along bottom
			for k in 4:
				var rx := inset.position.x + inset.size.x * (0.14 + float(k) * 0.24)
				var ry := base_y - 16.0 - float(k % 2) * 5.0
				draw_rect(Rect2(rx - 14.0, ry, 28.0, base_y - ry), dark.lightened(0.06))
				draw_colored_polygon(PackedVector2Array([Vector2(rx - 17, ry), Vector2(rx + 17, ry), Vector2(rx + 9, ry - 10), Vector2(rx - 9, ry - 10)]), th.roof)
				draw_rect(Rect2(rx - 2.0, ry + 5.0, 4.0, 5.0), Pal.with_alpha(th.accent, 0.75))
		elif item_id == "istanbul":
			# Bosphorus shimmering water along lower third
			draw_rect(Rect2(inset.position.x, horizon + 4.0, inset.size.x, base_y - (horizon + 4.0)), th.water)
			for k in 5:
				var wx := inset.position.x + inset.size.x * (0.14 + float(k) * 0.17)
				var wy := horizon + 12.0 + float(k % 2) * 8.0
				draw_line(Vector2(wx, wy), Vector2(wx + 14.0, wy), Pal.with_alpha(th.accent, 0.45), 1.4, true)
			# Ottoman multi-dome mosque + twin slender minarets
			var cx := inset.position.x + inset.size.x * 0.52
			for off in [-26.0, 26.0]:
				draw_rect(Rect2(cx + off - 1.8, horizon - 32.0, 3.6, 38.0), dark)
				draw_colored_polygon(PackedVector2Array([Vector2(cx + off - 2.6, horizon - 32), Vector2(cx + off + 2.6, horizon - 32), Vector2(cx + off, horizon - 40)]), dark)
			draw_circle(Vector2(cx - 12.0, horizon - 4.0), 9.0, dark)
			draw_circle(Vector2(cx + 12.0, horizon - 4.0), 9.0, dark)
			draw_circle(Vector2(cx, horizon - 11.0), 14.0, dark)
			draw_rect(Rect2(cx - 24.0, horizon - 6.0, 48.0, 12.0), dark)
			# Galata Tower on left
			var gx := inset.position.x + inset.size.x * 0.18
			draw_rect(Rect2(gx - 5.5, horizon - 20.0, 11.0, 26.0), dark)
			draw_colored_polygon(PackedVector2Array([Vector2(gx - 6.5, horizon - 20), Vector2(gx + 6.5, horizon - 20), Vector2(gx, horizon - 32)]), th.roof)
			draw_circle(Vector2(gx, horizon - 14.0), 1.6, th.accent)
		else:
			# Paris: Eiffel Tower + Sacre-Coeur domes + Haussmann zinc mansards
			var ex := inset.position.x + inset.size.x * 0.66
			draw_colored_polygon(PackedVector2Array([
				Vector2(ex - 16, horizon + 10), Vector2(ex - 7, horizon - 8), Vector2(ex - 3, horizon - 30), Vector2(ex - 1, horizon - 44),
				Vector2(ex + 1, horizon - 44), Vector2(ex + 3, horizon - 30), Vector2(ex + 7, horizon - 8), Vector2(ex + 16, horizon + 10),
				Vector2(ex + 7, horizon + 10), Vector2(ex + 4, horizon + 2), Vector2(ex - 4, horizon + 2), Vector2(ex - 7, horizon + 10)
			]), dark)
			draw_line(Vector2(ex - 9, horizon - 8), Vector2(ex + 9, horizon - 8), Pal.with_alpha(th.accent, 0.72), 1.4, true)
			draw_circle(Vector2(ex, horizon - 45), 2.0, th.accent)
			# Haussmann foreground townhouses with glowing windows
			for k in 4:
				var px := inset.position.x + inset.size.x * (0.14 + float(k) * 0.24)
				var py := base_y - 18.0 - float((k + 1) % 2) * 6.0
				draw_rect(Rect2(px - 15.0, py, 30.0, base_y - py), dark.lightened(0.08))
				draw_colored_polygon(PackedVector2Array([Vector2(px - 16, py), Vector2(px + 16, py), Vector2(px + 11, py - 8), Vector2(px - 11, py - 8)]), th.roof)
				draw_rect(Rect2(px - 5.0, py + 5.0, 4.0, 6.0), Pal.with_alpha(th.accent, 0.68))
				draw_rect(Rect2(px + 2.0, py + 5.0, 4.0, 6.0), Pal.with_alpha(th.accent, 0.48))
		UiDraw.round_rect(self, rect, 12, Color(0, 0, 0, 0), Pal.with_alpha(UiTokens.INK_IVORY, 0.16), 1)

	func _draw_swatch(rect: Rect2) -> void:
		match group:
			"cat":
				UiDraw.round_rect(self, rect, 12, Color("131c2e"))
				var coat_cols: Array = CollectionCatalog.CATS.get(item_id, CollectionCatalog.CATS["black"]).colors
				var halo_c: Color = coat_cols[2].lerp(UiTokens.ACCENT_SUNSET, 0.45)
				UiTokens.draw_radial_fan(self, rect.get_center() + Vector2(0, 4.0), minf(rect.size.x, rect.size.y) * 0.56, Pal.with_alpha(halo_c, 0.24), Pal.with_alpha(halo_c, 0.0), 1e9, 24)
				# Subtle floor shadow beneath paws
				var sh_c := Vector2(rect.get_center().x, rect.end.y - 9.0)
				var sh_pts := PackedVector2Array()
				for k in 20:
					var a := TAU * float(k) / 20.0
					sh_pts.append(sh_c + Vector2(cos(a) * rect.size.x * 0.28, sin(a) * 4.5))
				draw_colored_polygon(sh_pts, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.65))
				var tex := JourneyArt.cat_pose(item_id, "idle")
				if tex != null:
					var s := minf((rect.size.x - 14.0) / float(tex.get_width()), (rect.size.y - 8.0) / float(tex.get_height()))
					var dw := float(tex.get_width()) * s
					var dh := float(tex.get_height()) * s
					var p := Vector2(rect.get_center().x - dw * 0.5, rect.end.y - dh - 5.0)
					var mod := Color.WHITE if is_owned or is_previewed else Color(0.84, 0.87, 0.94, 0.90)
					draw_texture_rect(tex, Rect2(p, Vector2(dw, dh)), false, mod)
			"scarf":
				UiDraw.round_rect(self, rect, 12, Color("131c2e"))
				var cols: Array = CollectionCatalog.SCARVES.get(item_id, CollectionCatalog.SCARVES["dusk"]).colors
				CollectionScreen.draw_scarf_art(self, rect.get_center() + Vector2(-2.0, -4.0), minf(rect.size.x * 0.95, rect.size.y * 1.15), cols)
			"trail":
				UiDraw.round_rect(self, rect, 12, Color("0f1729"))
				var cols: Array = CollectionCatalog.TRAILS.get(item_id, CollectionCatalog.TRAILS["none"]).colors
				var c0: Color = cols[0]
				var c1: Color = cols[1]
				var x0 := rect.position.x + 18.0
				var x1 := rect.end.x - 18.0
				var base_y := rect.end.y - 16.0
				var arc_h := rect.size.y * 0.56
				if item_id == "none":
					for ln in 3:
						var pts := PackedVector2Array()
						for k in 13:
							var t := float(k) / 12.0
							pts.append(Vector2(lerpf(x0, x1, t), base_y - sin(t * PI) * arc_h + float(ln - 1) * 5.0))
						draw_polyline(pts, Pal.with_alpha(UiTokens.INK_IVORY, 0.34 - absf(float(ln - 1)) * 0.10), 1.8, true)
				else:
					var segs := 18
					for s in segs:
						var t0 := float(s) / float(segs)
						var t1 := float(s + 1) / float(segs)
						var p0 := Vector2(lerpf(x0, x1, t0), base_y - sin(t0 * PI) * arc_h)
						var p1 := Vector2(lerpf(x0, x1, t1), base_y - sin(t1 * PI) * arc_h)
						var col := c1.lerp(c0, t1)
						var a := clampf(t1 * 1.25, 0.15, 1.0)
						draw_line(p0, p1, Pal.with_alpha(col, 0.25 * a), lerpf(2.0, 11.0, t1), true)
						draw_line(p0, p1, Pal.with_alpha(col, 0.90 * a), lerpf(1.0, 3.8, t1), true)
					for k in 5:
						var t := 0.22 + float(k) * 0.17
						var pp := Vector2(lerpf(x0, x1, t), base_y - sin(t * PI) * arc_h + (5.0 if k % 2 == 0 else -5.0))
						var rad := lerpf(3.2, 6.8, t)
						if item_id in ["stardust", "golden"]:
							UiDraw.sparkle(self, pp, rad * 1.25, c0)
						elif item_id == "sakura":
							draw_set_transform(pp, float(k) * 0.8, Vector2.ONE)
							draw_colored_polygon(PackedVector2Array([Vector2(0, -rad), Vector2(rad * 0.65, 0), Vector2(0, rad), Vector2(-rad * 0.65, 0)]), c0)
							draw_set_transform(Vector2.ZERO)
						else:
							draw_circle(pp, rad * 0.65, c0)
