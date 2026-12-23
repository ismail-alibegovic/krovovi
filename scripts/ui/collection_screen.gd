class_name CollectionScreen
extends FullScreenPage
## Dedicated full-screen interactive wardrobe and travel collection for Cities,
## Cats, Scarves, and Trails. Features a live interactive rooftop stage (tap to
## pet, swipe to browse), a scrollable illustrated card grid with real swatches
## and thumbnails, preview-before-purchase without mutating persistence, and a
## clean equipped badge instead of a redundant disabled button.

signal shop_requested
signal trial_requested(group: String, item: String)

const GROUPS := ["city", "cat", "scarf", "trail"]
const PREVIEW_ROOF := preload("res://resources/rooftops/terracotta_small.tres")

var group := "city"
var current_item := ""

var _back: SoftButton
var _heading: Label
var _count_lbl: Label
var _balance: Label
var _tabs: Array[SoftButton] = []

var _preview: Control
var _city_view: Backdrop
var _preview_roof: Rooftop
var _preview_shadow: CatShadow
var _preview_fx: FeedbackFx
var _cat_view: Cat
var _preview_frame: Control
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
var _swipe_start := Vector2.INF
var _busy_buy := false


func _build() -> void:
	# --- Header ------------------------------------------------------------
	_back = SoftButton.new()
	_back.name = "Back"
	_back.kind = SoftButton.Kind.ICON
	_back.icon_name = "back"
	_back.custom_minimum_size = Vector2(60, 60)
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

	_preview_roof = Rooftop.new()
	_preview.add_child(_preview_roof)
	_preview_roof.setup(RooftopGeometry.new(PREVIEW_ROOF))
	_preview_roof.set_jump_target(false)

	_preview_shadow = CatShadow.new()
	_preview.add_child(_preview_shadow)
	_preview_shadow.z_index = 2
	_preview_shadow.facing = 1.0
	_preview_shadow.amount = 0.85

	_preview_fx = FeedbackFx.new()
	_preview_fx.z_index = 3
	_preview.add_child(_preview_fx)

	_cat_view = Cat.new()
	_cat_view.z_index = 5
	_cat_view.set_state(Cat.State.IDLE)
	_preview.add_child(_cat_view)

	_preview_frame = Control.new()
	_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_frame.draw.connect(_draw_preview_frame)
	_preview.add_child(_preview_frame)

	_preview_hint = Typo.label("", Typo.ui_medium(), 15, Pal.with_alpha(UiTokens.INK_IVORY, 0.70), HORIZONTAL_ALIGNMENT_CENTER, true)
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
	_card_grid.add_theme_constant_override("h_separation", 10)
	_card_grid.add_theme_constant_override("v_separation", 10)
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
		PackedColorArray([UiTokens.SURFACE_TWILIGHT.darkened(0.18), UiTokens.SURFACE_TWILIGHT.darkened(0.18), UiTokens.BG_MIDNIGHT, UiTokens.BG_MIDNIGHT]))


