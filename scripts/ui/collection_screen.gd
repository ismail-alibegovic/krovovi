class_name CollectionScreen
extends ModalOverlay

signal shop_requested
signal trial_requested(group: String, item: String)

const GROUPS := ["city", "cat", "scarf", "trail"]
var group := "city"
var current_item := ""
var _tabs: Array[SoftButton] = []
var _heading: Label
var _balance: Label
var _preview: Control
var _city_view: Backdrop
var _cat_view: Cat
var _preview_roof: Rooftop
var _preview_fx: FeedbackFx
const PREVIEW_ROOF := preload("res://resources/rooftops/terracotta_small.tres")
var _item_name: Label
var _item_note: Label
var _index: Label
var _state: Label
var _frame: Panel
var _nav: HBoxContainer
var _prev: SoftButton
var _next: SoftButton
var _use: SoftButton
var _trial_btn: SoftButton
var _shop_btn: SoftButton
var _back: SoftButton
var _status: Label
var _preview_t := 0.0


func _init() -> void:
	_max_width = 620.0
	_pad_x = 32.0
	_pad_top = 56.0
	_pad_bottom = 28.0


func _build_content() -> void:
	var headline := HBoxContainer.new()
	headline.add_theme_constant_override("separation", 12)
	content.add_child(headline)
	_heading = Typo.label("", Typo.heading(), 38, Pal.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headline.add_child(_heading)
	_balance = Typo.label("", Typo.ui_semibold(), 19, Pal.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	headline.add_child(_balance)
	add_spacer(5)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for g: String in GROUPS:
		var button := _small_button("", func(): _select_group(g))
		button.font_size = 20
		row.add_child(button)
		_tabs.append(button)
	add_spacer(6)
	_preview = Control.new()
	_preview.custom_minimum_size.y = 282
	_preview.clip_contents = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_preview)
	_city_view = Backdrop.new()
	_preview.add_child(_city_view)
	_city_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_roof = Rooftop.new()
	_preview.add_child(_preview_roof)
	_preview_roof.setup(RooftopGeometry.new(PREVIEW_ROOF))
	_preview_roof.scale = Vector2.ONE * 0.71
	_preview_roof.set_jump_target(false)
	_preview_fx = FeedbackFx.new()
	_preview.add_child(_preview_fx)
	_cat_view = Cat.new()
	_cat_view.scale = Vector2.ONE * 1.65
	_cat_view.set_state(Cat.State.RESTING)
	_preview.add_child(_cat_view)
	_frame = Panel.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := StyleBoxFlat.new()
	border.bg_color = Color.TRANSPARENT
	border.border_color = Pal.with_alpha(Pal.CREAM, 0.28)
	border.set_border_width_all(2)
	_frame.add_theme_stylebox_override("panel", border)
	_preview.add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.resized.connect(_layout_preview)

	_nav = HBoxContainer.new()
	_nav.add_theme_constant_override("separation", 10)
	content.add_child(_nav)
	_prev = _small_button("‹", func(): _move(-1), false)
	_nav.add_child(_prev)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nav.add_child(copy)
	_item_name = Typo.label("", Typo.heading_soft(), 37, Pal.CREAM)
	copy.add_child(_item_name)
	_index = Typo.label("", Typo.ui_medium(), 22, Pal.CREAM)
	_index.add_theme_color_override("font_color", Pal.with_alpha(Pal.CREAM, 0.72))
	copy.add_child(_index)
	_next = _small_button("›", func(): _move(1), false)
	_nav.add_child(_next)
	_state = add_caption("", 18)
	_item_note = add_subtitle("", 22, Pal.CREAM)
	_use = add_button("", SoftButton.Kind.PRIMARY, "use", 72, 27)
	_trial_btn = add_button("", SoftButton.Kind.SECONDARY, "trial", 58, 22)
	_trial_btn.hide()
	_shop_btn = add_button("", SoftButton.Kind.SECONDARY, "shop", 56, 22)
	_shop_btn.hide()
	_status = add_subtitle("", 21, Pal.AMBER)
	_status.hide()
	_back = add_button("", SoftButton.Kind.GHOST, "close", 58, 25)
	action.connect(_on_action)


func _small_button(title: String, callback: Callable, expand: bool = true) -> SoftButton:
	var b := SoftButton.new()
	b.text = title
	b.kind = SoftButton.Kind.SECONDARY
	b.font_size = 23 if expand else 42
	b.custom_minimum_size = Vector2(0 if expand else 64, 58)
	if expand:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	return b


func _layout_card() -> void:
	if is_instance_valid(_preview):
		var compact := size.y < 930
		_pad_top = 42.0 if compact else 56.0
		_preview.custom_minimum_size.y = 208.0 if compact else 282.0
	super._layout_card()


func _layout_preview() -> void:
	var preview_scale := minf(_preview.size.x / 540.0, _preview.size.y / 282.0)
	_preview_roof.scale = Vector2.ONE * 0.71 * preview_scale
	_cat_view.scale = Vector2.ONE * 1.65 * preview_scale
	_preview_roof.position = _preview.size * Vector2(0.50, 0.69)
	_cat_view.position = _preview_roof.position + Vector2(-8, -4)


func _process(delta: float) -> void:
	super._process(delta)
	if is_open() and group == "trail" and is_instance_valid(_preview_fx):
		_preview_t += delta
		var arc_x := _preview.size.x * (0.28 + 0.44 * (0.5 + 0.5 * sin(_preview_t * 2.1)))
		var arc_y := _preview.size.y * 0.68 - absf(cos(_preview_t * 2.1)) * (_preview.size.y * 0.16)
		_cat_view.position = Vector2(arc_x, arc_y)
		_cat_view.facing = 1.0 if cos(_preview_t * 2.1) >= 0.0 else -1.0
		_cat_view.set_state(Cat.State.AIRBORNE)
		_preview_fx.trail_step(Vector2(arc_x, arc_y - 12.0), current_item, 0, delta)


func show_collection() -> void:
	get_viewport().gui_release_focus()
	_status.text = ""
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
	if is_instance_valid(_preview_fx):
		_preview_fx.clear()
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
		var was_locked := not Collection.ledger.has_item(group, current_item)
		if Collection.choose(group, current_item, was_locked):
			if was_locked:
				Audio.play_unlock()
				Audio.haptic("perfect")
			_status.text = Loc.t("collection.unlocked") if was_locked else ""
		else:
			_status.text = Loc.t("collection.save_error")
		refresh_texts()


func refresh_texts() -> void:
	if _balance == null:
		return
	var ids := CollectionCatalog.entries(group).keys()
	if not current_item in ids:
		current_item = str(ids[0])
	for i in GROUPS.size():
		_tabs[i].text = Loc.t("collection.tab." + GROUPS[i])
		_tabs[i].kind = SoftButton.Kind.PRIMARY if group == GROUPS[i] else SoftButton.Kind.SECONDARY
		_tabs[i].queue_redraw()
	_heading.text = Loc.t("collection.heading")
	_balance.text = Loc.t("collection.wallet", [Collection.balance()])
	_item_name.text = Loc.t("collection.item." + current_item)
	_index.text = "%s  /  %s" % [str(ids.find(current_item) + 1).pad_zeros(2), str(ids.size()).pad_zeros(2)]
	_prev.tooltip_text = Loc.t("collection.prev")
	_next.tooltip_text = Loc.t("collection.next")
	_back.text = Loc.t("collection.back")
	_city_view.set_city(current_item if group == "city" else Collection.selected("city"))
	_cat_view.visible = group != "city"
	_preview_roof.visible = group in ["cat", "scarf"]
	if group != "trail":
		_cat_view.set_state(Cat.State.RESTING)
		_cat_view.facing = 1.0
	_preview_roof.def = CollectionCatalog.dress_roof(PREVIEW_ROOF, Collection.selected("city"))
	_preview_roof.queue_redraw()
	_cat_view.set_costume(current_item if group == "cat" else Collection.selected("cat"), current_item if group == "scarf" else Collection.selected("scarf"))
	_layout_preview()
	var selected := Collection.selected(group) == current_item
	var owned := Collection.ledger.has_item(group, current_item)
	var trial_active := str(Collection.trial_overrides.get(group, "")) == current_item
	var price := CollectionCatalog.price(group, current_item)
	_state.text = Loc.t("collection.selected" if selected else ("collection.trial_active" if trial_active else ("collection.owned" if owned else "collection.locked")))
	_state.add_theme_color_override("font_color", Pal.with_alpha(Pal.CREAM, 0.72) if owned and not selected else Pal.AMBER)
	_use.disabled = selected or not Collection.ledger.available or (not owned and Collection.balance() < price)
	_use.kind = SoftButton.Kind.SECONDARY if _use.disabled else SoftButton.Kind.PRIMARY
	_use.text = Loc.t("collection.selected") if selected else (Loc.t("collection.use") if owned else Loc.t("collection.unlock", [price]))
	_trial_btn.visible = not owned and not trial_active and Monetization.can_offer_reward("trial")
	_trial_btn.text = Loc.t("collection.try_video")
	_shop_btn.visible = not owned and Collection.balance() < price and Monetization.shop_enabled()
	_shop_btn.text = Loc.t("collection.get_coins")
	if not owned:
		_item_note.text = Loc.t("collection.need", [price - Collection.balance()]) if price > Collection.balance() else Loc.t("collection.afford")
	elif group == "city":
		_item_note.text = Loc.t("collection.city." + current_item)
	elif group == "trail":
		_item_note.text = Loc.t("collection.trail." + current_item)
	else:
		_item_note.text = Loc.t("collection.cosmetic")
	_status.visible = not _status.text.is_empty()
	_queue_layout()