func _draw_preview_frame() -> void:
	var r := Rect2(Vector2.ZERO, _preview_frame.size)
	if r.size.y > 48.0:
		_preview_frame.draw_polygon(
			PackedVector2Array([Vector2(0, r.size.y - 46.0), Vector2(r.size.x, r.size.y - 46.0), Vector2(r.size.x, r.size.y), Vector2(0, r.size.y)]),
			PackedColorArray([Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.0), Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.0), Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.72), Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.72)]))
	# Subtle vignette frame border around the rooftop viewport.
	UiDraw.round_rect(_preview_frame, r, UiTokens.RAD_LG, Color(0, 0, 0, 0), UiTokens.BORDER_MEDIUM, 2)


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

	# Preview stage (keeps >= 282 px height on standard portrait screens for visual breathing room & smoke check)
	var preview_y := tabs_y + 56.0
	var preview_h := 220.0 if h < 930.0 else clampf(h * 0.26, 286.0, 340.0)
	_preview.position = Vector2(left, preview_y)
	_preview.size = Vector2(cw, preview_h)
	_preview_hint.position = Vector2(0, preview_h - 28.0)
	_preview_hint.size = Vector2(cw, 22.0)
	_layout_preview()

	# Selected item header
	var info_y := preview_y + preview_h + 12.0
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

	# Scrollable card grid fills all remaining middle height cleanly
	var grid_top := info_y + 74.0
	var grid_h := maxf(120.0, cursor_y - grid_top - 10.0)
	_card_scroll.position = Vector2(left, grid_top)
	_card_scroll.size = Vector2(cw, grid_h)
	_card_grid.columns = 2 if cw < 420.0 else 3
	var cols := _card_grid.columns
	var card_w := floorf((cw - 10.0 * float(cols - 1) - 4.0) / float(cols))
	var card_h := 132.0 if h >= 930.0 else 112.0
	for card: CollectionCard in _cards.values():
		if is_instance_valid(card):
			card.custom_minimum_size = Vector2(card_w, card_h)


func _layout_preview() -> void:
	if _preview == null or _preview.size.x < 10.0:
		return
	var ps := minf(_preview.size.x / 540.0, _preview.size.y / 282.0)
	_preview_roof.scale = Vector2.ONE * 0.72 * ps
	_cat_view.scale = Vector2.ONE * 1.58 * ps
	_preview_shadow.scale = Vector2.ONE * 1.58 * ps
	_preview_roof.position = _preview.size * Vector2(0.50, 0.70)
	var cat_pos := _preview_roof.position + Vector2(-4.0 * ps, -4.0 * ps)
	_cat_view.position = cat_pos
	_preview_shadow.position = cat_pos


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
		elif group != "city":
			# Tap the cat in showcase for a playful reaction!
			_pet_timer = 0.65
			_cat_view.set_state(Cat.State.PERFECT)
			Audio.play_sfx("ui_confirm", 0.08, -7.0, 1.25)
			Audio.haptic("landing")
			accept_event()


func _animate(delta: float) -> void:
	if _pet_timer > 0.0:
		_pet_timer = maxf(0.0, _pet_timer - delta)
		if _pet_timer <= 0.0 and group != "trail":
			_cat_view.set_state(Cat.State.IDLE)
	if group == "trail" and is_instance_valid(_preview_fx):
		if not UiTokens.reduced_motion():
			_preview_t += delta
		var arc_x := _preview.size.x * (0.28 + 0.44 * (0.5 + 0.5 * sin(_preview_t * 2.0)))
		var arc_y := _preview.size.y * 0.66 - absf(cos(_preview_t * 2.0)) * (_preview.size.y * 0.16)
		_cat_view.position = Vector2(arc_x, arc_y)
		_cat_view.facing = 1.0 if cos(_preview_t * 2.0) >= 0.0 else -1.0
		_cat_view.set_state(Cat.State.AIRBORNE)
		_preview_fx.trail_step(Vector2(arc_x, arc_y - 12.0), current_item, 0, delta)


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
	_preview_hint.text = "" if group == "city" else Loc.t("collection.preview_hint")
	_preview_hint.visible = group != "city"

	# Update live preview (never mutates persistence)
	var show_city := current_item if group == "city" else Collection.selected("city")
	_city_view.set_city(show_city)
	_cat_view.visible = group != "city"
	_preview_roof.visible = group in ["cat", "scarf"]
	_preview_shadow.visible = group in ["cat", "scarf"]
	if group != "trail":
		_cat_view.set_state(Cat.State.PERFECT if _pet_timer > 0.0 else Cat.State.IDLE)
		_cat_view.facing = 1.0
		_preview_shadow.facing = 1.0
	_preview_roof.def = CollectionCatalog.dress_roof(PREVIEW_ROOF, show_city)
	_preview_roof.queue_redraw()
	_cat_view.set_costume(current_item if group == "cat" else Collection.selected("cat"), current_item if group == "scarf" else Collection.selected("scarf"))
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
		card.cost = CollectionCatalog.price(group, item_id)
		card.is_owned = Collection.ledger.has_item(group, item_id)
		card.is_equipped = equipped_id == item_id
		card.is_previewed = current_item == item_id
		card.can_afford = bal >= card.cost
		card.tooltip_text = card.title
		card.queue_redraw()

	# Action bar: hide disabled CTA for equipped items and display clean Equipped badge!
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
# Sub-components: EquippedPill & Illustrated CollectionCard
# ---------------------------------------------------------------------------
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
		UiDraw.round_rect(self, r, UiTokens.RAD_MD, Pal.with_alpha(bg, 0.94), border, bw)

		# Top visual swatch area
		var swatch := Rect2(r.position.x + 8.0, r.position.y + 8.0, r.size.x - 16.0, r.size.y * 0.56)
		_draw_swatch(swatch)

		# Semantic badge in top-right corner
		var badge_c := Vector2(r.end.x - 18.0, r.position.y + 18.0)
		if is_equipped:
			draw_circle(badge_c, 11.0, UiTokens.STATE_SUCCESS)
			draw_polyline(PackedVector2Array([badge_c + Vector2(-5, 0), badge_c + Vector2(-1, 4), badge_c + Vector2(5, -4)]), UiTokens.BG_MIDNIGHT, 2.4, true)
		elif not is_owned:
			draw_circle(badge_c, 10.5, Pal.with_alpha(UiTokens.SURFACE_DEEP, 0.78))
			draw_arc(badge_c + Vector2(0, -2), 3.6, PI, TAU, 12, UiTokens.ACCENT_SUNSET if can_afford else UiTokens.INK_MUTED, 1.8, true)
			draw_rect(Rect2(badge_c.x - 4.8, badge_c.y - 2.0, 9.6, 6.8), UiTokens.ACCENT_SUNSET if can_afford else UiTokens.INK_MUTED)

		# Title + price/status footer
		var f_name := Typo.ui_semibold()
		var fs_name := 15 if r.size.x < 145.0 else 17
		var name_y := swatch.end.y + 20.0
		draw_string(f_name, Vector2(r.position.x + 8.0, name_y), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0, fs_name, UiTokens.INK_IVORY if is_owned or is_previewed else UiTokens.INK_SECONDARY)

		var f_sub := Typo.ui_medium()
		var sub_y := r.end.y - 10.0
		if is_equipped:
			draw_string(f_sub, Vector2(r.position.x + 8.0, sub_y), Loc.t("collection.equipped_badge"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0, 13, UiTokens.STATE_SUCCESS)
		elif is_owned:
			draw_string(f_sub, Vector2(r.position.x + 8.0, sub_y), Loc.t("collection.owned"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0, 13, UiTokens.INK_MUTED)
		else:
			var c_col := UiTokens.ACCENT_SUNSET if can_afford else UiTokens.INK_MUTED
			draw_string(f_sub, Vector2(r.position.x + 8.0, sub_y), "%d" % cost, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0, 14, c_col)

		if has_focus():
			UiDraw.round_rect(self, r.grow(2.5), UiTokens.RAD_MD + 2, Color(0, 0, 0, 0), UiTokens.ACCENT_SUNSET, 2)

	func _draw_swatch(rect: Rect2) -> void:
		match group:
			"city":
				var th := UiTokens.city_theme(item_id)
				UiDraw.round_rect(self, rect, 12, th.paper_top)
				var sun := Vector2(rect.position.x + rect.size.x * 0.68, rect.position.y + rect.size.y * 0.48)
				draw_circle(sun, rect.size.y * 0.28, Pal.with_alpha(th.accent, 0.85))
				# Mini skyline silhouette inside card swatch
				var base_y := rect.end.y
				draw_rect(Rect2(rect.position.x, base_y - rect.size.y * 0.34, rect.size.x, rect.size.y * 0.34), th.hill)
				if item_id == "sarajevo":
					draw_colored_polygon(PackedVector2Array([Vector2(rect.position.x + 18, base_y - 14), Vector2(rect.position.x + 42, base_y - 14), Vector2(rect.position.x + 30, base_y - 34)]), th.roof)
					draw_rect(Rect2(rect.end.x - 28, base_y - 44, 4, 30), th.paper_bot)
				elif item_id == "istanbul":
					draw_circle(Vector2(rect.get_center().x, base_y - 20), 14.0, th.paper_bot)
					draw_rect(Rect2(rect.get_center().x - 22, base_y - 42, 3.5, 32), th.paper_bot)
					draw_rect(Rect2(rect.get_center().x + 19, base_y - 42, 3.5, 32), th.paper_bot)
				else:
					var ex := rect.get_center().x
					draw_colored_polygon(PackedVector2Array([Vector2(ex - 12, base_y - 6), Vector2(ex - 2, base_y - 48), Vector2(ex + 2, base_y - 48), Vector2(ex + 12, base_y - 6)]), th.paper_bot)
			"cat":
				UiDraw.round_rect(self, rect, 12, Pal.with_alpha(UiTokens.BG_MIDNIGHT, 0.65))
				var tex := JourneyArt.cat_pose(item_id, "idle")
				if tex != null:
					var s := minf((rect.size.x - 16.0) / float(tex.get_width()), (rect.size.y - 6.0) / float(tex.get_height()))
					var dw := float(tex.get_width()) * s
					var dh := float(tex.get_height()) * s
					var p := Vector2(rect.get_center().x - dw * 0.5, rect.end.y - dh - 2.0)
					var mod := Color.WHITE if is_owned or is_previewed else Color(0.82, 0.85, 0.92, 0.86)
					draw_texture_rect(tex, Rect2(p, Vector2(dw, dh)), false, mod)
			"scarf":
				UiDraw.round_rect(self, rect, 12, Pal.with_alpha(UiTokens.BG_MIDNIGHT, 0.65))
				var cols: Array = CollectionCatalog.SCARVES.get(item_id, CollectionCatalog.SCARVES["dusk"]).colors
				var c := rect.get_center()
				var bw := rect.size.x * 0.64
				UiDraw.round_rect(self, Rect2(c.x - bw * 0.5, c.y - 12.0, bw, 22.0), 10, cols[0], cols[1], 2)
				draw_line(Vector2(c.x - bw * 0.38, c.y - 1.0), Vector2(c.x + bw * 0.38, c.y - 1.0), cols[2], 3.0, true)
				# Tail ribbon
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x + bw * 0.14, c.y + 6.0), Vector2(c.x + bw * 0.38, c.y + 6.0),
					Vector2(c.x + bw * 0.44, c.y + 24.0), Vector2(c.x + bw * 0.20, c.y + 24.0)
				]), cols[1])
			"trail":
				UiDraw.round_rect(self, rect, 12, Pal.with_alpha(UiTokens.BG_MIDNIGHT, 0.72))
				var cols: Array = CollectionCatalog.TRAILS.get(item_id, CollectionCatalog.TRAILS["none"]).colors
				for k in 7:
					var t := float(k) / 6.0
					var px := lerpf(rect.position.x + 16.0, rect.end.x - 16.0, t)
					var py := rect.end.y - 14.0 - sin(t * PI) * (rect.size.y * 0.52)
					var rad := lerpf(2.2, 6.4, t)
					var col: Color = cols[0].lerp(cols[1], t)
					draw_circle(Vector2(px, py), rad * 1.7, Pal.with_alpha(col, 0.22))
					if item_id == "stardust" or item_id == "golden":
						UiDraw.sparkle(self, Vector2(px, py), rad * 1.4, col)
					else:
						draw_circle(Vector2(px, py), rad, col)
